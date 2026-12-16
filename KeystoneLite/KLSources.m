#import "KLSources.h"
#import "KLSettings.h"
#import <CommonCrypto/CommonCryptor.h>

static NSString *const kSaavnBase = @"https://www.jiosaavn.com/api.php";

static NSString *KLDecodeEntities(id v) {
  if (![v isKindOfClass:[NSString class]]) return @"";
  NSString *r = v;
  r = [r stringByReplacingOccurrencesOfString:@"&quot;" withString:@"\""];
  r = [r stringByReplacingOccurrencesOfString:@"&#039;" withString:@"'"];
  r = [r stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
  r = [r stringByReplacingOccurrencesOfString:@"&lt;" withString:@"<"];
  r = [r stringByReplacingOccurrencesOfString:@"&gt;" withString:@">"];
  return r;
}

@interface KLYTResolve : NSObject
@property (nonatomic, copy) NSString *videoId, *visitor;
@property (nonatomic, strong) NSArray<NSDictionary *> *clients;
@property (nonatomic, strong) NSMutableArray<NSString *> *log;
@property (nonatomic, copy) void (^done)(NSURL *, NSDictionary *, NSString *);
- (void)tryClient:(NSUInteger)i;
@end

@interface KLSources (Private)
+ (void)postJSON:(NSURL *)url headers:(NSDictionary *)headers body:(NSDictionary *)body completion:(void (^)(id json, NSString *problem))completion;
+ (NSArray<NSDictionary *> *)ytPickFormats:(NSDictionary *)streaming;
+ (void)ytProbe:(NSURL *)url headers:(NSDictionary *)headers completion:(void (^)(BOOL ok))completion;
@end

@implementation KLStream
@end

@implementation KLSources

+ (NSURLSession *)session {
  static NSURLSession *s;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSURLSessionConfiguration *c = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    c.timeoutIntervalForRequest = 12;
    c.HTTPAdditionalHeaders = @{ @"Accept": @"application/json", @"Accept-Language": @"en-IN,en;q=0.9" };
    s = [NSURLSession sessionWithConfiguration:c];
  });
  return s;
}

/// completion(json, problem): json is nil on failure and problem says why ("no connection", "HTTP 403", ...).
+ (void)getJSON:(NSURL *)url completion:(void (^)(id json, NSString *problem))completion {
  [[[self session] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
    if (err || !data) { completion(nil, err ? @"no connection" : @"no data"); return; }
    NSInteger code = [resp isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)resp statusCode] : 0;
    if (code != 200) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    completion(json, json ? nil : @"bad response");
  }] resume];
}

+ (NSURL *)makeURL:(NSString *)base params:(NSDictionary *)params {
  NSURLComponents *c = [NSURLComponents componentsWithString:base];
  NSMutableArray *items = [NSMutableArray array];
  for (NSString *k in params) [items addObject:[NSURLQueryItem queryItemWithName:k value:params[k]]];
  c.queryItems = items;
  return c.URL;
}

+ (NSURL *)saavnCall:(NSString *)method params:(NSDictionary *)extra {
  NSMutableDictionary *p = [@{ @"__call": method, @"_format": @"json", @"_marker": @"0", @"api_version": @"4", @"ctx": @"android" } mutableCopy];
  [p addEntriesFromDictionary:extra];
  return [self makeURL:kSaavnBase params:p];
}

#pragma mark - Search

+ (void)search:(NSString *)query mode:(KLSourceMode)mode completion:(void (^)(NSArray<KLTrack *> *, NSString *))completion {
  NSString *q = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  if (q.length == 0) { completion(@[], @""); return; }
  __block NSArray *saavn = @[], *yt = @[];
  __block NSString *saavnProblem = nil, *ytProblem = nil;
  dispatch_group_t g = dispatch_group_create();
  if (mode != KLSourceYouTube) {
    dispatch_group_enter(g);
    [self searchSaavn:q completion:^(NSArray *r, NSString *p) { saavn = r; saavnProblem = p; dispatch_group_leave(g); }];
  }
  if (mode != KLSourceSaavn) {
    dispatch_group_enter(g);
    [self searchYouTube:q completion:^(NSArray *r, NSString *p) { yt = r; ytProblem = p; dispatch_group_leave(g); }];
  }
  dispatch_group_notify(g, dispatch_get_main_queue(), ^{
    NSMutableArray *out = [NSMutableArray array];
    NSUInteger n = MAX(saavn.count, yt.count);
    for (NSUInteger i = 0; i < n; i++) {     // interleave so both sources show near the top
      if (i < saavn.count) [out addObject:saavn[i]];
      if (i < yt.count) [out addObject:yt[i]];
    }
    NSMutableArray *parts = [NSMutableArray array];
    if (mode != KLSourceYouTube) [parts addObject:saavnProblem ? [@"JioSaavn: " stringByAppendingString:saavnProblem] : [NSString stringWithFormat:@"JioSaavn: %lu", (unsigned long)saavn.count]];
    if (mode != KLSourceSaavn) [parts addObject:ytProblem ? [@"YouTube Music: " stringByAppendingString:ytProblem] : [NSString stringWithFormat:@"YouTube Music: %lu", (unsigned long)yt.count]];
    completion(out, [parts componentsJoinedByString:@"   "]);
  });
}

+ (void)searchSaavn:(NSString *)q completion:(void (^)(NSArray *, NSString *))completion {
  NSURL *u = [self saavnCall:@"search.getResults" params:@{ @"q": q, @"p": @"1", @"n": @"20" }];
  [self getJSON:u completion:^(id json, NSString *problem) {
    if (!json) { completion(@[], problem); return; }
    NSMutableArray *out = [NSMutableArray array];
    NSArray *results = [json isKindOfClass:[NSDictionary class]] ? json[@"results"] : nil;
    if (![results isKindOfClass:[NSArray class]]) { completion(@[], @"unexpected reply"); return; }
    for (NSDictionary *s in results) {
      if (![s isKindOfClass:[NSDictionary class]]) continue;
      NSString *sid = [s[@"id"] isKindOfClass:[NSString class]] ? s[@"id"] : nil;
      if (sid.length == 0) continue;
      NSDictionary *info = [s[@"more_info"] isKindOfClass:[NSDictionary class]] ? s[@"more_info"] : @{};
      NSMutableArray *names = [NSMutableArray array];
      NSArray *primary = [info[@"artistMap"] isKindOfClass:[NSDictionary class]] ? info[@"artistMap"][@"primary_artists"] : nil;
      if ([primary isKindOfClass:[NSArray class]])
        for (NSDictionary *a in primary) if ([a isKindOfClass:[NSDictionary class]] && [a[@"name"] length]) [names addObject:a[@"name"]];
      NSString *img = [s[@"image"] isKindOfClass:[NSString class]] ? s[@"image"] : @"";
      img = [img stringByReplacingOccurrencesOfString:@"http://" withString:@"https://"];
      img = [img stringByReplacingOccurrencesOfString:@"150x150" withString:@"500x500"];
      img = [img stringByReplacingOccurrencesOfString:@"50x50" withString:@"500x500"];
      KLTrack *t = [KLTrack new];
      t.trackId = [@"saavn:" stringByAppendingString:sid];
      t.title = KLDecodeEntities(s[@"title"]);
      t.artist = names.count ? KLDecodeEntities([names componentsJoinedByString:@", "]) : @"Unknown Artist";
      t.artworkURL = img;
      t.duration = [[NSString stringWithFormat:@"%@", info[@"duration"] ?: @"0"] doubleValue];
      t.encryptedURL = [info[@"encrypted_media_url"] isKindOfClass:[NSString class]] ? info[@"encrypted_media_url"] : @"";
      t.has320 = [[[NSString stringWithFormat:@"%@", info[@"320kbps"]] lowercaseString] isEqualToString:@"true"];
      [out addObject:t];
    }
    completion(out, nil);
  }];
}

#pragma mark - Streams

+ (BOOL)hasSaavnKey {
  NSString *key = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"JioSaavnDesKey"];
  return [key isKindOfClass:[NSString class]] && key.length >= 8 && ![key hasPrefix:@"$("];
}

+ (void)streamForTrack:(KLTrack *)track completion:(void (^)(KLStream *, NSString *))completion {
  void (^done)(NSURL *, NSDictionary *, NSString *) = ^(NSURL *u, NSDictionary *h, NSString *why) {
    KLStream *st = nil;
    if (u) { st = [KLStream new]; st.url = u; st.headers = h ?: @{}; }
    dispatch_async(dispatch_get_main_queue(), ^{ completion(st, st ? nil : (why ?: @"unavailable")); });
  };
  if ([track.trackId hasPrefix:@"yt:"]) {
    [self resolveYouTube:[track.trackId substringFromIndex:3] completion:done];
    return;
  }
  if (![self hasSaavnKey]) { done(nil, nil, @"JioSaavn songs need the JIOSAAVN_DES_KEY secret in the build"); return; }
  if (track.encryptedURL.length) { done([self saavnURLFromEncrypted:track.encryptedURL has320:track.has320], nil, @"could not decrypt the JioSaavn link (wrong key?)"); return; }
  // Search did not include the stream link: ask the catalogue for the song's details.
  NSString *pid = [track.trackId substringFromIndex:6];
  [self getJSON:[self saavnCall:@"song.getDetails" params:@{ @"pids": pid }] completion:^(id json, NSString *problem) {
    NSDictionary *song = nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
      NSArray *songs = json[@"songs"];
      if ([songs isKindOfClass:[NSArray class]] && songs.count && [songs.firstObject isKindOfClass:[NSDictionary class]]) song = songs.firstObject;
      else if ([json[pid] isKindOfClass:[NSDictionary class]]) song = json[pid];
      else for (id v in [json allValues]) if ([v isKindOfClass:[NSDictionary class]]) { song = v; break; }
    }
    NSDictionary *info = [song[@"more_info"] isKindOfClass:[NSDictionary class]] ? song[@"more_info"] : nil;
    NSString *enc = [info[@"encrypted_media_url"] isKindOfClass:[NSString class]] ? info[@"encrypted_media_url"] : nil;
    if (!enc.length) { done(nil, nil, problem ? [@"JioSaavn: " stringByAppendingString:problem] : @"JioSaavn has no stream for this song"); return; }
    track.encryptedURL = enc;
    track.has320 = [[[NSString stringWithFormat:@"%@", info[@"320kbps"]] lowercaseString] isEqualToString:@"true"];
    done([self saavnURLFromEncrypted:enc has320:track.has320], nil, @"could not decrypt the JioSaavn link (wrong key?)");
  }];
}

+ (NSURL *)saavnURLFromEncrypted:(NSString *)enc has320:(BOOL)has320 {
  NSString *url = [self decryptSaavn:enc];
  if (!url.length) return nil;
  // The link names the 96 kbps file; a parallel 160 or 320 exists only when the catalogue says so.
  NSInteger want = [KLSettings qualityKbps];
  NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"_(48|96|160|320)\\.(mp4|aac|mp3)(?=[?#]|$)"
                                                                      options:NSRegularExpressionCaseInsensitive error:nil];
  NSTextCheckingResult *m = [re firstMatchInString:url options:0 range:NSMakeRange(0, url.length)];
  if (m && has320 && want > 96) {
    NSString *ext = [url substringWithRange:[m rangeAtIndex:2]];
    url = [url stringByReplacingCharactersInRange:m.range withString:[NSString stringWithFormat:@"_%ld.%@", (long)want, ext]];
  }
  url = [url stringByReplacingOccurrencesOfString:@"http://" withString:@"https://"];
  return [NSURL URLWithString:url];
}

/// JioSaavn's client-side obfuscation: single DES, ECB, PKCS7 over a base64 URL. The key is supplied at build time.
+ (NSString *)decryptSaavn:(NSString *)encrypted {
  NSString *key = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"JioSaavnDesKey"];
  if (![self hasSaavnKey] || encrypted.length == 0) return nil;
  NSData *keyData = [[key dataUsingEncoding:NSUTF8StringEncoding] subdataWithRange:NSMakeRange(0, 8)];
  NSData *input = [[NSData alloc] initWithBase64EncodedString:encrypted options:NSDataBase64DecodingIgnoreUnknownCharacters];
  if (!input.length) return nil;
  size_t outLen = 0;
  NSMutableData *out = [NSMutableData dataWithLength:input.length + kCCBlockSizeDES];
  CCCryptorStatus st = CCCrypt(kCCDecrypt, kCCAlgorithmDES, kCCOptionPKCS7Padding | kCCOptionECBMode,
                               keyData.bytes, kCCKeySizeDES, NULL, input.bytes, input.length,
                               out.mutableBytes, out.length, &outLen);
  if (st != kCCSuccess) return nil;
  out.length = outLen;
  NSString *s = [[NSString alloc] initWithData:out encoding:NSUTF8StringEncoding];
  return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}


#pragma mark - YouTube Music

+ (void)postJSON:(NSURL *)url headers:(NSDictionary *)headers body:(NSDictionary *)body
      completion:(void (^)(id json, NSString *problem))completion {
  NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
  req.HTTPMethod = @"POST";
  req.timeoutInterval = 12;
  [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
  for (NSString *k in headers) [req setValue:headers[k] forHTTPHeaderField:k];
  req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
  [[[self session] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
    if (err || !data) { completion(nil, @"no connection"); return; }
    NSInteger code = [resp isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)resp statusCode] : 0;
    if (code != 200) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    completion(json, json ? nil : @"bad response");
  }] resume];
}

static void KLWalk(id node, void (^onItem)(NSDictionary *)) {
  if ([node isKindOfClass:[NSDictionary class]]) {
    id r = node[@"musicResponsiveListItemRenderer"];
    if ([r isKindOfClass:[NSDictionary class]]) onItem(r);
    for (id v in [node allValues]) KLWalk(v, onItem);
  } else if ([node isKindOfClass:[NSArray class]]) {
    for (id v in node) KLWalk(v, onItem);
  }
}

static NSString *KLRuns(id col) {
  id renderer = [col isKindOfClass:[NSDictionary class]] ? col[@"musicResponsiveListItemFlexColumnRenderer"] : nil;
  id text = [renderer isKindOfClass:[NSDictionary class]] ? renderer[@"text"] : nil;
  id runs = [text isKindOfClass:[NSDictionary class]] ? text[@"runs"] : nil;
  NSMutableString *out = [NSMutableString string];
  if ([runs isKindOfClass:[NSArray class]])
    for (id r in runs) if ([r isKindOfClass:[NSDictionary class]] && [r[@"text"] isKindOfClass:[NSString class]]) [out appendString:r[@"text"]];
  return out;
}

static NSString *KLVideoId(NSDictionary *r) {
  id data = r[@"playlistItemData"];
  if ([data isKindOfClass:[NSDictionary class]] && [data[@"videoId"] isKindOfClass:[NSString class]]) return data[@"videoId"];
  @try {
    id v = r[@"overlay"][@"musicItemThumbnailOverlayRenderer"][@"content"][@"musicPlayButtonRenderer"][@"playNavigationEndpoint"][@"watchEndpoint"][@"videoId"];
    if ([v isKindOfClass:[NSString class]]) return v;
  } @catch (NSException *e) {}
  return nil;
}

static NSString *KLThumb(NSDictionary *r, NSString *vid) {
  @try {
    NSArray *list = r[@"thumbnail"][@"musicThumbnailRenderer"][@"thumbnail"][@"thumbnails"];
    NSString *url = list.lastObject[@"url"];
    if (url.length) {
      NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"=w\\d+-h\\d+.*$" options:0 error:nil];
      return [re stringByReplacingMatchesInString:url options:0 range:NSMakeRange(0, url.length) withTemplate:@"=w544-h544-l90-rj"];
    }
  } @catch (NSException *e) {}
  return [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/hqdefault.jpg", vid];
}

static KLTrack *KLParseYT(NSDictionary *r) {
  NSString *vid = KLVideoId(r);
  NSArray *cols = [r[@"flexColumns"] isKindOfClass:[NSArray class]] ? r[@"flexColumns"] : nil;
  if (!vid || cols.count < 2) return nil;
  NSString *title = KLRuns(cols[0]);
  if (!title.length) return nil;
  NSMutableArray *tokens = [NSMutableArray array];
  for (NSString *part in [KLRuns(cols[1]) componentsSeparatedByString:@"•"]) {
    NSString *t = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (t.length) [tokens addObject:t];
  }
  if (tokens.count && ([tokens.firstObject isEqualToString:@"Song"] || [tokens.firstObject isEqualToString:@"Video"])) [tokens removeObjectAtIndex:0];
  if (!tokens.count) return nil;
  NSRegularExpression *dur = [NSRegularExpression regularExpressionWithPattern:@"^\\d+:\\d{2}(:\\d{2})?$" options:0 error:nil];
  NSInteger durIdx = -1;
  for (NSInteger i = (NSInteger)tokens.count - 1; i >= 0; i--) {
    NSString *t = tokens[i];
    if ([dur firstMatchInString:t options:0 range:NSMakeRange(0, t.length)]) { durIdx = i; break; }
  }
  double seconds = 0;
  if (durIdx >= 0) {
    for (NSString *p in [tokens[durIdx] componentsSeparatedByString:@":"]) seconds = seconds * 60 + p.doubleValue;
    [tokens removeObjectAtIndex:durIdx];
  }
  if (seconds < 30 || seconds > 20 * 60 || !tokens.count) return nil;
  KLTrack *t = [KLTrack new];
  t.trackId = [@"yt:" stringByAppendingString:vid];
  t.title = title;
  t.artist = tokens.firstObject;
  t.artworkURL = KLThumb(r, vid);
  t.duration = seconds;
  return t;
}

+ (void)searchYouTube:(NSString *)q completion:(void (^)(NSArray *, NSString *))completion {
  NSString *songsFilter = @"EgWKAQIIAWoMEA4QChADEAQQCRAF";
  [self ytSearch:q params:songsFilter completion:^(NSArray *songs, NSString *problem) {
    if (songs.count || problem) { completion(songs, problem); return; }
    [self ytSearch:q params:nil completion:completion];   // no "songs" shelf: take whatever matches
  }];
}

+ (void)ytSearch:(NSString *)q params:(NSString *)params completion:(void (^)(NSArray *, NSString *))completion {
  NSMutableDictionary *body = [@{ @"context": @{ @"client": @{ @"clientName": @"WEB_REMIX", @"clientVersion": @"1.20250210.01.00", @"hl": @"en", @"gl": @"US" } },
                                  @"query": q } mutableCopy];
  if (params) body[@"params"] = params;
  NSDictionary *headers = @{ @"Origin": @"https://music.youtube.com", @"Referer": @"https://music.youtube.com/",
                             @"User-Agent": @"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36" };
  [self postJSON:[NSURL URLWithString:@"https://music.youtube.com/youtubei/v1/search?prettyPrint=false"] headers:headers body:body
      completion:^(id json, NSString *problem) {
    if (!json) { completion(@[], problem); return; }
    NSMutableArray *out = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    KLWalk(json, ^(NSDictionary *item) {
      KLTrack *t = KLParseYT(item);
      if (t && ![seen containsObject:t.trackId]) { [seen addObject:t.trackId]; [out addObject:t]; }
    });
    completion([out subarrayWithRange:NSMakeRange(0, MIN(out.count, 20))], nil);
  }];
}

// A tokenless client: YouTube accepts these without a proof-of-origin token and returns direct audio links.
+ (NSArray<NSDictionary *> *)ytClients {
  NSString *vrUA1 = @"com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip";
  NSString *vrUA0 = @"com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip";
  NSDictionary *vr = @{ @"deviceMake": @"Oculus", @"deviceModel": @"Quest 3", @"osName": @"Android", @"osVersion": @"12L", @"androidSdkVersion": @32 };
  return @[
    @{ @"name": @"VISIONOS", @"version": @"0.1", @"id": @"101", @"music": @YES, @"mediaHeaders": @NO,
       @"ua": @"Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15",
       @"context": @{ @"osName": @"VISION_OS", @"osVersion": @"1.3", @"deviceMake": @"Apple", @"deviceModel": @"RealityDevice14,1", @"platform": @"MOBILE" } },
    @{ @"name": @"ANDROID_VR", @"version": @"1.65.10", @"id": @"28", @"music": @NO, @"mediaHeaders": @YES, @"ua": vrUA1, @"context": vr },
    @{ @"name": @"ANDROID_VR", @"version": @"1.60.19", @"id": @"28", @"music": @NO, @"mediaHeaders": @YES, @"ua": vrUA0, @"context": vr },
  ];
}

+ (void)ytVisitor:(void (^)(NSString *visitor))completion {
  static NSString *cached; static NSDate *at;
  if (cached && [[NSDate date] timeIntervalSinceDate:at] < 4 * 3600) { completion(cached); return; }
  NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://www.youtube.com/sw.js_data"]];
  [req setValue:@"Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0" forHTTPHeaderField:@"User-Agent"];
  [req setValue:@"application/json,text/plain,*/*" forHTTPHeaderField:@"Accept"];
  [[[self session] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
    NSString *v = nil;
    NSString *body = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
    NSRange nl = [body rangeOfString:@"\n"];
    if (body && nl.location != NSNotFound) {
      id j = [NSJSONSerialization JSONObjectWithData:[[body substringFromIndex:nl.location + 1] dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
      @try { id x = j[0][2][0][0][13]; if ([x isKindOfClass:[NSString class]] && [x length]) v = x; } @catch (NSException *e) {}
    }
    if (v) { cached = v; at = [NSDate date]; completion(v); return; }
    // Fallback: the music site's home page carries visitorData.
    NSMutableURLRequest *r2 = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://music.youtube.com/"]];
    [r2 setValue:@"Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0" forHTTPHeaderField:@"User-Agent"];
    [[[self session] dataTaskWithRequest:r2 completionHandler:^(NSData *d2, NSURLResponse *rr, NSError *e2) {
      NSString *html = d2 ? [[NSString alloc] initWithData:d2 encoding:NSISOLatin1StringEncoding] : nil;
      NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\"(?:VISITOR_DATA|visitorData)\"\\s*:\\s*\"([^\"]+)\"" options:0 error:nil];
      NSTextCheckingResult *m = html ? [re firstMatchInString:html options:0 range:NSMakeRange(0, html.length)] : nil;
      NSString *v2 = m ? [html substringWithRange:[m rangeAtIndex:1]] : nil;
      if (v2) { cached = v2; at = [NSDate date]; }
      completion(v2);
    }] resume];
  }] resume];
}

/// Picks an AAC (mp4) audio link by the quality setting: Low = smallest, Normal = middle, High = largest.
+ (NSArray<NSDictionary *> *)ytPickFormats:(NSDictionary *)streaming {
  NSMutableArray *audio = [NSMutableArray array], *muxed = [NSMutableArray array];
  for (NSDictionary *f in ([streaming[@"adaptiveFormats"] isKindOfClass:[NSArray class]] ? streaming[@"adaptiveFormats"] : @[])) {
    NSString *mime = [f[@"mimeType"] isKindOfClass:[NSString class]] ? f[@"mimeType"] : @"";
    if ([mime hasPrefix:@"audio/mp4"] && [f[@"url"] isKindOfClass:[NSString class]]) [audio addObject:f];   // iOS plays AAC, not opus/webm
  }
  for (NSDictionary *f in ([streaming[@"formats"] isKindOfClass:[NSArray class]] ? streaming[@"formats"] : @[])) {
    NSString *mime = [f[@"mimeType"] isKindOfClass:[NSString class]] ? f[@"mimeType"] : @"";
    if ([mime hasPrefix:@"video/mp4"] && [mime containsString:@"mp4a"] && [f[@"url"] isKindOfClass:[NSString class]]) [muxed addObject:f];
  }
  NSSortDescriptor *byRate = [NSSortDescriptor sortDescriptorWithKey:@"bitrate" ascending:YES];
  [audio sortUsingDescriptors:@[ byRate ]];
  [muxed sortUsingDescriptors:@[ byRate ]];
  NSMutableArray *ordered = [NSMutableArray array];
  if (audio.count) {
    NSInteger q = [KLSettings quality];
    NSInteger first = q == 0 ? 0 : (q == 1 ? (NSInteger)audio.count / 2 : (NSInteger)audio.count - 1);
    [ordered addObject:audio[first]];
    for (NSDictionary *f in [audio reverseObjectEnumerator]) if (f != audio[first]) [ordered addObject:f];
  }
  if (muxed.count) [ordered addObject:muxed.firstObject];
  return ordered;
}

+ (void)ytProbe:(NSURL *)url headers:(NSDictionary *)headers completion:(void (^)(BOOL ok))completion {
  NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
  req.timeoutInterval = 8;
  [req setValue:@"bytes=0-1" forHTTPHeaderField:@"Range"];
  for (NSString *k in headers) [req setValue:headers[k] forHTTPHeaderField:k];
  [[[self session] dataTaskWithRequest:req completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
    NSInteger code = [r isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)r statusCode] : 0;
    completion(!e && (code == 200 || code == 206));
  }] resume];
}

+ (void)resolveYouTube:(NSString *)videoId completion:(void (^)(NSURL *, NSDictionary *, NSString *))done {
  [self ytVisitor:^(NSString *visitor) {
    KLYTResolve *r = [KLYTResolve new];
    r.videoId = videoId;
    r.visitor = visitor;
    r.clients = [self ytClients];
    r.done = done;
    [r tryClient:0];
  }];
}

@end

#pragma mark - YouTube stream resolver (one object per lookup, so nothing is retained after it finishes)

@implementation KLYTResolve

- (void)tryClient:(NSUInteger)i {
  if (i >= self.clients.count) {
    self.done(nil, nil, [@"YouTube Music: " stringByAppendingString:self.log.count ? [self.log componentsJoinedByString:@", "] : @"no stream"]);
    return;
  }
  NSDictionary *c = self.clients[i];
  BOOL music = [c[@"music"] boolValue];
  NSMutableDictionary *client = [@{ @"clientName": c[@"name"], @"clientVersion": c[@"version"], @"hl": @"en", @"gl": @"US" } mutableCopy];
  if (self.visitor) client[@"visitorData"] = self.visitor;
  [client addEntriesFromDictionary:c[@"context"]];
  NSString *origin = music ? @"https://music.youtube.com" : @"https://www.youtube.com";
  NSMutableDictionary *headers = [@{ @"User-Agent": c[@"ua"], @"X-Goog-Api-Format-Version": @"1", @"X-YouTube-Client-Name": c[@"id"],
                                     @"X-YouTube-Client-Version": c[@"version"], @"Origin": origin, @"X-Origin": origin,
                                     @"Referer": [origin stringByAppendingString:@"/"] } mutableCopy];
  if (self.visitor) headers[@"X-Goog-Visitor-Id"] = self.visitor;
  NSString *endpoint = [NSString stringWithFormat:@"https://%@/youtubei/v1/player?prettyPrint=false", music ? @"music.youtube.com" : @"www.youtube.com"];
  NSDictionary *body = @{ @"context": @{ @"client": client }, @"videoId": self.videoId, @"contentCheckOk": @YES, @"racyCheckOk": @YES };
  [KLSources postJSON:[NSURL URLWithString:endpoint] headers:headers body:body completion:^(id json, NSString *problem) {
    NSArray *formats = nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
      id ps = json[@"playabilityStatus"];
      NSString *status = [ps isKindOfClass:[NSDictionary class]] && [ps[@"status"] isKindOfClass:[NSString class]] ? ps[@"status"] : @"NO_STATUS";
      NSDictionary *sd = [json[@"streamingData"] isKindOfClass:[NSDictionary class]] ? json[@"streamingData"] : nil;
      formats = sd ? [KLSources ytPickFormats:sd] : @[];
      if (!formats.count) [self.log addObject:[NSString stringWithFormat:@"%@ %@", c[@"name"], status]];
    } else {
      [self.log addObject:[NSString stringWithFormat:@"%@ %@", c[@"name"], problem ?: @"failed"]];
    }
    if (!formats.count) { [self tryClient:i + 1]; return; }
    NSDictionary *media = [c[@"mediaHeaders"] boolValue] ? @{ @"User-Agent": c[@"ua"] } : @{};
    [self tryFormats:formats index:0 media:media client:i];
  }];
}

/// Tries the best two links of a client until one answers, then falls through to the next client.
- (void)tryFormats:(NSArray *)formats index:(NSUInteger)k media:(NSDictionary *)media client:(NSUInteger)i {
  if (k >= MIN(formats.count, 2)) {
    [self.log addObject:[NSString stringWithFormat:@"%@ link rejected", self.clients[i][@"name"]]];
    [self tryClient:i + 1];
    return;
  }
  NSURL *u = [NSURL URLWithString:formats[k][@"url"]];
  [KLSources ytProbe:u headers:media completion:^(BOOL ok) {
    if (ok) self.done(u, media, nil);
    else [self tryFormats:formats index:k + 1 media:media client:i];
  }];
}

- (instancetype)init { if ((self = [super init])) _log = [NSMutableArray array]; return self; }
@end

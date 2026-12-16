#import "KLPlayer.h"
#import "KLSources.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

NSString *const KLPlayerChanged = @"KLPlayerChanged";
NSString *const KLPlayerTick = @"KLPlayerTick";

@interface KLPlayer ()
@property (nonatomic, strong) NSArray<KLTrack *> *queueStore;
@property (nonatomic, assign) NSInteger indexStore;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) NSTimer *tick;
@property (nonatomic, assign) NSInteger token;         // invalidates stale async loads
@property (nonatomic, assign) NSInteger failures;
@property (nonatomic, assign) BOOL wantsPlay;
@property (nonatomic, copy) NSString *errorText;
@property (nonatomic, assign) NSInteger failedToken;
@end

@implementation KLPlayer

+ (instancetype)shared {
  static KLPlayer *p;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ p = [KLPlayer new]; });
  return p;
}

- (instancetype)init {
  if ((self = [super init])) {
    _queueStore = @[];
    _indexStore = -1;
    AVAudioSession *s = [AVAudioSession sharedInstance];
    [s setCategory:AVAudioSessionCategoryPlayback error:nil];
    [s setActive:YES error:nil];
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(itemEnded:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    [nc addObserver:self selector:@selector(interrupted:) name:AVAudioSessionInterruptionNotification object:nil];
    [self setupRemote];
    _tick = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(onTick) userInfo:nil repeats:YES];
  }
  return self;
}

#pragma mark - State

- (NSArray<KLTrack *> *)queue { return self.queueStore; }
- (NSInteger)index { return self.indexStore; }
- (KLTrack *)current {
  return (self.indexStore >= 0 && self.indexStore < (NSInteger)self.queueStore.count) ? self.queueStore[self.indexStore] : nil;
}
- (BOOL)playing { return self.wantsPlay; }
- (NSTimeInterval)position {
  NSTimeInterval t = CMTimeGetSeconds(self.player.currentTime);
  return (isnan(t) || t < 0) ? 0 : t;
}
- (NSTimeInterval)duration {
  NSTimeInterval d = CMTimeGetSeconds(self.player.currentItem.duration);
  if (isnan(d) || d <= 0) d = self.current.duration;
  return d > 0 ? d : 0;
}

- (void)changed {
  [[NSNotificationCenter defaultCenter] postNotificationName:KLPlayerChanged object:nil];
  [self updateNowPlaying];
}

- (void)onTick {
  AVPlayerItem *item = self.player.currentItem;
  if (self.wantsPlay && item && item.status == AVPlayerItemStatusFailed && self.failedToken != self.token) {
    self.failedToken = self.token;    // handle each failed load once
    [self failedAdvance:@"This song could not be streamed"];
    return;
  }
  if (self.wantsPlay) [[NSNotificationCenter defaultCenter] postNotificationName:KLPlayerTick object:nil];
}

#pragma mark - Playback

- (void)playQueue:(NSArray<KLTrack *> *)queue startIndex:(NSInteger)index {
  if (index < 0 || index >= (NSInteger)queue.count) return;
  self.queueStore = [queue copy];
  self.failures = 0;
  [self startIndex:index];
}

- (void)playNext:(KLTrack *)track {
  if (!self.current) { [self playQueue:@[ track ] startIndex:0]; return; }
  NSMutableArray *q = [self.queueStore mutableCopy];
  [q insertObject:track atIndex:self.indexStore + 1];
  self.queueStore = q;
  [self changed];
}

- (void)startIndex:(NSInteger)index {
  if (index < 0 || index >= (NSInteger)self.queueStore.count) return;
  self.indexStore = index;
  self.wantsPlay = YES;
  NSInteger token = ++self.token;
  [self changed];
  self.errorText = nil;
  [KLSources streamForTrack:self.current completion:^(KLStream *stream, NSString *why) {
    if (token != self.token) return;
    if (!stream) { [self failedAdvance:why ?: @"This song is unavailable"]; return; }
    self.failures = 0;
    if (!self.player) self.player = [AVPlayer new];
    AVPlayerItem *item;
    if (stream.headers.count) {
      // YouTube checks the client's User-Agent on the media request.
      AVURLAsset *asset = [AVURLAsset URLAssetWithURL:stream.url options:@{ @"AVURLAssetHTTPHeaderFieldsKey": stream.headers }];
      item = [AVPlayerItem playerItemWithAsset:asset];
    } else {
      item = [AVPlayerItem playerItemWithURL:stream.url];
    }
    [self.player replaceCurrentItemWithPlayerItem:item];
    [self.player play];
    [self changed];
  }];
}

/// A song could not be resolved: skip to the next one, but give up after a few in a row.
- (void)failedAdvance:(NSString *)why {
  self.errorText = why;
  if (++self.failures >= 3 || self.indexStore + 1 >= (NSInteger)self.queueStore.count) { self.wantsPlay = NO; [self changed]; return; }
  [self startIndex:self.indexStore + 1];
}

- (void)togglePlay {
  if (!self.current) return;
  if (self.wantsPlay) { self.wantsPlay = NO; [self.player pause]; }
  else { self.wantsPlay = YES; [[AVAudioSession sharedInstance] setActive:YES error:nil]; [self.player play]; }
  [self changed];
}

- (void)next {
  if (self.indexStore + 1 < (NSInteger)self.queueStore.count) [self startIndex:self.indexStore + 1];
}

- (void)previous {
  if (self.position > 4 || self.indexStore <= 0) { [self seekTo:0]; return; }
  [self startIndex:self.indexStore - 1];
}

- (void)seekTo:(NSTimeInterval)seconds {
  [self.player seekToTime:CMTimeMakeWithSeconds(MAX(0, seconds), 600)];
  [self updateNowPlaying];
}

- (void)itemEnded:(NSNotification *)n {
  if (n.object != self.player.currentItem) return;
  if (self.indexStore + 1 < (NSInteger)self.queueStore.count) { self.failures = 0; [self startIndex:self.indexStore + 1]; }
  else { self.wantsPlay = NO; [self changed]; }
}

- (void)interrupted:(NSNotification *)n {
  AVAudioSessionInterruptionType type = [n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue];
  if (type == AVAudioSessionInterruptionTypeBegan) {
    self.wantsPlay = NO;
    [self.player pause];
    [self changed];
  } else if ([n.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue] & AVAudioSessionInterruptionOptionShouldResume) {
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    self.wantsPlay = YES;
    [self.player play];
    [self changed];
  }
}

#pragma mark - Lock screen

- (void)setupRemote {
  MPRemoteCommandCenter *rc = [MPRemoteCommandCenter sharedCommandCenter];
  __weak KLPlayer *w = self;
  [rc.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
    if (!w.wantsPlay) [w togglePlay]; return MPRemoteCommandHandlerStatusSuccess; }];
  [rc.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
    if (w.wantsPlay) [w togglePlay]; return MPRemoteCommandHandlerStatusSuccess; }];
  [rc.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
    [w next]; return MPRemoteCommandHandlerStatusSuccess; }];
  [rc.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
    [w previous]; return MPRemoteCommandHandlerStatusSuccess; }];
  if (@available(iOS 9.1, *)) {
    [rc.changePlaybackPositionCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
      [w seekTo:((MPChangePlaybackPositionCommandEvent *)e).positionTime]; return MPRemoteCommandHandlerStatusSuccess; }];
  }
}

- (void)updateNowPlaying {
  KLTrack *t = self.current;
  if (!t) { [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil; return; }
  [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = @{
    MPMediaItemPropertyTitle: t.title ?: @"", MPMediaItemPropertyArtist: t.artist ?: @"",
    MPMediaItemPropertyPlaybackDuration: @(self.duration),
    MPNowPlayingInfoPropertyElapsedPlaybackTime: @(self.position),
    MPNowPlayingInfoPropertyPlaybackRate: @(self.wantsPlay ? 1.0 : 0.0) };
}

@end

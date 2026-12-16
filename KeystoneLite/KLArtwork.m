#import "KLArtwork.h"

@implementation KLArtwork
+ (void)load:(NSString *)urlString completion:(void (^)(UIImage *))completion {
  static NSCache *cache;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 12; });
  NSURL *url = urlString.length ? [NSURL URLWithString:urlString] : nil;
  if (!url) { completion(nil); return; }
  UIImage *hit = [cache objectForKey:urlString];
  if (hit) { completion(hit); return; }
  [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
    UIImage *img = data ? [UIImage imageWithData:data] : nil;
    if (img) [cache setObject:img forKey:urlString];
    dispatch_async(dispatch_get_main_queue(), ^{ completion(img); });
  }] resume];
}
@end

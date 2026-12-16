#import <UIKit/UIKit.h>
/// Tiny cover loader with an in-memory cache. Calls back on the main queue; nil image on failure.
@interface KLArtwork : NSObject
+ (void)load:(NSString *)url completion:(void (^)(UIImage *image))completion;
@end

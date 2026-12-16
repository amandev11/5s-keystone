#import <Foundation/Foundation.h>
#import "KLTrack.h"

typedef NS_ENUM(NSInteger, KLSourceMode) { KLSourceAll = 0, KLSourceSaavn = 1, KLSourceYouTube = 2 };

/// A playable address plus the request headers the server expects (YouTube wants the client's User-Agent).
@interface KLStream : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *headers;
@end

/// Online sources: JioSaavn and YouTube Music.
/// JioSaavn playback needs the build-time DES key; YouTube Music needs nothing.
@interface KLSources : NSObject
/// report: one line per source, for example "JioSaavn: 18   YouTube Music: HTTP 403", so a failing source is visible.
+ (void)search:(NSString *)query mode:(KLSourceMode)mode
    completion:(void (^)(NSArray<KLTrack *> *tracks, NSString *report))completion;
/// Resolves a playable stream. Calls back on the main queue; nil plus a reason when unavailable.
+ (void)streamForTrack:(KLTrack *)track completion:(void (^)(KLStream *stream, NSString *failure))completion;
@end

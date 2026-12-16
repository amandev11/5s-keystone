#import <Foundation/Foundation.h>
#import "KLTrack.h"

extern NSString *const KLPlayerChanged;   // state changed (track, play/pause)
extern NSString *const KLPlayerTick;      // position moved (about 4 times a second while playing)

/// One audio engine: queue, background playback and lock-screen controls.
@interface KLPlayer : NSObject
+ (instancetype)shared;
@property (nonatomic, readonly) NSArray<KLTrack *> *queue;
@property (nonatomic, readonly) NSInteger index;
@property (nonatomic, readonly) KLTrack *current;
@property (nonatomic, readonly) BOOL playing;
@property (nonatomic, readonly) NSTimeInterval position;
@property (nonatomic, readonly) NSTimeInterval duration;
/// Why the last song could not play (nil when fine).
@property (nonatomic, readonly, copy) NSString *errorText;
- (void)playQueue:(NSArray<KLTrack *> *)queue startIndex:(NSInteger)index;
/// Inserts a song right after the one playing (starts it if nothing is playing).
- (void)playNext:(KLTrack *)track;
- (void)togglePlay;
- (void)next;
- (void)previous;
- (void)seekTo:(NSTimeInterval)seconds;
@end

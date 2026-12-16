#import <Foundation/Foundation.h>

/// One online song. trackId is "saavn:<id>" or "yt:<videoId>".
@interface KLTrack : NSObject
@property (nonatomic, copy) NSString *trackId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *artworkURL;     // large (about 500 px) cover
@property (nonatomic, assign) NSTimeInterval duration;
@property (nonatomic, copy) NSString *encryptedURL;   // JioSaavn only
@property (nonatomic, assign) BOOL has320;            // JioSaavn only
@end

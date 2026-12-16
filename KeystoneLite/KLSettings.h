#import <Foundation/Foundation.h>

/// Audio quality: 0 = Low (96 kbps), 1 = Normal (160 kbps), 2 = High (320 kbps when the song has it).
@interface KLSettings : NSObject
@property (class, nonatomic, assign) NSInteger quality;
+ (NSArray<NSString *> *)qualityTitles;
+ (NSArray<NSString *> *)qualityDetails;
+ (NSInteger)qualityKbps;
@end

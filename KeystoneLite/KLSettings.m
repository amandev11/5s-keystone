#import "KLSettings.h"

static NSString *const kQualityKey = @"quality";

@implementation KLSettings
+ (NSInteger)quality {
  NSNumber *n = [[NSUserDefaults standardUserDefaults] objectForKey:kQualityKey];
  return n ? MAX(0, MIN(2, n.integerValue)) : 1;
}
+ (void)setQuality:(NSInteger)q {
  [[NSUserDefaults standardUserDefaults] setInteger:MAX(0, MIN(2, q)) forKey:kQualityKey];
}
+ (NSArray<NSString *> *)qualityTitles { return @[ @"Low", @"Normal", @"High" ]; }
+ (NSArray<NSString *> *)qualityDetails { return @[ @"96 kbps, saves data", @"160 kbps, balanced", @"320 kbps, best sound" ]; }
+ (NSInteger)qualityKbps { return [@[ @96, @160, @320 ][self.quality] integerValue]; }
@end

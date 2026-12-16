#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, KLIconKind) { KLIconPlay, KLIconPause, KLIconNext, KLIconPrev, KLIconPlus, KLIconDown };

/// Vector icons drawn in code (no image files): crisp at any size, tinted by the button's tintColor.
@interface KLIcons : NSObject
+ (UIImage *)image:(KLIconKind)kind size:(CGFloat)size;
+ (UIButton *)button:(KLIconKind)kind size:(CGFloat)size target:(id)target action:(SEL)action;
@end

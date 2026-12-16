#import "KLIcons.h"

@implementation KLIcons

static UIBezierPath *KLPoly(CGFloat s, BOOL mirror, const CGFloat *p, int n) {
  UIBezierPath *path = [UIBezierPath bezierPath];
  for (int i = 0; i < n; i++) {
    CGFloat x = mirror ? 1 - p[i * 2] : p[i * 2];
    CGPoint pt = CGPointMake(x * s, p[i * 2 + 1] * s);
    if (i == 0) [path moveToPoint:pt]; else [path addLineToPoint:pt];
  }
  [path closePath];
  return path;
}

+ (UIImage *)image:(KLIconKind)kind size:(CGFloat)s {
  UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(s, s)];
  UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
    [[UIColor blackColor] setFill];
    [[UIColor blackColor] setStroke];
    switch (kind) {
      case KLIconPlay: {
        const CGFloat p[] = { 0.30, 0.18, 0.30, 0.82, 0.82, 0.50 };
        [KLPoly(s, NO, p, 3) fill];
        break;
      }
      case KLIconPause: {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.25 * s, 0.2 * s, 0.18 * s, 0.6 * s) cornerRadius:0.04 * s] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.57 * s, 0.2 * s, 0.18 * s, 0.6 * s) cornerRadius:0.04 * s] fill];
        break;
      }
      case KLIconNext:
      case KLIconPrev: {
        BOOL m = (kind == KLIconPrev);
        const CGFloat tri[] = { 0.18, 0.22, 0.18, 0.78, 0.66, 0.50 };
        const CGFloat bar[] = { 0.72, 0.22, 0.72, 0.78, 0.82, 0.78, 0.82, 0.22 };
        [KLPoly(s, m, tri, 3) fill];
        [KLPoly(s, m, bar, 4) fill];
        break;
      }
      case KLIconPlus: {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.46 * s, 0.2 * s, 0.08 * s, 0.6 * s) cornerRadius:0.04 * s] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.2 * s, 0.46 * s, 0.6 * s, 0.08 * s) cornerRadius:0.04 * s] fill];
        break;
      }
      case KLIconDown: {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(0.2 * s, 0.35 * s)];
        [p addLineToPoint:CGPointMake(0.5 * s, 0.65 * s)];
        [p addLineToPoint:CGPointMake(0.8 * s, 0.35 * s)];
        p.lineWidth = 0.09 * s; p.lineCapStyle = kCGLineCapRound; p.lineJoinStyle = kCGLineJoinRound;
        [p stroke];
        break;
      }
    }
  }];
  return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (UIButton *)button:(KLIconKind)kind size:(CGFloat)size target:(id)target action:(SEL)action {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
  [b setImage:[self image:kind size:size] forState:UIControlStateNormal];
  b.tintColor = [UIColor whiteColor];
  b.adjustsImageWhenHighlighted = YES;
  [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
  return b;
}
@end

#import "KLNowPlayingViewController.h"
#import "KLPlayer.h"
#import "KLIcons.h"
#import "KLArtwork.h"

static NSString *KLClock(NSTimeInterval t) {
  int s = (int)MAX(0, t);
  return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

@interface KLNowPlayingViewController ()
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *titleLabel, *artistLabel, *elapsed, *remaining, *errorLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UIButton *closeButton, *prevButton, *nextButton, *playButton;
@property (nonatomic, strong) UIView *playCircle;
@property (nonatomic, assign) BOOL scrubbing;
@property (nonatomic, copy) NSString *shownArtwork;
@end

@implementation KLNowPlayingViewController

- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor colorWithWhite:0.04 alpha:1];

  self.closeButton = [KLIcons button:KLIconDown size:28 target:self action:@selector(close)];
  self.art = [UIImageView new];
  self.art.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1];
  self.art.contentMode = UIViewContentModeScaleAspectFill;
  self.art.clipsToBounds = YES;
  self.art.layer.cornerRadius = 14;
  self.titleLabel = [self labelSize:22 bold:YES color:[UIColor whiteColor]];
  self.artistLabel = [self labelSize:16 bold:NO color:[UIColor colorWithWhite:0.65 alpha:1]];
  self.errorLabel = [self labelSize:12 bold:NO color:[UIColor colorWithRed:1 green:0.6 blue:0.5 alpha:1]];
  self.errorLabel.numberOfLines = 2;
  self.elapsed = [self labelSize:12 bold:NO color:[UIColor grayColor]];
  self.remaining = [self labelSize:12 bold:NO color:[UIColor grayColor]];
  self.remaining.textAlignment = NSTextAlignmentRight;
  self.slider = [UISlider new];
  self.slider.minimumTrackTintColor = [UIColor whiteColor];
  self.slider.maximumTrackTintColor = [UIColor colorWithWhite:0.25 alpha:1];
  [self.slider addTarget:self action:@selector(scrubBegan) forControlEvents:UIControlEventTouchDown];
  [self.slider addTarget:self action:@selector(scrubMoved) forControlEvents:UIControlEventValueChanged];
  [self.slider addTarget:self action:@selector(scrubEnded) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
  self.prevButton = [KLIcons button:KLIconPrev size:44 target:self action:@selector(prev)];
  self.nextButton = [KLIcons button:KLIconNext size:44 target:self action:@selector(next)];
  self.playCircle = [UIView new];
  self.playCircle.backgroundColor = [UIColor whiteColor];
  self.playCircle.userInteractionEnabled = NO;
  self.playButton = [KLIcons button:KLIconPlay size:40 target:self action:@selector(toggle)];
  self.playButton.tintColor = [UIColor blackColor];
  for (UIView *v in @[ self.art, self.titleLabel, self.artistLabel, self.errorLabel, self.slider, self.elapsed, self.remaining,
                       self.prevButton, self.nextButton, self.playCircle, self.playButton, self.closeButton ])
    [self.view addSubview:v];

  NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
  [nc addObserver:self selector:@selector(refresh) name:KLPlayerChanged object:nil];
  [nc addObserver:self selector:@selector(tick) name:KLPlayerTick object:nil];
  [self refresh];
}

- (UILabel *)labelSize:(CGFloat)size bold:(BOOL)bold color:(UIColor *)color {
  UILabel *l = [UILabel new];
  l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
  l.textColor = color;
  return l;
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height, top = 0, bottom = 0;
  if (@available(iOS 11.0, *)) { top = self.view.safeAreaInsets.top; bottom = self.view.safeAreaInsets.bottom; }
  else top = 20;
  BOOL small = h < 600;                         // iPhone 5s / SE: 568 pt tall
  CGFloat side = small ? 32 : 28;
  CGFloat y = top + 4;
  self.closeButton.frame = CGRectMake(w / 2 - 25, y, 50, 36);
  y += small ? 40 : 52;
  CGFloat artSize = MIN(w - side * 2, h * (small ? 0.40 : 0.44));
  self.art.frame = CGRectMake((w - artSize) / 2, y, artSize, artSize);
  y += artSize + (small ? 14 : 24);
  self.titleLabel.frame = CGRectMake(side, y, w - side * 2, 28);
  self.artistLabel.frame = CGRectMake(side, y + 28, w - side * 2, 22);
  self.errorLabel.frame = CGRectMake(side, y + 52, w - side * 2, 32);
  y += small ? 86 : 94;
  self.slider.frame = CGRectMake(side, y, w - side * 2, 28);
  self.elapsed.frame = CGRectMake(side, y + 28, 60, 16);
  self.remaining.frame = CGRectMake(w - side - 60, y + 28, 60, 16);
  CGFloat cy = MIN(y + (small ? 78 : 96), h - bottom - 50);
  self.playCircle.frame = CGRectMake(w / 2 - 36, cy - 36, 72, 72);
  self.playCircle.layer.cornerRadius = 36;
  self.playButton.frame = self.playCircle.frame;
  self.prevButton.frame = CGRectMake(w / 2 - 36 - 28 - 60, cy - 30, 60, 60);
  self.nextButton.frame = CGRectMake(w / 2 + 36 + 28, cy - 30, 60, 60);
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)refresh {
  KLPlayer *p = [KLPlayer shared];
  KLTrack *t = p.current;
  self.titleLabel.text = t ? t.title : @"Nothing playing";
  self.artistLabel.text = t ? t.artist : @"";
  self.errorLabel.text = p.errorText ?: @"";
  [self.playButton setImage:[KLIcons image:p.playing ? KLIconPause : KLIconPlay size:40] forState:UIControlStateNormal];
  NSString *url = t.artworkURL;
  if (![url ?: @"" isEqualToString:self.shownArtwork ?: @""]) {
    self.shownArtwork = url;
    self.art.image = nil;
    [KLArtwork load:url completion:^(UIImage *img) {
      if ([self.shownArtwork ?: @"" isEqualToString:url ?: @""]) self.art.image = img;
    }];
  }
  [self tick];
}

- (void)tick {
  if (self.scrubbing) return;
  KLPlayer *p = [KLPlayer shared];
  NSTimeInterval d = p.duration;
  self.slider.maximumValue = d > 0 ? d : 1;
  self.slider.value = p.position;
  self.elapsed.text = KLClock(p.position);
  self.remaining.text = d > 0 ? [@"-" stringByAppendingString:KLClock(d - p.position)] : @"";
}

- (void)scrubBegan { self.scrubbing = YES; }
- (void)scrubMoved {
  NSTimeInterval d = self.slider.maximumValue;
  self.elapsed.text = KLClock(self.slider.value);
  self.remaining.text = [@"-" stringByAppendingString:KLClock(d - self.slider.value)];
}
- (void)scrubEnded { self.scrubbing = NO; [[KLPlayer shared] seekTo:self.slider.value]; }
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)prev { [[KLPlayer shared] previous]; }
- (void)next { [[KLPlayer shared] next]; }
- (void)toggle { [[KLPlayer shared] togglePlay]; }

@end

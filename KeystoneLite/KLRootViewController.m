#import "KLRootViewController.h"
#import "KLSearchViewController.h"
#import "KLSettingsViewController.h"
#import "KLNowPlayingViewController.h"
#import "KLPlayer.h"
#import "KLIcons.h"
#import "KLArtwork.h"

static const CGFloat kBarHeight = 62;

@interface KLRootViewController ()
@property (nonatomic, strong) UITabBarController *tabs;
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UIView *progress;
@property (nonatomic, strong) UIImageView *thumb;
@property (nonatomic, strong) UILabel *titleLabel, *artistLabel;
@property (nonatomic, strong) UIButton *playButton, *nextButton;
@property (nonatomic, copy) NSString *shownArtwork;
@end

@implementation KLRootViewController

- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor blackColor];

  UINavigationController *search = [[UINavigationController alloc] initWithRootViewController:[KLSearchViewController new]];
  search.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Search" image:nil tag:0];
  UINavigationController *settings = [[UINavigationController alloc] initWithRootViewController:[KLSettingsViewController new]];
  settings.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Settings" image:nil tag:1];
  for (UINavigationController *n in @[ search, settings ]) {
    n.navigationBar.barStyle = UIBarStyleBlack;
    n.navigationBar.translucent = NO;
    n.tabBarItem.titlePositionAdjustment = UIOffsetMake(0, -12);
  }
  self.tabs = [UITabBarController new];
  self.tabs.viewControllers = @[ search, settings ];
  self.tabs.tabBar.barStyle = UIBarStyleBlack;
  self.tabs.tabBar.translucent = NO;
  self.tabs.tabBar.tintColor = [UIColor whiteColor];
  [self addChildViewController:self.tabs];
  [self.view addSubview:self.tabs.view];
  [self.tabs didMoveToParentViewController:self];

  self.bar = [UIView new];
  self.bar.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1];
  [self.bar addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openPlayer)]];
  [self.view addSubview:self.bar];

  self.progress = [UIView new];
  self.progress.backgroundColor = [UIColor whiteColor];
  self.progress.userInteractionEnabled = NO;
  self.thumb = [UIImageView new];
  self.thumb.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1];
  self.thumb.contentMode = UIViewContentModeScaleAspectFill;
  self.thumb.clipsToBounds = YES;
  self.thumb.layer.cornerRadius = 6;
  self.titleLabel = [UILabel new];
  self.titleLabel.font = [UIFont boldSystemFontOfSize:15];
  self.titleLabel.textColor = [UIColor whiteColor];
  self.artistLabel = [UILabel new];
  self.artistLabel.font = [UIFont systemFontOfSize:12];
  self.artistLabel.textColor = [UIColor lightGrayColor];
  self.playButton = [KLIcons button:KLIconPlay size:34 target:self action:@selector(toggle)];
  self.nextButton = [KLIcons button:KLIconNext size:34 target:self action:@selector(next)];
  for (UIView *v in @[ self.progress, self.thumb, self.titleLabel, self.artistLabel, self.playButton, self.nextButton ])
    [self.bar addSubview:v];

  NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
  [nc addObserver:self selector:@selector(refresh) name:KLPlayerChanged object:nil];
  [nc addObserver:self selector:@selector(tick) name:KLPlayerTick object:nil];
  [self refresh];
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height, bottom = 0;
  if (@available(iOS 11.0, *)) bottom = self.view.safeAreaInsets.bottom;
  CGFloat bh = kBarHeight + bottom;
  self.tabs.view.frame = CGRectMake(0, 0, w, h - bh);
  self.bar.frame = CGRectMake(0, h - bh, w, bh);
  self.thumb.frame = CGRectMake(12, 9, 44, 44);
  self.nextButton.frame = CGRectMake(w - 12 - 44, 9, 44, 44);
  self.playButton.frame = CGRectMake(w - 12 - 44 - 48, 9, 44, 44);
  CGFloat tx = 68, tw = w - tx - 12 - 44 - 48 - 8;
  self.titleLabel.frame = CGRectMake(tx, 12, tw, 20);
  self.artistLabel.frame = CGRectMake(tx, 32, tw, 16);
  [self tick];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)refresh {
  KLPlayer *p = [KLPlayer shared];
  KLTrack *t = p.current;
  self.titleLabel.text = t ? t.title : @"Nothing playing";
  self.artistLabel.text = p.errorText ?: (t ? t.artist : @"Search for a song to start");
  self.artistLabel.textColor = p.errorText ? [UIColor colorWithRed:1 green:0.6 blue:0.5 alpha:1] : [UIColor lightGrayColor];
  [self.playButton setImage:[KLIcons image:p.playing ? KLIconPause : KLIconPlay size:34] forState:UIControlStateNormal];
  self.playButton.enabled = self.nextButton.enabled = (t != nil);
  self.playButton.alpha = self.nextButton.alpha = t ? 1 : 0.3;
  NSString *url = t.artworkURL;
  if (![url ?: @"" isEqualToString:self.shownArtwork ?: @""]) {
    self.shownArtwork = url;
    self.thumb.image = nil;
    [KLArtwork load:url completion:^(UIImage *img) {
      if ([self.shownArtwork ?: @"" isEqualToString:url ?: @""]) self.thumb.image = img;
    }];
  }
  [self tick];
}

- (void)tick {
  KLPlayer *p = [KLPlayer shared];
  CGFloat d = p.duration, frac = d > 0 ? MIN(1, p.position / d) : 0;
  self.progress.frame = CGRectMake(0, 0, self.bar.bounds.size.width * frac, 2);
}

- (void)openPlayer {
  if (![KLPlayer shared].current) return;
  KLNowPlayingViewController *vc = [KLNowPlayingViewController new];
  vc.modalPresentationStyle = UIModalPresentationFullScreen;
  [self presentViewController:vc animated:YES completion:nil];
}
- (void)toggle { [[KLPlayer shared] togglePlay]; }
- (void)next { [[KLPlayer shared] next]; }

@end

#import "KLSearchViewController.h"
#import "KLSources.h"
#import "KLPlayer.h"
#import "KLIcons.h"

@interface KLSearchViewController ()
@property (nonatomic, strong) NSArray<KLTrack *> *results;
@property (nonatomic, strong) UISearchBar *bar;
@property (nonatomic, strong) UISegmentedControl *scope;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, assign) NSInteger searchToken;
@end

@implementation KLSearchViewController

- (instancetype)init { return [super initWithStyle:UITableViewStylePlain]; }

- (void)viewDidLoad {
  [super viewDidLoad];
  self.title = @"Search";
  self.results = @[];
  self.tableView.backgroundColor = [UIColor blackColor];
  self.tableView.separatorColor = [UIColor colorWithWhite:0.18 alpha:1];
  self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

  UIView *head = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 92)];
  self.bar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
  self.bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  self.bar.delegate = self;
  self.bar.placeholder = @"Songs, artists";
  self.bar.barStyle = UIBarStyleBlack;
  self.bar.returnKeyType = UIReturnKeySearch;
  self.scope = [[UISegmentedControl alloc] initWithItems:@[ @"All", @"JioSaavn", @"YouTube Music" ]];
  self.scope.frame = CGRectMake(12, 52, 296, 30);
  self.scope.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  self.scope.selectedSegmentIndex = 0;
  self.scope.tintColor = [UIColor whiteColor];
  [self.scope addTarget:self action:@selector(scopeChanged) forControlEvents:UIControlEventValueChanged];
  [head addSubview:self.bar];
  [head addSubview:self.scope];
  self.tableView.tableHeaderView = head;

  self.status = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
  self.status.textAlignment = NSTextAlignmentCenter;
  self.status.textColor = [UIColor grayColor];
  self.status.font = [UIFont systemFontOfSize:14];
  self.status.text = @"Search online music";
  self.tableView.tableFooterView = self.status;

}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat w = self.tableView.bounds.size.width;
  self.tableView.tableHeaderView.frame = CGRectMake(0, 0, w, 92);
  self.scope.frame = CGRectMake(12, 52, w - 24, 30);
  self.status.frame = CGRectMake(0, 0, w, 60);
}

- (void)runSearch {
  NSString *q = self.bar.text;
  if ([q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].length == 0) return;
  NSInteger token = ++self.searchToken;
  self.status.text = @"Searching…";
  [KLSources search:q mode:(KLSourceMode)self.scope.selectedSegmentIndex completion:^(NSArray<KLTrack *> *tracks, NSString *report) {
    if (token != self.searchToken) return;
    self.results = tracks;
    self.status.text = tracks.count ? report : [@"No results.\n" stringByAppendingString:report];
    self.status.numberOfLines = 2;
    [self.tableView reloadData];
  }];
}

- (void)scopeChanged { [self runSearch]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar { [bar resignFirstResponder]; [self runSearch]; }

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.results.count; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"c"];
  if (!c) {
    c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"];
    c.backgroundColor = [UIColor blackColor];
    c.textLabel.textColor = [UIColor whiteColor];
    c.detailTextLabel.textColor = [UIColor grayColor];
    c.tintColor = [UIColor whiteColor];
  }
  KLTrack *t = self.results[ip.row];
  c.textLabel.text = t.title;
  c.detailTextLabel.text = [NSString stringWithFormat:@"%@  \u2022  %@", t.artist, [t.trackId hasPrefix:@"saavn:"] ? @"JioSaavn" : @"YouTube Music"];
  UIButton *add = [KLIcons button:KLIconPlus size:30 target:self action:@selector(addTapped:)];
  add.frame = CGRectMake(0, 0, 44, 44);
  add.tag = ip.row;
  c.accessoryView = add;
  return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [tv deselectRowAtIndexPath:ip animated:YES];
  [[KLPlayer shared] playQueue:self.results startIndex:ip.row];
}

/// The + button: play this song next.
- (void)addTapped:(UIButton *)b {
  if (b.tag < (NSInteger)self.results.count) [[KLPlayer shared] playNext:self.results[b.tag]];
}

@end

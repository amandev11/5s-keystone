#import "KLSettingsViewController.h"
#import "KLSettings.h"

@implementation KLSettingsViewController

- (instancetype)init { return [super initWithStyle:UITableViewStyleGrouped]; }

- (void)viewDidLoad {
  [super viewDidLoad];
  self.title = @"Settings";
  self.tableView.backgroundColor = [UIColor blackColor];
  self.tableView.separatorColor = [UIColor colorWithWhite:0.18 alpha:1];

  UIView *head = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 130)];
  UIImageView *logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"Logo"]];
  logo.frame = CGRectMake(0, 20, 72, 72);
  logo.layer.cornerRadius = 16;
  logo.clipsToBounds = YES;
  logo.tag = 1;
  UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(0, 96, 320, 22)];
  name.text = @"Keystone Lite";
  name.textAlignment = NSTextAlignmentCenter;
  name.textColor = [UIColor whiteColor];
  name.font = [UIFont boldSystemFontOfSize:17];
  name.tag = 2;
  [head addSubview:logo];
  [head addSubview:name];
  self.tableView.tableHeaderView = head;
}

- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  UIView *head = self.tableView.tableHeaderView;
  CGFloat w = self.tableView.bounds.size.width;
  head.frame = CGRectMake(0, 0, w, 130);
  [head viewWithTag:1].frame = CGRectMake((w - 72) / 2, 20, 72, 72);
  [head viewWithTag:2].frame = CGRectMake(0, 98, w, 22);
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 1; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return 3; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return @"AUDIO QUALITY"; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
  return @"Applies to the next song you start. JioSaavn songs without a 320 kbps version play at 96 kbps. YouTube Music uses the closest AAC quality it offers.";
}

- (void)tableView:(UITableView *)tv willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
  if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor grayColor];
}
- (void)tableView:(UITableView *)tv willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
  if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor grayColor];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"q"];
  if (!c) {
    c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"q"];
    c.backgroundColor = [UIColor colorWithWhite:0.09 alpha:1];
    c.textLabel.textColor = [UIColor whiteColor];
    c.detailTextLabel.textColor = [UIColor grayColor];
    c.tintColor = [UIColor whiteColor];
  }
  c.textLabel.text = [KLSettings qualityTitles][ip.row];
  c.detailTextLabel.text = [KLSettings qualityDetails][ip.row];
  c.accessoryType = (ip.row == KLSettings.quality) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
  return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
  KLSettings.quality = ip.row;
  [tv deselectRowAtIndexPath:ip animated:YES];
  [tv reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
}

@end

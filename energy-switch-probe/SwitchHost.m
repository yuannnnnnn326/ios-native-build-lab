#import <UIKit/UIKit.h>
#import "EnergySwitch.h"

extern uint32_t YYGConsumerRead(void);

@interface SwitchController : UIViewController
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) UISwitch *toggle;
@property(nonatomic) NSUInteger count;
@end

@implementation SwitchController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    UILabel *title = [[UILabel alloc] init];
    title.text = @"Energy Switch Probe";
    title.font = [UIFont boldSystemFontOfSize:24];
    title.textAlignment = NSTextAlignmentCenter;

    self.toggle = [[UISwitch alloc] init];
    self.toggle.on = YYGEnergySwitchGet() != 0;
    [self.toggle addTarget:self
                    action:@selector(changed:)
          forControlEvents:UIControlEventValueChanged];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.font = [UIFont monospacedSystemFontOfSize:17
                                                     weight:UIFontWeightRegular];

    UIStackView *stack = [[UIStackView alloc]
        initWithArrangedSubviews:@[title, self.toggle, self.statusLabel]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 24;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor]
    ]];

    [self refreshStatus];
}

- (void)changed:(UISwitch *)sender {
    YYGEnergySwitchSet(sender.isOn ? 1 : 0);
    self.count++;
    [self refreshStatus];
}

- (void)refreshStatus {
    uint32_t a = YYGEnergySwitchGet();
    uint32_t b = YYGConsumerRead();

    self.statusLabel.text = [NSString stringWithFormat:
        @"Module A: %@\nModule B: %@\nResult: %@\nSwitches: %lu",
        a ? @"ON" : @"OFF",
        b ? @"ON" : @"OFF",
        a == b ? @"PASS" : @"FAIL",
        (unsigned long)self.count];

    self.statusLabel.textColor =
        a == b ? UIColor.systemGreenColor : UIColor.systemRedColor;
}
@end

@interface ProbeHostApp : UIResponder <UIApplicationDelegate>
@end
@implementation ProbeHostApp
@end

@interface ProbeHostScene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation ProbeHostScene
- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)options {
    (void)session;
    (void)options;

    if (![scene isKindOfClass:[UIWindowScene class]]) return;

    self.window = [[UIWindow alloc]
        initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [[SwitchController alloc] init];
    [self.window makeKeyAndVisible];
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil,
            NSStringFromClass([ProbeHostApp class]));
    }
}

#import <UIKit/UIKit.h>
#import <os/log.h>
#include <math.h>
#include "EnergySwitch.h"
#include "MoneyReader.h"
#include <dlfcn.h>

typedef int (*YYGHostRead)(
    const char *, YYGMoneyObservation *
);

typedef int (*YYGHostWrite)(
    const char *, YYGMoneyChange, int32_t *, bool *
);

typedef int (*YYGProtectedWrite)(
    const char *, YYGMoneyChange, int32_t *, bool *,
    YYGHostRead, YYGHostWrite
);

static int YYGReadForHost(
    const char *path, YYGMoneyObservation *observed
) {
    return (int)YYGReadCurrentMoney(path, observed);
}

static int YYGWriteForHost(
    const char *path, YYGMoneyChange change,
    int32_t *actual, bool *confirmed
) {
    return (int)YYGWriteMoney(
        path, change, actual, confirmed
    );
}

static int YYGSubmitProtected(
    const char *path, YYGMoneyChange change,
    int32_t *actual, bool *confirmed
) {
    *confirmed = false;

    NSString *hostPath =
        [NSBundle.mainBundle.privateFrameworksPath
            stringByAppendingPathComponent:
                @"YYGRestoreTrace.framework/YYGRestoreTrace"];

    if (hostPath.length == 0) return 190;

    void *handle = dlopen(
        hostPath.fileSystemRepresentation,
        RTLD_NOLOAD | RTLD_LOCAL | RTLD_LAZY
    );

    if (handle == NULL) return 190;

    YYGProtectedWrite submit =
        (YYGProtectedWrite)dlsym(
            handle, "YYGMoney100MenuWrite"
        );

    int result = 191;

    if (submit != NULL) {
        result = submit(
            path, change, actual, confirmed,
            YYGReadForHost, YYGWriteForHost
        );
    }

    dlclose(handle);
    return result;
}

static bool YYGParseAmount(
    NSString *text, int32_t *amount
) {
    if (text.length == 0 || amount == NULL)
        return false;

    int32_t value = 0;

    for (NSUInteger i = 0; i < text.length; ++i) {
        unichar c = [text characterAtIndex:i];

        if (c < '0' || c > '9')
            return false;

        int digit = c - '0';

        if (value > (INT32_MAX - digit) / 10)
            return false;

        value = value * 10 + digit;
    }

    if (value <= 0) return false;

    *amount = value;
    return true;
}

#ifndef YYG_BUILD_ID
#error YYG_BUILD_ID must identify this build
#endif

#define YYGLog(event) os_log(OS_LOG_DEFAULT, "YYG_2B_FRIENDLY_MENU build=" YYG_BUILD_ID " event=" event)

static UIColor *YYGColor(NSUInteger rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0
                           green:((rgb >> 8) & 255) / 255.0
                            blue:(rgb & 255) / 255.0
                           alpha:1];
}

static UIButton *YYGButton(NSString *title, UIColor *foreground, UIColor *background) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.backgroundColor = background;
    button.layer.cornerRadius = 9;
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:foreground forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    button.titleLabel.minimumScaleFactor = 0.65;
    return button;
}

static const CGFloat YYGEntryDiameter = 34;

static CGFloat YYGClampUnit(CGFloat value) {
    return fmax(0, fmin(1, value));
}

@interface YYGStage2AMenuRing : UIView
@property(nonatomic, copy) void (^activate)(void);
@end

@implementation YYGStage2AMenuRing
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    (void)event;
    CGFloat dx = point.x - YYGEntryDiameter / 2;
    CGFloat dy = point.y - YYGEntryDiameter / 2;
    return dx * dx + dy * dy <= YYGEntryDiameter * YYGEntryDiameter / 4;
}

- (BOOL)accessibilityActivate {
    if (self.activate == nil) {
        return NO;
    }
    self.activate();
    return YES;
}
@end

@interface YYGStage2AMenuEntry : UIView
@property(nonatomic, strong) YYGStage2AMenuRing *ring;
@property(nonatomic) CGPoint position;
@property(nonatomic) CGPoint dragStartPosition;
- (instancetype)initWithActivation:(void (^)(void))activate;
@end

@implementation YYGStage2AMenuEntry

- (instancetype)initWithActivation:(void (^)(void))activate {
    self = [super initWithFrame:CGRectZero];
    if (self == nil) {
        return nil;
    }

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.position = CGPointMake(0.96, 0.025);

    self.ring = [[YYGStage2AMenuRing alloc] initWithFrame:CGRectMake(0, 0, YYGEntryDiameter, YYGEntryDiameter)];
    self.ring.layer.cornerRadius = YYGEntryDiameter / 2;
    self.ring.layer.borderWidth = 1;
    self.ring.layer.borderColor = [YYGColor(0x557361) colorWithAlphaComponent:0.30].CGColor;
    self.ring.isAccessibilityElement = YES;
    self.ring.accessibilityLabel = @"辅助菜单";
    self.ring.accessibilityTraits = UIAccessibilityTraitButton;
    self.ring.accessibilityIdentifier = @"stage2a.menu.entry";
    self.ring.activate = activate;
    [self addSubview:self.ring];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)];
    pan.maximumNumberOfTouches = 1;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap:)];
    [tap requireGestureRecognizerToFail:pan];
    [self.ring addGestureRecognizer:pan];
    [self.ring addGestureRecognizer:tap];
    return self;
}

- (CGPoint)travelRange {
    return CGPointMake(fmax(0, CGRectGetWidth(self.bounds) - YYGEntryDiameter),
                       fmax(0, CGRectGetHeight(self.bounds) - YYGEntryDiameter));
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGPoint travel = [self travelRange];
    self.ring.center = CGPointMake(CGRectGetMidX(self.bounds) + travel.x * (self.position.x - 0.5),
                                   CGRectGetMidY(self.bounds) + travel.y * (self.position.y - 0.5));
    self.ring.hidden = CGRectGetWidth(self.bounds) < YYGEntryDiameter ||
                       CGRectGetHeight(self.bounds) < YYGEntryDiameter;
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.ring.hidden || !CGRectContainsPoint(self.bounds, point)) {
        return NO;
    }
    return [self.ring pointInside:[self.ring convertPoint:point fromView:self] withEvent:event];
}

- (void)tap:(UITapGestureRecognizer *)tap {
    if (tap.state == UIGestureRecognizerStateRecognized) {
        [self.ring accessibilityActivate];
    }
}

- (void)drag:(UIPanGestureRecognizer *)pan {
    switch (pan.state) {
        case UIGestureRecognizerStateBegan:
            self.dragStartPosition = self.position;
            break;
        case UIGestureRecognizerStateChanged:
        case UIGestureRecognizerStateEnded:
            break;
        case UIGestureRecognizerStateCancelled:
            self.position = self.dragStartPosition;
            [self setNeedsLayout];
            return;
        default:
            return;
    }

    CGPoint translation = [pan translationInView:self];
    CGPoint travel = [self travelRange];
    self.position = CGPointMake(travel.x > 0 ? YYGClampUnit(self.dragStartPosition.x + translation.x / travel.x) : self.position.x,
                                travel.y > 0 ? YYGClampUnit(self.dragStartPosition.y + translation.y / travel.y) : self.position.y);
    [self setNeedsLayout];

}

@end

@interface YYGStage2AMenuPanel : UIViewController
@property(nonatomic) BOOL didReportOpen;
@property(nonatomic, strong) UILabel *moneyStatus;
@property(nonatomic, strong) UITextField *moneyInput;
@property(nonatomic) BOOL moneySubmitting;
- (void)refreshMoney;
- (void)increasePreset:(UIButton *)sender;
- (void)increaseCustom;
- (void)increaseMoneyBy:(int32_t)amount;
@property(nonatomic) BOOL closing;
- (void)closeMenu;
- (void)changeObservationSwitch:(UISwitch *)sender;
@end

@implementation YYGStage2AMenuPanel

- (void)loadView {
    UIView *backdrop = [[UIView alloc] init];
    backdrop.backgroundColor = [UIColor colorWithWhite:0 alpha:0.36];
    self.view = backdrop;

    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = YYGColor(0xfbfaf5);
    card.layer.borderColor = YYGColor(0xd9ded3).CGColor;
    card.layer.borderWidth = 1;
    card.layer.cornerRadius = 14;
    card.accessibilityViewIsModal = YES;
    [backdrop addSubview:card];

    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"辅助菜单";
    title.textColor = YYGColor(0x222c26);
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    title.adjustsFontForContentSizeCategory = YES;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.65;
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    [card addSubview:title];

    UIButton *close = YYGButton(@"关闭", YYGColor(0x344f42), YYGColor(0xe3ebe1));
    [close addTarget:self action:@selector(closeMenu) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:close];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [card addSubview:scroll];

    UILabel *note = [[UILabel alloc] init];
    note.text = @"功能预览";
    note.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    note.adjustsFontForContentSizeCategory = YES;
    note.textColor = YYGColor(0x515e55);
    note.numberOfLines = 0;

    UIStackView *sections = [[UIStackView alloc] initWithArrangedSubviews:@[note]];
    sections.translatesAutoresizingMaskIntoConstraints = NO;
    sections.axis = UILayoutConstraintAxisVertical;
    sections.spacing = 5;
    [scroll addSubview:sections];
    for (NSString *name in @[@"资源", @"人物", @"探索", @"成长", @"存档"]) {
        UIView *rule = [[UIView alloc] init];
        rule.backgroundColor = YYGColor(0xd9ded3);
        [rule.heightAnchor constraintEqualToConstant:1].active = YES;
        [sections addArrangedSubview:rule];

        UILabel *label = [[UILabel alloc] init];
        label.text = name;
        label.textColor = YYGColor(0x222c26);
        label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        label.adjustsFontForContentSizeCategory = YES;
        label.numberOfLines = 0;
        [label.heightAnchor constraintGreaterThanOrEqualToConstant:34].active = YES;
        [sections addArrangedSubview:label];
        if ([name isEqualToString:@"资源"]) {
            UILabel *observationLabel = [[UILabel alloc] init];
            observationLabel.text = @"无限精力";
            observationLabel.textColor = YYGColor(0x222c26);
            observationLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
            observationLabel.adjustsFontForContentSizeCategory = YES;
            observationLabel.numberOfLines = 0;

            UISwitch *toggle = [[UISwitch alloc] init];
            toggle.on = YYGEnergySwitchGet() != 0;
            toggle.accessibilityLabel = observationLabel.text;
            toggle.accessibilityIdentifier = @"stage2b.friendly.observation.switch";
            [toggle addTarget:self action:@selector(changeObservationSwitch:) forControlEvents:UIControlEventValueChanged];

            UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[observationLabel, toggle]];
            row.spacing = 8;
            row.alignment = UIStackViewAlignmentCenter;
            [sections addArrangedSubview:row];

            self.moneyStatus = [[UILabel alloc] init];
            self.moneyStatus.text = @"灵石：—";
            self.moneyStatus.numberOfLines = 0;
            self.moneyStatus.textColor = YYGColor(0x344f42);
            self.moneyStatus.font =
                [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
            [sections addArrangedSubview:self.moneyStatus];

            UIButton *refreshMoney =
                YYGButton(@"刷新灵石",
                          YYGColor(0x344f42), YYGColor(0xe3ebe1));
            [refreshMoney addTarget:self
                            action:@selector(refreshMoney)
                  forControlEvents:UIControlEventTouchUpInside];
            [refreshMoney.heightAnchor
                constraintGreaterThanOrEqualToConstant:44].active = YES;
            [sections addArrangedSubview:refreshMoney];

            UIStackView *presets =
                [[UIStackView alloc] init];

            presets.axis = UILayoutConstraintAxisHorizontal;
            presets.distribution =
                UIStackViewDistributionFillEqually;
            presets.spacing = 6;

            for (NSNumber *amount in @[@100, @1000, @10000]) {
                UIButton *button = YYGButton(
                    [NSString stringWithFormat:@"+%@", amount],
                    YYGColor(0x344f42),
                    YYGColor(0xe3ebe1)
                );

                button.tag = amount.integerValue;

                [button addTarget:self
                           action:@selector(increasePreset:)
                 forControlEvents:UIControlEventTouchUpInside];

                [button.heightAnchor
                    constraintGreaterThanOrEqualToConstant:44].active = YES;

                [presets addArrangedSubview:button];
            }

            [sections addArrangedSubview:presets];

            self.moneyInput = [[UITextField alloc] init];
            self.moneyInput.translatesAutoresizingMaskIntoConstraints = NO;
            self.moneyInput.overrideUserInterfaceStyle =
                UIUserInterfaceStyleLight;
            self.moneyInput.borderStyle = UITextBorderStyleRoundedRect;
            self.moneyInput.placeholder = @"输入增加数量";
            self.moneyInput.keyboardType = UIKeyboardTypeNumberPad;
            self.moneyInput.textColor = YYGColor(0x222c26);
            self.moneyInput.backgroundColor = YYGColor(0xffffff);

            UIButton *custom = YYGButton(
                @"增加",
                YYGColor(0x344f42),
                YYGColor(0xe3ebe1)
            );

            [custom addTarget:self
                       action:@selector(increaseCustom)
             forControlEvents:UIControlEventTouchUpInside];

            [custom.widthAnchor
                constraintEqualToConstant:64].active = YES;

            UIStackView *customRow =
                [[UIStackView alloc] initWithArrangedSubviews:
                    @[self.moneyInput, custom]];

            customRow.axis = UILayoutConstraintAxisHorizontal;
            customRow.spacing = 8;

            [customRow.heightAnchor
                constraintGreaterThanOrEqualToConstant:44].active = YES;

            [sections addArrangedSubview:customRow];

        }
    }

    UILayoutGuide *safe = backdrop.safeAreaLayoutGuide;
    NSLayoutConstraint *width = [card.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-24];
    width.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *height = [card.heightAnchor constraintEqualToConstant:342];
    height.priority = UILayoutPriorityDefaultHigh;

    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [card.widthAnchor constraintLessThanOrEqualToConstant:356],
        [card.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-24],
        [card.heightAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor constant:-24],
        width, height,
        [title.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [title.centerYAnchor constraintEqualToAnchor:close.centerYAnchor],
        [title.trailingAnchor constraintLessThanOrEqualToAnchor:close.leadingAnchor constant:-10],
        [close.topAnchor constraintEqualToAnchor:card.topAnchor constant:10],
        [close.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [close.widthAnchor constraintEqualToConstant:64],
        [close.heightAnchor constraintEqualToConstant:44],
        [scroll.topAnchor constraintEqualToAnchor:close.bottomAnchor constant:8],
        [scroll.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [scroll.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [scroll.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
        [sections.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [sections.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [sections.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [sections.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [sections.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
    ]];
}



- (NSString *)moneyFrameworkPath {
    return [NSBundle.mainBundle.privateFrameworksPath
        stringByAppendingPathComponent:
            @"UnityFramework.framework/UnityFramework"];
}

- (BOOL)canUseMoneyControls {
    return UIApplication.sharedApplication.applicationState ==
               UIApplicationStateActive &&
           self.viewIfLoaded.window != nil &&
           !self.closing;
}

- (void)refreshMoney {
    if (![self canUseMoneyControls]) return;

    YYGMoneyObservation observed = {0};
    NSString *path = [self moneyFrameworkPath];
    YYGMoneyResult result = YYGReadCurrentMoney(
        path.fileSystemRepresentation, &observed
    );

    if (result == YYGMoneyReadOK) {
        self.moneyStatus.text =
            [NSString stringWithFormat:@"灵石：%d",
                                       (int)observed.value];
    } else {
        self.moneyStatus.text =
            [NSString stringWithFormat:@"读取失败 (%d)",
                                       (int)result];
    }
}

- (void)increasePreset:(UIButton *)sender {
    [self.moneyInput resignFirstResponder];
    [self increaseMoneyBy:(int32_t)sender.tag];
}

- (void)increaseCustom {
    int32_t amount = 0;

    if (!YYGParseAmount(self.moneyInput.text, &amount)) {
        self.moneyStatus.text = @"请输入合法正整数";
        return;
    }

    [self.moneyInput resignFirstResponder];
    [self increaseMoneyBy:amount];
}

- (void)increaseMoneyBy:(int32_t)amount {
    if (![self canUseMoneyControls] ||
        self.moneySubmitting) return;

    self.moneySubmitting = YES;

    NSString *path = [self moneyFrameworkPath];
    YYGMoneyObservation observed = {0};
    int32_t target = 0;

    YYGMoneyResult readResult = YYGReadCurrentMoney(
        path.fileSystemRepresentation, &observed
    );

    if (readResult != YYGMoneyReadOK ||
        observed.instanceID == 0 ||
        !YYGMoneyTargetForAmount(
            observed.value, amount, &target
        )) {
        self.moneyStatus.text = @"读取失败或数量超出范围";
        self.moneySubmitting = NO;
        return;
    }

    YYGMoneyChange change = {observed, target};
    int32_t actual = 0;
    bool confirmed = false;

    int result = YYGSubmitProtected(
        path.fileSystemRepresentation,
        change, &actual, &confirmed
    );

    self.moneySubmitting = NO;

    if (result == 0 && confirmed && actual == target) {
        self.moneyStatus.text =
            [NSString stringWithFormat:
                @"灵石：%d（+%d）", actual, amount];
    } else {
        self.moneyStatus.text =
            [NSString stringWithFormat:
                @"未确认增加成功（%d），请刷新余额", result];
    }

    YYGLog("money_write_attempt");
}

- (void)changeObservationSwitch:(UISwitch *)sender {
    YYGEnergySwitchSet(sender.isOn ? 1U : 0U);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.didReportOpen) {
        self.didReportOpen = YES;
        YYGLog("opened");
        UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
    }
}

- (void)closeMenu {
    if (self.closing || self.presentingViewController == nil) {
        return;
    }
    self.closing = YES;
    [self dismissViewControllerAnimated:YES completion:^{
        YYGLog("closed");
        UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
    }];
}

- (BOOL)accessibilityPerformEscape {
    [self closeMenu];
    return YES;
}

@end

static BOOL YYGIsGameWindow(UIWindow *window) {
    return window != nil && !window.hidden && window.windowLevel == UIWindowLevelNormal &&
           window.rootViewController.viewIfLoaded.window == window;
}

static UIWindow *YYGActiveWindow(UIApplication *app) {
    if (app.applicationState != UIApplicationStateActive) {
        return nil;
    }
    for (UIScene *scene in app.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive ||
            ![scene isKindOfClass:UIWindowScene.class]) {
            continue;
        }
        UIWindow *key = ((UIWindowScene *)scene).keyWindow;
        if (YYGIsGameWindow(key)) {
            return key;
        }
    }
    // Supported for apps which still use the app-delegate window lifecycle.
    if (app.connectedScenes.count == 0 && [app.delegate respondsToSelector:@selector(window)]) {
        UIWindow *window = app.delegate.window;
        if (window.isKeyWindow && YYGIsGameWindow(window)) {
            return window;
        }
    }
    return nil;
}

@interface YYGStage2AMenuController : NSObject
@property(nonatomic, strong) YYGStage2AMenuEntry *entry;
@property(nonatomic, weak) YYGStage2AMenuPanel *panel;
@property(nonatomic, weak) UIViewController *host;
@property(nonatomic) BOOL retryScheduled;
@property(nonatomic) NSUInteger remainingRetries;
- (void)start;
- (void)attachEntry;
- (void)openMenu;
@end

@implementation YYGStage2AMenuController

- (void)start {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[
        UIApplicationDidBecomeActiveNotification, UISceneDidActivateNotification,
        UIWindowDidBecomeKeyNotification, UIWindowDidBecomeVisibleNotification,
    ]) {
        [center addObserver:self selector:@selector(hostChanged:) name:name object:nil];
    }
    [self hostChanged:nil];
}

- (void)hostChanged:(NSNotification * _Nullable)notification {
    (void)notification;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.remainingRetries = 40;
        [self attachEntry];
    });
}

- (void)attachEntry {
    UIApplication *app = UIApplication.sharedApplication;
    UIViewController *root = YYGActiveWindow(app).rootViewController;
    UIView *target = root.viewIfLoaded;
    if (target == nil) {
        if (app.applicationState == UIApplicationStateActive &&
            self.remainingRetries > 0 && !self.retryScheduled) {
            self.remainingRetries--;
            self.retryScheduled = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                self.retryScheduled = NO;
                [self attachEntry];
            });
        }
        return;
    }
    if (self.entry != nil && self.entry.superview == target) {
        return;
    }

    BOOL isFirstAttachment = (self.entry == nil);
    if (isFirstAttachment) {
        __weak YYGStage2AMenuController *owner = self;
        self.entry = [[YYGStage2AMenuEntry alloc] initWithActivation:^{
            [owner openMenu];
        }];
    }
    [self.entry removeFromSuperview];
    self.host = root;
    [target addSubview:self.entry];
    UILayoutGuide *safe = target.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.entry.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.entry.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.entry.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.entry.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
    ]];
    if (isFirstAttachment) {
        YYGLog("created");
    } else {
        YYGLog("reattached");
    }
}

- (void)openMenu {
    UIViewController *host = self.host;
    UIWindow *window = YYGActiveWindow(UIApplication.sharedApplication);
    if (self.panel != nil || host == nil || window == nil || window.rootViewController != host ||
        host.viewIfLoaded.window != window || host.presentedViewController != nil ||
        host.transitionCoordinator != nil || host.isBeingDismissed || host.isBeingPresented) {
        return;
    }

    YYGStage2AMenuPanel *panel = [[YYGStage2AMenuPanel alloc] init];
    panel.modalPresentationStyle = UIModalPresentationOverFullScreen;
    panel.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    self.panel = panel;
    [host presentViewController:panel animated:YES completion:nil];
}

@end

__attribute__((constructor)) static void YYGStartNativeMenu(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        static YYGStage2AMenuController *controller;
        if (controller == nil) {
            controller = [[YYGStage2AMenuController alloc] init];
            YYGLog("loaded");
            [controller start];
        }
    });
}

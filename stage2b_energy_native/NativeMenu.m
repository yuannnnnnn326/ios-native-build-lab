#import <UIKit/UIKit.h>
#import <os/log.h>
#include <math.h>
#include "EnergyReader.h"

#ifndef YYG_BUILD_ID
#error YYG_BUILD_ID must identify this build
#endif

#define YYGLog(event) os_log(OS_LOG_DEFAULT, "YYG_2B_ENERGY build=" YYG_BUILD_ID " event=" event)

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
static NSString *const YYGEntryPositionKey = @"Stage2A.Menu.EntryPosition.v1";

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
    NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:YYGEntryPositionKey];
    if (stored.count == 2 && [stored[0] isKindOfClass:NSNumber.class] &&
        [stored[1] isKindOfClass:NSNumber.class]) {
        CGFloat x = [stored[0] doubleValue];
        CGFloat y = [stored[1] doubleValue];
        if (isfinite(x) && isfinite(y)) {
            self.position = CGPointMake(YYGClampUnit(x), YYGClampUnit(y));
        }
    }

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
    if (pan.state == UIGestureRecognizerStateEnded) {
        [NSUserDefaults.standardUserDefaults setObject:@[@(self.position.x), @(self.position.y)]
                                                forKey:YYGEntryPositionKey];
        YYGLog("position_saved");
    }
}

@end

@interface YYGStage2AMenuPanel : UIViewController
@property(nonatomic) BOOL didReportOpen;
@property(nonatomic) BOOL closing;
@property(nonatomic, strong) UILabel *energyReading;
- (void)closeMenu;
- (void)refreshEnergy;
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
            self.energyReading = [[UILabel alloc] init];
            self.energyReading.text = @"精力：—（只读）";
            self.energyReading.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
            self.energyReading.adjustsFontForContentSizeCategory = YES;
            self.energyReading.textColor = YYGColor(0x344f42);
            self.energyReading.numberOfLines = 0;
            self.energyReading.accessibilityIdentifier = @"stage2b.energy.reading";
            UIButton *refresh = YYGButton(@"刷新精力", YYGColor(0x344f42), YYGColor(0xe3ebe1));
            refresh.accessibilityIdentifier = @"stage2b.energy.refresh";
            [refresh addTarget:self action:@selector(refreshEnergy) forControlEvents:UIControlEventTouchUpInside];
            [refresh.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
            [refresh.widthAnchor constraintGreaterThanOrEqualToConstant:92].active = YES;
            UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[self.energyReading, refresh]];
            row.spacing = 10;
            row.alignment = UIStackViewAlignmentCenter;
            [sections addArrangedSubview:row];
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

- (void)refreshEnergy {
    if (!NSThread.isMainThread || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        self.closing || self.viewIfLoaded.window == nil) {
        return;
    }
    NSBundle *host = NSBundle.mainBundle;
    NSString *version = [host objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSString *build = [[host objectForInfoDictionaryKey:@"CFBundleVersion"] description];
    if (![host.bundleIdentifier isEqualToString:@"com.hydrozoa.yyg"] ||
        ![version isEqualToString:@"1.24"] || ![build isEqualToString:@"1"]) {
        self.energyReading.text = @"当前版本不可读取";
        return;
    }

    NSString *framework = [host.privateFrameworksPath stringByAppendingPathComponent:@"UnityFramework.framework/UnityFramework"];
    int32_t value = 0;
    switch (YYGReadCurrentEnergy(framework.fileSystemRepresentation, &value)) {
        case YYGEnergyReadOK:
            self.energyReading.text = [NSString stringWithFormat:@"精力：%d", (int)value];
            YYGLog("energy_read");
            break;
        case YYGEnergyRuntimeUnavailable:
            self.energyReading.text = @"读取接口不可用";
            break;
        case YYGEnergyContextUnavailable:
            self.energyReading.text = @"请进入存档后刷新";
            break;
        case YYGEnergySignatureMismatch:
            self.energyReading.text = @"读取签名不匹配";
            break;
        case YYGEnergyNoUniqueRoot:
            self.energyReading.text = @"未确认唯一活动实例";
            break;
        case YYGEnergyInvocationFailed:
            self.energyReading.text = @"精力读取失败";
            break;
    }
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

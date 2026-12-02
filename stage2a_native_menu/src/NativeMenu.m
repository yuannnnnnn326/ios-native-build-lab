#import <UIKit/UIKit.h>
#import <os/log.h>

#ifndef YYG_BUILD_ID
#error YYG_BUILD_ID must identify this build
#endif

static void YYGLog(const char *event) {
    os_log_info(OS_LOG_DEFAULT, "YYG_2A_MENU build=" YYG_BUILD_ID " event=%{public}s", event);
}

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

@interface YYGStage2AMenuPanel : UIViewController
@property(nonatomic) BOOL didReportOpen;
@property(nonatomic) BOOL closing;
- (void)closeMenu;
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
@property(nonatomic, strong) UIButton *entry;
@property(nonatomic, weak) YYGStage2AMenuPanel *panel;
@property(nonatomic, weak) UIViewController *host;
@property(nonatomic) BOOL retryScheduled;
@property(nonatomic) NSUInteger remainingRetries;
- (void)start;
- (void)attachEntry;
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
        self.entry = YYGButton(@"辅助菜单", UIColor.whiteColor, YYGColor(0x344f42));
        self.entry.accessibilityIdentifier = @"stage2a.menu.entry";
        [self.entry addTarget:self action:@selector(openMenu) forControlEvents:UIControlEventTouchUpInside];
    }
    [self.entry removeFromSuperview];
    self.host = root;
    [target addSubview:self.entry];
    UILayoutGuide *safe = target.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.entry.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
        [self.entry.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.entry.widthAnchor constraintEqualToConstant:92],
        [self.entry.heightAnchor constraintEqualToConstant:44],
    ]];
    YYGLog(isFirstAttachment ? "created" : "reattached");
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

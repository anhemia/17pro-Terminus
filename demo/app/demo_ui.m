#import <UIKit/UIKit.h>

#import "bridging_header.h"

static NSString *DemoPhaseTitle(DemoPhase phase)
{
    switch (phase) {
        case DemoPhaseIdle: return @"do it";
        case DemoPhaseFailed: return @"failed — reboot and try again";
        case DemoPhaseKASLR: return @"defeating kASLR...";
        case DemoPhaseExploit: return @"running exploit...";
        case DemoPhaseFind: return @"finding SpringBoard...";
        case DemoPhaseRemoteCall: return @"remotecalling... (1/3)";
        case DemoPhaseRemoteCall2: return @"remotecalling... (2/3)";
        case DemoPhaseRemoteCall3: return @"remotecalling... (3/3)";
        case DemoPhaseDone: return @"done!";
    }
    return @"do it";
}

static BOOL DemoPhaseIsEnabled(DemoPhase phase)
{
    return phase == DemoPhaseIdle || phase == DemoPhaseDone ||
        phase == DemoPhaseFailed;
}

static BOOL DemoPhaseIsBlue(DemoPhase phase)
{
    return phase == DemoPhaseIdle || phase == DemoPhaseDone;
}

@interface DemoViewController : UIViewController

@property (nonatomic, strong) UIButton *runButton;
@property (nonatomic, assign) DemoPhase phase;
@property (nonatomic, assign) BOOL autoRunScheduled;

@end

@implementation DemoViewController

- (instancetype)init
{
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        self.title = @"Demo";
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.titleLabel.font = [UIFont systemFontOfSize:17.0];
    [button addTarget:self action:@selector(run)
        forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:button];
    self.runButton = button;

    [NSLayoutConstraint activateConstraints:@[
        [button.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [button.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
    ]];

    [self applyPhase:DemoPhaseIdle];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (self.autoRunScheduled ||
        ![NSProcessInfo.processInfo.arguments containsObject:@"--auto-run"]) {
        return;
    }
    self.autoRunScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf run];
    });
}

- (void)applyPhase:(DemoPhase)phase
{
    self.phase = phase;
    self.runButton.enabled = DemoPhaseIsEnabled(phase);
    [self.runButton setTitle:DemoPhaseTitle(phase) forState:UIControlStateNormal];
    [self.runButton setTitleColor:(DemoPhaseIsBlue(phase) ?
        UIColor.systemBlueColor : UIColor.labelColor) forState:UIControlStateNormal];
}

- (void)run
{
    if (!DemoPhaseIsEnabled(self.phase)) {
        return;
    }
    [self applyPhase:DemoPhaseKASLR];
    UIApplication.sharedApplication.idleTimerDisabled = YES;
    __weak typeof(self) weakSelf = self;
    RemoteCallRun(^(DemoPhase phase) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DemoViewController *strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf applyPhase:phase];
            if (phase == DemoPhaseFailed) {
                UIApplication.sharedApplication.idleTimerDisabled = NO;
            } else if (phase == DemoPhaseDone) {
                // Drop to the Home Screen so the SpringBoard overlay remains.
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                        (int64_t)(1.0 * NSEC_PER_SEC)),
                    dispatch_get_main_queue(), ^{
                        [UIApplication.sharedApplication
                            performSelector:NSSelectorFromString(@"suspend")];
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                (int64_t)(0.5 * NSEC_PER_SEC)),
                            dispatch_get_main_queue(), ^{
                                exit(0);
                            });
                    });
            }
        });
    });
}

@end

@interface DemoAppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation DemoAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    (void)application;
    (void)launchOptions;
    return YES;
}

@end

@interface DemoSceneDelegate : UIResponder <UIWindowSceneDelegate>

@property (nonatomic, strong) UIWindow *window;

@end

@implementation DemoSceneDelegate

- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)connectionOptions
{
    (void)session;
    (void)connectionOptions;
    if (![scene isKindOfClass:UIWindowScene.class]) {
        return;
    }
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [[UINavigationController alloc]
        initWithRootViewController:[DemoViewController new]];
    [self.window makeKeyAndVisible];
}

@end

int main(int argc, char *argv[])
{
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil,
                                 NSStringFromClass(DemoAppDelegate.class));
    }
}

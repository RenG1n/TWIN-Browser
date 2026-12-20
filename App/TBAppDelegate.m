#import "TBAppDelegate.h"
#import "TBBrowserViewController.h"

@implementation TBAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    TBBrowserViewController *browser = [[TBBrowserViewController alloc] init];
    self.window.rootViewController = browser;
    [self.window makeKeyAndVisible];
    return YES;
}

@end

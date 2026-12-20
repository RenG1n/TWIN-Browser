#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import "../TWINBrowser/BrowserViewController.h"
#import "../TWINBrowser/BrowserAddressResolver.h"

@interface BrowserViewController (SmokeTestSupport)
- (void)loadInitialPage;
- (void)loadAddress:(NSString *)input;
- (void)goHome;
- (void)selectSearchEngine:(NSString *)engine;
- (void)openNewTab;
- (void)closeTabAtIndex:(NSUInteger)index;
- (void)switchToTabAtIndex:(NSUInteger)index;
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView;
- (void)removeProgressObserverFromWebView:(WKWebView *)webView;
@end

@interface TWINRecoveryTestWebView : WKWebView
@property (nonatomic, strong) NSURL *reportedURL;
@property (nonatomic, assign) NSUInteger reloadCount;
@end

@implementation TWINRecoveryTestWebView
- (NSURL *)URL {
    return self.reportedURL ?: [super URL];
}
- (WKNavigation *)reload {
    self.reloadCount += 1;
    return nil;
}
@end

@interface TWINBrowserViewControllerSmokeTestController : BrowserViewController
@property (nonatomic, strong) NSURL *lastResolvedURL;
@end

@implementation TWINBrowserViewControllerSmokeTestController

// Keep UI smoke tests deterministic: do not contact a live search engine.
- (void)loadInitialPage {
}

// Keep UI smoke tests and tab lifecycle tests offline and deterministic.
- (void)loadAddress:(NSString *)input {
    NSString *engine = [self valueForKey:@"searchEngine"] ?: @"Google";
    self.lastResolvedURL = [BrowserAddressResolver URLForAddress:input searchEngine:engine];
}

@end

@interface BrowserViewControllerTests : XCTestCase
@property (nonatomic, strong) UIWindow *testWindow;
@property (nonatomic, strong) NSUserDefaults *defaults;
@end

@implementation BrowserViewControllerTests

- (void)setUp {
    [super setUp];
    self.defaults = [NSUserDefaults standardUserDefaults];
    [self.defaults removeObjectForKey:@"TWINBrowser.SearchEngine"];
}

- (void)tearDown {
    [self.defaults removeObjectForKey:@"TWINBrowser.SearchEngine"];
    self.testWindow.hidden = YES;
    self.testWindow.rootViewController = nil;
    self.testWindow = nil;
    [super tearDown];
}

- (UIView *)viewOfClass:(Class)viewClass inView:(UIView *)rootView {
    if ([rootView isKindOfClass:viewClass]) return rootView;
    for (UIView *subview in rootView.subviews) {
        UIView *match = [self viewOfClass:viewClass inView:subview];
        if (match) return match;
    }
    return nil;
}

- (BrowserViewController *)newLaidOutBrowserController {
    return [self newLaidOutBrowserControllerWithSize:CGSizeMake(390, 844)];
}

- (BrowserViewController *)newLaidOutBrowserControllerWithSize:(CGSize)size {
    BrowserViewController *controller = [[TWINBrowserViewControllerSmokeTestController alloc] init];
    [controller loadViewIfNeeded];

    // Layout guide sizes are only final once the controller is attached to a window.
    self.testWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, size.width, size.height)];
    self.testWindow.rootViewController = controller;
    controller.view.frame = self.testWindow.bounds;
    [self.testWindow addSubview:controller.view];
    self.testWindow.hidden = NO;
    [self.testWindow setNeedsLayout];
    [self.testWindow layoutIfNeeded];
    [controller.view setNeedsLayout];
    [controller.view layoutIfNeeded];
    return controller;
}

- (void)testAddressBarSubmissionAndHomeUseTheSavedSearchEngine {
    [self.defaults setObject:@"Startpage" forKey:@"TWINBrowser.SearchEngine"];
    TWINBrowserViewControllerSmokeTestController *controller =
        (TWINBrowserViewControllerSmokeTestController *)[self newLaidOutBrowserController];

    UITextField *addressField = (UITextField *)[self viewOfClass:UITextField.class inView:controller.view];
    addressField.text = @"private search test";
    XCTAssertTrue([controller textFieldShouldReturn:addressField]);

    XCTAssertEqualObjects(controller.lastResolvedURL.host, @"www.startpage.com");
    XCTAssertEqualObjects(controller.lastResolvedURL.path, @"/sp/search");
    NSURLComponents *searchComponents = [NSURLComponents componentsWithURL:controller.lastResolvedURL resolvingAgainstBaseURL:NO];
    XCTAssertEqualObjects(searchComponents.queryItems.firstObject.name, @"query");
    XCTAssertEqualObjects(searchComponents.queryItems.firstObject.value, @"private search test");

    [controller goHome];
    XCTAssertEqualObjects(controller.lastResolvedURL.host, @"www.startpage.com");
    XCTAssertTrue([controller.lastResolvedURL.absoluteString hasPrefix:@"https://www.startpage.com"]);

    [controller openNewTab];
    XCTAssertEqualObjects(controller.lastResolvedURL.host, @"www.startpage.com");
    XCTAssertEqual([[controller valueForKey:@"webViews"] count], 2u,
                   @"A new tab must use the currently selected search engine without starting a network request.");
}

- (void)testSelectingSearchEngineUpdatesUIPersistenceAndNextSearch {
    TWINBrowserViewControllerSmokeTestController *controller =
        (TWINBrowserViewControllerSmokeTestController *)[self newLaidOutBrowserController];

    [controller selectSearchEngine:@"Qwant"];

    XCTAssertEqualObjects([self.defaults stringForKey:@"TWINBrowser.SearchEngine"], @"Qwant");
    UIButton *engineButton = [controller valueForKey:@"searchEngineButton"];
    XCTAssertNotNil(engineButton);
    XCTAssertEqualObjects(engineButton.accessibilityValue, @"Qwant");
    XCTAssertTrue([[engineButton titleForState:UIControlStateNormal] containsString:@"Qwant"]);

    UITextField *addressField = (UITextField *)[self viewOfClass:UITextField.class inView:controller.view];
    addressField.text = @"open source browser";
    [controller textFieldShouldReturn:addressField];
    XCTAssertEqualObjects(controller.lastResolvedURL.host, @"www.qwant.com");
    NSURLComponents *components = [NSURLComponents componentsWithURL:controller.lastResolvedURL resolvingAgainstBaseURL:NO];
    XCTAssertEqualObjects(components.queryItems.firstObject.name, @"q");
    XCTAssertEqualObjects(components.queryItems.firstObject.value, @"open source browser");

    [controller selectSearchEngine:@"NotARealSearchEngine"];
    XCTAssertEqualObjects([self.defaults stringForKey:@"TWINBrowser.SearchEngine"], @"Qwant");
    XCTAssertEqualObjects(engineButton.accessibilityValue, @"Qwant");
}

- (void)testBrowserBuildsCoreInterfaceAndEightPrimaryControls {
    BrowserViewController *controller = [self newLaidOutBrowserController];

    UITextField *addressField = (UITextField *)[self viewOfClass:UITextField.class inView:controller.view];
    XCTAssertNotNil(addressField, @"The browser must expose an address and search field.");
    XCTAssertEqualObjects(addressField.accessibilityLabel, @"Address and search");
    XCTAssertEqualObjects(addressField.accessibilityHint, @"Enter a website address or search terms, then tap Go.");
    XCTAssertEqual(addressField.keyboardType, UIKeyboardTypeWebSearch,
                   @"The address field must make spaces easy to enter for multi-word searches.");
    XCTAssertEqualObjects(addressField.leftView.accessibilityLabel, @"Home");
    XCTAssertEqualObjects(addressField.rightView.accessibilityLabel, @"Search engine");
    XCTAssertNotNil([self viewOfClass:UIProgressView.class inView:controller.view],
                    @"The browser must expose navigation progress.");

    WKWebView *webView = (WKWebView *)[self viewOfClass:WKWebView.class inView:controller.view];
    XCTAssertNotNil(webView, @"The browser must create a WebKit page.");
    XCTAssertNil(webView.URL, @"The smoke-test controller must not start a live network request.");

    UIStackView *toolbar = (UIStackView *)[self viewOfClass:UIStackView.class inView:controller.view];
    XCTAssertNotNil(toolbar, @"The primary navigation toolbar must exist.");
    XCTAssertEqual(toolbar.arrangedSubviews.count, 8,
                   @"The toolbar must contain back, forward, reload, bookmark, bookmarks, history, new tab, and tabs controls.");

    NSArray<NSString *> *expectedAccessibilityLabels = @[
        @"Back", @"Forward", @"Reload", @"Add bookmark",
        @"Show bookmarks", @"Show history", @"New tab", @"Show tabs"
    ];
    NSUInteger controlsToCheck = MIN(toolbar.arrangedSubviews.count, expectedAccessibilityLabels.count);
    for (NSUInteger index = 0; index < controlsToCheck; index++) {
        UIView *control = toolbar.arrangedSubviews[index];
        XCTAssertTrue([control isKindOfClass:UIButton.class],
                      @"Every primary toolbar item must be an interactive button.");
        XCTAssertGreaterThanOrEqual(CGRectGetWidth(control.bounds), 36.0);
        XCTAssertGreaterThanOrEqual(CGRectGetHeight(control.bounds), 40.0);
        XCTAssertEqualObjects(((UIButton *)control).accessibilityLabel, expectedAccessibilityLabels[index]);
    }
}

- (void)testProgressIndicatorStaysHiddenForIdleTabs {
    BrowserViewController *controller = [self newLaidOutBrowserController];
    UIProgressView *progressView = [controller valueForKey:@"progressView"];

    XCTAssertTrue(progressView.hidden, @"The progress bar must start hidden before the first navigation.");

    [controller openNewTab];
    XCTAssertTrue(progressView.hidden, @"An idle new tab must not display a loading indicator.");

    [controller switchToTabAtIndex:0];
    XCTAssertTrue(progressView.hidden, @"Switching to an idle tab must not leave a stale progress indicator visible.");
}

- (void)testWebContentProcessTerminationReloadsActiveTabAndDefersBackgroundTabs {
    BrowserViewController *controller = [self newLaidOutBrowserController];
    TWINRecoveryTestWebView *activeTab =
        [[TWINRecoveryTestWebView alloc] initWithFrame:CGRectZero configuration:[[WKWebViewConfiguration alloc] init]];
    activeTab.reportedURL = [NSURL URLWithString:@"https://active.example/"];

    TWINRecoveryTestWebView *backgroundTab =
        [[TWINRecoveryTestWebView alloc] initWithFrame:CGRectZero configuration:[[WKWebViewConfiguration alloc] init]];
    backgroundTab.reportedURL = [NSURL URLWithString:@"https://background.example/"];

    WKWebView *originalWebView = [controller valueForKey:@"webView"];
    [controller removeProgressObserverFromWebView:originalWebView];
    [originalWebView removeFromSuperview];
    [controller setValue:[NSMutableArray arrayWithObjects:activeTab, backgroundTab, nil] forKey:@"webViews"];
    [controller setValue:activeTab forKey:@"webView"];
    [controller setValue:@0 forKey:@"activeTabIndex"];
    [controller setValue:[NSMutableSet set] forKey:@"webViewsNeedingReload"];

    [controller webViewWebContentProcessDidTerminate:activeTab];
    XCTAssertEqual(activeTab.reloadCount, 1u,
                   @"The active page must reload immediately after WebKit terminates its content process.");

    [controller webViewWebContentProcessDidTerminate:backgroundTab];
    XCTAssertEqual(backgroundTab.reloadCount, 0u,
                   @"A background page must be deferred to avoid concurrent reloads on memory-constrained devices.");
    XCTAssertTrue([[controller valueForKey:@"webViewsNeedingReload"] containsObject:backgroundTab]);

    [controller switchToTabAtIndex:1];
    XCTAssertEqual(backgroundTab.reloadCount, 1u,
                   @"A deferred page must reload when the user returns to its tab.");
    XCTAssertEqual([[controller valueForKey:@"activeTabIndex"] unsignedIntegerValue], 1u);
}

- (void)testToolbarFitsTheCompactIPhone6PortraitViewport {
    BrowserViewController *controller = [self newLaidOutBrowserControllerWithSize:CGSizeMake(375, 667)];
    UIStackView *toolbar = (UIStackView *)[self viewOfClass:UIStackView.class inView:controller.view];

    XCTAssertNotNil(toolbar);
    XCTAssertEqual(toolbar.arrangedSubviews.count, 8);

    for (UIView *control in toolbar.arrangedSubviews) {
        CGRect frameInController = [toolbar convertRect:control.frame toView:controller.view];
        XCTAssertGreaterThanOrEqual(CGRectGetWidth(control.bounds), 36.0);
        XCTAssertGreaterThanOrEqual(CGRectGetHeight(control.bounds), 40.0);
        XCTAssertGreaterThanOrEqual(CGRectGetMinX(frameInController), -0.5);
        XCTAssertLessThanOrEqual(CGRectGetMaxX(frameInController), CGRectGetWidth(controller.view.bounds) + 0.5);
        XCTAssertTrue(CGRectIntersectsRect(frameInController, controller.view.bounds),
                      @"Every toolbar control must remain visible on a compact iPhone 6 screen.");
    }
}

- (void)testTabLifecycleKeepsActiveIndexValidAndEnforcesEightTabLimit {
    BrowserViewController *controller = [self newLaidOutBrowserController];

    for (NSUInteger index = 1; index < 8; index++) {
        [controller openNewTab];
    }

    NSMutableArray *tabs = [controller valueForKey:@"webViews"];
    XCTAssertEqual(tabs.count, 8, @"The browser must allow up to eight open tabs.");
    UIButton *newTabButton = [controller valueForKey:@"addTabButton"];
    XCTAssertFalse(newTabButton.enabled, @"The New Tab control must disable at the eight-tab limit.");

    XCTAssertEqual(tabs.count, 8, @"A disabled New Tab control must not open a ninth tab.");

    [controller switchToTabAtIndex:3];
    XCTAssertEqual([[controller valueForKey:@"activeTabIndex"] unsignedIntegerValue], 3u);

    [controller closeTabAtIndex:1];
    XCTAssertEqual(tabs.count, 7);
    XCTAssertEqual([[controller valueForKey:@"activeTabIndex"] unsignedIntegerValue], 2u,
                   @"Closing a tab before the active tab must preserve the selected tab.");

    [controller closeTabAtIndex:2];
    XCTAssertEqual(tabs.count, 6);
    XCTAssertEqual([[controller valueForKey:@"activeTabIndex"] unsignedIntegerValue], 2u,
                   @"Closing the active tab must select a valid neighboring tab.");

    [controller closeTabAtIndex:0];
    XCTAssertEqual(tabs.count, 5);
    XCTAssertEqual([[controller valueForKey:@"activeTabIndex"] unsignedIntegerValue], 1u);
    XCTAssertTrue(newTabButton.enabled, @"Closing a tab must re-enable New Tab.");
}

- (void)testBrowserWebViewEnablesInlineMediaAirPlayAndPictureInPicture {
    BrowserViewController *controller = [self newLaidOutBrowserController];
    WKWebView *webView = (WKWebView *)[self viewOfClass:WKWebView.class inView:controller.view];

    XCTAssertNotNil(webView);
    XCTAssertTrue(webView.configuration.allowsInlineMediaPlayback);
    XCTAssertTrue(webView.configuration.allowsAirPlayForMediaPlayback);
    XCTAssertTrue(webView.configuration.allowsPictureInPictureMediaPlayback);
    XCTAssertTrue(webView.allowsBackForwardNavigationGestures);

    NSArray<WKUserScript *> *scripts = webView.configuration.userContentController.userScripts;
    XCTAssertEqual(scripts.count, 2, @"Every tab must receive viewport and inline-video compatibility scripts.");
    BOOL foundViewportScript = NO;
    BOOL foundInlineVideoScript = NO;
    for (WKUserScript *script in scripts) {
        XCTAssertEqual(script.injectionTime, WKUserScriptInjectionTimeAtDocumentStart);
        if ([script.source containsString:@"twin-responsive-viewport-fallback"]) {
            foundViewportScript = YES;
            XCTAssertTrue(script.forMainFrameOnly, @"Viewport fallback must not interfere with embedded players.");
        }
        if ([script.source containsString:@"webkit-playsinline"]) {
            foundInlineVideoScript = YES;
            XCTAssertFalse(script.forMainFrameOnly, @"Inline playback hints must also reach embedded player frames.");
        }
    }
    XCTAssertTrue(foundViewportScript);
    XCTAssertTrue(foundInlineVideoScript);
}

@end

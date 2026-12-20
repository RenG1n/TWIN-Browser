#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import "../TWINBrowser/BrowserViewController.h"

@interface BrowserViewControllerTests : XCTestCase
@end

@implementation BrowserViewControllerTests

- (UIView *)viewOfClass:(Class)viewClass inView:(UIView *)rootView {
    if ([rootView isKindOfClass:viewClass]) return rootView;
    for (UIView *subview in rootView.subviews) {
        UIView *match = [self viewOfClass:viewClass inView:subview];
        if (match) return match;
    }
    return nil;
}

- (void)testBrowserBuildsCoreInterfaceAndEightPrimaryControls {
    BrowserViewController *controller = [[BrowserViewController alloc] init];
    [controller loadViewIfNeeded];

    XCTAssertNotNil([self viewOfClass:UITextField.class inView:controller.view],
                    @"The browser must expose an address and search field.");
    XCTAssertNotNil([self viewOfClass:UIProgressView.class inView:controller.view],
                    @"The browser must expose navigation progress.");
    XCTAssertNotNil([self viewOfClass:WKWebView.class inView:controller.view],
                    @"The browser must create a WebKit page.");

    UIStackView *toolbar = (UIStackView *)[self viewOfClass:UIStackView.class inView:controller.view];
    XCTAssertNotNil(toolbar, @"The primary navigation toolbar must exist.");
    XCTAssertEqual(toolbar.arrangedSubviews.count, 8,
                   @"The toolbar must contain back, forward, reload, bookmark, bookmarks, history, new tab, and tabs controls.");

    for (UIView *control in toolbar.arrangedSubviews) {
        XCTAssertTrue([control isKindOfClass:UIButton.class],
                      @"Every primary toolbar item must be an interactive button.");
        XCTAssertGreaterThanOrEqual(CGRectGetWidth(control.bounds), 36.0);
        XCTAssertGreaterThanOrEqual(CGRectGetHeight(control.bounds), 40.0);
        XCTAssertTrue(((UIButton *)control).accessibilityLabel.length > 0,
                      @"Every primary control must have an accessibility label.");
    }
}

- (void)testBrowserWebViewEnablesInlineMediaAndPictureInPicture {
    BrowserViewController *controller = [[BrowserViewController alloc] init];
    [controller loadViewIfNeeded];

    WKWebView *webView = (WKWebView *)[self viewOfClass:WKWebView.class inView:controller.view];
    XCTAssertNotNil(webView);
    XCTAssertTrue(webView.configuration.allowsInlineMediaPlayback);
    XCTAssertTrue(webView.configuration.allowsPictureInPictureMediaPlayback);
    XCTAssertTrue(webView.allowsBackForwardNavigationGestures);
}

@end

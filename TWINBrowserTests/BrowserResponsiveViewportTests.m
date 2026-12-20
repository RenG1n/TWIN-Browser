#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "../TWINBrowser/BrowserMediaCompatibility.h"

@interface BrowserResponsiveViewportTests : XCTestCase <WKNavigationDelegate>
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) XCTestExpectation *navigationExpectation;
@property (nonatomic, copy) NSString *expectedViewportContent;
@end

@implementation BrowserResponsiveViewportTests

- (void)assertViewportForHTML:(NSString *)HTML expectedContent:(NSString *)expectedContent {
    self.expectedViewportContent = expectedContent;
    self.navigationExpectation = [self expectationWithDescription:@"HTML page finishes loading"];

    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    WKUserScript *script = [[WKUserScript alloc] initWithSource:[BrowserMediaCompatibility responsiveViewportUserScript]
                                                  injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                               forMainFrameOnly:YES];
    [configuration.userContentController addUserScript:script];

    self.webView = [[WKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:configuration];
    self.webView.navigationDelegate = self;
    [self.webView loadHTMLString:HTML baseURL:nil];
    [self waitForExpectationsWithTimeout:10.0 handler:nil];
}

- (void)testAddsMobileViewportWhenPageDoesNotDefineOne {
    [self assertViewportForHTML:@"<!doctype html><html><head><title>Viewport test</title></head><body>Content</body></html>"
                 expectedContent:@"width=device-width, initial-scale=1"];
}

- (void)testPreservesExistingSiteViewportConfiguration {
    NSString *HTML = @"<!doctype html><html><head><meta name='viewport' content='width=980, initial-scale=0.5, maximum-scale=1'><title>Viewport test</title></head><body>Content</body></html>";
    [self assertViewportForHTML:HTML
                 expectedContent:@"width=980, initial-scale=0.5, maximum-scale=1"];
}

- (void)testPreservesViewportInsertedByPageScriptDuringParsing {
    NSString *HTML = @"<!doctype html><html><head><script>var viewport=document.createElement('meta');viewport.name='viewport';viewport.content='width=720, initial-scale=0.75';document.head.appendChild(viewport);</script></head><body>Content</body></html>";
    [self assertViewportForHTML:HTML
                 expectedContent:@"width=720, initial-scale=0.75"];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    NSString *check = @"(function(){var metas=document.querySelectorAll('meta[name=viewport]');var meta=metas.length?metas[0]:null;return {count:metas.length,content:meta?meta.getAttribute('content'):null};})()";
    [webView evaluateJavaScript:check completionHandler:^(id result, NSError *error) {
        XCTAssertNil(error);
        XCTAssertTrue([result isKindOfClass:NSDictionary.class]);
        NSDictionary *viewport = [result isKindOfClass:NSDictionary.class] ? result : @{};
        XCTAssertEqual([viewport[@"count"] unsignedIntegerValue], 1u);
        XCTAssertEqualObjects(viewport[@"content"], self.expectedViewportContent);
        [self.navigationExpectation fulfill];
    }];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    XCTFail(@"The local viewport compatibility test page failed to load: %@", error);
    [self.navigationExpectation fulfill];
}

@end

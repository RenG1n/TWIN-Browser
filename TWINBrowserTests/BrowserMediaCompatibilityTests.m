#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
#import "../TWINBrowser/BrowserMediaCompatibility.h"

@interface BrowserMediaCompatibilityTests : XCTestCase <WKNavigationDelegate>
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) XCTestExpectation *navigationExpectation;
@end

@implementation BrowserMediaCompatibilityTests

- (void)testCapabilityReportScriptHasRequiredFields {
    NSString *script = [BrowserMediaCompatibility capabilityReportScript];
    XCTAssertTrue([script containsString:@"MediaSource"]);
    XCTAssertTrue([script containsString:@"ManagedMediaSource"]);
    XCTAssertTrue([script containsString:@"application/vnd.apple.mpegurl"]);
    XCTAssertTrue([script containsString:@"video/mp4"]);
    XCTAssertTrue([script containsString:@"videoCount"]);
    XCTAssertTrue([script containsString:@"videoStates"]);
    XCTAssertTrue([script containsString:@"hasCurrentSource"]);
    XCTAssertFalse([script containsString:@"currentSrc:v.currentSrc"]);
}

- (void)testInlinePlaybackAttributesAreAppliedToExistingAndNestedDynamicVideos {
    self.navigationExpectation = [self expectationWithDescription:@"HTML page finishes loading"];
    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    WKUserScript *script = [[WKUserScript alloc] initWithSource:[BrowserMediaCompatibility inlinePlaybackUserScript]
                                                  injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                               forMainFrameOnly:NO];
    [configuration.userContentController addUserScript:script];

    self.webView = [[WKWebView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) configuration:configuration];
    self.webView.navigationDelegate = self;
    [self.webView loadHTMLString:@"<!doctype html><html><body><video id='initial'></video></body></html>" baseURL:nil];
    [self waitForExpectationsWithTimeout:10.0 handler:nil];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    NSString *initialCheck = @"(function(){var v=document.getElementById('initial');return !!v&&v.hasAttribute('playsinline')&&v.hasAttribute('webkit-playsinline')&&v.playsInline===true;})()";
    [webView evaluateJavaScript:initialCheck completionHandler:^(id initialResult, NSError *initialError) {
        XCTAssertNil(initialError);
        XCTAssertEqualObjects(initialResult, @YES);

        NSString *insertVideo = @"var wrapper=document.createElement('div');wrapper.id='dynamic-wrapper';var v=document.createElement('video');v.id='dynamic';wrapper.appendChild(v);document.body.appendChild(wrapper);'inserted';";
        [webView evaluateJavaScript:insertVideo completionHandler:^(id insertResult, NSError *insertError) {
            XCTAssertNil(insertError);
            dispatch_async(dispatch_get_main_queue(), ^{
                NSString *dynamicCheck = @"(function(){var v=document.getElementById('dynamic');return !!v&&v.hasAttribute('playsinline')&&v.hasAttribute('webkit-playsinline')&&v.playsInline===true;})()";
                [webView evaluateJavaScript:dynamicCheck completionHandler:^(id dynamicResult, NSError *dynamicError) {
                    XCTAssertNil(dynamicError);
                    XCTAssertEqualObjects(dynamicResult, @YES);

                    NSString *noAutoplayCheck = @"document.getElementById('dynamic').paused && !document.getElementById('dynamic').autoplay";
                    [webView evaluateJavaScript:noAutoplayCheck completionHandler:^(id playbackState, NSError *playbackError) {
                        XCTAssertNil(playbackError);
                        XCTAssertEqualObjects(playbackState, @YES);

                        [webView evaluateJavaScript:[BrowserMediaCompatibility capabilityReportScript] completionHandler:^(id reportResult, NSError *reportError) {
                            XCTAssertNil(reportError);
                            XCTAssertTrue([reportResult isKindOfClass:NSString.class]);
                            NSData *data = [(NSString *)reportResult dataUsingEncoding:NSUTF8StringEncoding];
                            NSDictionary *report = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                            XCTAssertTrue([report[@"mediaSource"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([report[@"managedMediaSource"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([report[@"nativeHLS"] isKindOfClass:NSString.class]);
                            XCTAssertTrue([report[@"mp4"] isKindOfClass:NSString.class]);
                            XCTAssertTrue([report[@"videoCount"] isKindOfClass:NSNumber.class]);
                            XCTAssertEqual([report[@"videoCount"] unsignedIntegerValue], 2);
                            XCTAssertTrue([report[@"videoStates"] isKindOfClass:NSArray.class]);
                            NSArray *videoStates = report[@"videoStates"];
                            XCTAssertEqual(videoStates.count, 2);
                            NSDictionary *firstPlayer = videoStates.firstObject;
                            XCTAssertTrue([firstPlayer[@"readyState"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"networkState"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"paused"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"hasCurrentSource"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"errorCode"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"ended"] isKindOfClass:NSNumber.class]);
                            XCTAssertTrue([firstPlayer[@"muted"] isKindOfClass:NSNumber.class]);
                            [self.navigationExpectation fulfill];
                        }];
                    }];
                }];
            });
        }];
    }];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    XCTFail(@"The local video compatibility test page failed to load: %@", error);
    [self.navigationExpectation fulfill];
}

@end

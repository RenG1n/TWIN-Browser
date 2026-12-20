#import <XCTest/XCTest.h>
#import "../TWINBrowser/BrowserNavigationPolicy.h"

@interface BrowserNavigationPolicyTests : XCTestCase
@end

@implementation BrowserNavigationPolicyTests

- (void)testHTTPAndHTTPSStayInsideTheBrowser {
    NSURL *httpURL = [NSURL URLWithString:@"http://example.com"];
    NSURL *httpsURL = [NSURL URLWithString:@"https://example.com"];

    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:httpURL], BrowserNavigationPolicyDispositionAllowInWebView);
    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:httpsURL], BrowserNavigationPolicyDispositionAllowInWebView);
}

- (void)testCommunicationLinksAreDelegatedToIOS {
    NSArray<NSString *> *URLs = @[
        @"tel:+15551234567",
        @"mailto:hello@example.com",
        @"sms:+15551234567",
        @"facetime:+15551234567"
    ];

    for (NSString *URLString in URLs) {
        NSURL *URL = [NSURL URLWithString:URLString];
        XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:URL],
                       BrowserNavigationPolicyDispositionOpenExternally,
                       @"Expected %@ to be handed to iOS", URLString);
    }
}

- (void)testExecutableAndLocalSchemesAreBlocked {
    NSArray<NSString *> *URLs = @[
        @"javascript:alert(1)",
        @"data:text/html,hello",
        @"file:///private/data",
        @"ftp://example.com/file",
        @"itms-apps://example.com/app"
    ];

    for (NSString *URLString in URLs) {
        NSURL *URL = [NSURL URLWithString:URLString];
        XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:URL],
                       BrowserNavigationPolicyDispositionCancel,
                       @"Expected %@ to be blocked", URLString);
    }
}

- (void)testNilAndUnknownURLsAreBlocked {
    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:nil], BrowserNavigationPolicyDispositionCancel);
    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:[NSURL URLWithString:@"//example.com/path"]], BrowserNavigationPolicyDispositionCancel);
    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:[NSURL URLWithString:@"customscheme://example.com"]],
                   BrowserNavigationPolicyDispositionCancel);
}


- (void)testEmbeddedCredentialsAndInvalidPortsAreBlockedForWebsiteLinks {
    NSArray<NSString *> *URLs = @[
        @"https://user:password@example.com/",
        @"http://example.com:0/",
        @"https://example.com:65536/",
        @"https:relative-hostless"
    ];

    for (NSString *URLString in URLs) {
        NSURL *URL = [NSURL URLWithString:URLString];
        XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:URL],
                       BrowserNavigationPolicyDispositionCancel,
                       @"Expected unsafe URL %@ to be blocked", URLString);
    }
}

- (void)testSchemeMatchingIsCaseInsensitive {
    NSURL *URL = [NSURL URLWithString:@"HTTPS://example.com"];
    XCTAssertEqual([BrowserNavigationPolicy dispositionForURL:URL], BrowserNavigationPolicyDispositionAllowInWebView);
}

@end

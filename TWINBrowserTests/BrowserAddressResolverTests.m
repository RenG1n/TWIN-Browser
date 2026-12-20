#import <XCTest/XCTest.h>
#import "../TWINBrowser/BrowserAddressResolver.h"

@interface BrowserAddressResolverTests : XCTestCase
@end

@implementation BrowserAddressResolverTests

- (void)testInvalidPortsAreRejected {
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"https://example.com:0" searchEngine:@"Google"]);
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"https://example.com:65536" searchEngine:@"Google"]);
}

- (void)testEmbeddedCredentialsAreRejected {
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"https://user:password@example.com" searchEngine:@"Google"]);
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"user:password@example.com" searchEngine:@"Google"]);
}

- (void)testAllSixSearchEnginesAreAvailable {
    XCTAssertEqualObjects([BrowserAddressResolver supportedSearchEngines],
                          (@[@"Google", @"Bing", @"DuckDuckGo", @"Brave", @"Ecosia", @"Yandex"]));
}

- (void)testHomeURLExistsForEverySupportedSearchEngine {
    NSDictionary<NSString *, NSString *> *expectedHosts = @{
        @"Google": @"www.google.com",
        @"Bing": @"www.bing.com",
        @"DuckDuckGo": @"duckduckgo.com",
        @"Brave": @"search.brave.com",
        @"Ecosia": @"www.ecosia.org",
        @"Yandex": @"yandex.com"
    };

    for (NSString *engine in [BrowserAddressResolver supportedSearchEngines]) {
        XCTAssertEqualObjects([BrowserAddressResolver homeURLForSearchEngine:engine].host, expectedHosts[engine]);
    }
}

- (void)testPlainTextUsesSelectedSearchEngine {
    NSDictionary<NSString *, NSString *> *expectedHosts = @{
        @"Google": @"www.google.com",
        @"Bing": @"www.bing.com",
        @"DuckDuckGo": @"duckduckgo.com",
        @"Brave": @"search.brave.com",
        @"Ecosia": @"www.ecosia.org",
        @"Yandex": @"yandex.com"
    };

    for (NSString *engine in [BrowserAddressResolver supportedSearchEngines]) {
        NSURL *URL = [BrowserAddressResolver URLForAddress:@"twin browser" searchEngine:engine];
        XCTAssertEqualObjects(URL.host, expectedHosts[engine]);
        NSURLComponents *components = [NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO];
        NSString *parameter = [engine isEqualToString:@"Yandex"] ? @"text" : @"q";
        NSPredicate *predicate = [NSPredicate predicateWithFormat:@"name == %@", parameter];
        NSURLQueryItem *queryItem = [components.queryItems filteredArrayUsingPredicate:predicate].firstObject;
        XCTAssertEqualObjects(queryItem.value, @"twin browser");
    }
}

- (void)testSearchQueryPreservesReservedCharacters {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"cats & dogs" searchEngine:@"Google"];
    NSURLComponents *components = [NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO];

    XCTAssertEqualObjects(components.queryItems.firstObject.value, @"cats & dogs");
}

- (void)testDomainWithoutSchemeUsesHTTPS {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"example.com/path" searchEngine:@"Google"];

    XCTAssertEqualObjects(URL.absoluteString, @"https://example.com/path");
}

- (void)testExplicitHTTPURLIsPreserved {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"http://example.com/page" searchEngine:@"Google"];

    XCTAssertEqualObjects(URL.absoluteString, @"http://example.com/page");
}

- (void)testAddressWhitespaceIsTrimmed {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"  https://example.com  " searchEngine:@"Google"];

    XCTAssertEqualObjects(URL.absoluteString, @"https://example.com");
}

- (void)testEmptyInputIsRejected {
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"   " searchEngine:@"Google"]);
}

- (void)testRelativeURLIsNotAcceptedAsAnAddress {
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"//example.com/path" searchEngine:@"Google"]);
}

- (void)testUnsupportedExplicitSchemesAreRejected {
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"ftp://example.com/file" searchEngine:@"Google"]);
    XCTAssertNil([BrowserAddressResolver URLForAddress:@"file:///private/example" searchEngine:@"Google"]);
}

- (void)testUnknownSearchEngineFallsBackToGoogle {
    NSURL *home = [BrowserAddressResolver homeURLForSearchEngine:@"NotARealEngine"];
    NSURL *search = [BrowserAddressResolver URLForAddress:@"twin" searchEngine:@"NotARealEngine"];
    XCTAssertEqualObjects(home.host, @"www.google.com");
    XCTAssertEqualObjects(search.host, @"www.google.com");
}

- (void)testScriptLikeTextIsSearchedRatherThanExecuted {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"javascript:alert(1)" searchEngine:@"Google"];
    XCTAssertEqualObjects(URL.scheme, @"https");
    XCTAssertEqualObjects(URL.host, @"www.google.com");
    XCTAssertEqualObjects([NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO].queryItems.firstObject.value,
                          @"javascript:alert(1)");
}

- (void)testHTTPSAndPathQueryArePreservedForExplicitAddress {
    NSURL *URL = [BrowserAddressResolver URLForAddress:@"https://example.com/watch?v=abc#player" searchEngine:@"Google"];
    XCTAssertEqualObjects(URL.absoluteString, @"https://example.com/watch?v=abc#player");
}

@end

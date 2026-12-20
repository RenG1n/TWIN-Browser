#import <XCTest/XCTest.h>
#import "../TWINBrowser/BrowserSiteCompatibility.h"

@interface BrowserSiteCompatibilityTests : XCTestCase
@end

@implementation BrowserSiteCompatibilityTests

- (void)testTwitchSubdomainsAreIdentifiedWithoutMatchingLookalikeDomains {
    NSURL *twitchURL = [NSURL URLWithString:@"https://clips.twitch.tv/example"];
    NSURL *lookalikeURL = [NSURL URLWithString:@"https://twitch.tv.example.org/"];

    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:twitchURL], BrowserSiteKindTwitch);
    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:lookalikeURL], BrowserSiteKindOther);
}

- (void)testTwitchClassificationIsCaseInsensitive {
    NSURL *URL = [NSURL URLWithString:@"https://WWW.TWITCH.TV/examplechannel"];

    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:URL], BrowserSiteKindTwitch);
}

- (void)testYouTubeWWWHostUsesMobileSiteOnLegacyWebKit {
    NSURL *URL = [NSURL URLWithString:@"https://www.youtube.com/watch?v=abc123"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:12];

    XCTAssertEqualObjects(compatibleURL.absoluteString, @"https://m.youtube.com/watch?v=abc123");
}

- (void)testYouTubeApexHostUsesMobileSiteOnLegacyWebKit {
    NSURL *URL = [NSURL URLWithString:@"http://youtube.com/results?search_query=music"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:12];

    XCTAssertEqualObjects(compatibleURL.absoluteString, @"http://m.youtube.com/results?search_query=music");
}

- (void)testYouTubeHostIsNotRewrittenOnModernWebKit {
    NSURL *URL = [NSURL URLWithString:@"https://www.youtube.com/watch?v=abc123"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:13];

    XCTAssertEqualObjects(compatibleURL, URL);
}

- (void)testTwitchIsIdentifiedButNotRewrittenWithoutVerifiedLegacyRoute {
    NSURL *URL = [NSURL URLWithString:@"https://www.twitch.tv/examplechannel"];
    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:URL], BrowserSiteKindTwitch);
    XCTAssertEqualObjects([BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:12], URL);
}

- (void)testYouTubeSubdomainsAreIdentifiedWithoutMatchingLookalikeDomains {
    NSURL *youtubeURL = [NSURL URLWithString:@"https://music.youtube.com/"];
    NSURL *lookalikeURL = [NSURL URLWithString:@"https://youtube.com.example.org/"];

    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:youtubeURL], BrowserSiteKindYouTube);
    XCTAssertEqual([BrowserSiteCompatibility siteKindForURL:lookalikeURL], BrowserSiteKindOther);
}

- (void)testNonHTTPURLIsNotRewritten {
    NSURL *URL = [NSURL URLWithString:@"file:///private/example"];
    XCTAssertEqualObjects([BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:12], URL);
}

- (void)testLegacyYouTubeAdaptationAppliesToMainFrameNavigation {
    NSURL *URL = [NSURL URLWithString:@"https://www.youtube.com/watch?v=abc123"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForNavigationURL:URL
                                                                 systemMajorVersion:12
                                                                        isMainFrame:YES];

    XCTAssertEqualObjects(compatibleURL.absoluteString, @"https://m.youtube.com/watch?v=abc123");
}

- (void)testLegacyYouTubeAdaptationDoesNotRewriteEmbeddedFrames {
    NSURL *URL = [NSURL URLWithString:@"https://www.youtube.com/embed/abc123?autoplay=0"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForNavigationURL:URL
                                                                 systemMajorVersion:12
                                                                        isMainFrame:NO];

    XCTAssertEqualObjects(compatibleURL, URL);
}

- (void)testEmbeddedTwitchPlayerURLIsNeverRewritten {
    NSURL *URL = [NSURL URLWithString:@"https://player.twitch.tv/?channel=example"];
    NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForNavigationURL:URL
                                                                 systemMajorVersion:12
                                                                        isMainFrame:NO];

    XCTAssertEqualObjects(compatibleURL, URL);
}

@end

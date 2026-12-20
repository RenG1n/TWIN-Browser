#include <stdlib.h>
#include <math.h>
#import <Foundation/Foundation.h>
#import "TBAddressParser.h"
#import "TBSiteDetector.h"
#import "TBBookmarkStore.h"
#import "TBHistoryStore.h"
#import "TBWebsitePreferencesStore.h"
#import "TBBrowserTabStore.h"
#import "TBCompatibilitySignalAnalyzer.h"
#import "TBFileDownloadManager.h"

static void Check(BOOL condition, NSString *name) {
    if (!condition) {
        NSLog(@"FAIL: %@", name);
        exit(1);
    }
    NSLog(@"PASS: %@", name);
}

static NSURL *Parse(TBAddressParser *parser, NSString *input, NSString *engine, TBAddressInputKind *kind) {
    return [parser URLForInput:input searchEngine:engine kind:kind];
}

int main(void) {
    @autoreleasepool {
        TBAddressParser *parser = [[TBAddressParser alloc] init];
        TBAddressInputKind kind = TBAddressInputKindInvalid;

        Check([parser isSupportedWebNavigationURL:[NSURL URLWithString:@"https://example.com"]] &&
              [parser isSupportedWebNavigationURL:[NSURL URLWithString:@"http://localhost:8080"]],
              @"HTTP and HTTPS navigation are allowed");
        NSArray<NSString *> *blockedNavigationURLs = @[
            @"javascript:alert(1)", @"file:///etc/passwd", @"ftp://example.com",
            @"mailto:test@example.com", @"customapp://open"
        ];
        for (NSString *value in blockedNavigationURLs) {
            Check(![parser isSupportedWebNavigationURL:[NSURL URLWithString:value]],
                  [NSString stringWithFormat:@"non-web navigation is blocked: %@", value]);
        }
        Check(![parser isSupportedWebNavigationURL:[NSURL URLWithString:@"https:example.com"]],
              @"HTTPS URL without a host is rejected");

        NSArray<NSString *> *credentialNavigationURLs = @[
            @"https://user@example.com",
            @"https://user:password@example.com",
            @"http://:password@example.com"
        ];
        for (NSString *value in credentialNavigationURLs) {
            Check(![parser isSupportedWebNavigationURL:[NSURL URLWithString:value]],
                  [NSString stringWithFormat:@"credential-bearing website navigation is blocked: %@", value]);
        }

        Check([parser isSafeToShareURL:[NSURL URLWithString:@"https://example.com/article?category=browser#section"]],
              @"ordinary query parameters and page fragments remain shareable");
        NSArray<NSString *> *unsafeShareURLs = @[
            @"https://example.com/callback?access_token=secret",
            @"https://example.com/callback?code=one-time-secret",
            @"https://example.com/#refresh_token=secret",
            @"https://example.com/#/callback?state=one-time-secret",
            @"https://user:password@example.com"
        ];
        for (NSString *value in unsafeShareURLs) {
            Check(![parser isSafeToShareURL:[NSURL URLWithString:value]],
                  [NSString stringWithFormat:@"sensitive URL is blocked from sharing: %@", value]);
        }
        Check(![parser isSafeToShareURL:[NSURL URLWithString:@"ftp://example.com/file"]],
              @"non-web URLs are not shareable");
        NSArray<NSString *> *encodedSecretURLs = @[
            @"https://example.com/callback?%61ccess_token=secret",
            @"https://example.com/callback?ACCESS_TOKEN=secret",
            @"https://example.com/#/callback?%72efresh_token=secret",
            @"https://example.com/#access_token=secret",
            @"https://example.com/#/callback?access_token=secret?display=compact"
        ];
        for (NSString *value in encodedSecretURLs) {
            Check(![parser isSafeToShareURL:[NSURL URLWithString:value]],
                  [NSString stringWithFormat:@"encoded or case-varied secret URL is blocked: %@", value]);
        }

        NSURL *url = Parse(parser, @"example.com", @"Google", &kind);
        Check(url && [url.scheme isEqualToString:@"https"] && [url.host isEqualToString:@"example.com"] && kind == TBAddressInputKindURL,
              @"bare domain defaults to HTTPS");

        url = Parse(parser, @"http://example.com/path", @"Google", &kind);
        Check(url && [url.scheme isEqualToString:@"http"] && [url.path isEqualToString:@"/path"] && kind == TBAddressInputKindURL,
              @"explicit HTTP URL is preserved");

        url = Parse(parser, @"localhost:8080", @"Google", &kind);
        Check(url && [url.host isEqualToString:@"localhost"] && url.port.integerValue == 8080 && kind == TBAddressInputKindURL,
              @"localhost with port");

        url = Parse(parser, @"localhost:8080/health", @"Google", &kind);
        Check(url && [url.host isEqualToString:@"localhost"] && url.port.integerValue == 8080 &&
              [url.path isEqualToString:@"/health"], @"host, port, and path");

        url = Parse(parser, @"example.com:8080?mode=compact", @"Google", &kind);
        NSURLComponents *portQuery = url ? [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO] : nil;
        Check(url && [url.host isEqualToString:@"example.com"] && url.port.integerValue == 8080 &&
              [portQuery.queryItems.firstObject.value isEqualToString:@"compact"], @"host, port, and query");

        url = Parse(parser, @"192.168.1.10:3000", @"Google", &kind);
        Check(url && [url.host isEqualToString:@"192.168.1.10"] && url.port.integerValue == 3000,
              @"IPv4 address with port");

        url = Parse(parser, @"example.com:65536", @"Google", &kind);
        Check(url == nil && kind == TBAddressInputKindInvalid, @"out-of-range port is rejected");

        NSArray<NSString *> *credentialURLs = @[
            @"https://user@example.com",
            @"https://user:password@example.com",
            @"http://:password@example.com"
        ];
        for (NSString *input in credentialURLs) {
            kind = TBAddressInputKindInvalid;
            url = Parse(parser, input, @"Google", &kind);
            Check(url == nil && kind == TBAddressInputKindInvalid,
                  [NSString stringWithFormat:@"embedded URL credentials are rejected: %@", input]);
        }

        url = Parse(parser, @"find old browser support", @"Google", &kind);
        NSURLComponents *googleSearch = url ? [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO] : nil;
        Check(url && [url.host isEqualToString:@"www.google.com"] && [googleSearch.queryItems.firstObject.name isEqualToString:@"q"] &&
              [googleSearch.queryItems.firstObject.value isEqualToString:@"find old browser support"] && kind == TBAddressInputKindSearch,
              @"Google search preserves query text");

        url = Parse(parser, @"тест совместимости", @"Yandex", &kind);
        NSURLComponents *yandexSearch = url ? [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO] : nil;
        Check(url && [url.host isEqualToString:@"yandex.com"] && [yandexSearch.queryItems.firstObject.name isEqualToString:@"text"] &&
              [yandexSearch.queryItems.firstObject.value isEqualToString:@"тест совместимости"] && kind == TBAddressInputKindSearch,
              @"Yandex search supports Unicode text");

        url = Parse(parser, @"site:example.com compatibility", @"Google", &kind);
        NSURLComponents *operatorSearch = url ? [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO] : nil;
        Check(url && [url.host isEqualToString:@"www.google.com"] &&
              [operatorSearch.queryItems.firstObject.value isEqualToString:@"site:example.com compatibility"] &&
              kind == TBAddressInputKindSearch, @"search operators containing a colon remain searchable");

        NSArray<NSString *> *blocked = @[@"javascript:alert(1)", @"javascript:123", @"file:///etc/passwd",
                                         @"ftp://example.com", @"data:text/html,test", @"mailto:test@example.com"];
        for (NSString *input in blocked) {
            kind = TBAddressInputKindInvalid;
            url = Parse(parser, input, @"Google", &kind);
            Check(url == nil && kind == TBAddressInputKindInvalid,
                  [NSString stringWithFormat:@"blocked URI scheme: %@", input]);
        }

        url = Parse(parser, @"", @"Google", &kind);
        Check(url == nil && kind == TBAddressInputKindInvalid, @"empty input is rejected");

        NSString *controlInput = [@"example." stringByAppendingFormat:@"%C%@", (unichar)0x0001, @"com"];
        url = Parse(parser, controlInput, @"Google", &kind);
        Check(url == nil && kind == TBAddressInputKindInvalid, @"control characters are rejected");

        TBSiteDetector *detector = [[TBSiteDetector alloc] init];
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://www.google.co.uk/search?q=test"]] == TBSiteKindGoogle,
              @"Google country domain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://mail.google.com"]] == TBSiteKindGoogle,
              @"Google subdomain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://yandex.kz"]] == TBSiteKindYandex,
              @"Yandex regional domain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://music.youtube.com"]] == TBSiteKindYouTube,
              @"YouTube subdomain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://www.youtube-nocookie.com/embed/example"]] == TBSiteKindYouTube,
              @"YouTube privacy-enhanced domain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://player.twitch.tv"]] == TBSiteKindTwitch,
              @"Twitch player subdomain is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://google.com.attacker.invalid"]] == TBSiteKindUnknown,
              @"lookalike suffix domain is not misclassified");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://notgoogle.com"]] == TBSiteKindUnknown,
              @"unrelated lookalike domain is not misclassified");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://www.google.com./search?q=test"]] == TBSiteKindGoogle,
              @"Google absolute DNS name with one terminal dot is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://mail.yandex.ru./"]] == TBSiteKindYandex,
              @"Yandex absolute DNS name with one terminal dot is detected");
        Check([detector siteKindForURL:[NSURL URLWithString:@"https://google.com.."]] == TBSiteKindUnknown,
              @"malformed multiple terminal dots are not normalized into a trusted domain");
        Check([detector siteKindForURL:nil] == TBSiteKindUnknown,
              @"missing URL safely resolves to the unknown site profile");


        NSString *suiteName = [NSString stringWithFormat:@"TWINBrowserBookmarkTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *bookmarkDefaults = [[NSUserDefaults alloc] initWithSuiteName:suiteName];
        TBBookmarkStore *bookmarkStore = [[TBBookmarkStore alloc] initWithUserDefaults:bookmarkDefaults];
        NSURL *firstBookmarkURL = [NSURL URLWithString:@"https://example.com/first"];
        NSURL *secondBookmarkURL = [NSURL URLWithString:@"https://example.org/second"];
        Check([bookmarkStore addBookmarkWithTitle:@"  Example home  " URL:firstBookmarkURL],
              @"valid HTTP/HTTPS bookmark is saved");
        Check(![bookmarkStore addBookmarkWithTitle:@"Duplicate" URL:firstBookmarkURL],
              @"duplicate bookmark URL is rejected");
        Check([bookmarkStore allBookmarks].count == 1 &&
              [bookmarkStore allBookmarks].firstObject[@"title"] &&
              [[bookmarkStore allBookmarks].firstObject[@"title"] isEqualToString:@"Example home"],
              @"bookmark title is trimmed and persisted");
        Check(![bookmarkStore addBookmarkWithTitle:@"Unsafe" URL:[NSURL URLWithString:@"javascript:alert(1)"]] &&
              ![bookmarkStore addBookmarkWithTitle:@"Credential URL" URL:[NSURL URLWithString:@"https://user:pass@example.com"]],
              @"unsafe schemes and credential-bearing bookmark URLs are rejected");
        Check(![bookmarkStore addBookmarkWithTitle:@"OAuth fragment" URL:[NSURL URLWithString:@"https://example.com/#/callback?refresh_token=secret?view=compact"]] &&
              ![bookmarkStore addBookmarkWithTitle:@"Encoded fragment" URL:[NSURL URLWithString:@"https://example.com/#/callback?%61ccess_token=secret"]],
              @"bookmark storage rejects secrets inside hash-router fragments, including encoded names");
        Check([bookmarkStore addBookmarkWithTitle:@"" URL:secondBookmarkURL] &&
              [[bookmarkStore allBookmarks].firstObject[@"title"] isEqualToString:@"example.org"],
              @"empty bookmark title falls back to the host");
        Check(![bookmarkStore removeBookmarkAtIndex:99] && [bookmarkStore removeBookmarkAtIndex:0] &&
              [bookmarkStore allBookmarks].count == 1,
              @"bookmark removal validates the index and updates storage");
        for (NSUInteger index = 0; index < 29; index++) {
            NSURL *limitedURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://bookmark-%lu.example", (unsigned long)index]];
            Check([bookmarkStore addBookmarkWithTitle:@"Bookmark" URL:limitedURL],
                  [NSString stringWithFormat:@"bookmark count accepts item %lu", (unsigned long)index + 2]);
        }
        Check([bookmarkStore allBookmarks].count == 30 &&
              ![bookmarkStore addBookmarkWithTitle:@"Too many" URL:[NSURL URLWithString:@"https://extra.example"]],
              @"bookmark storage enforces its 30-item limit");
        [bookmarkDefaults removePersistentDomainForName:suiteName];


        NSString *historySuite = [NSString stringWithFormat:@"TWINBrowserHistoryTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *historyDefaults = [[NSUserDefaults alloc] initWithSuiteName:historySuite];
        TBHistoryStore *historyStore = [[TBHistoryStore alloc] initWithUserDefaults:historyDefaults];
        NSURL *historyURL1 = [NSURL URLWithString:@"https://example.com/one"];
        NSURL *historyURL2 = [NSURL URLWithString:@"https://example.org/two"];
        Check([historyStore recordTitle:@"Example one" URL:historyURL1], @"valid page is recorded in history");
        Check([historyStore recordTitle:@"Example two" URL:historyURL2] &&
              [[historyStore allHistory].firstObject[@"url"] isEqualToString:historyURL2.absoluteString],
              @"newest history entry appears first");
        Check([historyStore recordTitle:@"Updated title" URL:historyURL1] &&
              [historyStore allHistory].count == 2 &&
              [[historyStore allHistory].firstObject[@"title"] isEqualToString:@"Updated title"],
              @"revisits move to top and do not duplicate URLs");
        Check(![historyStore recordTitle:@"Unsafe" URL:[NSURL URLWithString:@"javascript:alert(1)"]] &&
              ![historyStore recordTitle:@"Credentials" URL:[NSURL URLWithString:@"https://user:pass@example.com"]],
              @"history rejects unsafe schemes and credential-bearing URLs");
        Check(![historyStore recordTitle:@"OAuth callback" URL:[NSURL URLWithString:@"https://example.com/callback?code=one-time-secret"]] &&
              ![historyStore recordTitle:@"Session URL" URL:[NSURL URLWithString:@"https://example.com/?access_token=secret"]],
              @"history does not persist common authentication or one-time secret query parameters");
        Check(![historyStore recordTitle:@"OAuth fragment" URL:[NSURL URLWithString:@"https://example.com/#/callback?refresh_token=secret?view=compact"]] &&
              ![historyStore recordTitle:@"Encoded fragment" URL:[NSURL URLWithString:@"https://example.com/#/callback?%61ccess_token=secret"]],
              @"history rejects secrets inside hash-router fragments, including encoded names");
        for (NSUInteger index = 0; index < 105; index++) {
            NSURL *historyURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://history-%lu.example", (unsigned long)index]];
            Check([historyStore recordTitle:@"History item" URL:historyURL], @"valid history entry is accepted");
        }
        Check([historyStore allHistory].count == 100, @"history is limited to 100 entries");
        [historyStore clearHistory];
        Check([historyStore allHistory].count == 0, @"history clear removes only history entries");
        [historyDefaults removePersistentDomainForName:historySuite];

        NSString *websitePreferencesSuite = [NSString stringWithFormat:@"TWINBrowserWebsitePreferencesTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *websitePreferencesDefaults = [[NSUserDefaults alloc] initWithSuiteName:websitePreferencesSuite];
        TBWebsitePreferencesStore *websitePreferencesStore = [[TBWebsitePreferencesStore alloc] initWithUserDefaults:websitePreferencesDefaults];
        Check(![websitePreferencesStore isDesktopSiteEnabledForHost:@"google.com"],
              @"desktop mode is disabled by default");
        Check([websitePreferencesStore setDesktopSiteEnabled:YES forHost:@"WWW.Google.COM."] &&
              [websitePreferencesStore isDesktopSiteEnabledForHost:@"www.google.com"],
              @"desktop preference normalizes case and one terminal DNS dot");
        Check(![websitePreferencesStore isDesktopSiteEnabledForHost:@"google.com"] &&
              ![websitePreferencesStore isDesktopSiteEnabledForHost:@"mail.google.com"],
              @"desktop preference is scoped to the exact hostname");
        Check([websitePreferencesStore setDesktopSiteEnabled:NO forHost:@"www.google.com."] &&
              ![websitePreferencesStore isDesktopSiteEnabledForHost:@"www.google.com"],
              @"mobile preference removes the host-specific desktop override");
        Check(![websitePreferencesStore setDesktopSiteEnabled:YES forHost:@"-bad.example"] &&
              ![websitePreferencesStore setDesktopSiteEnabled:YES forHost:@"bad..example"] &&
              ![websitePreferencesStore setDesktopSiteEnabled:YES forHost:@"bad host.example"],
              @"invalid hostnames are rejected");
        BOOL allWebsitePreferencesSaved = YES;
        for (NSUInteger index = 0; index < 100; index++) {
            NSString *host = [NSString stringWithFormat:@"host-%lu.example", (unsigned long)index];
            allWebsitePreferencesSaved = allWebsitePreferencesSaved &&
                [websitePreferencesStore setDesktopSiteEnabled:YES forHost:host];
        }
        Check(allWebsitePreferencesSaved &&
              ![websitePreferencesStore setDesktopSiteEnabled:YES forHost:@"overflow.example"],
              @"desktop preferences enforce a 100-host storage limit");
        Check([websitePreferencesStore textScalePercentageForHost:@"google.com"] == 100,
              @"text size defaults to 100 percent");
        Check([websitePreferencesStore setTextScalePercentage:115 forHost:@"WWW.Google.COM."] &&
              [websitePreferencesStore textScalePercentageForHost:@"www.google.com"] == 115,
              @"text size is persisted by normalized hostname");
        Check([websitePreferencesStore textScalePercentageForHost:@"mail.google.com"] == 100,
              @"text size preference does not leak to sibling hostnames");
        Check(![websitePreferencesStore setTextScalePercentage:110 forHost:@"google.com"] &&
              ![websitePreferencesStore setTextScalePercentage:200 forHost:@"google.com"],
              @"unsupported text sizes are rejected");
        Check([websitePreferencesStore setTextScalePercentage:100 forHost:@"www.google.com"] &&
              [websitePreferencesStore textScalePercentageForHost:@"www.google.com"] == 100,
              @"setting text size to default removes the saved override");
        [websitePreferencesDefaults removePersistentDomainForName:websitePreferencesSuite];

        NSString *textScaleSuite = [NSString stringWithFormat:@"TWINBrowserTextScaleLimitTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *textScaleDefaults = [[NSUserDefaults alloc] initWithSuiteName:textScaleSuite];
        TBWebsitePreferencesStore *textScaleStore = [[TBWebsitePreferencesStore alloc] initWithUserDefaults:textScaleDefaults];
        BOOL allTextScalesSaved = YES;
        for (NSUInteger index = 0; index < 100; index++) {
            NSString *host = [NSString stringWithFormat:@"text-%lu.example", (unsigned long)index];
            allTextScalesSaved = allTextScalesSaved && [textScaleStore setTextScalePercentage:115 forHost:host];
        }
        Check(allTextScalesSaved &&
              ![textScaleStore setTextScalePercentage:115 forHost:@"text-overflow.example"],
              @"per-site text size settings enforce a 100-host limit");
        [textScaleDefaults removePersistentDomainForName:textScaleSuite];


        NSString *tabSuite = [NSString stringWithFormat:@"TWINBrowserTabStoreTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *tabDefaults = [[NSUserDefaults alloc] initWithSuiteName:tabSuite];
        TBBrowserTabStore *tabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:tabDefaults allowsSensitiveURLs:NO];
        NSArray<NSDictionary<NSString *, NSString *> *> *initialTabs = [tabStore allTabs];
        Check(initialTabs.count == 1 && [initialTabs.firstObject[@"title"] isEqualToString:@"New Tab"],
              @"tab store starts with one blank tab");
        NSString *firstTabID = tabStore.activeTabIdentifier;
        Check([tabStore setActiveTabScrollOffsetY:123.5] &&
              fabs([tabStore scrollOffsetYForIdentifier:firstTabID] - 123.5) < 0.01,
              @"active tab scroll position is saved and returned");
        Check(![tabStore setActiveTabScrollOffsetY:NAN],
              @"non-finite scroll offsets are rejected");
        Check([tabStore updateActiveTabWithTitle:@"Example" URL:[NSURL URLWithString:@"https://example.com"]],
              @"active tab metadata can be updated");
        Check([tabStore createTab] != nil && [tabStore allTabs].count == 2,
              @"new tab is created and becomes active");
        NSString *secondTabID = tabStore.activeTabIdentifier;
        Check(![tabStore canGoBack] && ![tabStore canGoForward],
              @"new tab has an independent empty navigation history");
        Check(![secondTabID isEqualToString:firstTabID] &&
              [tabStore selectTabWithIdentifier:firstTabID] &&
              [tabStore.activeTabIdentifier isEqualToString:firstTabID],
              @"tabs can be switched by stable identifier");
        Check([tabStore updateActiveTabWithTitle:@"Protected" URL:[NSURL URLWithString:@"https://example.com/callback?access_token=not-for-storage"]],
              @"protected page metadata update completes without persisting its URL");
        NSDictionary *protectedTab = [tabStore allTabs].firstObject;
        Check([protectedTab[@"url"] length] == 0 &&
              [protectedTab[@"title"] isEqualToString:@"Protected page"],
              @"sensitive URL values are excluded from persistent tab storage");
        NSArray<NSString *> *historyURLs = @[
            @"https://history-a.example/",
            @"https://history-b.example/",
            @"https://history-c.example/"
        ];
        BOOL allHistoryRecorded = YES;
        for (NSString *historyURLString in historyURLs) {
            allHistoryRecorded = allHistoryRecorded &&
                [tabStore recordNavigationURL:[NSURL URLWithString:historyURLString]];
        }
        Check(allHistoryRecorded && [tabStore canGoBack] && ![tabStore canGoForward],
              @"per-tab navigation history records sequential web pages");
        NSURL *peekBackURL = [tabStore peekBackURL];
        Check([peekBackURL.host isEqualToString:@"history-b.example"] &&
              ![tabStore canGoForward],
              @"peeking at Back leaves the tab history cursor unchanged");
        NSURL *backURL = [tabStore goBackURL];
        Check([backURL.host isEqualToString:@"history-b.example"] &&
              [tabStore canGoForward],
              @"per-tab Back moves to the previous entry and enables Forward");
        NSURL *peekForwardURL = [tabStore peekForwardURL];
        Check([peekForwardURL.host isEqualToString:@"history-c.example"] &&
              [tabStore canGoForward],
              @"peeking at Forward leaves the tab history cursor unchanged");
        NSURL *forwardURL = [tabStore goForwardURL];
        Check([forwardURL.host isEqualToString:@"history-c.example"] &&
              ![tabStore canGoForward],
              @"per-tab Forward returns to the next entry");
        backURL = [tabStore goBackURL];
        Check([backURL.host isEqualToString:@"history-b.example"] &&
              [tabStore recordNavigationURL:[NSURL URLWithString:@"https://history-d.example/"]] &&
              ![tabStore canGoForward],
              @"a new navigation after Back discards the old Forward branch");
        Check([[tabStore goBackURL].host isEqualToString:@"history-b.example"] &&
              [[tabStore goForwardURL].host isEqualToString:@"history-d.example"],
              @"branched tab history remains navigable in both directions");
        NSURL *protectedHistoryURL = [NSURL URLWithString:@"https://example.com/callback?access_token=secret"];
        Check([tabStore recordNavigationURL:protectedHistoryURL],
              @"protected navigation is represented without persisting its URL");
        NSString *storedHistoryJSON = [tabStore allTabs].firstObject[@"history"];
        Check(![storedHistoryJSON containsString:@"access_token"] &&
              [storedHistoryJSON containsString:@"__TWIN_UNRESTORABLE_ENTRY__"],
              @"normal tab history stores only a non-sensitive marker for protected URLs");
        NSURL *backFromProtectedPage = [tabStore goBackURL];
        Check([backFromProtectedPage.host isEqualToString:@"history-d.example"] &&
              ![tabStore canGoForward] && [tabStore goForwardURL] == nil,
              @"Back skips protected pages safely and Forward cannot restore their secret URL");
        for (NSUInteger index = 0; index < 3; index++) {
            Check([tabStore createTab] != nil, @"tab can be created before the configured limit");
        }
        Check([tabStore allTabs].count == TBBrowserTabStore.maximumTabCount &&
              [tabStore createTab] == nil,
              @"tab store enforces a five-tab limit");
        NSString *persistedActiveID = tabStore.activeTabIdentifier;
        TBBrowserTabStore *reopenedTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:tabDefaults allowsSensitiveURLs:NO];
        Check(fabs([reopenedTabStore scrollOffsetYForIdentifier:firstTabID] - 123.5) < 0.01,
              @"normal tab scroll position survives store recreation");
        Check([reopenedTabStore selectTabWithIdentifier:firstTabID] &&
              [reopenedTabStore canGoBack],
              @"normal per-tab navigation history survives store recreation");
        Check([reopenedTabStore allTabs].count == 5 &&
              [reopenedTabStore.activeTabIdentifier isEqualToString:firstTabID],
              @"normal tab descriptors and active selection survive store recreation");
        Check([reopenedTabStore closeTabWithIdentifier:persistedActiveID] &&
              [reopenedTabStore allTabs].count == 4 &&
              ![reopenedTabStore.activeTabIdentifier isEqualToString:persistedActiveID],
              @"closing the active tab selects a remaining tab");
        NSArray<NSDictionary<NSString *, NSString *> *> *remainingTabs = [reopenedTabStore allTabs];
        for (NSDictionary<NSString *, NSString *> *tab in remainingTabs) {
            Check([reopenedTabStore closeTabWithIdentifier:tab[@"id"]],
                  @"tab can be closed by identifier");
        }
        Check([reopenedTabStore allTabs].count == 1 &&
              [[reopenedTabStore allTabs].firstObject[@"url"] length] == 0,
              @"closing the final tab creates one clean blank tab");


        NSString *spaSuite = [NSString stringWithFormat:@"TWINBrowserSPARouteTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *spaDefaults = [[NSUserDefaults alloc] initWithSuiteName:spaSuite];
        TBBrowserTabStore *spaStore = [[TBBrowserTabStore alloc] initWithUserDefaults:spaDefaults allowsSensitiveURLs:NO];
        Check([spaStore recordNavigationURL:[NSURL URLWithString:@"https://spa.example/home"]] &&
              [spaStore recordNavigationURL:[NSURL URLWithString:@"https://spa.example/feed"]] &&
              [spaStore recordNavigationURL:[NSURL URLWithString:@"https://spa.example/watch/first"]],
              @"single-page app URL routes are added to tab history");
        Check([spaStore replaceCurrentNavigationURL:[NSURL URLWithString:@"https://spa.example/watch/second"]],
              @"replaceState updates the current URL-history entry");
        NSString *spaHistoryJSON = [spaStore allTabs].firstObject[@"history"];
        NSData *spaHistoryData = [spaHistoryJSON dataUsingEncoding:NSUTF8StringEncoding];
        NSArray *spaHistory = spaHistoryData
            ? [NSJSONSerialization JSONObjectWithData:spaHistoryData options:0 error:nil]
            : nil;
        Check([spaHistory isKindOfClass:[NSArray class]] &&
              [spaHistory containsObject:@"https://spa.example/watch/second"] &&
              ![spaHistory containsObject:@"https://spa.example/watch/first"],
              @"replaced SPA route is saved without retaining the superseded URL");
        Check([[spaStore goBackURL].absoluteString isEqualToString:@"https://spa.example/feed"] &&
              [spaStore moveHistoryIndexToURL:[NSURL URLWithString:@"https://spa.example/home"]] &&
              [spaStore moveHistoryIndexToURL:[NSURL URLWithString:@"https://spa.example/feed"]] &&
              [spaStore moveHistoryIndexToURL:[NSURL URLWithString:@"https://spa.example/watch/second"]],
              @"SPA popstate traversal can move both backward and forward across known routes");
        NSURL *protectedSPARoute = [NSURL URLWithString:@"https://spa.example/callback?access_token=secret"];
        Check([spaStore replaceCurrentNavigationURL:protectedSPARoute] &&
              ![[spaStore allTabs].firstObject[@"history"] containsString:@"access_token"] &&
              [[spaStore allTabs].firstObject[@"history"] containsString:@"__TWIN_UNRESTORABLE_ENTRY__"],
              @"replaceState never persists a sensitive SPA route in a normal tab");
        TBBrowserTabStore *privateSPARouteStore = [[TBBrowserTabStore alloc] initWithUserDefaults:nil allowsSensitiveURLs:YES];
        Check([privateSPARouteStore recordNavigationURL:[NSURL URLWithString:@"https://spa.example/home"]] &&
              [privateSPARouteStore recordNavigationURL:protectedSPARoute] &&
              [privateSPARouteStore moveHistoryIndexToURL:[NSURL URLWithString:@"https://spa.example/home"]] &&
              [privateSPARouteStore moveHistoryIndexToURL:protectedSPARoute] &&
              [[privateSPARouteStore allTabs].firstObject[@"history"] containsString:@"access_token"],
              @"sensitive SPA routes remain available only in the volatile private tab store");
        [spaDefaults removePersistentDomainForName:spaSuite];

        NSString *historyLimitSuite = [NSString stringWithFormat:@"TWINBrowserTabHistoryLimitTests.%@", [NSUUID UUID].UUIDString];
        NSUserDefaults *historyLimitDefaults = [[NSUserDefaults alloc] initWithSuiteName:historyLimitSuite];
        TBBrowserTabStore *historyLimitStore = [[TBBrowserTabStore alloc] initWithUserDefaults:historyLimitDefaults allowsSensitiveURLs:NO];
        BOOL allHistoryLimitEntriesRecorded = YES;
        for (NSUInteger index = 0; index < 55; index++) {
            NSURL *historyURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://limit-%lu.example/", (unsigned long)index]];
            allHistoryLimitEntriesRecorded = allHistoryLimitEntriesRecorded &&
                [historyLimitStore recordNavigationURL:historyURL];
        }
        NSDictionary *limitedTab = [historyLimitStore allTabs].firstObject;
        NSData *limitedHistoryData = [limitedTab[@"history"] dataUsingEncoding:NSUTF8StringEncoding];
        NSArray *limitedHistory = limitedHistoryData
            ? [NSJSONSerialization JSONObjectWithData:limitedHistoryData options:0 error:nil]
            : nil;
        Check(allHistoryLimitEntriesRecorded && [limitedHistory isKindOfClass:[NSArray class]] &&
              [limitedHistory count] == 50,
              @"per-tab navigation history is bounded to 50 entries");
        NSUInteger backSteps = 0;
        while ([historyLimitStore canGoBack] && backSteps < 60) {
            if (![historyLimitStore goBackURL]) break;
            backSteps += 1;
        }
        Check(backSteps == 49 && ![historyLimitStore canGoBack],
              @"bounded tab history cannot navigate before its oldest retained entry");
        [historyLimitDefaults removePersistentDomainForName:historyLimitSuite];

        TBBrowserTabStore *privateTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:nil allowsSensitiveURLs:YES];
        Check([privateTabStore updateActiveTabWithTitle:@"Private OAuth" URL:
              [NSURL URLWithString:@"https://example.com/callback#access_token=temporary"]],
              @"volatile private tab accepts its in-memory page URL");
        Check([[privateTabStore allTabs].firstObject[@"url"] containsString:@"access_token"],
              @"volatile private tab can retain a sensitive URL only in memory");
        NSURL *privateHistoryURL = [NSURL URLWithString:@"https://example.com/watch?access_token=temporary"];
        Check([privateTabStore recordNavigationURL:privateHistoryURL] &&
              [[privateTabStore allTabs].firstObject[@"history"] containsString:@"access_token"],
              @"sensitive navigation history is permitted only in the volatile private store");
        TBBrowserTabStore *newPrivateTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:nil allowsSensitiveURLs:YES];
        Check([[newPrivateTabStore allTabs].firstObject[@"url"] length] == 0,
              @"a new private tab store starts empty and cannot restore prior private URLs");
        [tabDefaults removePersistentDomainForName:tabSuite];

 
        TBCompatibilitySignalAnalyzer *signalAnalyzer = [[TBCompatibilitySignalAnalyzer alloc] init];
        NSDictionary *healthyStreamingSignals = @{
            @"fetch": @YES, @"promise": @YES, @"urlSearchParams": @YES,
            @"videoElement": @YES, @"mediaSource": @YES, @"mseH264": @YES,
            @"hls": @"", @"mp4": @""
        };
        NSArray<NSString *> *healthyYouTubeWarnings =
            [signalAnalyzer potentialLimitationsForReport:healthyStreamingSignals siteKind:TBSiteKindYouTube];
        Check(healthyYouTubeWarnings.count == 1 &&
              [healthyYouTubeWarnings.firstObject containsString:@"No obvious blocker"],
              @"healthy YouTube capability signals produce a cautious no-obvious-blocker note");

        NSDictionary *missingStreamingSignals = @{
            @"fetch": @NO, @"promise": @YES, @"urlSearchParams": @YES,
            @"videoElement": @YES, @"mediaSource": @NO, @"mseH264": @NO,
            @"hls": @"", @"mp4": @""
        };
        NSArray<NSString *> *twitchWarnings =
            [signalAnalyzer potentialLimitationsForReport:missingStreamingSignals siteKind:TBSiteKindTwitch];
        Check(twitchWarnings.count == 3 &&
              [twitchWarnings[0] containsString:@"Fetch API"] &&
              [twitchWarnings[1] containsString:@"Media Source Extensions"] &&
              [twitchWarnings[2] containsString:@"No HLS or H.264/MP4"],
              @"Twitch warnings identify missing core and streaming signals");

        NSArray<NSString *> *googleWarnings =
            [signalAnalyzer potentialLimitationsForReport:missingStreamingSignals siteKind:TBSiteKindGoogle];
        Check(googleWarnings.count == 1 &&
              [googleWarnings.firstObject containsString:@"Fetch API"],
              @"ordinary sites receive core API warnings without streaming-only warnings");

        NSDictionary *runtimeNoVideo = @{
            @"fetch": @YES, @"promise": @YES, @"urlSearchParams": @YES,
            @"videoElement": @YES, @"mediaSource": @YES, @"mseH264": @YES,
            @"hls": @"maybe", @"mp4": @"maybe", @"runtimeVideoCount": @"0"
        };
        NSArray<NSString *> *runtimeNoVideoWarnings =
            [signalAnalyzer potentialLimitationsForReport:runtimeNoVideo siteKind:TBSiteKindYouTube];
        Check(runtimeNoVideoWarnings.count == 1 &&
              [runtimeNoVideoWarnings.firstObject containsString:@"top-level document"] &&
              [runtimeNoVideoWarnings.firstObject containsString:@"shadow-root"],
              @"runtime diagnostics explain when a video element is not visible in the main document");

        NSDictionary *runtimeDecodeFailure = @{
            @"fetch": @YES, @"promise": @YES, @"urlSearchParams": @YES,
            @"videoElement": @YES, @"mediaSource": @YES, @"mseH264": @YES,
            @"hls": @"maybe", @"mp4": @"maybe", @"runtimeVideoCount": @"1",
            @"runtimeVideoReadyState": @"HAVE_CURRENT_DATA",
            @"runtimeVideoError": @"MEDIA_ERR_DECODE"
        };
        NSArray<NSString *> *runtimeDecodeWarnings =
            [signalAnalyzer potentialLimitationsForReport:runtimeDecodeFailure siteKind:TBSiteKindTwitch];
        Check(runtimeDecodeWarnings.count == 1 &&
              [runtimeDecodeWarnings.firstObject containsString:@"MEDIA_ERR_DECODE"] &&
              [runtimeDecodeWarnings.firstObject containsString:@"current playback attempt"],
              @"runtime diagnostics distinguish a current decode error from general codec declarations");

        NSDictionary *runtimeNotStarted = @{
            @"fetch": @YES, @"promise": @YES, @"urlSearchParams": @YES,
            @"videoElement": @YES, @"mediaSource": @YES, @"mseH264": @YES,
            @"hls": @"maybe", @"mp4": @"maybe", @"runtimeVideoCount": @"1",
            @"runtimeVideoReadyState": @"HAVE_NOTHING", @"runtimeVideoError": @"None"
        };
        NSArray<NSString *> *runtimeNotStartedWarnings =
            [signalAnalyzer potentialLimitationsForReport:runtimeNotStarted siteKind:TBSiteKindYouTube];
        Check(runtimeNotStartedWarnings.count == 1 &&
              [runtimeNotStartedWarnings.firstObject containsString:@"no media data available"],
              @"runtime diagnostics identify a video element that has not received media data");

        Check([[signalAnalyzer potentialLimitationsForReport:nil siteKind:TBSiteKindYouTube] count] == 0,
              @"invalid capability input returns no fabricated compatibility warnings");

        Check([TBFileDownloadManager maximumDownloadBytes] == 25ULL * 1024ULL * 1024ULL,
              @"file download manager enforces a 25 MB size limit");
        NSURL *attachmentTestURL = [NSURL URLWithString:@"https://files.example/report.pdf"];
        NSHTTPURLResponse *attachmentResponse = [[NSHTTPURLResponse alloc]
            initWithURL:attachmentTestURL
            statusCode:200
            HTTPVersion:@"HTTP/1.1"
            headerFields:@{@"content-disposition": @"ATTACHMENT; filename=report.pdf"}];
        NSHTTPURLResponse *inlineResponse = [[NSHTTPURLResponse alloc]
            initWithURL:attachmentTestURL
            statusCode:200
            HTTPVersion:@"HTTP/1.1"
            headerFields:@{@"Content-Disposition": @"inline; filename=attachment.txt"}];
        NSHTTPURLResponse *ordinaryResponse = [[NSHTTPURLResponse alloc]
            initWithURL:attachmentTestURL
            statusCode:200
            HTTPVersion:@"HTTP/1.1"
            headerFields:@{@"Content-Type": @"text/html"}];
        Check([TBFileDownloadManager responseRequiresAttachmentHandling:attachmentResponse],
              @"attachment handling reads Content-Disposition case-insensitively on iOS 12");
        Check(![TBFileDownloadManager responseRequiresAttachmentHandling:inlineResponse],
              @"inline filename containing attachment does not trigger a download");
        Check(![TBFileDownloadManager responseRequiresAttachmentHandling:ordinaryResponse] &&
              ![TBFileDownloadManager responseRequiresAttachmentHandling:nil],
              @"ordinary and missing Content-Disposition headers do not trigger downloads");
        Check([TBFileDownloadManager maximumRedirectCount] == 5,
              @"file download manager limits redirects to five");
        Check([TBFileDownloadManager isWithinDownloadSizeLimit:25ULL * 1024ULL * 1024ULL] &&
              ![TBFileDownloadManager isWithinDownloadSizeLimit:(25ULL * 1024ULL * 1024ULL) + 1ULL],
              @"file download manager accepts 25 MB and rejects larger files");
        Check([TBFileDownloadManager isAllowedRedirectURL:[NSURL URLWithString:@"https://files.example/document.pdf"]
                                                  method:@"GET"
                                           redirectCount:0] &&
              [TBFileDownloadManager isAllowedRedirectURL:[NSURL URLWithString:@"https://files.example/document.pdf"]
                                                  method:@"GET"
                                           redirectCount:4],
              @"safe GET redirects are allowed while below the limit");
        Check(![TBFileDownloadManager isAllowedRedirectURL:[NSURL URLWithString:@"https://files.example/document.pdf"]
                                                   method:@"GET"
                                            redirectCount:5] &&
              ![TBFileDownloadManager isAllowedRedirectURL:[NSURL URLWithString:@"https://files.example/document.pdf"]
                                                   method:@"POST"
                                            redirectCount:0] &&
              ![TBFileDownloadManager isAllowedRedirectURL:[NSURL URLWithString:@"https://files.example/callback?access_token=secret"]
                                                   method:@"GET"
                                            redirectCount:0],
              @"excessive, POST, and credential-bearing redirects are rejected");
        NSLog(@"All address parser, site detector, bookmark, history, website preference, tab/scroll, compatibility signal, and download smoke tests passed.");
    }
    return 0;
}

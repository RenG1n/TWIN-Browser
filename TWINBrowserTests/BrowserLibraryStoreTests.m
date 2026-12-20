#import <XCTest/XCTest.h>
#import "../TWINBrowser/BrowserLibraryStore.h"

@interface BrowserLibraryStoreTests : XCTestCase
@property (nonatomic, strong) NSUserDefaults *defaults;

@end

@implementation BrowserLibraryStoreTests

- (void)testHistoryIsCappedAtOneHundredEntries {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    for (NSUInteger index = 0; index < 125; index++) {
        NSString *URL = [NSString stringWithFormat:@"https://example.com/page-%lu", (unsigned long)index];
        [store recordVisitToURL:URL title:@"Page"];
    }

    NSArray *items = store.historyItems;
    XCTAssertEqual(items.count, 100);
    XCTAssertEqualObjects(items.firstObject[@"url"], @"https://example.com/page-124");
    XCTAssertEqualObjects(items.lastObject[@"url"], @"https://example.com/page-25");
}

- (void)testBlankBookmarkTitleFallsBackToURL {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    XCTAssertTrue([store addBookmarkURL:@"https://example.com" title:@"   "]);
    XCTAssertEqualObjects(store.bookmarkItems.firstObject[@"title"], @"https://example.com");
}


- (void)setUp {
    [super setUp];
    self.defaults = [NSUserDefaults standardUserDefaults];
    [self.defaults removeObjectForKey:@"TWINBrowser.History"];
    [self.defaults removeObjectForKey:@"TWINBrowser.Bookmarks"];
}

- (void)tearDown {
    [self.defaults removeObjectForKey:@"TWINBrowser.History"];
    [self.defaults removeObjectForKey:@"TWINBrowser.Bookmarks"];
    [super tearDown];
}

- (void)testHistoryRemovesCredentialsFromSavedURLs {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    [store recordVisitToURL:@"https://alice:secret@example.com/account" title:@"Account"];

    NSDictionary *entry = store.historyItems.firstObject;
    XCTAssertEqualObjects(entry[@"url"], @"https://example.com/account");
    XCTAssertEqualObjects(entry[@"title"], @"Account");
}

- (void)testHistoryKeepsNewestVisitFirstAndUpdatesConsecutiveDuplicate {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    [store recordVisitToURL:@"https://example.com/first" title:@"First"];
    [store recordVisitToURL:@"https://example.com/second" title:@"Second"];
    [store recordVisitToURL:@"https://example.com/second" title:@"Updated second"];

    NSArray *items = store.historyItems;
    XCTAssertEqual(items.count, 2);
    XCTAssertEqualObjects(items[0][@"url"], @"https://example.com/second");
    XCTAssertEqualObjects(items[0][@"title"], @"Updated second");
    XCTAssertEqualObjects(items[1][@"url"], @"https://example.com/first");
}

- (void)testBookmarkForSameURLIsUpdatedInsteadOfDuplicated {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    XCTAssertTrue([store addBookmarkURL:@"https://example.com" title:@"Example"]);
    XCTAssertTrue([store addBookmarkURL:@"https://example.com" title:@"Example site"]);

    XCTAssertEqual(store.bookmarkItems.count, 1);
    XCTAssertEqualObjects(store.bookmarkItems.firstObject[@"title"], @"Example site");
}

- (void)testUnsupportedSchemeCannotBeBookmarkedOrStoredInHistory {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    XCTAssertFalse([store addBookmarkURL:@"javascript:alert(1)" title:@"Unsafe"]);
    [store recordVisitToURL:@"file:///private/data" title:@"Local file"];

    XCTAssertEqual(store.bookmarkItems.count, 0);
    XCTAssertEqual(store.historyItems.count, 0);
}

- (void)testBookmarkCanBeRemovedWithoutAffectingHistory {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    [store addBookmarkURL:@"https://example.com/saved" title:@"Saved"];
    [store recordVisitToURL:@"https://example.com/saved" title:@"Saved"];

    XCTAssertTrue([store removeBookmarkURL:@"https://example.com/saved"]);
    XCTAssertFalse([store removeBookmarkURL:@"https://example.com/saved"]);
    XCTAssertEqual(store.bookmarkItems.count, 0);
    XCTAssertEqual(store.historyItems.count, 1);
}

- (void)testClearHistoryDoesNotClearBookmarks {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    [store recordVisitToURL:@"https://example.com" title:@"Example"];
    [store addBookmarkURL:@"https://example.com" title:@"Example"];

    [store clearHistory];

    XCTAssertEqual(store.historyItems.count, 0);
    XCTAssertEqual(store.bookmarkItems.count, 1);
}

@end

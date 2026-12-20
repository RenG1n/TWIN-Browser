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

- (void)testBookmarksAreCappedAtOneHundredEntries {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    for (NSUInteger index = 0; index < 125; index++) {
        NSString *URL = [NSString stringWithFormat:@"https://example.com/bookmark-%lu", (unsigned long)index];
        XCTAssertTrue([store addBookmarkURL:URL title:@"Bookmark"]);
    }

    NSArray *items = store.bookmarkItems;
    XCTAssertEqual(items.count, 100);
    XCTAssertEqualObjects(items.firstObject[@"url"], @"https://example.com/bookmark-124");
    XCTAssertEqualObjects(items.lastObject[@"url"], @"https://example.com/bookmark-25");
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

- (void)testRevisitingOlderHistoryEntryMovesItToTopWithoutDuplicating {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    [store recordVisitToURL:@"https://example.com/first" title:@"First"];
    [store recordVisitToURL:@"https://example.com/second" title:@"Second"];
    [store recordVisitToURL:@"https://example.com/third" title:@"Third"];
    [store recordVisitToURL:@"https://example.com/first" title:@"First updated"];

    NSArray *items = store.historyItems;
    XCTAssertEqual(items.count, 3);
    XCTAssertEqualObjects(items[0][@"url"], @"https://example.com/first");
    XCTAssertEqualObjects(items[0][@"title"], @"First updated");
    XCTAssertEqualObjects(items[1][@"url"], @"https://example.com/third");
    XCTAssertEqualObjects(items[2][@"url"], @"https://example.com/second");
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


- (void)testCorruptStoredHistoryEntriesAreIgnoredAndTitlesAreNormalized {
    NSArray *corruptEntries = @[
        @"not a dictionary",
        @{@"url": @42, @"title": @"Non-string URL"},
        @{@"url": @"javascript:alert(1)", @"title": @"Unsafe URL"},
        @{@"url": @"https://example.com:65536", @"title": @"Invalid port"},
        @{@"url": @"https://example.com/valid", @"title": @42, @"visitedAt": @"not a date"}
    ];
    [self.defaults setObject:corruptEntries forKey:@"TWINBrowser.History"];

    NSArray *items = [BrowserLibraryStore sharedStore].historyItems;
    XCTAssertEqual(items.count, 1);
    XCTAssertEqualObjects(items.firstObject[@"url"], @"https://example.com/valid");
    XCTAssertEqualObjects(items.firstObject[@"title"], @"https://example.com/valid");
    XCTAssertNil(items.firstObject[@"visitedAt"]);
}

- (void)testBookmarkReadsIgnoreMalformedPersistedItems {
    [self.defaults setObject:@[
        @{@"url": @"file:///private/data", @"title": @"Local"},
        @{@"url": @"https://example.com/saved", @"title": @"  Saved  "}
    ] forKey:@"TWINBrowser.Bookmarks"];

    NSArray *items = [BrowserLibraryStore sharedStore].bookmarkItems;
    XCTAssertEqual(items.count, 1);
    XCTAssertEqualObjects(items.firstObject[@"title"], @"Saved");
}

- (void)testBookmarkRejectsInvalidPortAndStripsCredentials {
    BrowserLibraryStore *store = [BrowserLibraryStore sharedStore];
    XCTAssertFalse([store addBookmarkURL:@"https://example.com:65536" title:@"Bad port"]);
    XCTAssertTrue([store addBookmarkURL:@"https://alice:secret@example.com/saved" title:@"Saved"]);
    XCTAssertEqualObjects(store.bookmarkItems.firstObject[@"url"], @"https://example.com/saved");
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

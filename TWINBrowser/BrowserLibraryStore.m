#import "BrowserLibraryStore.h"

static NSString * const TWINHistoryDefaultsKey = @"TWINBrowser.History";
static NSString * const TWINBookmarksDefaultsKey = @"TWINBrowser.Bookmarks";
static NSUInteger const TWINMaximumHistoryItems = 100;
static NSUInteger const TWINMaximumBookmarkItems = 100;

@interface BrowserLibraryStore ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@end

@implementation BrowserLibraryStore

+ (instancetype)sharedStore {
    static BrowserLibraryStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[BrowserLibraryStore alloc] init];
    });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _defaults = [NSUserDefaults standardUserDefaults];
    }
    return self;
}

- (NSString *)privacySafeURLString:(NSString *)URLString {
    if (URLString.length == 0) return nil;
    NSURLComponents *components = [NSURLComponents componentsWithString:URLString];
    if (!components || ![@[@"http", @"https"] containsObject:components.scheme.lowercaseString] || components.host.length == 0) {
        return nil;
    }
    // Never persist credentials embedded in a URL.
    components.user = nil;
    components.password = nil;
    return components.URL.absoluteString;
}

- (NSString *)normalizedTitle:(NSString *)title fallback:(NSString *)fallback {
    NSString *value = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length == 0) value = fallback;
    if (value.length > 200) value = [[value substringToIndex:200] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return value ?: @"Untitled";
}

- (NSArray<NSDictionary<NSString *, id> *> *)itemsForKey:(NSString *)key {
    NSArray *items = [self.defaults arrayForKey:key];
    return [items isKindOfClass:NSArray.class] ? items : @[];
}

- (void)recordVisitToURL:(NSString *)URL title:(NSString *)title {
    NSString *safeURL = [self privacySafeURLString:URL];
    if (safeURL.length == 0) return;

    NSMutableArray *items = [[self itemsForKey:TWINHistoryDefaultsKey] mutableCopy];
    NSDictionary *first = items.firstObject;
    if ([first[@"url"] isEqualToString:safeURL]) {
        NSMutableDictionary *updated = [first mutableCopy];
        updated[@"title"] = [self normalizedTitle:title fallback:safeURL];
        updated[@"visitedAt"] = [NSDate date];
        [items replaceObjectAtIndex:0 withObject:updated];
    } else {
        NSDictionary *entry = @{
            @"url": safeURL,
            @"title": [self normalizedTitle:title fallback:safeURL],
            @"visitedAt": [NSDate date]
        };
        [items insertObject:entry atIndex:0];
    }

    if (items.count > TWINMaximumHistoryItems) {
        [items removeObjectsInRange:NSMakeRange(TWINMaximumHistoryItems, items.count - TWINMaximumHistoryItems)];
    }
    [self.defaults setObject:items forKey:TWINHistoryDefaultsKey];
}

- (BOOL)addBookmarkURL:(NSString *)URL title:(NSString *)title {
    NSString *safeURL = [self privacySafeURLString:URL];
    if (safeURL.length == 0) return NO;

    NSMutableArray *items = [[self itemsForKey:TWINBookmarksDefaultsKey] mutableCopy];
    NSUInteger existingIndex = [items indexOfObjectPassingTest:^BOOL(NSDictionary *item, NSUInteger idx, BOOL *stop) {
        return [item[@"url"] isEqualToString:safeURL];
    }];

    NSDictionary *entry = @{
        @"url": safeURL,
        @"title": [self normalizedTitle:title fallback:safeURL]
    };
    if (existingIndex != NSNotFound) {
        [items removeObjectAtIndex:existingIndex];
    }
    [items insertObject:entry atIndex:0];

    if (items.count > TWINMaximumBookmarkItems) {
        [items removeObjectsInRange:NSMakeRange(TWINMaximumBookmarkItems, items.count - TWINMaximumBookmarkItems)];
    }
    [self.defaults setObject:items forKey:TWINBookmarksDefaultsKey];
    return YES;
}

- (BOOL)removeBookmarkURL:(NSString *)URL {
    NSString *safeURL = [self privacySafeURLString:URL];
    if (safeURL.length == 0) return NO;

    NSMutableArray *items = [[self itemsForKey:TWINBookmarksDefaultsKey] mutableCopy];
    NSUInteger existingIndex = [items indexOfObjectPassingTest:^BOOL(NSDictionary *item, NSUInteger idx, BOOL *stop) {
        return [item[@"url"] isEqualToString:safeURL];
    }];
    if (existingIndex == NSNotFound) return NO;

    [items removeObjectAtIndex:existingIndex];
    [self.defaults setObject:items forKey:TWINBookmarksDefaultsKey];
    return YES;
}

- (NSArray<NSDictionary<NSString *, id> *> *)historyItems {
    return [self itemsForKey:TWINHistoryDefaultsKey];
}

- (NSArray<NSDictionary<NSString *, id> *> *)bookmarkItems {
    return [self itemsForKey:TWINBookmarksDefaultsKey];
}

- (void)clearHistory {
    [self.defaults removeObjectForKey:TWINHistoryDefaultsKey];
}

@end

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
    if (![URLString isKindOfClass:NSString.class] || URLString.length == 0) return nil;

    NSURLComponents *components = [NSURLComponents componentsWithString:URLString];
    NSString *scheme = components.scheme.lowercaseString;
    if (!components || scheme.length == 0 || ![@[@"http", @"https"] containsObject:scheme] || components.host.length == 0) {
        return nil;
    }

    NSCharacterSet *whitespace = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    if ([components.host rangeOfCharacterFromSet:whitespace].location != NSNotFound) return nil;
    NSNumber *port = components.port;
    if (port && (port.integerValue < 1 || port.integerValue > 65535)) return nil;

    // Never persist credentials embedded in a URL.
    components.user = nil;
    components.password = nil;
    return components.URL.absoluteString;
}

- (NSString *)normalizedTitle:(NSString *)title fallback:(NSString *)fallback {
    NSString *candidate = [title isKindOfClass:NSString.class] ? title : @"";
    NSString *value = [candidate stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length == 0) value = fallback;
    if (value.length > 200) value = [[value substringToIndex:200] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return value ?: @"Untitled";
}

- (NSArray<NSDictionary<NSString *, id> *> *)itemsForKey:(NSString *)key {
    NSArray *storedItems = [self.defaults arrayForKey:key];
    if (![storedItems isKindOfClass:NSArray.class]) return @[];

    BOOL isHistory = [key isEqualToString:TWINHistoryDefaultsKey];
    NSMutableArray<NSDictionary<NSString *, id> *> *validatedItems = [NSMutableArray array];
    for (id candidate in storedItems) {
        if (![candidate isKindOfClass:NSDictionary.class]) continue;

        id rawURL = candidate[@"url"];
        if (![rawURL isKindOfClass:NSString.class]) continue;
        NSString *safeURL = [self privacySafeURLString:rawURL];
        if (safeURL.length == 0) continue;

        NSString *title = [self normalizedTitle:candidate[@"title"] fallback:safeURL];
        NSMutableDictionary<NSString *, id> *entry = [@{@"url": safeURL, @"title": title} mutableCopy];
        if (isHistory) {
            id visitedAt = candidate[@"visitedAt"];
            if ([visitedAt isKindOfClass:NSDate.class]) {
                entry[@"visitedAt"] = visitedAt;
            }
        }
        [validatedItems addObject:entry];
    }
    return validatedItems;
}

- (void)recordVisitToURL:(NSString *)URL title:(NSString *)title {
    NSString *safeURL = [self privacySafeURLString:URL];
    if (safeURL.length == 0) return;

    NSMutableArray *items = [[self itemsForKey:TWINHistoryDefaultsKey] mutableCopy];

    // A revisit should update the existing history row and move it to the top,
    // rather than leaving multiple stale entries for the same URL.
    NSUInteger existingIndex = [items indexOfObjectPassingTest:^BOOL(NSDictionary *item, NSUInteger idx, BOOL *stop) {
        return [item[@"url"] isEqualToString:safeURL];
    }];
    if (existingIndex != NSNotFound) {
        [items removeObjectAtIndex:existingIndex];
    }

    NSDictionary *entry = @{
        @"url": safeURL,
        @"title": [self normalizedTitle:title fallback:safeURL],
        @"visitedAt": [NSDate date]
    };
    [items insertObject:entry atIndex:0];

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

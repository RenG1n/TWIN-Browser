#import "TBBrowserTabStore.h"
#import "TBAddressParser.h"
#import <math.h>

static NSString * const TBBrowserTabsDefaultsKey = @"TBBrowserTabs.v1";
static NSString * const TBBrowserActiveTabDefaultsKey = @"TBBrowserActiveTab.v1";
static const NSUInteger TBBrowserMaximumTabs = 5;
static const NSUInteger TBBrowserMaximumTitleLength = 72;
static const NSUInteger TBBrowserMaximumURLLength = 4096;
static const double TBBrowserMaximumStoredScrollOffset = 10000000.0;
static const NSUInteger TBBrowserMaximumHistoryEntries = 50;
static NSString * const TBBrowserUnrestorableHistoryMarker = @"__TWIN_UNRESTORABLE_ENTRY__";

@interface TBBrowserTabStore ()
@property (nonatomic, strong, nullable) NSUserDefaults *userDefaults;
@property (nonatomic, strong) NSMutableArray<NSDictionary<NSString *, NSString *> *> *tabs;
@property (nonatomic, copy) NSString *activeIdentifier;
@property (nonatomic, assign) BOOL allowsSensitiveURLs;
@property (nonatomic, strong) TBAddressParser *addressParser;
@end

@implementation TBBrowserTabStore

+ (NSUInteger)maximumTabCount {
    return TBBrowserMaximumTabs;
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults
                 allowsSensitiveURLs:(BOOL)allowsSensitiveURLs {
    self = [super init];
    if (!self) return nil;

    _userDefaults = userDefaults;
    // Sensitive URLs may only live in an explicitly volatile store.
    _allowsSensitiveURLs = (userDefaults == nil && allowsSensitiveURLs);
    _addressParser = [[TBAddressParser alloc] init];
    _tabs = [NSMutableArray array];
    [self loadStoredTabs];
    if (_tabs.count == 0) {
        [self insertBlankTab];
    } else {
        NSString *storedActive = [userDefaults stringForKey:TBBrowserActiveTabDefaultsKey];
        if ([self containsTabIdentifier:storedActive]) {
            _activeIdentifier = [storedActive copy];
        } else {
            _activeIdentifier = _tabs.firstObject[@"id"];
        }
        [self persist];
    }
    return self;
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)allTabs {
    return [[NSArray alloc] initWithArray:self.tabs copyItems:YES];
}

- (NSString *)activeTabIdentifier {
    return [self.activeIdentifier copy];
}

- (nullable NSString *)createTab {
    if (self.tabs.count >= TBBrowserMaximumTabs) return nil;
    NSString *identifier = [NSUUID UUID].UUIDString;
    [self.tabs addObject:@{
        @"id": identifier,
        @"title": @"New Tab",
        @"url": @"",
        @"scrollY": @"0",
        @"history": @"[]",
        @"historyIndex": @"-1"
    }];
    self.activeIdentifier = identifier;
    [self persist];
    return identifier;
}

- (BOOL)selectTabWithIdentifier:(NSString *)identifier {
    if (![self containsTabIdentifier:identifier]) return NO;
    self.activeIdentifier = [identifier copy];
    [self persist];
    return YES;
}

- (BOOL)updateActiveTabWithTitle:(NSString *)title URL:(NSURL *)url {
    if (self.activeIdentifier.length == 0) return NO;
    NSUInteger index = [self indexOfTabIdentifier:self.activeIdentifier];
    if (index == NSNotFound) return NO;

    NSString *cleanTitle = [title isKindOfClass:[NSString class]]
        ? [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
        : @"";
    if (cleanTitle.length == 0) cleanTitle = @"New Tab";
    if (cleanTitle.length > TBBrowserMaximumTitleLength) {
        cleanTitle = [cleanTitle substringToIndex:TBBrowserMaximumTitleLength];
    }

    NSString *urlString = @"";
    if (url && url.absoluteString.length <= TBBrowserMaximumURLLength &&
        [self.addressParser isSupportedWebNavigationURL:url]) {
        BOOL safeToPersist = self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url];
        if (safeToPersist) urlString = url.absoluteString;
        else cleanTitle = @"Protected page";
    }

    NSString *savedScrollY = self.tabs[index][@"scrollY"] ?: @"0";
    self.tabs[index] = @{
        @"id": self.activeIdentifier,
        @"title": cleanTitle,
        @"url": urlString,
        @"scrollY": savedScrollY,
        @"history": self.tabs[index][@"history"] ?: @"[]",
        @"historyIndex": self.tabs[index][@"historyIndex"] ?: @"-1"
    };
    [self persist];
    return YES;
}

- (BOOL)closeTabWithIdentifier:(NSString *)identifier {
    NSUInteger index = [self indexOfTabIdentifier:identifier];
    if (index == NSNotFound) return NO;

    BOOL closingActive = [self.activeIdentifier isEqualToString:identifier];
    [self.tabs removeObjectAtIndex:index];
    if (self.tabs.count == 0) {
        [self insertBlankTab];
        return YES;
    }

    if (closingActive) {
        NSUInteger replacementIndex = MIN(index, self.tabs.count - 1);
        self.activeIdentifier = self.tabs[replacementIndex][@"id"];
    }
    [self persist];
    return YES;
}


- (BOOL)setActiveTabScrollOffsetY:(double)offsetY {
    if (!isfinite(offsetY)) return NO;
    NSUInteger index = [self indexOfTabIdentifier:self.activeIdentifier];
    if (index == NSNotFound) return NO;

    double boundedOffset = MIN(TBBrowserMaximumStoredScrollOffset, MAX(0.0, offsetY));
    NSMutableDictionary<NSString *, NSString *> *updated = [self.tabs[index] mutableCopy];
    updated[@"scrollY"] = [[NSNumber numberWithDouble:boundedOffset] stringValue];
    self.tabs[index] = [updated copy];
    [self persist];
    return YES;
}

- (double)scrollOffsetYForIdentifier:(NSString *)identifier {
    NSUInteger index = [self indexOfTabIdentifier:identifier];
    if (index == NSNotFound) return 0.0;
    id storedValue = self.tabs[index][@"scrollY"];
    if (![storedValue isKindOfClass:[NSString class]]) return 0.0;

    NSScanner *scanner = [NSScanner scannerWithString:storedValue];
    scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    double parsedOffset = 0.0;
    if (![scanner scanDouble:&parsedOffset] || !scanner.isAtEnd || !isfinite(parsedOffset)) return 0.0;
    return MIN(TBBrowserMaximumStoredScrollOffset, MAX(0.0, parsedOffset));
}

- (NSString *)validatedScrollOffsetString:(id)value {
    if (![value isKindOfClass:[NSString class]]) return @"0";
    NSScanner *scanner = [NSScanner scannerWithString:value];
    scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    double parsedOffset = 0.0;
    if (![scanner scanDouble:&parsedOffset] || !scanner.isAtEnd || !isfinite(parsedOffset)) return @"0";
    double boundedOffset = MIN(TBBrowserMaximumStoredScrollOffset, MAX(0.0, parsedOffset));
    return [[NSNumber numberWithDouble:boundedOffset] stringValue];
}


- (NSString *)serializedHistoryURLs:(NSArray<NSString *> *)urls {
    NSError *error = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:urls ?: @[] options:0 error:&error];
    if (error || !data) return @"[]";
    NSString *serialized = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    return serialized ?: @"[]";
}

- (NSArray<NSString *> *)validatedHistoryURLsFromValue:(id)value {
    if (![value isKindOfClass:[NSString class]]) return @[];
    NSData *data = [(NSString *)value dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return @[];
    id decoded = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![decoded isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<NSString *> *safeURLs = [NSMutableArray array];
    for (id item in (NSArray *)decoded) {
        if (![item isKindOfClass:[NSString class]]) continue;
        if ([(NSString *)item isEqualToString:TBBrowserUnrestorableHistoryMarker]) {
            if (safeURLs.count && [safeURLs.lastObject isEqualToString:TBBrowserUnrestorableHistoryMarker]) continue;
            [safeURLs addObject:TBBrowserUnrestorableHistoryMarker];
            continue;
        }
        if ([(NSString *)item length] > TBBrowserMaximumURLLength) continue;
        NSURL *url = [NSURL URLWithString:item];
        BOOL permitted = [self.addressParser isSupportedWebNavigationURL:url] &&
            (self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url]);
        if (!permitted) continue;
        NSString *normalizedURL = url.absoluteString;
        if (safeURLs.count && [safeURLs.lastObject isEqualToString:normalizedURL]) continue;
        [safeURLs addObject:normalizedURL];
    }
    if (safeURLs.count > TBBrowserMaximumHistoryEntries) {
        [safeURLs removeObjectsInRange:NSMakeRange(0, safeURLs.count - TBBrowserMaximumHistoryEntries)];
    }
    return [safeURLs copy];
}

- (NSInteger)historyIndexForTabAtIndex:(NSUInteger)tabIndex historyCount:(NSUInteger)historyCount {
    if (historyCount == 0) return -1;
    id rawValue = self.tabs[tabIndex][@"historyIndex"];
    if (![rawValue isKindOfClass:[NSString class]]) return (NSInteger)historyCount - 1;
    NSScanner *scanner = [NSScanner scannerWithString:rawValue];
    scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    NSInteger parsedIndex = -1;
    if (![scanner scanInteger:&parsedIndex] || !scanner.isAtEnd) return (NSInteger)historyCount - 1;
    return MIN((NSInteger)historyCount - 1, MAX(0, parsedIndex));
}

- (NSArray<NSString *> *)historyURLsForTabAtIndex:(NSUInteger)tabIndex {
    if (tabIndex >= self.tabs.count) return @[];
    NSArray<NSString *> *history = [self validatedHistoryURLsFromValue:self.tabs[tabIndex][@"history"]];
    if (history.count == 0) {
        NSString *currentURL = self.tabs[tabIndex][@"url"];
        if ([currentURL isKindOfClass:[NSString class]] && currentURL.length > 0) {
            NSURL *url = [NSURL URLWithString:currentURL];
            BOOL permitted = [self.addressParser isSupportedWebNavigationURL:url] &&
                (self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url]);
            if (permitted) return @[url.absoluteString];
        }
    }
    return history;
}

- (void)saveHistoryURLs:(NSArray<NSString *> *)history index:(NSInteger)historyIndex tabIndex:(NSUInteger)tabIndex {
    if (tabIndex >= self.tabs.count) return;
    NSMutableDictionary<NSString *, NSString *> *updated = [self.tabs[tabIndex] mutableCopy];
    updated[@"history"] = [self serializedHistoryURLs:history];
    updated[@"historyIndex"] = [NSString stringWithFormat:@"%ld", (long)historyIndex];
    self.tabs[tabIndex] = [updated copy];
    [self persist];
}

- (BOOL)recordNavigationURL:(NSURL *)url {
    if (![self.addressParser isSupportedWebNavigationURL:url]) return NO;
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return NO;

    BOOL isRestorable = self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url];
    NSMutableArray<NSString *> *history = [[self historyURLsForTabAtIndex:tabIndex] mutableCopy];
    NSInteger historyIndex = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    NSString *urlString = isRestorable ? url.absoluteString : TBBrowserUnrestorableHistoryMarker;

    if (historyIndex >= 0 && [history[(NSUInteger)historyIndex] isEqualToString:urlString]) {
        [self saveHistoryURLs:history index:historyIndex tabIndex:tabIndex];
        return YES;
    }
    if (historyIndex > 0 && [history[(NSUInteger)(historyIndex - 1)] isEqualToString:urlString]) {
        historyIndex -= 1;
        [self saveHistoryURLs:history index:historyIndex tabIndex:tabIndex];
        return YES;
    }
    if (historyIndex >= 0 && (NSUInteger)(historyIndex + 1) < history.count &&
        [history[(NSUInteger)(historyIndex + 1)] isEqualToString:urlString]) {
        historyIndex += 1;
        [self saveHistoryURLs:history index:historyIndex tabIndex:tabIndex];
        return YES;
    }

    NSUInteger keepCount = historyIndex < 0 ? 0 : (NSUInteger)historyIndex + 1;
    if (keepCount < history.count) {
        [history removeObjectsInRange:NSMakeRange(keepCount, history.count - keepCount)];
    }
    [history addObject:urlString];
    if (history.count > TBBrowserMaximumHistoryEntries) {
        [history removeObjectsInRange:NSMakeRange(0, history.count - TBBrowserMaximumHistoryEntries)];
    }
    historyIndex = (NSInteger)history.count - 1;
    [self saveHistoryURLs:history index:historyIndex tabIndex:tabIndex];
    return YES;
}


- (BOOL)replaceCurrentNavigationURL:(NSURL *)url {
    if (![self.addressParser isSupportedWebNavigationURL:url] ||
        url.absoluteString.length > TBBrowserMaximumURLLength) return NO;
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return NO;

    NSMutableArray<NSString *> *history = [[self historyURLsForTabAtIndex:tabIndex] mutableCopy];
    NSInteger historyIndex = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    if (historyIndex < 0 || history.count == 0) return [self recordNavigationURL:url];

    BOOL isRestorable = self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url];
    NSString *urlString = isRestorable ? url.absoluteString : TBBrowserUnrestorableHistoryMarker;
    history[(NSUInteger)historyIndex] = urlString;

    // Consecutive identical URLs cannot represent distinct URL-only history states.
    if (historyIndex > 0 && [history[(NSUInteger)(historyIndex - 1)] isEqualToString:urlString]) {
        [history removeObjectAtIndex:(NSUInteger)historyIndex];
        historyIndex -= 1;
    } else if ((NSUInteger)(historyIndex + 1) < history.count &&
               [history[(NSUInteger)(historyIndex + 1)] isEqualToString:urlString]) {
        [history removeObjectAtIndex:(NSUInteger)(historyIndex + 1)];
    }

    [self saveHistoryURLs:history index:historyIndex tabIndex:tabIndex];
    return YES;
}

- (BOOL)moveHistoryIndexToURL:(NSURL *)url {
    if (![self.addressParser isSupportedWebNavigationURL:url] ||
        url.absoluteString.length > TBBrowserMaximumURLLength) return NO;
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return NO;

    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger currentIndex = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    if (currentIndex < 0 || history.count == 0) return NO;

    BOOL isRestorable = self.allowsSensitiveURLs || [self.addressParser isSafeToShareURL:url];
    NSString *urlString = isRestorable ? url.absoluteString : TBBrowserUnrestorableHistoryMarker;
    if ([history[(NSUInteger)currentIndex] isEqualToString:urlString]) return YES;

    for (NSUInteger distance = 1; distance < history.count; distance++) {
        NSInteger previousIndex = currentIndex - (NSInteger)distance;
        if (previousIndex >= 0 && [history[(NSUInteger)previousIndex] isEqualToString:urlString]) {
            [self saveHistoryURLs:history index:previousIndex tabIndex:tabIndex];
            return YES;
        }

        NSUInteger nextIndex = (NSUInteger)currentIndex + distance;
        if (nextIndex < history.count && [history[nextIndex] isEqualToString:urlString]) {
            [self saveHistoryURLs:history index:(NSInteger)nextIndex tabIndex:tabIndex];
            return YES;
        }
    }
    return NO;
}

- (NSInteger)previousRestorableHistoryIndex:(NSArray<NSString *> *)history fromIndex:(NSInteger)index {
    for (NSInteger candidate = index - 1; candidate >= 0; candidate--) {
        if (![history[(NSUInteger)candidate] isEqualToString:TBBrowserUnrestorableHistoryMarker]) return candidate;
    }
    return NSNotFound;
}

- (NSInteger)nextRestorableHistoryIndex:(NSArray<NSString *> *)history fromIndex:(NSInteger)index {
    for (NSUInteger candidate = (NSUInteger)(index + 1); candidate < history.count; candidate++) {
        if (![history[candidate] isEqualToString:TBBrowserUnrestorableHistoryMarker]) return (NSInteger)candidate;
    }
    return NSNotFound;
}

- (BOOL)canGoBack {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return NO;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    return index > 0 && [self previousRestorableHistoryIndex:history fromIndex:index] != NSNotFound;
}

- (BOOL)canGoForward {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return NO;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    return index >= 0 && [self nextRestorableHistoryIndex:history fromIndex:index] != NSNotFound;
}


- (nullable NSURL *)peekBackURL {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return nil;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    NSInteger previousIndex = [self previousRestorableHistoryIndex:history fromIndex:index];
    if (previousIndex == NSNotFound) return nil;
    return [NSURL URLWithString:history[(NSUInteger)previousIndex]];
}

- (nullable NSURL *)peekForwardURL {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return nil;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    NSInteger nextIndex = [self nextRestorableHistoryIndex:history fromIndex:index];
    if (nextIndex == NSNotFound) return nil;
    return [NSURL URLWithString:history[(NSUInteger)nextIndex]];
}

- (nullable NSURL *)goBackURL {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return nil;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    NSInteger previousIndex = [self previousRestorableHistoryIndex:history fromIndex:index];
    if (previousIndex == NSNotFound) return nil;
    [self saveHistoryURLs:history index:previousIndex tabIndex:tabIndex];
    return [NSURL URLWithString:history[(NSUInteger)previousIndex]];
}

- (nullable NSURL *)goForwardURL {
    NSUInteger tabIndex = [self indexOfTabIdentifier:self.activeIdentifier];
    if (tabIndex == NSNotFound) return nil;
    NSArray<NSString *> *history = [self historyURLsForTabAtIndex:tabIndex];
    NSInteger index = [self historyIndexForTabAtIndex:tabIndex historyCount:history.count];
    NSInteger nextIndex = [self nextRestorableHistoryIndex:history fromIndex:index];
    if (nextIndex == NSNotFound) return nil;
    [self saveHistoryURLs:history index:nextIndex tabIndex:tabIndex];
    return [NSURL URLWithString:history[(NSUInteger)nextIndex]];
}

- (void)loadStoredTabs {
    id stored = [self.userDefaults objectForKey:TBBrowserTabsDefaultsKey];
    if (![stored isKindOfClass:[NSArray class]]) return;

    NSMutableSet<NSString *> *seenIdentifiers = [NSMutableSet set];
    for (id item in (NSArray *)stored) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        id identifier = item[@"id"];
        id title = item[@"title"];
        id urlValue = item[@"url"];
        if (![identifier isKindOfClass:[NSString class]] ||
            ![title isKindOfClass:[NSString class]] ||
            ![urlValue isKindOfClass:[NSString class]] ||
            [(NSString *)identifier length] == 0 ||
            [(NSString *)identifier length] > 64 ||
            [seenIdentifiers containsObject:identifier]) continue;

        NSString *cleanTitle = [(NSString *)title stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (cleanTitle.length == 0) cleanTitle = @"New Tab";
        if (cleanTitle.length > TBBrowserMaximumTitleLength) {
            cleanTitle = [cleanTitle substringToIndex:TBBrowserMaximumTitleLength];
        }

        NSString *safeURL = @"";
        if ([(NSString *)urlValue length] <= TBBrowserMaximumURLLength) {
            NSURL *url = [NSURL URLWithString:urlValue];
            if ([self.addressParser isSupportedWebNavigationURL:url] &&
                [self.addressParser isSafeToShareURL:url]) {
                safeURL = url.absoluteString;
            }
        }
        [seenIdentifiers addObject:identifier];
        [self.tabs addObject:@{
            @"id": identifier,
            @"title": cleanTitle,
            @"url": safeURL,
            @"scrollY": [self validatedScrollOffsetString:item[@"scrollY"]],
            @"history": [self serializedHistoryURLs:[self validatedHistoryURLsFromValue:item[@"history"]]],
            @"historyIndex": @"-1"
        }];
        NSMutableDictionary<NSString *, NSString *> *storedTab = [self.tabs.lastObject mutableCopy];
        NSArray<NSString *> *loadedHistory = [self historyURLsForTabAtIndex:self.tabs.count - 1];
        NSString *historyIndexValue = [item[@"historyIndex"] isKindOfClass:[NSString class]] ? item[@"historyIndex"] : @"-1";
        NSScanner *historyScanner = [NSScanner scannerWithString:historyIndexValue];
        historyScanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        NSInteger parsedHistoryIndex = (NSInteger)loadedHistory.count - 1;
        if (![historyScanner scanInteger:&parsedHistoryIndex] || !historyScanner.isAtEnd) {
            parsedHistoryIndex = (NSInteger)loadedHistory.count - 1;
        }
        if (loadedHistory.count == 0) parsedHistoryIndex = -1;
        else parsedHistoryIndex = MIN((NSInteger)loadedHistory.count - 1, MAX(0, parsedHistoryIndex));
        storedTab[@"historyIndex"] = [NSString stringWithFormat:@"%ld", (long)parsedHistoryIndex];
        self.tabs[self.tabs.count - 1] = [storedTab copy];
        if (self.tabs.count >= TBBrowserMaximumTabs) break;
    }
}

- (void)insertBlankTab {
    NSString *identifier = [NSUUID UUID].UUIDString;
    [self.tabs addObject:@{@"id": identifier, @"title": @"New Tab", @"url": @"", @"scrollY": @"0", @"history": @"[]", @"historyIndex": @"-1"}];
    self.activeIdentifier = identifier;
    [self persist];
}

- (NSUInteger)indexOfTabIdentifier:(NSString *)identifier {
    if (identifier.length == 0) return NSNotFound;
    return [self.tabs indexOfObjectPassingTest:^BOOL(NSDictionary<NSString *,NSString *> *tab,
                                                     NSUInteger index,
                                                     BOOL *stop) {
        return [tab[@"id"] isEqualToString:identifier];
    }];
}

- (BOOL)containsTabIdentifier:(NSString *)identifier {
    return [self indexOfTabIdentifier:identifier] != NSNotFound;
}

- (void)persist {
    if (!self.userDefaults) return;
    [self.userDefaults setObject:[self.tabs copy] forKey:TBBrowserTabsDefaultsKey];
    [self.userDefaults setObject:self.activeIdentifier ?: @"" forKey:TBBrowserActiveTabDefaultsKey];
}

@end

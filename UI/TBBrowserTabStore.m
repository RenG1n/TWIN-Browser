#import "TBBrowserTabStore.h"
#import "TBAddressParser.h"
#import <math.h>

static NSString * const TBBrowserTabsDefaultsKey = @"TBBrowserTabs.v1";
static NSString * const TBBrowserActiveTabDefaultsKey = @"TBBrowserActiveTab.v1";
static const NSUInteger TBBrowserMaximumTabs = 5;
static const NSUInteger TBBrowserMaximumTitleLength = 72;
static const NSUInteger TBBrowserMaximumURLLength = 4096;
static const double TBBrowserMaximumStoredScrollOffset = 10000000.0;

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
        @"scrollY": @"0"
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
        @"scrollY": savedScrollY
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
            @"scrollY": [self validatedScrollOffsetString:item[@"scrollY"]]
        }];
        if (self.tabs.count >= TBBrowserMaximumTabs) break;
    }
}

- (void)insertBlankTab {
    NSString *identifier = [NSUUID UUID].UUIDString;
    [self.tabs addObject:@{@"id": identifier, @"title": @"New Tab", @"url": @"", @"scrollY": @"0"}];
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

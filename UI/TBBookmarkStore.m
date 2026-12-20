#import "TBBookmarkStore.h"

static NSString * const TBBookmarkDefaultsKey = @"TBBookmarks.v1";
static const NSUInteger TBBookmarkMaximumCount = 30;
static const NSUInteger TBBookmarkMaximumTitleLength = 48;
static const NSUInteger TBBookmarkMaximumURLLength = 4096;

@interface TBBookmarkStore ()
@property (nonatomic, strong) NSUserDefaults *userDefaults;
@end

@implementation TBBookmarkStore

- (instancetype)init {
    return [self initWithUserDefaults:[NSUserDefaults standardUserDefaults]];
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults {
    self = [super init];
    if (self) {
        _userDefaults = userDefaults ?: [NSUserDefaults standardUserDefaults];
    }
    return self;
}

- (NSURLComponents *)safeComponentsForURL:(NSURL *)url {
    if (!url || url.absoluteString.length == 0 || url.absoluteString.length > TBBookmarkMaximumURLLength) {
        return nil;
    }

    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    NSString *scheme = components.scheme.lowercaseString;
    BOOL isWebScheme = [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"];
    if (!components || !isWebScheme || components.host.length == 0 ||
        components.user.length > 0 || components.password.length > 0) {
        return nil;
    }
    static NSSet<NSString *> *sensitiveQueryNames;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sensitiveQueryNames = [NSSet setWithArray:@[
            @"access_token", @"refresh_token", @"id_token", @"token", @"auth",
            @"authorization", @"code", @"state", @"session", @"sessionid",
            @"password", @"passwd", @"secret", @"api_key", @"apikey",
            @"signature", @"sig", @"ticket", @"jwt", @"sso"
        ]];
    });
    for (NSURLQueryItem *item in components.queryItems) {
        if ([sensitiveQueryNames containsObject:item.name.lowercaseString]) return nil;
    }
    NSString *fragmentQuery = components.percentEncodedFragment;
    // Hash-router paths may precede the query; inspect from the first '?'.
    NSRange fragmentDelimiter = [fragmentQuery rangeOfString:@"?"];
    if (fragmentDelimiter.location != NSNotFound) {
        fragmentQuery = [fragmentQuery substringFromIndex:fragmentDelimiter.location + 1];
    }
    if (fragmentQuery.length > 0) {
        NSURLComponents *fragmentComponents = [NSURLComponents componentsWithString:
            [@"https://fragment.invalid/?" stringByAppendingString:fragmentQuery]];
        for (NSURLQueryItem *item in fragmentComponents.queryItems) {
            if ([sensitiveQueryNames containsObject:item.name.lowercaseString]) return nil;
        }
    }
    return components;
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)allBookmarks {
    id stored = [self.userDefaults objectForKey:TBBookmarkDefaultsKey];
    if (![stored isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<NSDictionary<NSString *, NSString *> *> *validBookmarks = [NSMutableArray array];
    NSMutableSet<NSString *> *seenURLs = [NSMutableSet set];
    for (id item in (NSArray *)stored) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        id titleValue = item[@"title"];
        id urlValue = item[@"url"];
        if (![titleValue isKindOfClass:[NSString class]] || ![urlValue isKindOfClass:[NSString class]]) continue;

        NSURL *url = [NSURL URLWithString:urlValue];
        NSURLComponents *components = [self safeComponentsForURL:url];
        if (!components || [seenURLs containsObject:urlValue]) continue;

        NSString *title = [titleValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (title.length == 0) title = components.host;
        if (title.length > TBBookmarkMaximumTitleLength) {
            title = [title substringToIndex:TBBookmarkMaximumTitleLength];
        }

        [seenURLs addObject:urlValue];
        [validBookmarks addObject:@{@"title": title, @"url": urlValue}];
        if (validBookmarks.count >= TBBookmarkMaximumCount) break;
    }
    return [validBookmarks copy];
}

- (BOOL)addBookmarkWithTitle:(NSString *)title URL:(NSURL *)url {
    NSURLComponents *components = [self safeComponentsForURL:url];
    if (!components) return NO;

    NSString *urlString = url.absoluteString;
    NSArray<NSDictionary<NSString *, NSString *> *> *current = [self allBookmarks];
    if (current.count >= TBBookmarkMaximumCount) return NO;

    for (NSDictionary<NSString *, NSString *> *bookmark in current) {
        if ([bookmark[@"url"] isEqualToString:urlString]) return NO;
    }

    NSString *cleanTitle = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanTitle.length == 0) cleanTitle = components.host;
    if (cleanTitle.length > TBBookmarkMaximumTitleLength) {
        cleanTitle = [cleanTitle substringToIndex:TBBookmarkMaximumTitleLength];
    }

    NSMutableArray *updated = [current mutableCopy];
    [updated insertObject:@{@"title": cleanTitle, @"url": urlString} atIndex:0];
    [self.userDefaults setObject:updated forKey:TBBookmarkDefaultsKey];
    return YES;
}

- (BOOL)removeBookmarkAtIndex:(NSUInteger)index {
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *updated = [[self allBookmarks] mutableCopy];
    if (index >= updated.count) return NO;

    [updated removeObjectAtIndex:index];
    [self.userDefaults setObject:updated forKey:TBBookmarkDefaultsKey];
    return YES;
}

@end

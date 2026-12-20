#import "TBHistoryStore.h"

static NSString * const TBHistoryDefaultsKey = @"TBHistory.v1";
static const NSUInteger TBHistoryMaximumCount = 100;
static const NSUInteger TBHistoryMaximumTitleLength = 72;
static const NSUInteger TBHistoryMaximumURLLength = 4096;

@interface TBHistoryStore ()
@property (nonatomic, strong) NSUserDefaults *userDefaults;
@end

@implementation TBHistoryStore

- (instancetype)init {
    return [self initWithUserDefaults:[NSUserDefaults standardUserDefaults]];
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults {
    self = [super init];
    if (self) _userDefaults = userDefaults ?: [NSUserDefaults standardUserDefaults];
    return self;
}

- (NSURLComponents *)safeComponentsForURL:(NSURL *)url {
    if (!url || url.absoluteString.length == 0 || url.absoluteString.length > TBHistoryMaximumURLLength) return nil;
    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    NSString *scheme = components.scheme.lowercaseString;
    BOOL isWeb = [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"];
    if (!components || !isWeb || components.host.length == 0 ||
        components.user.length > 0 || components.password.length > 0) return nil;

    // Avoid persisting common authentication and one-time secret parameters in local history.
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
        NSString *name = item.name.lowercaseString;
        if ([sensitiveQueryNames containsObject:name]) return nil;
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

- (NSArray<NSDictionary<NSString *, id> *> *)allHistory {
    id stored = [self.userDefaults objectForKey:TBHistoryDefaultsKey];
    if (![stored isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray *result = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (id item in (NSArray *)stored) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        id titleValue = item[@"title"], urlValue = item[@"url"], dateValue = item[@"visitedAt"];
        if (![titleValue isKindOfClass:[NSString class]] ||
            ![urlValue isKindOfClass:[NSString class]] ||
            ![dateValue isKindOfClass:[NSNumber class]]) continue;
        NSURL *url = [NSURL URLWithString:urlValue];
        NSURLComponents *components = [self safeComponentsForURL:url];
        if (!components || [seen containsObject:urlValue]) continue;
        NSString *title = [titleValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (title.length == 0) title = components.host;
        if (title.length > TBHistoryMaximumTitleLength) title = [title substringToIndex:TBHistoryMaximumTitleLength];
        [seen addObject:urlValue];
        [result addObject:@{@"title":title, @"url":urlValue, @"visitedAt":dateValue}];
        if (result.count == TBHistoryMaximumCount) break;
    }
    return [result copy];
}

- (BOOL)recordTitle:(NSString *)title URL:(NSURL *)url {
    NSURLComponents *components = [self safeComponentsForURL:url];
    if (!components) return NO;
    NSString *urlString = url.absoluteString;
    NSMutableArray *entries = [[self allHistory] mutableCopy];
    NSIndexSet *duplicates = [entries indexesOfObjectsPassingTest:^BOOL(NSDictionary *entry, NSUInteger idx, BOOL *stop) {
        return [entry[@"url"] isEqualToString:urlString];
    }];
    if (duplicates.count) [entries removeObjectsAtIndexes:duplicates];
    NSString *cleanTitle = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanTitle.length == 0) cleanTitle = components.host;
    if (cleanTitle.length > TBHistoryMaximumTitleLength) cleanTitle = [cleanTitle substringToIndex:TBHistoryMaximumTitleLength];
    [entries insertObject:@{@"title":cleanTitle, @"url":urlString, @"visitedAt":@([[NSDate date] timeIntervalSince1970])} atIndex:0];
    if (entries.count > TBHistoryMaximumCount) [entries removeObjectsInRange:NSMakeRange(TBHistoryMaximumCount, entries.count - TBHistoryMaximumCount)];
    [self.userDefaults setObject:entries forKey:TBHistoryDefaultsKey];
    return YES;
}

- (void)clearHistory {
    [self.userDefaults removeObjectForKey:TBHistoryDefaultsKey];
}

@end

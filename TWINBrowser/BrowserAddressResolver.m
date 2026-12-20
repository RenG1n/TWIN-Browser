#import "BrowserAddressResolver.h"

static BOOL TWINIsValidWebURL(NSURL *URL) {
    if (!URL || URL.host.length == 0) return NO;

    NSString *scheme = URL.scheme.lowercaseString;
    if (scheme.length == 0 || (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"])) return NO;
    if (URL.user.length > 0 || URL.password.length > 0) return NO;

    NSNumber *port = URL.port;
    if (port && (port.integerValue < 1 || port.integerValue > 65535)) return NO;
    return YES;
}

@implementation BrowserAddressResolver

+ (NSArray<NSString *> *)supportedSearchEngines {
    return @[@"Google", @"Bing", @"DuckDuckGo", @"Brave", @"Ecosia", @"Yandex", @"Startpage", @"Qwant", @"Yahoo"];
}

+ (NSDictionary<NSString *, NSString *> *)homePages {
    return @{
        @"Google": @"https://www.google.com",
        @"Bing": @"https://www.bing.com",
        @"DuckDuckGo": @"https://duckduckgo.com",
        @"Brave": @"https://search.brave.com",
        @"Ecosia": @"https://www.ecosia.org",
        @"Yandex": @"https://yandex.com",
        @"Startpage": @"https://www.startpage.com",
        @"Qwant": @"https://www.qwant.com",
        @"Yahoo": @"https://search.yahoo.com"
    };
}

+ (NSDictionary<NSString *, NSString *> *)searchPages {
    return @{
        @"Google": @"https://www.google.com/search",
        @"Bing": @"https://www.bing.com/search",
        @"DuckDuckGo": @"https://duckduckgo.com/",
        @"Brave": @"https://search.brave.com/search",
        @"Ecosia": @"https://www.ecosia.org/search",
        @"Yandex": @"https://yandex.com/search/",
        // Startpage documents this GET search string for browser address bars.
        @"Startpage": @"https://www.startpage.com/sp/search",
        @"Qwant": @"https://www.qwant.com/",
        @"Yahoo": @"https://search.yahoo.com/search"
    };
}

+ (NSDictionary<NSString *, NSString *> *)queryParameters {
    return @{
        @"Yandex": @"text",
        @"Startpage": @"query",
        @"Yahoo": @"p"
    };
}

+ (NSURL *)homeURLForSearchEngine:(NSString *)searchEngine {
    NSString *URLString = [self homePages][searchEngine] ?: [self homePages][@"Google"];
    return [NSURL URLWithString:URLString];
}

+ (NSURL *)searchURLForQuery:(NSString *)query searchEngine:(NSString *)searchEngine {
    NSString *URLString = [self searchPages][searchEngine] ?: [self searchPages][@"Google"];
    NSURLComponents *components = [NSURLComponents componentsWithString:URLString];
    NSString *parameter = [self queryParameters][searchEngine] ?: @"q";
    components.queryItems = @[[NSURLQueryItem queryItemWithName:parameter value:query]];
    return components.URL;
}

+ (NSURL *)URLForAddress:(NSString *)input searchEngine:(NSString *)searchEngine {
    NSString *value = [input stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length == 0) return nil;

    BOOL hasExplicitScheme = [value rangeOfString:@"^[A-Za-z][A-Za-z0-9+.-]*://" options:NSRegularExpressionSearch].location != NSNotFound;
    if (hasExplicitScheme) {
        NSURL *URL = [NSURL URLWithString:value];
        if (!TWINIsValidWebURL(URL)) return nil;
        return URL;
    }

    BOOL containsWhitespace = [value rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound;
    NSString *lowercaseValue = value.lowercaseString;
    BOOL isLocalhostAuthority =
        [lowercaseValue isEqualToString:@"localhost"] ||
        [lowercaseValue hasPrefix:@"localhost:"] ||
        [lowercaseValue hasPrefix:@"localhost/"] ||
        [lowercaseValue hasPrefix:@"localhost?"] ||
        [lowercaseValue hasPrefix:@"localhost#"];
    BOOL isBracketedIPv6Address =
        [value hasPrefix:@"["] &&
        [value rangeOfString:@"]"].location != NSNotFound &&
        [value containsString:@":"];
    BOOL looksLikeHost = !containsWhitespace &&
        ([value containsString:@"."] || isLocalhostAuthority || isBracketedIPv6Address);
    if (looksLikeHost) {
        NSURL *URL = [NSURL URLWithString:[@"https://" stringByAppendingString:value]];
        if (!TWINIsValidWebURL(URL)) return nil;
        return URL;
    }

    return [self searchURLForQuery:value searchEngine:searchEngine];
}

@end

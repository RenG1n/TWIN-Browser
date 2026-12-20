#import "BrowserAddressResolver.h"

@implementation BrowserAddressResolver

+ (NSArray<NSString *> *)supportedSearchEngines {
    return @[@"Google", @"Bing", @"DuckDuckGo", @"Brave", @"Ecosia", @"Yandex"];
}

+ (NSDictionary<NSString *, NSString *> *)homePages {
    return @{
        @"Google": @"https://www.google.com",
        @"Bing": @"https://www.bing.com",
        @"DuckDuckGo": @"https://duckduckgo.com",
        @"Brave": @"https://search.brave.com",
        @"Ecosia": @"https://www.ecosia.org",
        @"Yandex": @"https://yandex.com"
    };
}

+ (NSDictionary<NSString *, NSString *> *)searchPages {
    return @{
        @"Google": @"https://www.google.com/search",
        @"Bing": @"https://www.bing.com/search",
        @"DuckDuckGo": @"https://duckduckgo.com/",
        @"Brave": @"https://search.brave.com/search",
        @"Ecosia": @"https://www.ecosia.org/search",
        @"Yandex": @"https://yandex.com/search/"
    };
}

+ (NSURL *)homeURLForSearchEngine:(NSString *)searchEngine {
    NSString *URLString = [self homePages][searchEngine] ?: [self homePages][@"Google"];
    return [NSURL URLWithString:URLString];
}

+ (NSURL *)searchURLForQuery:(NSString *)query searchEngine:(NSString *)searchEngine {
    NSString *URLString = [self searchPages][searchEngine] ?: [self searchPages][@"Google"];
    NSURLComponents *components = [NSURLComponents componentsWithString:URLString];
    NSString *parameter = [searchEngine isEqualToString:@"Yandex"] ? @"text" : @"q";
    components.queryItems = @[[NSURLQueryItem queryItemWithName:parameter value:query]];
    return components.URL;
}

+ (NSURL *)URLForAddress:(NSString *)input searchEngine:(NSString *)searchEngine {
    NSString *value = [input stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length == 0) return nil;

    BOOL hasExplicitScheme = [value rangeOfString:@"^[A-Za-z][A-Za-z0-9+.-]*://" options:NSRegularExpressionSearch].location != NSNotFound;
    if (hasExplicitScheme) {
        NSURL *URL = [NSURL URLWithString:value];
        NSString *scheme = URL.scheme.lowercaseString;
        if (!URL.host.length || ![@[@"http", @"https"] containsObject:scheme]) return nil;
        return URL;
    }

    BOOL containsWhitespace = [value rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound;
    NSString *lowercaseValue = value.lowercaseString;
    BOOL looksLikeHost = !containsWhitespace &&
        ([value containsString:@"."] || [lowercaseValue hasPrefix:@"localhost"] || [value hasPrefix:@"["]);
    if (looksLikeHost) {
        NSURL *URL = [NSURL URLWithString:[@"https://" stringByAppendingString:value]];
        if (!URL.host.length || ![@[@"http", @"https"] containsObject:URL.scheme.lowercaseString]) return nil;
        return URL;
    }

    return [self searchURLForQuery:value searchEngine:searchEngine];
}

@end

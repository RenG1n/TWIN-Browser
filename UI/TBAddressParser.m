#import "TBAddressParser.h"

@implementation TBAddressParser

- (NSURL *)URLForInput:(NSString *)input
          searchEngine:(NSString *)searchEngine
                  kind:(TBAddressInputKind *)kind {
    if (kind) *kind = TBAddressInputKindInvalid;

    NSString *value = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (value.length == 0) return nil;

    if ([self containsControlCharacters:value]) return nil;

    BOOL isPortNotation = [self looksLikeHostWithPort:value];
    BOOL hasExplicitScheme = [self hasExplicitScheme:value] && !isPortNotation;
    BOOL hasWhitespace = [value rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound;

    if (hasExplicitScheme) {
        NSURLComponents *components = [NSURLComponents componentsWithString:value];
        NSString *scheme = components.scheme.lowercaseString;
        if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return nil;
        if (components.host.length == 0 || !components.URL) return nil;
        if (kind) *kind = TBAddressInputKindURL;
        return components.URL;
    }

    BOOL looksLikeAddress = [value containsString:@"."] ||
        [value containsString:@"/"] ||
        [value containsString:@"?"] ||
        [value containsString:@"#"] ||
        isPortNotation ||
        [value.lowercaseString isEqualToString:@"localhost"] ||
        [value.lowercaseString hasPrefix:@"www."] ||
        [value hasPrefix:@"["];

    if (hasWhitespace || !looksLikeAddress) {
        NSURL *searchURL = [self searchURLForText:value searchEngine:searchEngine];
        if (searchURL && kind) *kind = TBAddressInputKindSearch;
        return searchURL;
    }

    NSString *candidate = [@"https://" stringByAppendingString:value];
    NSURLComponents *components = [NSURLComponents componentsWithString:candidate];
    if (!components || components.host.length == 0) return nil;

    NSString *scheme = components.scheme.lowercaseString;
    if (![scheme isEqualToString:@"https"] || !components.URL) return nil;

    if (kind) *kind = TBAddressInputKindURL;
    return components.URL;
}

- (NSURL *)searchURLForText:(NSString *)text searchEngine:(NSString *)searchEngine {
    BOOL useYandex = [searchEngine isEqualToString:@"Yandex"];
    NSURLComponents *components = [NSURLComponents componentsWithString:
        useYandex ? @"https://yandex.com/search/" : @"https://www.google.com/search"];
    if (!components) return nil;

    NSString *parameter = useYandex ? @"text" : @"q";
    components.queryItems = @[[NSURLQueryItem queryItemWithName:parameter value:text]];
    return components.URL;
}

- (BOOL)hasExplicitScheme:(NSString *)value {
    NSRange colon = [value rangeOfString:@":"];
    if (colon.location == NSNotFound || colon.location == 0) return NO;

    NSString *prefix = [value substringToIndex:colon.location];
    unichar first = [prefix characterAtIndex:0];
    if (![[NSCharacterSet letterCharacterSet] characterIsMember:first]) return NO;

    NSCharacterSet *validSchemeCharacters = [NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+.-"];
    return [prefix rangeOfCharacterFromSet:[validSchemeCharacters invertedSet]].location == NSNotFound;
}

- (BOOL)looksLikeHostWithPort:(NSString *)value {
    NSRange colon = [value rangeOfString:@":"];
    if (colon.location == NSNotFound || colon.location == 0 || colon.location + 1 >= value.length) return NO;

    NSString *prefix = [[value substringToIndex:colon.location] lowercaseString];
    NSString *suffix = [value substringFromIndex:colon.location + 1];
    if ([prefix isEqualToString:@"http"] || [prefix isEqualToString:@"https"]) return NO;

    unichar firstSuffixCharacter = [suffix characterAtIndex:0];
    return [[NSCharacterSet decimalDigitCharacterSet] characterIsMember:firstSuffixCharacter];
}

- (BOOL)containsControlCharacters:(NSString *)value {
    return [value rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound;
}

@end

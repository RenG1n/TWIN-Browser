#import "TBAddressParser.h"

@implementation TBAddressParser

- (NSURL *)URLForInput:(NSString *)input
          searchEngine:(NSString *)searchEngine
                  kind:(TBAddressInputKind *)kind {
    if (kind) *kind = TBAddressInputKindInvalid;

    NSString *value = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (value.length == 0 || [self containsControlCharacters:value]) return nil;

    BOOL hasExplicitScheme = [self hasExplicitScheme:value];
    NSString *typedScheme = hasExplicitScheme
        ? [[value substringToIndex:[value rangeOfString:@":"].location] lowercaseString]
        : @"";

    // Never reinterpret executable, local-file, or non-web URI schemes as host:port.
    if ([self isBlockedScheme:typedScheme]) return nil;

    BOOL isPortNotation = [self looksLikeHostWithPort:value];
    BOOL hasURISeparator = [value containsString:@"://"];
    BOOL isHTTPFamilyScheme = [typedScheme isEqualToString:@"http"] || [typedScheme isEqualToString:@"https"];
    BOOL shouldParseAsScheme = hasExplicitScheme && !isPortNotation && (isHTTPFamilyScheme || hasURISeparator);
    BOOL looksLikeSearchOperator = hasExplicitScheme && !isPortNotation && !hasURISeparator;
    BOOL hasWhitespace = [value rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound;

    if (shouldParseAsScheme) {
        NSURLComponents *components = [NSURLComponents componentsWithString:value];
        NSString *scheme = components.scheme.lowercaseString;
        if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return nil;
        if (components.host.length == 0 || components.user.length > 0 || components.password.length > 0 ||
            ![self hasValidPort:components.port] || !components.URL) return nil;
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

    if (hasWhitespace || !looksLikeAddress || looksLikeSearchOperator) {
        NSURL *searchURL = [self searchURLForText:value searchEngine:searchEngine];
        if (searchURL && kind) *kind = TBAddressInputKindSearch;
        return searchURL;
    }

    NSURLComponents *components = [NSURLComponents componentsWithString:[@"https://" stringByAppendingString:value]];
    if (!components || components.host.length == 0 || components.user.length > 0 || components.password.length > 0 ||
        ![self hasValidPort:components.port] || !components.URL) return nil;

    if (kind) *kind = TBAddressInputKindURL;
    return components.URL;
}

- (BOOL)isSupportedWebNavigationURL:(NSURL *)url {
    NSString *scheme = url.scheme.lowercaseString;
    return url.host.length > 0 && url.user.length == 0 && url.password.length == 0 &&
        ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]);
}

- (BOOL)isSafeToShareURL:(NSURL *)url {
    if (![self isSupportedWebNavigationURL:url]) return NO;

    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if (!components) return NO;

    // Do not hand authentication or one-time values to the system share sheet.
    static NSSet<NSString *> *sensitiveParameterNames;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sensitiveParameterNames = [NSSet setWithArray:@[
            @"access_token", @"refresh_token", @"id_token", @"token", @"auth",
            @"authorization", @"code", @"state", @"session", @"sessionid",
            @"password", @"passwd", @"secret", @"api_key", @"apikey",
            @"signature", @"sig", @"ticket", @"jwt", @"sso"
        ]];
    });

    for (NSURLQueryItem *item in components.queryItems) {
        if ([sensitiveParameterNames containsObject:item.name.lowercaseString]) return NO;
    }

    NSString *fragmentQuery = components.percentEncodedFragment;
    // Parse from the first query delimiter so a later '?' cannot hide an earlier secret key.
    NSRange questionMark = [fragmentQuery rangeOfString:@"?"];
    if (questionMark.location != NSNotFound) {
        fragmentQuery = [fragmentQuery substringFromIndex:questionMark.location + 1];
    }
    if ([fragmentQuery hasPrefix:@"?"]) {
        fragmentQuery = [fragmentQuery substringFromIndex:1];
    }
    if (fragmentQuery.length > 0) {
        NSURLComponents *fragmentComponents = [NSURLComponents componentsWithString:
            [@"https://fragment.invalid/?" stringByAppendingString:fragmentQuery]];
        for (NSURLQueryItem *item in fragmentComponents.queryItems) {
            if ([sensitiveParameterNames containsObject:item.name.lowercaseString]) return NO;
        }
    }

    return YES;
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

- (BOOL)isBlockedScheme:(NSString *)scheme {
    if (scheme.length == 0) return NO;
    static NSArray<NSString *> *blockedSchemes;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        blockedSchemes = @[@"javascript", @"data", @"file", @"ftp", @"mailto", @"tel",
                           @"blob", @"about", @"intent", @"itms-services"];
    });
    return [blockedSchemes containsObject:scheme];
}

- (BOOL)looksLikeHostWithPort:(NSString *)value {
    NSRange colon = [value rangeOfString:@":"];
    if (colon.location == NSNotFound || colon.location == 0 || colon.location + 1 >= value.length) return NO;

    NSString *prefix = [[value substringToIndex:colon.location] lowercaseString];
    if ([prefix isEqualToString:@"http"] || [prefix isEqualToString:@"https"]) return NO;

    NSString *suffix = [value substringFromIndex:colon.location + 1];
    NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
    NSUInteger digitCount = 0;
    while (digitCount < suffix.length &&
           [digits characterIsMember:[suffix characterAtIndex:digitCount]]) {
        digitCount++;
    }
    if (digitCount == 0) return NO;

    // Accept a path, query, or fragment after the port (e.g. localhost:8080/status).
    if (digitCount == suffix.length) return YES;
    unichar delimiter = [suffix characterAtIndex:digitCount];
    return delimiter == '/' || delimiter == '?' || delimiter == '#';
}

- (BOOL)hasValidPort:(NSNumber *)port {
    if (!port) return YES;
    NSInteger value = port.integerValue;
    return value >= 1 && value <= 65535;
}

- (BOOL)containsControlCharacters:(NSString *)value {
    return [value rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound;
}

@end

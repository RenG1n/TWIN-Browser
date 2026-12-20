#import "BrowserNavigationPolicy.h"

@implementation BrowserNavigationPolicy

+ (BrowserNavigationPolicyDisposition)dispositionForURL:(NSURL *)URL {
    if (![URL isKindOfClass:NSURL.class]) return BrowserNavigationPolicyDispositionCancel;

    NSString *scheme = URL.scheme.lowercaseString;
    if (scheme.length == 0) return BrowserNavigationPolicyDispositionCancel;
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) {
        if (URL.host.length == 0 || URL.user.length > 0 || URL.password.length > 0) {
            return BrowserNavigationPolicyDispositionCancel;
        }
        NSNumber *port = URL.port;
        if (port && (port.integerValue < 1 || port.integerValue > 65535)) {
            return BrowserNavigationPolicyDispositionCancel;
        }
        return BrowserNavigationPolicyDispositionAllowInWebView;
    }

    NSSet<NSString *> *externalSchemes = [NSSet setWithArray:@[@"tel", @"mailto", @"sms", @"facetime"]];
    if ([externalSchemes containsObject:scheme]) {
        return BrowserNavigationPolicyDispositionOpenExternally;
    }

    return BrowserNavigationPolicyDispositionCancel;
}

@end

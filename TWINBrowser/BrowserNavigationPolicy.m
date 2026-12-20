#import "BrowserNavigationPolicy.h"

@implementation BrowserNavigationPolicy

+ (BrowserNavigationPolicyDisposition)dispositionForURL:(NSURL *)URL {
    NSString *scheme = URL.scheme.lowercaseString;
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) {
        return BrowserNavigationPolicyDispositionAllowInWebView;
    }

    NSSet<NSString *> *externalSchemes = [NSSet setWithArray:@[@"tel", @"mailto", @"sms", @"facetime"]];
    if ([externalSchemes containsObject:scheme]) {
        return BrowserNavigationPolicyDispositionOpenExternally;
    }

    return BrowserNavigationPolicyDispositionCancel;
}

@end

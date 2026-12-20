#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, BrowserNavigationPolicyDisposition) {
    BrowserNavigationPolicyDispositionCancel = 0,
    BrowserNavigationPolicyDispositionAllowInWebView,
    BrowserNavigationPolicyDispositionOpenExternally
};

@interface BrowserNavigationPolicy : NSObject

/// Allows only ordinary web URLs inside WKWebView, delegates known communication
/// links to iOS, and blocks unsupported or potentially executable URL schemes.
+ (BrowserNavigationPolicyDisposition)dispositionForURL:(NSURL *)URL;

@end

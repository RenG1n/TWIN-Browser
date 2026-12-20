#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, BrowserSiteKind) {
    BrowserSiteKindOther = 0,
    BrowserSiteKindYouTube,
    BrowserSiteKindTwitch
};

@interface BrowserSiteCompatibility : NSObject

/// Identifies known video platforms by hostname without matching lookalike domains.
+ (BrowserSiteKind)siteKindForURL:(NSURL *)URL;

/// Applies only compatibility redirects backed by the current legacy-WebKit policy.
/// Twitch is intentionally not rewritten until a tested destination is established.
+ (NSURL *)compatibleURLForURL:(NSURL *)URL systemMajorVersion:(NSInteger)systemMajorVersion;

@end

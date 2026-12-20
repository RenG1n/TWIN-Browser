#import "BrowserSiteCompatibility.h"

static BOOL TWINHostMatchesDomain(NSString *host, NSString *domain) {
    if (host.length == 0 || domain.length == 0) return NO;

    NSString *normalizedHost = host.lowercaseString;
    return [normalizedHost isEqualToString:domain] ||
           [normalizedHost hasSuffix:[@"." stringByAppendingString:domain]];
}

@implementation BrowserSiteCompatibility

+ (BrowserSiteKind)siteKindForURL:(NSURL *)URL {
    NSString *host = URL.host.lowercaseString;
    if (TWINHostMatchesDomain(host, @"youtube.com")) return BrowserSiteKindYouTube;
    if (TWINHostMatchesDomain(host, @"twitch.tv")) return BrowserSiteKindTwitch;
    return BrowserSiteKindOther;
}

+ (NSURL *)compatibleURLForURL:(NSURL *)URL systemMajorVersion:(NSInteger)systemMajorVersion {
    if (!URL || systemMajorVersion >= 13) return URL;

    NSString *scheme = URL.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return URL;

    NSString *host = URL.host.lowercaseString;
    BOOL isLegacyYouTubeHost = [host isEqualToString:@"youtube.com"] ||
                               [host isEqualToString:@"www.youtube.com"];
    if (!isLegacyYouTubeHost) return URL;

    NSURLComponents *components = [NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO];
    components.host = @"m.youtube.com";
    return components.URL ?: URL;
}

+ (NSURL *)compatibleURLForNavigationURL:(NSURL *)URL
                       systemMajorVersion:(NSInteger)systemMajorVersion
                              isMainFrame:(BOOL)isMainFrame {
    if (!isMainFrame) return URL;
    return [self compatibleURLForURL:URL systemMajorVersion:systemMajorVersion];
}

@end

#import "TBCompatibilityManager.h"

@implementation TBCompatibilityProfile
@end

@implementation TBCompatibilityManager

- (instancetype)init {
    self = [super init];
    if (self) _siteDetector = [[TBSiteDetector alloc] init];
    return self;
}

- (TBCompatibilityProfile *)profileForURL:(NSURL *)url {
    TBSiteKind kind = [self.siteDetector siteKindForURL:url];
    TBCompatibilityProfile *profile = [[TBCompatibilityProfile alloc] init];
    profile.siteKind = kind;
    profile.siteName = [self.siteDetector displayNameForSiteKind:kind];
    profile.profileVersion = @"0.1.0";
    profile.strategy = @"system-webkit";
    profile.hasTestedAdaptation = NO;

    switch (kind) {
        case TBSiteKindGoogle:
            profile.knownLimitations = @"Uses the mobile-compatible site where available. No JavaScript compatibility patches are enabled.";
            break;
        case TBSiteKindYandex:
            profile.knownLimitations = @"Uses the site's own responsive layout. No JavaScript compatibility patches are enabled.";
            break;
        case TBSiteKindYouTube:
            profile.knownLimitations = @"Modern player features and codecs may be unavailable in iOS 12 WebKit.";
            break;
        case TBSiteKindTwitch:
            profile.knownLimitations = @"Modern Twitch web playback may be unsupported by iOS 12 WebKit.";
            break;
        case TBSiteKindUnknown:
        default:
            profile.knownLimitations = @"No site-specific profile is available; using unmodified system WebKit.";
            break;
    }
    return profile;
}

- (void)prepareWebView:(WKWebView *)webView forURL:(NSURL *)url {
    if (!webView || !url) return;
    TBCompatibilityProfile *profile = [self profileForURL:url];
    // Deliberately do not rewrite page JavaScript or user-agent globally.
    // Site adaptations will be added only after a reproducible compatibility
    // failure has been documented for a specific profile.
    NSLog(@"[TWIN Compatibility] %@ | profile %@ | strategy %@ | tested adaptation: %@ | %@",
          profile.siteName,
          profile.profileVersion,
          profile.strategy,
          profile.hasTestedAdaptation ? @"yes" : @"no",
          profile.knownLimitations);
}

@end

#import "TBCompatibilityManager.h"

@implementation TBCompatibilityProfile
@end

@implementation TBCompatibilityManager

- (instancetype)init {
    self = [super init];
    if (self) _siteDetector = [[TBSiteDetector alloc] init];
    return self;
}

- (NSDictionary *)profileDefinitions {
    NSURL *profileURL = [[NSBundle mainBundle] URLForResource:@"SiteProfiles" withExtension:@"json"];
    if (!profileURL) {
        NSLog(@"[TWIN Compatibility] SiteProfiles.json is missing; using safe defaults.");
        return @{};
    }

    NSData *data = [NSData dataWithContentsOfURL:profileURL];
    if (!data) return @{};

    NSError *error = nil;
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (error || ![root isKindOfClass:[NSDictionary class]]) {
        NSLog(@"[TWIN Compatibility] Could not parse SiteProfiles.json: %@", error);
        return @{};
    }

    NSDictionary *profiles = root[@"profiles"];
    return [profiles isKindOfClass:[NSDictionary class]] ? profiles : @{};
}

- (NSString *)profileKeyForSiteKind:(TBSiteKind)kind {
    switch (kind) {
        case TBSiteKindGoogle: return @"google";
        case TBSiteKindYandex: return @"yandex";
        case TBSiteKindYouTube: return @"youtube";
        case TBSiteKindTwitch: return @"twitch";
        case TBSiteKindUnknown:
        default: return @"unknown";
    }
}

- (TBCompatibilityProfile *)profileForURL:(NSURL *)url {
    TBSiteKind kind = [self.siteDetector siteKindForURL:url];
    NSDictionary *definitions = [self profileDefinitions];
    NSDictionary *definition = definitions[[self profileKeyForSiteKind:kind]];
    if (![definition isKindOfClass:[NSDictionary class]]) definition = @{};

    TBCompatibilityProfile *profile = [[TBCompatibilityProfile alloc] init];
    profile.siteKind = kind;
    profile.siteName = [definition[@"name"] isKindOfClass:[NSString class]]
        ? definition[@"name"] : [self.siteDetector displayNameForSiteKind:kind];
    profile.profileVersion = [definition[@"version"] isKindOfClass:[NSString class]]
        ? definition[@"version"] : @"0.1.0";
    profile.strategy = [definition[@"strategy"] isKindOfClass:[NSString class]]
        ? definition[@"strategy"] : @"system-webkit";
    profile.knownLimitations = [definition[@"limitations"] isKindOfClass:[NSString class]]
        ? definition[@"limitations"] : @"No tested site-specific adaptation is available.";
    profile.hasTestedAdaptation = [definition[@"testedAdaptation"] respondsToSelector:@selector(boolValue)]
        ? [definition[@"testedAdaptation"] boolValue] : NO;
    return profile;
}

- (void)prepareWebView:(WKWebView *)webView forURL:(NSURL *)url {
    if (!webView || !url) return;
    TBCompatibilityProfile *profile = [self profileForURL:url];
    // Do not rewrite page JavaScript or the user agent globally.
    // Add a site patch only after a reproducible failure and a targeted test.
    NSLog(@"[TWIN Compatibility] %@ | profile %@ | strategy %@ | tested adaptation: %@ | %@",
          profile.siteName,
          profile.profileVersion,
          profile.strategy,
          profile.hasTestedAdaptation ? @"yes" : @"no",
          profile.knownLimitations);
}

@end

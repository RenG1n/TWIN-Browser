#import "TBCompatibilityManager.h"

@interface TBCompatibilityManager ()
@property (nonatomic, strong) NSDictionary *cachedProfileDefinitions;
@end

@implementation TBCompatibilityProfile
@end

@implementation TBCompatibilityManager

- (instancetype)init {
    self = [super init];
    if (self) _siteDetector = [[TBSiteDetector alloc] init];
    return self;
}

- (NSDictionary *)profileDefinitions {
    if (self.cachedProfileDefinitions) return self.cachedProfileDefinitions;

    NSDictionary *loadedProfiles = @{};
    NSURL *profileURL = [[NSBundle mainBundle] URLForResource:@"SiteProfiles" withExtension:@"json"];
    if (!profileURL) {
        NSLog(@"[TWIN Compatibility] SiteProfiles.json is missing; using safe defaults.");
        self.cachedProfileDefinitions = loadedProfiles;
        return loadedProfiles;
    }

    NSData *data = [NSData dataWithContentsOfURL:profileURL];
    if (!data) {
        self.cachedProfileDefinitions = loadedProfiles;
        return loadedProfiles;
    }

    NSError *error = nil;
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (error || ![root isKindOfClass:[NSDictionary class]]) {
        NSLog(@"[TWIN Compatibility] Could not parse SiteProfiles.json: %@", error);
        self.cachedProfileDefinitions = loadedProfiles;
        return loadedProfiles;
    }

    id schemaVersion = root[@"schemaVersion"];
    if (![schemaVersion isKindOfClass:[NSNumber class]] || [schemaVersion integerValue] != 1) {
        NSLog(@"[TWIN Compatibility] Unsupported or missing site profile schema version.");
        self.cachedProfileDefinitions = loadedProfiles;
        return loadedProfiles;
    }

    NSDictionary *profiles = root[@"profiles"];
    if ([profiles isKindOfClass:[NSDictionary class]]) loadedProfiles = profiles;

    // The profile file is bundled with the app and immutable at runtime.
    // Cache it to avoid synchronous file reads on every navigation.
    self.cachedProfileDefinitions = loadedProfiles;
    return loadedProfiles;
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

- (void)diagnoseWebView:(WKWebView *)webView
             completion:(void (^)(NSDictionary * _Nullable capabilities))completion {
    if (!webView) {
        if (completion) completion(nil);
        return;
    }

    // ES5-only feature detection keeps this diagnostic compatible with older WebKit.
    // It reads browser capabilities only; it does not inspect page content or alter the page.
    NSString *script =
        @"(function () {"
         "var video = document.createElement('video');"
         "var canPlay = video && typeof video.canPlayType === 'function';"
         "var mediaSource = window.MediaSource;"
         "var supportsMSEH264 = !!(mediaSource && typeof mediaSource.isTypeSupported === 'function' && "
             "mediaSource.isTypeSupported('video/mp4; codecs=\"avc1.42E01E\"'));"
         "var webgl = false;"
         "var localStorageAvailable = false;"
         "var sessionStorageAvailable = false;"
         "try { var canvas = document.createElement('canvas'); webgl = !!(canvas.getContext && "
             "(canvas.getContext('webgl') || canvas.getContext('experimental-webgl'))); } catch (e) { webgl = false; }"
         "try { localStorageAvailable = !!window.localStorage; } catch (e) { localStorageAvailable = false; }"
         "try { sessionStorageAvailable = !!window.sessionStorage; } catch (e) { sessionStorageAvailable = false; }"
         "return {"
             "fetch: typeof window.fetch === 'function',"
             "promise: typeof window.Promise === 'function',"
             "urlSearchParams: typeof window.URLSearchParams === 'function',"
             "webAssembly: typeof window.WebAssembly !== 'undefined',"
             "intersectionObserver: typeof window.IntersectionObserver === 'function',"
             "resizeObserver: typeof window.ResizeObserver === 'function',"
             "mutationObserver: typeof window.MutationObserver === 'function',"
             "requestAnimationFrame: typeof window.requestAnimationFrame === 'function',"
             "cssSupports: !!(window.CSS && typeof window.CSS.supports === 'function'),"
             "historyPushState: !!(window.history && typeof window.history.pushState === 'function'),"
             "webgl: webgl,"
             "localStorage: localStorageAvailable,"
             "sessionStorage: sessionStorageAvailable,"
             "serviceWorker: !!(navigator.serviceWorker),"
             "indexedDB: typeof window.indexedDB !== 'undefined',"
             "mediaSource: typeof mediaSource !== 'undefined',"
             "mseH264: supportsMSEH264,"
             "hls: canPlay ? video.canPlayType('application/vnd.apple.mpegurl') : '',"
             "mp4: canPlay ? video.canPlayType('video/mp4; codecs=\"avc1.42E01E\"') : ''"
         "};"
        "})()";

    [webView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        if (error || ![result isKindOfClass:[NSDictionary class]]) {
            NSLog(@"[TWIN WebKit] Capability check unavailable: %@", error.localizedDescription ?: @"invalid result");
            if (completion) completion(nil);
            return;
        }

        NSDictionary *report = (NSDictionary *)result;
        NSString *hls = [report[@"hls"] isKindOfClass:[NSString class]] ? report[@"hls"] : @"";
        NSString *mp4 = [report[@"mp4"] isKindOfClass:[NSString class]] ? report[@"mp4"] : @"";
        NSLog(@"[TWIN WebKit] fetch:%@ | MutationObserver:%@ | ResizeObserver:%@ | WebGL:%@ | MSE:%@ | MSE H.264:%@ | HLS:%@ | MP4:%@",
              [report[@"fetch"] boolValue] ? @"yes" : @"no",
              [report[@"mutationObserver"] boolValue] ? @"yes" : @"no",
              [report[@"resizeObserver"] boolValue] ? @"yes" : @"no",
              [report[@"webgl"] boolValue] ? @"yes" : @"no",
              [report[@"mediaSource"] boolValue] ? @"yes" : @"no",
              [report[@"mseH264"] boolValue] ? @"yes" : @"no",
              hls.length ? hls : @"no",
              mp4.length ? mp4 : @"no");

        if (completion) completion(report);
    }];
}

@end

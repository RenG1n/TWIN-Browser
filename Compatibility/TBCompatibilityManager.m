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

- (BOOL)reportedBoolean:(NSDictionary *)report key:(NSString *)key {
    id value = report[key];
    return [value respondsToSelector:@selector(boolValue)] && [value boolValue];
}

- (BOOL)hasNonEmptyDeclaration:(NSDictionary *)report key:(NSString *)key {
    id value = report[key];
    return [value isKindOfClass:[NSString class]] &&
        [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0;
}

- (NSArray<NSString *> *)potentialLimitationsForReport:(NSDictionary *)report
                                                profile:(TBCompatibilityProfile *)profile {
    if (![report isKindOfClass:[NSDictionary class]] || !profile) return @[];

    NSMutableArray<NSString *> *warnings = [NSMutableArray array];
    if (![self reportedBoolean:report key:@"fetch"]) {
        [warnings addObject:@"Fetch API is not declared. Some modern site requests may fail."];
    }
    if (![self reportedBoolean:report key:@"promise"]) {
        [warnings addObject:@"Promise is not declared. Modern site scripts may fail before the player starts."];
    }
    if (![self reportedBoolean:report key:@"urlSearchParams"]) {
        [warnings addObject:@"URLSearchParams is not declared. Sites using it may need a compatibility path."];
    }

    BOOL isStreamingSite = profile.siteKind == TBSiteKindYouTube || profile.siteKind == TBSiteKindTwitch;
    if (isStreamingSite) {
        BOOL nativeHLS = [self hasNonEmptyDeclaration:report key:@"hls"] ||
            [self hasNonEmptyDeclaration:report key:@"hlsXmpegurl"];
        BOOL nativeMP4H264 = [self hasNonEmptyDeclaration:report key:@"mp4"];
        BOOL mseH264 = [self reportedBoolean:report key:@"mseH264"];
        BOOL mediaSource = [self reportedBoolean:report key:@"mediaSource"];

        if (![self reportedBoolean:report key:@"videoElement"]) {
            [warnings addObject:@"HTML video element is not declared. Standard video playback may be unavailable."];
        }
        if (!mediaSource) {
            [warnings addObject:@"Media Source Extensions are not declared. A player that requires MSE may not start; native playback paths may still work."];
        }
        if (!nativeHLS && !nativeMP4H264 && !mseH264) {
            [warnings addObject:@"No HLS or H.264/MP4 playback path is declared by WebKit. Video playback may be blocked."];
        }
    }

    if (warnings.count == 0) {
        [warnings addObject:@"No obvious blocker was found by this limited API check. Site and stream compatibility are not guaranteed."];
    }
    return [warnings copy];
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
         "var audio = document.createElement('audio');"
         "var canPlay = video && typeof video.canPlayType === 'function';"
         "var mediaSource = window.MediaSource;"
         "var canUseMSE = !!(mediaSource && typeof mediaSource.isTypeSupported === 'function');"
         "function videoType(type) { try { return canPlay ? (video.canPlayType(type) || '') : ''; } catch (e) { return ''; } }"
         "function audioType(type) { try { return audio && typeof audio.canPlayType === 'function' ? (audio.canPlayType(type) || '') : ''; } catch (e) { return ''; } }"
         "function mseType(type) { try { return canUseMSE && mediaSource.isTypeSupported(type); } catch (e) { return false; } }"
         "var webgl = false;"
         "var webgl2 = false;"
         "var localStorageAvailable = false;"
         "var sessionStorageAvailable = false;"
         "try { var canvas = document.createElement('canvas'); webgl = !!(canvas.getContext && (canvas.getContext('webgl') || canvas.getContext('experimental-webgl'))); } catch (e) { webgl = false; }"
         "try { var canvas2 = document.createElement('canvas'); webgl2 = !!(canvas2.getContext && canvas2.getContext('webgl2')); } catch (e) { webgl2 = false; }"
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
             "webgl2: webgl2,"
             "localStorage: localStorageAvailable,"
             "sessionStorage: sessionStorageAvailable,"
             "serviceWorker: !!(navigator.serviceWorker),"
             "indexedDB: typeof window.indexedDB !== 'undefined',"
             "mediaSource: canUseMSE,"
             "mseH264: mseType('video/mp4; codecs=\"avc1.42E01E\"'),"
             "mseH264High: mseType('video/mp4; codecs=\"avc1.640028\"'),"
             "mseAAC: mseType('audio/mp4; codecs=\"mp4a.40.2\"'),"
             "mseVP9: mseType('video/mp4; codecs=\"vp09.00.10.08\"'),"
             "mseWebMVP9: mseType('video/webm; codecs=\"vp9\"'),"
             "videoElement: !!video,"
             "playsInline: !!(video && ('playsInline' in video)),"
             "webkitEnterFullscreen: typeof video.webkitEnterFullscreen === 'function',"
             "pictureInPicture: !!document.pictureInPictureEnabled,"
             "requestVideoFrameCallback: typeof video.requestVideoFrameCallback === 'function',"
             "mediaRecorder: typeof window.MediaRecorder === 'function',"
             "webRTC: typeof window.RTCPeerConnection === 'function',"
             "mediaSession: !!navigator.mediaSession,"
             "hls: videoType('application/vnd.apple.mpegurl'),"
             "hlsXmpegurl: videoType('application/x-mpegURL'),"
             "mp4: videoType('video/mp4; codecs=\"avc1.42E01E\"'),"
             "mp4H264High: videoType('video/mp4; codecs=\"avc1.640028\"'),"
             "aac: audioType('audio/mp4; codecs=\"mp4a.40.2\"'),"
             "webmVP8: videoType('video/webm; codecs=\"vp8\"'),"
             "webmVP9: videoType('video/webm; codecs=\"vp9\"')"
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
        NSLog(@"[TWIN WebKit] fetch:%@ | WebGL2:%@ | MSE:%@ | MSE H.264:%@ | HLS:%@ | MP4:%@ | WebRTC:%@",
              [report[@"fetch"] boolValue] ? @"yes" : @"no",
              [report[@"webgl2"] boolValue] ? @"yes" : @"no",
              [report[@"mediaSource"] boolValue] ? @"yes" : @"no",
              [report[@"mseH264"] boolValue] ? @"yes" : @"no",
              hls.length ? hls : @"not declared",
              mp4.length ? mp4 : @"not declared",
              [report[@"webRTC"] boolValue] ? @"yes" : @"no");

        if (completion) completion(report);
    }];
}

@end

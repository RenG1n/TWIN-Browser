#import "TBCompatibilitySignalAnalyzer.h"

@implementation TBCompatibilitySignalAnalyzer

- (BOOL)reportedBoolean:(NSDictionary *)report key:(NSString *)key {
    id value = report[key];
    return [value respondsToSelector:@selector(boolValue)] && [value boolValue];
}

- (BOOL)hasNonEmptyDeclaration:(NSDictionary *)report key:(NSString *)key {
    id value = report[key];
    if (![value isKindOfClass:[NSString class]]) return NO;
    NSString *declaration = [(NSString *)value stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return declaration.length > 0;
}

- (NSArray<NSString *> *)potentialLimitationsForReport:(NSDictionary * _Nullable)report
                                               siteKind:(TBSiteKind)siteKind {
    if (![report isKindOfClass:[NSDictionary class]]) return @[];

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

    BOOL isStreamingSite = siteKind == TBSiteKindYouTube || siteKind == TBSiteKindTwitch;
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

@end

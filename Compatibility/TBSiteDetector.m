#import "TBSiteDetector.h"

@implementation TBSiteDetector

- (TBSiteKind)siteKindForURL:(NSURL *)url {
    NSString *host = url.host.lowercaseString;
    if (host.length == 0) return TBSiteKindUnknown;

    if ([self host:host matchesDomain:@"google.com"] ||
        [self host:host matchesDomain:@"google.ru"] ||
        [self host:host matchesDomain:@"google.de"]) return TBSiteKindGoogle;

    if ([self host:host matchesDomain:@"yandex.ru"] ||
        [self host:host matchesDomain:@"yandex.com"] ||
        [self host:host matchesDomain:@"ya.ru"]) return TBSiteKindYandex;

    if ([self host:host matchesDomain:@"youtube.com"] ||
        [self host:host matchesDomain:@"youtu.be"]) return TBSiteKindYouTube;

    if ([self host:host matchesDomain:@"twitch.tv"]) return TBSiteKindTwitch;

    return TBSiteKindUnknown;
}

- (BOOL)host:(NSString *)host matchesDomain:(NSString *)domain {
    return [host isEqualToString:domain] ||
        [host hasSuffix:[@"." stringByAppendingString:domain]];
}

- (NSString *)displayNameForSiteKind:(TBSiteKind)siteKind {
    switch (siteKind) {
        case TBSiteKindGoogle: return @"Google";
        case TBSiteKindYandex: return @"Yandex";
        case TBSiteKindYouTube: return @"YouTube";
        case TBSiteKindTwitch: return @"Twitch";
        case TBSiteKindUnknown:
        default: return @"Other site";
    }
}

@end

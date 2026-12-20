#import "TBSiteDetector.h"

@implementation TBSiteDetector

- (TBSiteKind)siteKindForURL:(NSURL *)url {
    NSString *host = url.host.lowercaseString;
    if (host.length == 0) return TBSiteKindUnknown;

    // A single terminal dot is valid in an absolute DNS name. Normalize it
    // before matching, while leaving malformed multi-dot suffixes untouched.
    if ([host hasSuffix:@"."]) {
        host = [host substringToIndex:host.length - 1];
    }
    if (host.length == 0) return TBSiteKindUnknown;

    NSArray<NSString *> *googleDomains = @[
        @"google.com", @"google.ru", @"google.de", @"google.co.uk", @"google.ca",
        @"google.com.au", @"google.co.jp", @"google.fr", @"google.es", @"google.it",
        @"google.nl", @"google.com.br", @"google.co.in", @"google.com.tr", @"google.pl"
    ];
    for (NSString *domain in googleDomains) {
        if ([self host:host matchesDomain:domain]) return TBSiteKindGoogle;
    }

    NSArray<NSString *> *yandexDomains = @[
        @"yandex.ru", @"yandex.com", @"yandex.kz", @"yandex.by",
        @"yandex.uz", @"yandex.com.tr", @"ya.ru"
    ];
    for (NSString *domain in yandexDomains) {
        if ([self host:host matchesDomain:domain]) return TBSiteKindYandex;
    }

    NSArray<NSString *> *youtubeDomains = @[@"youtube.com", @"youtube-nocookie.com", @"youtu.be"];
    for (NSString *domain in youtubeDomains) {
        if ([self host:host matchesDomain:domain]) return TBSiteKindYouTube;
    }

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

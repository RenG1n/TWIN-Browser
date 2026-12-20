#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, TBSiteKind) {
    TBSiteKindUnknown = 0,
    TBSiteKindGoogle,
    TBSiteKindYandex,
    TBSiteKindYouTube,
    TBSiteKindTwitch
};

@interface TBSiteDetector : NSObject
- (TBSiteKind)siteKindForURL:(NSURL *)url;
- (NSString *)displayNameForSiteKind:(TBSiteKind)siteKind;
@end

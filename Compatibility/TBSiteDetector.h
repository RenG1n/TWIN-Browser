#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TBSiteKind) {
    TBSiteKindUnknown = 0,
    TBSiteKindGoogle,
    TBSiteKindYandex,
    TBSiteKindYouTube,
    TBSiteKindTwitch
};

@interface TBSiteDetector : NSObject
- (TBSiteKind)siteKindForURL:(NSURL * _Nullable)url;
- (NSString *)displayNameForSiteKind:(TBSiteKind)siteKind;
@end

NS_ASSUME_NONNULL_END

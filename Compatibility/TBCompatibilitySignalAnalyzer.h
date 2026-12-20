#import <Foundation/Foundation.h>
#import "TBSiteDetector.h"

NS_ASSUME_NONNULL_BEGIN

/// Produces cautious, site-aware warnings from reported WebKit API capabilities.
/// It never treats a capability probe as proof that a page or stream works.
@interface TBCompatibilitySignalAnalyzer : NSObject

- (NSArray<NSString *> *)potentialLimitationsForReport:(NSDictionary * _Nullable)report
                                               siteKind:(TBSiteKind)siteKind;

@end

NS_ASSUME_NONNULL_END

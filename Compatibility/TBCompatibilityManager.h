#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import "TBSiteDetector.h"

NS_ASSUME_NONNULL_BEGIN

@interface TBCompatibilityProfile : NSObject
@property (nonatomic, assign) TBSiteKind siteKind;
@property (nonatomic, copy) NSString *siteName;
@property (nonatomic, copy) NSString *profileVersion;
@property (nonatomic, copy) NSString *strategy;
@property (nonatomic, copy) NSString *knownLimitations;
@property (nonatomic, assign) BOOL hasTestedAdaptation;
@end

@interface TBCompatibilityManager : NSObject
@property (nonatomic, strong, readonly) TBSiteDetector *siteDetector;
- (TBCompatibilityProfile *)profileForURL:(NSURL * _Nullable)url;
- (void)prepareWebView:(WKWebView * _Nullable)webView forURL:(NSURL * _Nullable)url;
- (NSArray<NSString *> *)potentialLimitationsForReport:(NSDictionary *)report
                                                profile:(TBCompatibilityProfile *)profile;
- (void)diagnoseWebView:(WKWebView * _Nullable)webView
             completion:(void (^ _Nullable)(NSDictionary * _Nullable capabilities))completion;
@end

NS_ASSUME_NONNULL_END

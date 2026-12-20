#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import "TBSiteDetector.h"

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
- (TBCompatibilityProfile *)profileForURL:(NSURL *)url;
- (void)prepareWebView:(WKWebView *)webView forURL:(NSURL *)url;
- (void)diagnoseWebView:(WKWebView *)webView
             completion:(void (^)(NSDictionary * _Nullable capabilities))completion;
@end

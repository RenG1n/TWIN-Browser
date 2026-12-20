#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Keeps lightweight tab descriptors; the browser owns only one live WKWebView.
@interface TBBrowserTabStore : NSObject

@property (class, nonatomic, readonly) NSUInteger maximumTabCount;

- (instancetype)initWithUserDefaults:(nullable NSUserDefaults *)userDefaults
                 allowsSensitiveURLs:(BOOL)allowsSensitiveURLs;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)allTabs;
- (nullable NSString *)activeTabIdentifier;
- (nullable NSString *)createTab;
- (BOOL)selectTabWithIdentifier:(NSString *)identifier;
- (BOOL)updateActiveTabWithTitle:(NSString *)title URL:(nullable NSURL *)url;
- (BOOL)setActiveTabScrollOffsetY:(double)offsetY;
- (double)scrollOffsetYForIdentifier:(NSString *)identifier;
- (BOOL)recordNavigationURL:(NSURL *)url;
- (BOOL)replaceCurrentNavigationURL:(NSURL *)url;
- (BOOL)moveHistoryIndexToURL:(NSURL *)url;
- (BOOL)canGoBack;
- (BOOL)canGoForward;
- (nullable NSURL *)peekBackURL;
- (nullable NSURL *)peekForwardURL;
- (nullable NSURL *)goBackURL;
- (nullable NSURL *)goForwardURL;
- (BOOL)closeTabWithIdentifier:(NSString *)identifier;

@end

NS_ASSUME_NONNULL_END

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Stores explicit desktop-site requests by exact normalized hostname.
/// No override is applied unless the user enables it for that host.
@interface TBWebsitePreferencesStore : NSObject

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults;
- (BOOL)isDesktopSiteEnabledForHost:(NSString *)host;
- (BOOL)setDesktopSiteEnabled:(BOOL)enabled forHost:(NSString *)host;

@end

NS_ASSUME_NONNULL_END

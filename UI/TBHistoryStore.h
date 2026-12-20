#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface TBHistoryStore : NSObject
- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults;
- (NSArray<NSDictionary<NSString *, id> *> *)allHistory;
- (BOOL)recordTitle:(NSString *)title URL:(NSURL *)url;
- (void)clearHistory;
@end

NS_ASSUME_NONNULL_END

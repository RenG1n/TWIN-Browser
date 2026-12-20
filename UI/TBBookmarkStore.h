#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Stores a small, local-only bookmark collection in the supplied user defaults.
@interface TBBookmarkStore : NSObject

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)allBookmarks;
- (BOOL)addBookmarkWithTitle:(NSString *)title URL:(NSURL *)url;
- (BOOL)removeBookmarkAtIndex:(NSUInteger)index;

@end

NS_ASSUME_NONNULL_END

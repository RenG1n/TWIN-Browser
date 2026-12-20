#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TBAddressInputKind) {
    TBAddressInputKindSearch = 0,
    TBAddressInputKindURL,
    TBAddressInputKindInvalid
};

@interface TBAddressParser : NSObject

- (nullable NSURL *)URLForInput:(NSString *)input
                   searchEngine:(NSString *)searchEngine
                           kind:(TBAddressInputKind * _Nullable)kind;

- (BOOL)isSupportedWebNavigationURL:(nullable NSURL *)url;

- (BOOL)isSafeToShareURL:(nullable NSURL *)url;

@end

NS_ASSUME_NONNULL_END

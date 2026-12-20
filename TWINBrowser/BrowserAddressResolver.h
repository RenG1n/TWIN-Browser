#import <Foundation/Foundation.h>

@interface BrowserAddressResolver : NSObject

+ (NSArray<NSString *> *)supportedSearchEngines;
+ (NSURL *)homeURLForSearchEngine:(NSString *)searchEngine;
+ (NSURL *)URLForAddress:(NSString *)input searchEngine:(NSString *)searchEngine;

@end

#import <Foundation/Foundation.h>

@interface BrowserLibraryStore : NSObject

+ (instancetype)sharedStore;

- (void)recordVisitToURL:(NSString *)URL title:(NSString *)title;
- (BOOL)addBookmarkURL:(NSString *)URL title:(NSString *)title;
- (BOOL)removeBookmarkURL:(NSString *)URL;
- (NSArray<NSDictionary<NSString *, id> *> *)historyItems;
- (NSArray<NSDictionary<NSString *, id> *> *)bookmarkItems;
- (void)clearHistory;

@end

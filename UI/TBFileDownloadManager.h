#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^TBFileDownloadCompletion)(NSURL * _Nullable fileURL, NSError * _Nullable error);

/// Downloads direct, user-approved public files without reusing WKWebView cookies or credentials.
@interface TBFileDownloadManager : NSObject <NSURLSessionDownloadDelegate>

@property (nonatomic, assign, readonly, getter=isDownloading) BOOL downloading;
@property (class, nonatomic, readonly) uint64_t maximumDownloadBytes;
@property (class, nonatomic, readonly) NSUInteger maximumRedirectCount;
+ (BOOL)isWithinDownloadSizeLimit:(uint64_t)byteCount;
+ (BOOL)responseRequiresAttachmentHandling:(nullable NSHTTPURLResponse *)response;
+ (BOOL)isAllowedRedirectURL:(nullable NSURL *)url
                      method:(nullable NSString *)method
               redirectCount:(NSUInteger)redirectCount;

- (void)downloadFileAtURL:(NSURL *)url completion:(TBFileDownloadCompletion)completion;
- (void)cancelCurrentDownload;
- (void)invalidate;
- (void)removeDownloadedFileAtURL:(NSURL * _Nullable)fileURL;

@end

NS_ASSUME_NONNULL_END

#import "TBFileDownloadManager.h"
#import "TBAddressParser.h"

static NSString * const TBFileDownloadErrorDomain = @"com.rengin.TWINBrowser.FileDownload";
static const uint64_t TBFileDownloadMaximumBytes = 25ULL * 1024ULL * 1024ULL;
static const NSUInteger TBFileDownloadMaximumRedirects = 5;

@interface TBFileDownloadManager ()
@property (nonatomic, strong) TBAddressParser *addressParser;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong, nullable) NSURLSessionDownloadTask *activeTask;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, TBFileDownloadCompletion> *completionBlocks;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSURL *> *completedFileURLs;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSError *> *taskErrors;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *redirectCounts;
@end

@implementation TBFileDownloadManager

+ (uint64_t)maximumDownloadBytes {
    return TBFileDownloadMaximumBytes;
}

+ (NSUInteger)maximumRedirectCount {
    return TBFileDownloadMaximumRedirects;
}

+ (BOOL)isWithinDownloadSizeLimit:(uint64_t)byteCount {
    return byteCount <= TBFileDownloadMaximumBytes;
}

+ (BOOL)responseRequiresAttachmentHandling:(NSHTTPURLResponse *)response {
    if (!response) return NO;

    // allHeaderFields is available on the iOS 12 deployment target.
    // Avoid valueForHTTPHeaderField:, which is only available from iOS 13.
    NSDictionary *headers = response.allHeaderFields;
    NSString *contentDisposition = nil;
    for (id headerName in headers) {
        if (![headerName isKindOfClass:[NSString class]]) continue;
        if ([(NSString *)headerName caseInsensitiveCompare:@"Content-Disposition"] != NSOrderedSame) continue;

        id headerValue = headers[headerName];
        if ([headerValue isKindOfClass:[NSString class]]) {
            contentDisposition = (NSString *)headerValue;
        }
        break;
    }

    NSString *dispositionType = [[contentDisposition componentsSeparatedByString:@";"].firstObject
        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return dispositionType.length > 0 &&
        [dispositionType caseInsensitiveCompare:@"attachment"] == NSOrderedSame;
}

+ (BOOL)isAllowedRedirectURL:(NSURL *)url
                      method:(NSString *)method
               redirectCount:(NSUInteger)redirectCount {
    NSString *normalizedMethod = method.length > 0 ? method : @"GET";
    BOOL safeMethod = [normalizedMethod caseInsensitiveCompare:@"GET"] == NSOrderedSame;
    TBAddressParser *parser = [[TBAddressParser alloc] init];
    return redirectCount < TBFileDownloadMaximumRedirects &&
        safeMethod &&
        [parser isSafeToShareURL:url];
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    _addressParser = [[TBAddressParser alloc] init];
    _completionBlocks = [NSMutableDictionary dictionary];
    _completedFileURLs = [NSMutableDictionary dictionary];
    _taskErrors = [NSMutableDictionary dictionary];
    _redirectCounts = [NSMutableDictionary dictionary];

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    configuration.HTTPCookieStorage = nil;
    configuration.URLCredentialStorage = nil;
    configuration.HTTPShouldSetCookies = NO;
    configuration.URLCache = nil;
    configuration.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    configuration.timeoutIntervalForRequest = 60.0;
    configuration.timeoutIntervalForResource = 180.0;
    _session = [NSURLSession sessionWithConfiguration:configuration
                                             delegate:self
                                        delegateQueue:[NSOperationQueue mainQueue]];
    [self clearStaleTemporaryFiles];
    return self;
}

- (BOOL)isDownloading {
    return self.activeTask != nil;
}

- (NSError *)downloadErrorWithCode:(NSInteger)code description:(NSString *)description {
    return [NSError errorWithDomain:TBFileDownloadErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: description}];
}

- (void)completeImmediately:(TBFileDownloadCompletion)completion error:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        completion(nil, error);
    });
}

- (void)downloadFileAtURL:(NSURL *)url completion:(TBFileDownloadCompletion)completion {
    if (!completion) return;

    if (![self.addressParser isSafeToShareURL:url]) {
        [self completeImmediately:completion
                             error:[self downloadErrorWithCode:1
                                                    description:@"Only safe HTTP/HTTPS file URLs can be downloaded."]];
        return;
    }
    if (self.activeTask) {
        [self completeImmediately:completion
                             error:[self downloadErrorWithCode:2
                                                    description:@"Another download is already in progress."]];
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:60.0];
    request.HTTPMethod = @"GET";
    request.HTTPShouldHandleCookies = NO;

    NSURLSessionDownloadTask *task = [self.session downloadTaskWithRequest:request];
    NSNumber *identifier = @(task.taskIdentifier);
    self.completionBlocks[identifier] = [completion copy];
    self.redirectCounts[identifier] = @0;
    self.activeTask = task;
    [task resume];
}

- (void)cancelCurrentDownload {
    [self.activeTask cancel];
}

- (void)invalidate {
    [self.session invalidateAndCancel];
    self.session = nil;
}

- (NSURL *)downloadsDirectoryURL {
    NSURL *temporaryDirectory = [NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    return [temporaryDirectory URLByAppendingPathComponent:@"TWINDownloads" isDirectory:YES];
}

- (NSString *)safeFilenameFromSuggestedFilename:(NSString *)suggestedFilename {
    NSString *filename = suggestedFilename.length > 0
        ? suggestedFilename.lastPathComponent
        : @"download.bin";
    NSMutableCharacterSet *invalidCharacters = [[NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"] mutableCopy];
    [invalidCharacters formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];

    NSArray<NSString *> *parts = [filename componentsSeparatedByCharactersInSet:invalidCharacters];
    filename = [[parts componentsJoinedByString:@"_"] stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([filename hasPrefix:@"."]) filename = [filename substringFromIndex:1];
    if (filename.length == 0 || [filename isEqualToString:@"."] || [filename isEqualToString:@".."]) {
        filename = @"download.bin";
    }
    if (filename.length > 120) filename = [filename substringToIndex:120];
    return filename;
}

- (void)URLSession:(NSURLSession *)session
      task:(NSURLSessionTask *)task
willPerformHTTPRedirection:(NSHTTPURLResponse *)response
        newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler {
    NSNumber *identifier = @(task.taskIdentifier);
    NSUInteger redirects = [self.redirectCounts[identifier] unsignedIntegerValue];
    if (![TBFileDownloadManager isAllowedRedirectURL:request.URL
                                             method:request.HTTPMethod
                                      redirectCount:redirects]) {
        self.taskErrors[identifier] = [self downloadErrorWithCode:3
                                                      description:@"The download was stopped because its redirect was unsafe or exceeded the redirect limit."];
        completionHandler(nil);
        return;
    }

    NSMutableURLRequest *sanitizedRequest = [request mutableCopy];
    sanitizedRequest.HTTPShouldHandleCookies = NO;
    [sanitizedRequest setValue:nil forHTTPHeaderField:@"Cookie"];
    [sanitizedRequest setValue:nil forHTTPHeaderField:@"Authorization"];
    [sanitizedRequest setValue:nil forHTTPHeaderField:@"Proxy-Authorization"];
    self.redirectCounts[identifier] = @(redirects + 1);
    completionHandler(sanitizedRequest);
}

- (void)URLSession:(NSURLSession *)session
      downloadTask:(NSURLSessionDownloadTask *)downloadTask
      didWriteData:(int64_t)bytesWritten
 totalBytesWritten:(int64_t)totalBytesWritten
totalBytesExpectedToWrite:(int64_t)totalBytesExpectedToWrite {
    if (totalBytesWritten < 0 || ![TBFileDownloadManager isWithinDownloadSizeLimit:(uint64_t)totalBytesWritten]) {
        NSNumber *identifier = @(downloadTask.taskIdentifier);
        self.taskErrors[identifier] = [self downloadErrorWithCode:4
                                                      description:@"The file exceeds TWIN Browser's 25 MB download limit."];
        [downloadTask cancel];
    }
}

- (void)URLSession:(NSURLSession *)session
      downloadTask:(NSURLSessionDownloadTask *)downloadTask
 didFinishDownloadingToURL:(NSURL *)location {
    NSNumber *identifier = @(downloadTask.taskIdentifier);
    if (self.taskErrors[identifier]) return;

    NSURLResponse *response = downloadTask.response;
    if (![response isKindOfClass:[NSHTTPURLResponse class]] ||
        ((NSHTTPURLResponse *)response).statusCode < 200 ||
        ((NSHTTPURLResponse *)response).statusCode >= 300) {
        self.taskErrors[identifier] = [self downloadErrorWithCode:9
                                                      description:@"The server did not return a successful HTTP response."];
        return;
    }
    if (![self.addressParser isSafeToShareURL:response.URL]) {
        self.taskErrors[identifier] = [self downloadErrorWithCode:5
                                                      description:@"The final download URL was not safe to keep."];
        return;
    }

    NSDictionary *attributes =
        [[NSFileManager defaultManager] attributesOfItemAtPath:location.path error:nil];
    unsigned long long fileSize = [attributes[NSFileSize] unsignedLongLongValue];
    if (![TBFileDownloadManager isWithinDownloadSizeLimit:fileSize]) {
        self.taskErrors[identifier] = [self downloadErrorWithCode:4
                                                      description:@"The file exceeds TWIN Browser's 25 MB download limit."];
        return;
    }

    NSURL *directoryURL = [self downloadsDirectoryURL];
    NSError *directoryError = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtURL:directoryURL
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:&directoryError]) {
        self.taskErrors[identifier] = directoryError ?: [self downloadErrorWithCode:6
                                                                         description:@"TWIN could not prepare temporary download storage."];
        return;
    }

    NSString *filename = [self safeFilenameFromSuggestedFilename:response.suggestedFilename];
    NSString *uniqueFilename = [NSString stringWithFormat:@"%@-%@",
                                NSUUID.UUID.UUIDString, filename];
    NSURL *destinationURL = [directoryURL URLByAppendingPathComponent:uniqueFilename];
    NSError *moveError = nil;
    if (![[NSFileManager defaultManager] moveItemAtURL:location toURL:destinationURL error:&moveError]) {
        self.taskErrors[identifier] = moveError ?: [self downloadErrorWithCode:7
                                                                      description:@"TWIN could not store the downloaded file temporarily."];
        return;
    }
    self.completedFileURLs[identifier] = destinationURL;
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didCompleteWithError:(NSError *)error {
    NSNumber *identifier = @(task.taskIdentifier);
    TBFileDownloadCompletion completion = self.completionBlocks[identifier];
    NSURL *fileURL = self.completedFileURLs[identifier];
    NSError *reportedError = self.taskErrors[identifier] ?: error;

    if (!reportedError && !fileURL) {
        reportedError = [self downloadErrorWithCode:8
                                        description:@"The download finished without a file."];
    }
    if (reportedError && fileURL) {
        [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];
        fileURL = nil;
    }

    [self.completionBlocks removeObjectForKey:identifier];
    [self.completedFileURLs removeObjectForKey:identifier];
    [self.taskErrors removeObjectForKey:identifier];
    [self.redirectCounts removeObjectForKey:identifier];
    if (self.activeTask.taskIdentifier == task.taskIdentifier) self.activeTask = nil;

    if (completion) completion(fileURL, reportedError);
}

- (void)clearStaleTemporaryFiles {
    NSURL *directoryURL = [self downloadsDirectoryURL];
    NSArray<NSURL *> *files = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:directoryURL
                                                               includingPropertiesForKeys:nil
                                                                                  options:0
                                                                                    error:nil];
    for (NSURL *fileURL in files) {
        [self removeDownloadedFileAtURL:fileURL];
    }
}

- (void)removeDownloadedFileAtURL:(NSURL *)fileURL {
    if (!fileURL || !fileURL.isFileURL) return;
    NSString *rootPath = [self.downloadsDirectoryURL URLByStandardizingPath].path;
    NSString *filePath = [fileURL URLByStandardizingPath].path;
    NSString *requiredPrefix = [rootPath stringByAppendingString:@"/"];
    if (![filePath hasPrefix:requiredPrefix]) return;
    [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];
}

- (void)dealloc {
    [self invalidate];
}

@end

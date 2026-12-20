#import "BrowserViewController.h"
#import "BrowserLibraryStore.h"
#import "BrowserSiteCompatibility.h"
#import "BrowserAddressResolver.h"
#import "BrowserMediaCompatibility.h"
#import "BrowserNavigationPolicy.h"

static void *TWINEstimatedProgressContext = &TWINEstimatedProgressContext;
static NSUInteger const TWINMaximumOpenTabs = 8;

@interface BrowserViewController ()
- (void)loadInitialPage;
- (void)selectSearchEngine:(NSString *)engine;
@property (nonatomic, strong) UITextField *addressField;
@property (nonatomic, strong) UIButton *homeButton;
@property (nonatomic, strong) UIButton *searchEngineButton;
@property (nonatomic, copy) NSString *searchEngine;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) UIView *webViewContainer;
@property (nonatomic, strong) NSMutableArray<WKWebView *> *webViews;
@property (nonatomic, strong) NSMutableSet<WKWebView *> *webViewsNeedingReload;
@property (nonatomic, assign) NSUInteger activeTabIndex;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *forwardButton;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) UIButton *bookmarkButton;
@property (nonatomic, strong) UIButton *bookmarksButton;
@property (nonatomic, strong) UIButton *historyButton;
@property (nonatomic, strong) UIButton *addTabButton;
@property (nonatomic, strong) UIButton *tabsButton;
@end

@implementation BrowserViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    [self buildInterface];
    [self loadInitialPage];
}

- (void)loadInitialPage {
    [self loadAddress:[self homeURLForSearchEngine]];
}

- (void)dealloc {
    for (WKWebView *webView in self.webViews) {
        [self removeProgressObserverFromWebView:webView];
    }
}

- (void)removeProgressObserverFromWebView:(WKWebView *)webView {
    if (webView) {
        @try {
            [webView removeObserver:self forKeyPath:@"estimatedProgress" context:TWINEstimatedProgressContext];
        } @catch (__unused NSException *exception) {
            // The observer may already have been removed during tab cleanup.
        }
    }
}

- (void)buildInterface {
    self.addressField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.addressField.translatesAutoresizingMaskIntoConstraints = NO;
    self.addressField.borderStyle = UITextBorderStyleRoundedRect;
    self.addressField.placeholder = @"Search or enter website";
    self.addressField.accessibilityLabel = @"Address and search";
    self.addressField.accessibilityHint = @"Enter a website address or search terms, then tap Go.";
    self.addressField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.addressField.autocorrectionType = UITextAutocorrectionTypeNo;
    // Web-search layout keeps the space key available for multi-word searches
    // while still allowing users to enter full website addresses.
    self.addressField.keyboardType = UIKeyboardTypeWebSearch;
    self.addressField.returnKeyType = UIReturnKeyGo;
    self.addressField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.addressField.delegate = self;
    self.homeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.homeButton setTitle:@"⌂" forState:UIControlStateNormal];
    self.homeButton.titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightMedium];
    self.homeButton.accessibilityLabel = @"Home";
    self.homeButton.accessibilityHint = @"Open the selected search engine's home page";
    self.homeButton.contentEdgeInsets = UIEdgeInsetsMake(0, 6, 0, 6);
    self.homeButton.frame = CGRectMake(0, 0, 36, 36);
    [self.homeButton addTarget:self action:@selector(goHome) forControlEvents:UIControlEventTouchUpInside];
    self.addressField.leftView = self.homeButton;
    self.addressField.leftViewMode = UITextFieldViewModeAlways;
    NSString *savedSearchEngine = [[NSUserDefaults standardUserDefaults] stringForKey:@"TWINBrowser.SearchEngine"];
    NSArray<NSString *> *supportedSearchEngines = [BrowserAddressResolver supportedSearchEngines];
    self.searchEngine = [supportedSearchEngines containsObject:savedSearchEngine] ? savedSearchEngine : @"Google";
    self.searchEngineButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.searchEngineButton setTitle:[NSString stringWithFormat:@"%@ ▾", self.searchEngine] forState:UIControlStateNormal];
    self.searchEngineButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.searchEngineButton.contentEdgeInsets = UIEdgeInsetsMake(0, 5, 0, 5);
    self.searchEngineButton.accessibilityLabel = @"Search engine";
    self.searchEngineButton.accessibilityValue = self.searchEngine;
    self.searchEngineButton.accessibilityHint = @"Choose which search engine handles address-bar searches";
    [self.searchEngineButton addTarget:self action:@selector(showSearchEnginePicker) forControlEvents:UIControlEventTouchUpInside];
    [self updateSearchEngineButtonSize];
    self.addressField.rightView = self.searchEngineButton;
    self.addressField.rightViewMode = UITextFieldViewModeAlways;
    [self.view addSubview:self.addressField];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.translatesAutoresizingMaskIntoConstraints = NO;
    self.progressView.hidden = YES;
    [self.view addSubview:self.progressView];

    self.webViewContainer = [[UIView alloc] initWithFrame:CGRectZero];
    self.webViewContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.webViewContainer];
    self.webViews = [NSMutableArray array];
    self.webViewsNeedingReload = [NSMutableSet set];
    self.webView = [self createWebView];
    [self.webViews addObject:self.webView];
    self.activeTabIndex = 0;
    [self attachWebViewToContainer:self.webView];

    UIStackView *toolbar = [[UIStackView alloc] initWithFrame:CGRectZero];
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    toolbar.axis = UILayoutConstraintAxisHorizontal;
    toolbar.distribution = UIStackViewDistributionFillEqually;
    toolbar.alignment = UIStackViewAlignmentCenter;
    toolbar.layoutMargins = UIEdgeInsetsMake(4, 8, 4, 8);
    toolbar.layoutMarginsRelativeArrangement = YES;
    [self.view addSubview:toolbar];

    self.backButton = [self buttonWithTitle:@"‹" accessibilityLabel:@"Back" action:@selector(goBack)];
    self.forwardButton = [self buttonWithTitle:@"›" accessibilityLabel:@"Forward" action:@selector(goForward)];
    self.reloadButton = [self buttonWithTitle:@"↻" accessibilityLabel:@"Reload" action:@selector(reloadOrStopLoading)];
    self.bookmarkButton = [self buttonWithTitle:@"☆" accessibilityLabel:@"Add bookmark" action:@selector(addBookmark)];
    self.bookmarksButton = [self buttonWithTitle:@"★" accessibilityLabel:@"Show bookmarks" action:@selector(showBookmarks)];
    self.historyButton = [self buttonWithTitle:@"◷" accessibilityLabel:@"Show history" action:@selector(showHistory)];
    self.addTabButton = [self buttonWithTitle:@"＋" accessibilityLabel:@"New tab" action:@selector(openNewTab)];
    self.tabsButton = [self buttonWithTitle:@"1" accessibilityLabel:@"Show tabs" action:@selector(showTabs)];
    [toolbar addArrangedSubview:self.backButton];
    [toolbar addArrangedSubview:self.forwardButton];
    [toolbar addArrangedSubview:self.reloadButton];
    [toolbar addArrangedSubview:self.bookmarkButton];
    [toolbar addArrangedSubview:self.bookmarksButton];
    [toolbar addArrangedSubview:self.historyButton];
    [toolbar addArrangedSubview:self.addTabButton];
    [toolbar addArrangedSubview:self.tabsButton];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.addressField.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.addressField.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [self.addressField.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.addressField.heightAnchor constraintEqualToConstant:40],
        [self.progressView.topAnchor constraintEqualToAnchor:self.addressField.bottomAnchor constant:6],
        [self.progressView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.webViewContainer.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor constant:2],
        [self.webViewContainer.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.webViewContainer.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [toolbar.topAnchor constraintEqualToAnchor:self.webViewContainer.bottomAnchor],
        [toolbar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [toolbar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [toolbar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [toolbar.heightAnchor constraintEqualToConstant:48]
    ]];
    [self updateNavigationButtons];
}


- (void)configureWebViewConfiguration:(WKWebViewConfiguration *)configuration {
    configuration.websiteDataStore = [WKWebsiteDataStore defaultDataStore];
    configuration.allowsInlineMediaPlayback = YES;
    configuration.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeAll;
    configuration.allowsAirPlayForMediaPlayback = YES;
    configuration.allowsPictureInPictureMediaPlayback = YES;
    if (@available(iOS 13.0, *)) {
        configuration.defaultWebpagePreferences.preferredContentMode = WKContentModeMobile;
    }

    WKUserScript *responsiveScript = [[WKUserScript alloc] initWithSource:[BrowserMediaCompatibility responsiveViewportUserScript]
                                                                  injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                                               forMainFrameOnly:YES];
    [configuration.userContentController addUserScript:responsiveScript];

    // Embedded players often create their video elements after page load.
    // This script covers every frame without forcing autoplay.
    WKUserScript *inlineVideoUserScript = [[WKUserScript alloc] initWithSource:[BrowserMediaCompatibility inlinePlaybackUserScript]
                                                                  injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                                               forMainFrameOnly:NO];
    [configuration.userContentController addUserScript:inlineVideoUserScript];
}

- (WKWebView *)createWebView {
    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    [self configureWebViewConfiguration:configuration];
    WKWebView *webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    webView.allowsBackForwardNavigationGestures = YES;
    webView.translatesAutoresizingMaskIntoConstraints = NO;
    webView.navigationDelegate = self;
    webView.UIDelegate = self;
    [webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:TWINEstimatedProgressContext];
    return webView;
}

- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {
    NSString *host = frame.request.URL.host ?: @"Website";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:host message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        completionHandler();
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView runJavaScriptConfirmPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(BOOL result))completionHandler {
    NSString *host = frame.request.URL.host ?: @"Website";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:host message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        completionHandler(NO);
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        completionHandler(YES);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt defaultText:(NSString *)defaultText initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSString *result))completionHandler {
    NSString *host = frame.request.URL.host ?: @"Website";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:host message:prompt preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = defaultText;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        completionHandler(nil);
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        completionHandler(alert.textFields.firstObject.text ?: @"");
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webViewDidClose:(WKWebView *)webView {
    NSUInteger index = [self.webViews indexOfObjectIdenticalTo:webView];
    if (index != NSNotFound) {
        [self closeTabAtIndex:index];
    }
}

- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration forNavigationAction:(WKNavigationAction *)navigationAction windowFeatures:(WKWindowFeatures *)windowFeatures {
    if (navigationAction.targetFrame != nil) return nil;
    if (self.webViews.count >= TWINMaximumOpenTabs) {
        [self showNavigationError:@"You have reached the maximum of 8 open tabs. Close a tab before opening another."];
        return nil;
    }

    WKWebView *newWebView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    newWebView.allowsBackForwardNavigationGestures = YES;
    newWebView.translatesAutoresizingMaskIntoConstraints = NO;
    newWebView.navigationDelegate = self;
    newWebView.UIDelegate = self;
    [newWebView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:TWINEstimatedProgressContext];

    [self.webViews addObject:newWebView];
    [self switchToTabAtIndex:self.webViews.count - 1];
    [self updateNavigationButtons];
    return newWebView;
}

- (void)attachWebViewToContainer:(WKWebView *)webView {
    [self.webViewContainer addSubview:webView];
    [NSLayoutConstraint activateConstraints:@[
        [webView.topAnchor constraintEqualToAnchor:self.webViewContainer.topAnchor],
        [webView.leadingAnchor constraintEqualToAnchor:self.webViewContainer.leadingAnchor],
        [webView.trailingAnchor constraintEqualToAnchor:self.webViewContainer.trailingAnchor],
        [webView.bottomAnchor constraintEqualToAnchor:self.webViewContainer.bottomAnchor]
    ]];
}

- (void)switchToTabAtIndex:(NSUInteger)index {
    if (index >= self.webViews.count || index == self.activeTabIndex) return;
    [self.webView removeFromSuperview];
    self.activeTabIndex = index;
    self.webView = self.webViews[index];
    [self attachWebViewToContainer:self.webView];
    BOOL needsReload = [self.webViewsNeedingReload containsObject:self.webView];
    if (needsReload) [self.webViewsNeedingReload removeObject:self.webView];
    self.addressField.text = self.webView.URL.absoluteString ?: @"";
    self.progressView.progress = self.webView.estimatedProgress;
    // A completed or failed background navigation can leave estimatedProgress
    // below 1.0. Only show progress while this active tab is actually loading.
    self.progressView.hidden = !self.webView.isLoading || self.webView.estimatedProgress >= 1.0;
    [self updateNavigationButtons];
    if (needsReload && self.webView.URL) {
        [self.webView reload];
    }
}

- (void)openNewTab {
    if (self.webViews.count >= TWINMaximumOpenTabs) {
        [self showNavigationError:@"You have reached the maximum of 8 open tabs. Close a tab before opening another."];
        return;
    }
    WKWebView *webView = [self createWebView];
    [self.webViews addObject:webView];
    [self switchToTabAtIndex:self.webViews.count - 1];
    [self loadAddress:[self homeURLForSearchEngine]];
}

- (void)closeTabAtIndex:(NSUInteger)index {
    if (index >= self.webViews.count) return;
    if (self.webViews.count == 1) {
        [self.webView loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:[self homeURLForSearchEngine]]]];
        return;
    }
    WKWebView *closing = self.webViews[index];
    [closing stopLoading];
    [closing removeFromSuperview];
    [self removeProgressObserverFromWebView:closing];
    [self.webViewsNeedingReload removeObject:closing];
    [self.webViews removeObjectAtIndex:index];
    if (index < self.activeTabIndex) {
        self.activeTabIndex--;
    } else if (index == self.activeTabIndex) {
        self.activeTabIndex = NSUIntegerMax;
        NSUInteger nextIndex = MIN(index, self.webViews.count - 1);
        [self switchToTabAtIndex:nextIndex];
    }
    [self updateNavigationButtons];
}

- (void)showMediaCompatibilityReport {
    // Keep the inspected tab stable if the user switches tabs before WebKit replies.
    WKWebView *inspectedWebView = self.webView;
    NSURL *inspectedURL = inspectedWebView.URL;
    NSString *script = [BrowserMediaCompatibility capabilityReportScript];
    [inspectedWebView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || ![result isKindOfClass:NSString.class]) {
                [self showNavigationError:@"This WebKit version could not report its media capabilities."];
                return;
            }

            NSData *data = [(NSString *)result dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *report = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (![report isKindOfClass:NSDictionary.class]) {
                [self showNavigationError:@"The media capability report was invalid."];
                return;
            }

            NSString *(^supportLabel)(id) = ^NSString *(id value) {
                if (![value isKindOfClass:NSString.class] || [value length] == 0) return @"Not reported";
                return value;
            };
            BrowserSiteKind siteKind = [BrowserSiteCompatibility siteKindForURL:inspectedURL];
            NSString *siteName = @"Other website";
            if (siteKind == BrowserSiteKindYouTube) siteName = @"YouTube";
            else if (siteKind == BrowserSiteKindTwitch) siteName = @"Twitch";
            NSString *host = inspectedURL.host ?: @"No page loaded";
            NSArray *videoStates = [report[@"videoStates"] isKindOfClass:NSArray.class] ? report[@"videoStates"] : @[];
            NSString *playerSummary = @"No HTML video element detected";
            if (videoStates.count > 0 && [videoStates.firstObject isKindOfClass:NSDictionary.class]) {
                NSDictionary *player = videoStates.firstObject;
                playerSummary = [NSString stringWithFormat:
                    @"First player: ready %ld, network %ld, %@, source %@, error %ld",
                    (long)[player[@"readyState"] integerValue],
                    (long)[player[@"networkState"] integerValue],
                    [player[@"paused"] boolValue] ? @"paused" : @"playing",
                    [player[@"hasCurrentSource"] boolValue] ? @"present" : @"not found",
                    (long)[player[@"errorCode"] integerValue]];
            }
            NSUInteger videoCount = [report[@"videoCount"] respondsToSelector:@selector(unsignedIntegerValue)] ? [report[@"videoCount"] unsignedIntegerValue] : 0;
            NSString *message = [NSString stringWithFormat:
                @"Current page: %@ (%@)\n\niOS: %@\n\nMedia Source Extensions: %@\nManaged Media Source: %@\nNative HLS: %@\nMP4: %@\nInline video: %@\n\nVideo elements: %lu\n%@",
                siteName,
                host,
                UIDevice.currentDevice.systemVersion,
                [report[@"mediaSource"] boolValue] ? @"Available" : @"Unavailable",
                [report[@"managedMediaSource"] boolValue] ? @"Available" : @"Unavailable",
                supportLabel(report[@"nativeHLS"]),
                supportLabel(report[@"mp4"]),
                [report[@"playsInline"] boolValue] ? @"Supported" : @"Not reported",
                (unsigned long)videoCount,
                playerSummary];
            if (siteKind == BrowserSiteKindTwitch &&
                ![report[@"mediaSource"] boolValue] &&
                ![report[@"managedMediaSource"] boolValue]) {
                message = [message stringByAppendingString:
                    @"\n\nTwitch compatibility note: this WebKit does not expose Media Source Extensions. "
                     "If the current Twitch player requires MSE, live playback cannot work in this browser engine. "
                     "TWIN cannot add a missing WebKit API; test on a newer iOS version."];
            }
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"WebKit Media Support" message:message preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        });
    }];
}

- (void)showTabs {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Tabs (%lu)", (unsigned long)self.webViews.count] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSUInteger index = 0; index < self.webViews.count; index++) {
        WKWebView *webView = self.webViews[index];
        NSString *title = webView.title.length > 0 ? webView.title : (webView.URL.host ?: @"New Tab");
        if (title.length > 38) title = [[title substringToIndex:35] stringByAppendingString:@"…"];
        NSString *prefix = index == self.activeTabIndex ? @"✓ " : @"";
        [sheet addAction:[UIAlertAction actionWithTitle:[prefix stringByAppendingString:title] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self switchToTabAtIndex:index];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"New Tab" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self openNewTab];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Close Current Tab" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self closeTabAtIndex:self.activeTabIndex];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Check Media Support" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self showMediaCompatibilityReport];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *popover = sheet.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.tabsButton;
        popover.sourceRect = self.tabsButton.bounds;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (UIButton *)buttonWithTitle:(NSString *)title accessibilityLabel:(NSString *)accessibilityLabel action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:25 weight:UIFontWeightRegular];
    button.contentEdgeInsets = UIEdgeInsetsMake(4, 6, 4, 6);
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintGreaterThanOrEqualToConstant:36.0],
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:40.0]
    ]];
    button.accessibilityLabel = accessibilityLabel;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)updateSearchEngineButtonSize {
    [self.searchEngineButton sizeToFit];
    CGRect frame = self.searchEngineButton.frame;
    frame.size.width = MAX(64.0, frame.size.width);
    frame.size.height = 36.0;
    self.searchEngineButton.frame = frame;
}

- (NSString *)homeURLForSearchEngine {
    return [BrowserAddressResolver homeURLForSearchEngine:self.searchEngine].absoluteString;
}

- (void)goHome {
    [self loadAddress:[self homeURLForSearchEngine]];
}

- (void)selectSearchEngine:(NSString *)engine {
    if (![[BrowserAddressResolver supportedSearchEngines] containsObject:engine]) return;

    self.searchEngine = engine;
    [[NSUserDefaults standardUserDefaults] setObject:engine forKey:@"TWINBrowser.SearchEngine"];
    [self.searchEngineButton setTitle:[NSString stringWithFormat:@"%@ ▾", engine] forState:UIControlStateNormal];
    self.searchEngineButton.accessibilityValue = engine;
    [self updateSearchEngineButtonSize];
}

- (void)showSearchEnginePicker {
    NSArray<NSString *> *engines = [BrowserAddressResolver supportedSearchEngines];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Search Engine" message:@"Choose the search engine used for address-bar searches." preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *engine in engines) {
        NSString *title = [engine isEqualToString:self.searchEngine] ? [@"✓ " stringByAppendingString:engine] : engine;
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self selectSearchEngine:engine];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *popover = sheet.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.searchEngineButton;
        popover.sourceRect = self.searchEngineButton.bounds;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (NSURL *)siteCompatibleURL:(NSURL *)URL {
    NSInteger systemMajorVersion = NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
    return [BrowserSiteCompatibility compatibleURLForURL:URL systemMajorVersion:systemMajorVersion];
}

- (void)loadAddress:(NSString *)input {
    NSURL *url = [BrowserAddressResolver URLForAddress:input searchEngine:self.searchEngine];
    if (!url) {
        [self showNavigationError:@"Enter a valid HTTP or HTTPS address, or a search term."];
        return;
    }

    url = [self siteCompatibleURL:url];
    self.addressField.text = url.absoluteString;
    [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
    [self.addressField resignFirstResponder];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self loadAddress:textField.text];
    return YES;
}

- (void)goBack {
    if (self.webView.canGoBack) [self.webView goBack];
}

- (void)goForward {
    if (self.webView.canGoForward) [self.webView goForward];
}

- (void)reloadPage {
    if (self.webView.URL) [self.webView reload];
}

- (void)reloadOrStopLoading {
    if (self.webView.isLoading) {
        [self.webView stopLoading];
        self.progressView.hidden = YES;
    } else {
        [self reloadPage];
    }
    [self updateNavigationButtons];
}

- (void)addBookmark {
    NSString *URL = self.webView.URL.absoluteString;
    if (URL.length == 0) return;

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Add Bookmark" message:URL preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"Bookmark name";
        field.text = self.webView.title.length > 0 ? self.webView.title : URL;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *title = alert.textFields.firstObject.text;
        BOOL saved = [[BrowserLibraryStore sharedStore] addBookmarkURL:URL title:title];
        if (!saved) [self showNavigationError:@"This page could not be saved as a bookmark."];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showBookmarks {
    [self showLibraryItems:[[BrowserLibraryStore sharedStore] bookmarkItems] title:@"Bookmarks" isHistory:NO];
}

- (void)showHistory {
    [self showLibraryItems:[[BrowserLibraryStore sharedStore] historyItems] title:@"History" isHistory:YES];
}

- (void)showLibraryItems:(NSArray<NSDictionary<NSString *, id> *> *)items title:(NSString *)title isHistory:(BOOL)isHistory {
    [self showLibraryItems:items title:title isHistory:isHistory offset:0];
}

- (void)showLibraryItems:(NSArray<NSDictionary<NSString *, id> *> *)items title:(NSString *)title isHistory:(BOOL)isHistory offset:(NSUInteger)offset {
    if (items.count == 0) {
        UIAlertController *empty = [UIAlertController alertControllerWithTitle:title message:isHistory ? @"Your browsing history is empty." : @"You have no bookmarks yet." preferredStyle:UIAlertControllerStyleAlert];
        [empty addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:empty animated:YES completion:nil];
        return;
    }

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSUInteger pageSize = 12;
    NSUInteger safeOffset = MIN(offset, items.count - 1);
    NSUInteger visibleCount = MIN(pageSize, items.count - safeOffset);
    for (NSUInteger visibleIndex = 0; visibleIndex < visibleCount; visibleIndex++) {
        NSUInteger index = safeOffset + visibleIndex;
        NSDictionary *item = items[index];
        NSString *itemTitle = item[@"title"] ?: item[@"url"];
        if (itemTitle.length > 42) itemTitle = [[itemTitle substringToIndex:39] stringByAppendingString:@"…"];
        NSURL *itemURL = [NSURL URLWithString:item[@"url"] ?: @""];
        NSString *host = itemURL.host ?: @"";
        NSString *buttonTitle = host.length > 0 ? [NSString stringWithFormat:@"%@  ·  %@", itemTitle, host] : itemTitle;
        [sheet addAction:[UIAlertAction actionWithTitle:buttonTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            if (isHistory) {
                [self loadAddress:item[@"url"]];
                return;
            }

            UIAlertController *bookmarkActions = [UIAlertController alertControllerWithTitle:itemTitle message:host preferredStyle:UIAlertControllerStyleActionSheet];
            [bookmarkActions addAction:[UIAlertAction actionWithTitle:@"Open Bookmark" style:UIAlertActionStyleDefault handler:^(UIAlertAction *openAction) {
                [self loadAddress:item[@"url"]];
            }]];
            [bookmarkActions addAction:[UIAlertAction actionWithTitle:@"Remove Bookmark" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *removeAction) {
                if (![[BrowserLibraryStore sharedStore] removeBookmarkURL:item[@"url"]]) {
                    [self showNavigationError:@"This bookmark could not be removed."];
                    return;
                }

                NSArray<NSDictionary<NSString *, id> *> *updatedBookmarks = [[BrowserLibraryStore sharedStore] bookmarkItems];
                NSUInteger updatedOffset = safeOffset - (safeOffset % pageSize);
                if (updatedOffset >= updatedBookmarks.count && updatedOffset > 0) {
                    updatedOffset = ((updatedBookmarks.count - 1) / pageSize) * pageSize;
                }
                [self showLibraryItems:updatedBookmarks title:title isHistory:NO offset:updatedOffset];
            }]];
            [bookmarkActions addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            UIPopoverPresentationController *bookmarkPopover = bookmarkActions.popoverPresentationController;
            if (bookmarkPopover) {
                bookmarkPopover.sourceView = self.view;
                bookmarkPopover.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
                bookmarkPopover.permittedArrowDirections = 0;
            }
            [self presentViewController:bookmarkActions animated:YES completion:nil];
        }]];
    }
    if (safeOffset > 0) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Newer Items" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self showLibraryItems:items title:title isHistory:isHistory offset:(safeOffset > pageSize ? safeOffset - pageSize : 0)];
        }]];
    }
    if (safeOffset + visibleCount < items.count) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Older Items" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self showLibraryItems:items title:title isHistory:isHistory offset:safeOffset + pageSize];
        }]];
    }
    if (isHistory) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"Clear History" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            UIAlertController *confirmation = [UIAlertController alertControllerWithTitle:@"Clear History?" message:@"This removes saved browsing history from this device. Bookmarks will remain." preferredStyle:UIAlertControllerStyleAlert];
            [confirmation addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            [confirmation addAction:[UIAlertAction actionWithTitle:@"Clear History" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *confirmAction) {
                [[BrowserLibraryStore sharedStore] clearHistory];
                [self showLibraryItems:[[BrowserLibraryStore sharedStore] historyItems] title:@"History" isHistory:YES];
            }]];
            [self presentViewController:confirmation animated:YES completion:nil];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];

    UIPopoverPresentationController *popover = sheet.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.view;
        popover.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
        popover.permittedArrowDirections = 0;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)updateNavigationButtons {
    NSUInteger openTabCount = self.webViews.count;
    self.backButton.enabled = self.webView.canGoBack;
    self.forwardButton.enabled = self.webView.canGoForward;
    self.bookmarkButton.enabled = self.webView.URL != nil;

    // Disable tab creation at the actual limit instead of inviting a tap that
    // can only produce an error dialog. Closing a tab re-enables this control.
    self.addTabButton.enabled = openTabCount < TWINMaximumOpenTabs;
    [self.tabsButton setTitle:[NSString stringWithFormat:@"%lu", (unsigned long)openTabCount] forState:UIControlStateNormal];
    self.tabsButton.accessibilityValue = [NSString stringWithFormat:@"%lu open", (unsigned long)openTabCount];
    self.addTabButton.accessibilityValue = self.addTabButton.enabled ? @"Available" : @"Maximum of eight tabs reached";

    [self.reloadButton setTitle:self.webView.isLoading ? @"×" : @"↻" forState:UIControlStateNormal];
    self.reloadButton.accessibilityLabel = self.webView.isLoading ? @"Stop loading" : @"Reload";
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey, id> *)change context:(void *)context {
    if (context == TWINEstimatedProgressContext && [object isKindOfClass:WKWebView.class] && [keyPath isEqualToString:@"estimatedProgress"]) {
        if (object != self.webView) return;
        self.progressView.progress = self.webView.estimatedProgress;
        self.progressView.hidden = self.webView.estimatedProgress >= 1.0;
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *URL = navigationAction.request.URL;
    BrowserNavigationPolicyDisposition disposition = [BrowserNavigationPolicy dispositionForURL:URL];

    if (disposition == BrowserNavigationPolicyDispositionAllowInWebView) {
        // Keep embedded player and sign-in frame URLs intact.
        NSURL *compatibleURL = [BrowserSiteCompatibility compatibleURLForNavigationURL:URL
                                                                    systemMajorVersion:NSProcessInfo.processInfo.operatingSystemVersion.majorVersion
                                                                           isMainFrame:navigationAction.targetFrame.isMainFrame];
        if (![compatibleURL.absoluteString isEqualToString:URL.absoluteString]) {
            decisionHandler(WKNavigationActionPolicyCancel);
            [webView loadRequest:[NSURLRequest requestWithURL:compatibleURL]];
            return;
        }
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    decisionHandler(WKNavigationActionPolicyCancel);
    if (disposition == BrowserNavigationPolicyDispositionOpenExternally && URL) {
        [UIApplication.sharedApplication openURL:URL options:@{} completionHandler:nil];
    }
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    if (webView != self.webView) return;
    self.progressView.hidden = NO;
    self.progressView.progress = 0;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didCommitNavigation:(WKNavigation *)navigation {
    if (webView != self.webView) return;
    self.addressField.text = webView.URL.absoluteString;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    // A closing tab can still deliver a final WebKit callback while it is being torn down.
    if ([self.webViews indexOfObjectIdenticalTo:webView] == NSNotFound) return;
    [[BrowserLibraryStore sharedStore] recordVisitToURL:webView.URL.absoluteString title:webView.title];
    if (webView != self.webView) return;
    self.addressField.text = webView.URL.absoluteString;
    self.progressView.hidden = YES;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (webView != self.webView) return;
    self.progressView.hidden = YES;
    if (error.code != NSURLErrorCancelled) [self showNavigationError:error.localizedDescription];
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (webView != self.webView) return;
    self.progressView.hidden = YES;
    if (error.code != NSURLErrorCancelled) [self showNavigationError:error.localizedDescription];
    [self updateNavigationButtons];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    if ([self.webViews indexOfObjectIdenticalTo:webView] == NSNotFound) return;
    if (!webView.URL) {
        if (webView == self.webView) {
            [self showNavigationError:@"The page process stopped unexpectedly. Reopen this page to continue."];
        }
        return;
    }

    // Do not reload hidden tabs simultaneously: that can increase memory pressure
    // on older phones. Mark them stale and reload only when the user returns.
    if (webView != self.webView) {
        [self.webViewsNeedingReload addObject:webView];
        return;
    }

    [webView reload];
    self.progressView.hidden = NO;
    self.progressView.progress = 0;
    [self updateNavigationButtons];
}

- (void)showNavigationError:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Page couldn't be loaded" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

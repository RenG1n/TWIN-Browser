#import "TBBrowserViewController.h"
#import "TBFileDownloadManager.h"
#import "TBCompatibilityManager.h"
#import "TBAddressParser.h"
#import "TBBookmarkStore.h"
#import "TBHistoryStore.h"
#import "TBWebsitePreferencesStore.h"
#import "TBBrowserTabStore.h"

@interface TBWeakScriptMessageHandler : NSObject <WKScriptMessageHandler>
@property (nonatomic, weak) id<WKScriptMessageHandler> target;
@end

@implementation TBWeakScriptMessageHandler
- (void)userContentController:(WKUserContentController *)userContentController
      didReceiveScriptMessage:(WKScriptMessage *)message {
    [self.target userContentController:userContentController didReceiveScriptMessage:message];
}
@end

@interface TBBrowserViewController ()
@property (nonatomic, strong) UITextField *addressField;
@property (nonatomic, strong) UIButton *goButton;
@property (nonatomic, strong) UIButton *searchEngineButton;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *forwardButton;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, copy) NSString *searchEngine;
@property (nonatomic, strong) TBCompatibilityManager *compatibilityManager;
@property (nonatomic, strong) TBAddressParser *addressParser;
@property (nonatomic, strong) TBBookmarkStore *bookmarkStore;
@property (nonatomic, strong) TBHistoryStore *historyStore;
@property (nonatomic, strong) TBWebsitePreferencesStore *websitePreferencesStore;
@property (nonatomic, strong) TBBrowserTabStore *normalTabStore;
@property (nonatomic, strong, nullable) TBBrowserTabStore *privateTabStore;
@property (nonatomic, strong, nullable) WKWebsiteDataStore *privateWebsiteDataStore;
@property (nonatomic, strong) UIButton *tabsButton;
@property (nonatomic, strong) TBFileDownloadManager *fileDownloadManager;
@property (nonatomic, assign) BOOL observingProgress;
@property (nonatomic, strong) NSURL *recoveryAttemptedURL;
@property (nonatomic, strong) UIButton *diagnosticsButton;
@property (nonatomic, strong) UIButton *privacyButton;
@property (nonatomic, copy) NSDictionary *latestCapabilityReport;
@property (nonatomic, strong) NSURL *latestDiagnosticsURL;
@property (nonatomic, assign) BOOL applicationInBackground;
@property (nonatomic, assign) BOOL pendingWebContentRecovery;
@property (nonatomic, assign) BOOL memoryWarningSinceLastNavigation;
@property (nonatomic, assign) BOOL diagnosticsInProgress;
@property (nonatomic, assign) NSUInteger diagnosticsGeneration;
@property (nonatomic, strong) NSLayoutConstraint *toolbarBottomConstraint;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *webViewConstraints;
@property (nonatomic, assign) BOOL privateBrowsingEnabled;
@property (nonatomic, assign) BOOL pendingSafeUnsupportedResponseHandoff;
@property (nonatomic, strong) UIView *privateShieldView;
@property (nonatomic, strong) WKNavigation *historySuppressedNavigation;
@property (nonatomic, strong, nullable) WKNavigation *liveHistoryTraversalNavigation;
@property (nonatomic, assign) BOOL liveHistoryTraversalPending;
@property (nonatomic, strong, nullable) NSURL *liveHistoryTraversalTargetURL;
@property (nonatomic, copy, nullable) NSString *pendingTabHistoryDirection;
- (WKWebView *)newWebViewForPrivateMode:(BOOL)privateMode;
- (void)installWebView:(WKWebView *)webView;
- (void)confirmPrivateBrowsingToggleTapped;
- (void)applyPrivateBrowsingMode:(BOOL)enabled;
- (void)loadURLFromCurrentTabHistory:(NSURL *)url direction:(NSString *)direction;
- (BOOL)traverseLiveWebViewHistoryToURL:(NSURL *)url direction:(NSString *)direction;
- (void)rollbackPendingTabHistoryTraversal;
- (TBBrowserTabStore *)activeTabStore;
- (void)replaceActiveWebView;
- (void)updateTabsButton;
- (void)saveCurrentTabSnapshot;
- (void)showTabsTapped;
- (void)createNewTabTapped;
- (void)switchToTabIdentifier:(NSString *)identifier;
- (void)closeCurrentTabTapped;
- (void)loadSelectedTab;
@end

@implementation TBBrowserViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    NSString *savedEngine = [[NSUserDefaults standardUserDefaults] stringForKey:@"TBSearchEngine"];
    self.searchEngine = ([savedEngine isEqualToString:@"Yandex"] || [savedEngine isEqualToString:@"Google"]) ? savedEngine : @"Google";
    self.compatibilityManager = [[TBCompatibilityManager alloc] init];
    self.addressParser = [[TBAddressParser alloc] init];
    self.bookmarkStore = [[TBBookmarkStore alloc] init];
    self.historyStore = [[TBHistoryStore alloc] init];
    self.websitePreferencesStore = [[TBWebsitePreferencesStore alloc] init];
    self.normalTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:[NSUserDefaults standardUserDefaults] allowsSensitiveURLs:NO];
    self.fileDownloadManager = [[TBFileDownloadManager alloc] init];
    self.applicationInBackground = UIApplication.sharedApplication.applicationState == UIApplicationStateBackground;
    NSNotificationCenter *notificationCenter = [NSNotificationCenter defaultCenter];
    [notificationCenter addObserver:self selector:@selector(applicationDidEnterBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [notificationCenter addObserver:self selector:@selector(applicationWillResignActive:) name:UIApplicationWillResignActiveNotification object:nil];
    [notificationCenter addObserver:self selector:@selector(applicationDidBecomeActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [notificationCenter addObserver:self selector:@selector(keyboardFrameWillChange:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [self buildInterface];
    NSArray<NSDictionary<NSString *, NSString *> *> *storedTabs = [self.normalTabStore allTabs];
    NSString *activeIdentifier = self.normalTabStore.activeTabIdentifier;
    NSDictionary<NSString *, NSString *> *activeTab = nil;
    for (NSDictionary<NSString *, NSString *> *tab in storedTabs) {
        if ([tab[@"id"] isEqualToString:activeIdentifier]) {
            activeTab = tab;
            break;
        }
    }
    BOOL hasPreviousSession = storedTabs.count > 1 || activeTab[@"url"].length > 0 ||
        [[NSUserDefaults standardUserDefaults] boolForKey:@"TBBrowserDidInitializeTabs"];
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"TBBrowserDidInitializeTabs"];
    if (hasPreviousSession) {
        [self loadSelectedTab];
    } else {
        [self loadAddressOrSearch:@"https://www.google.com"];
    }
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];

    // WKWebView's content process is separate. Avoid an immediate reload loop
    // after iOS signals memory pressure; explicit user action can retry later.
    self.memoryWarningSinceLastNavigation = YES;
    self.pendingWebContentRecovery = NO;
    // Stop active navigation during memory pressure; do not immediately reload.
    if (self.webView.loading) [self.webView stopLoading];
    self.progressView.hidden = YES;
    [self updateNavigationButtons];
    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;
    [self.addressField resignFirstResponder];

    self.statusLabel.text = @"Memory is low. Automatic page recovery is paused.";
    self.statusLabel.accessibilityHint = @"If the page stops, tap Reload after memory pressure has eased.";
}

- (void)dealloc {
    [self.fileDownloadManager invalidate];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (self.observingProgress && self.webView) {
        [self.webView removeObserver:self forKeyPath:@"estimatedProgress"];
        self.observingProgress = NO;
    }
}

- (void)buildInterface {
    self.addressField = [[UITextField alloc] init];
    self.addressField.translatesAutoresizingMaskIntoConstraints = NO;
    self.addressField.borderStyle = UITextBorderStyleRoundedRect;
    self.addressField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.addressField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.addressField.keyboardType = UIKeyboardTypeWebSearch;
    self.addressField.returnKeyType = UIReturnKeyGo;
    self.addressField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.addressField.placeholder = @"Search or enter website";
    self.addressField.accessibilityLabel = @"Website address or search";
    self.addressField.delegate = self;
    [self.view addSubview:self.addressField];

    self.searchEngineButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.searchEngineButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchEngineButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [self.searchEngineButton addTarget:self action:@selector(searchEngineTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.searchEngineButton];
    [self updateSearchEngineButton];

    self.goButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.goButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.goButton setTitle:@"Go" forState:UIControlStateNormal];
    self.goButton.accessibilityLabel = @"Go to address or search";
    [self.goButton addTarget:self action:@selector(goTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.goButton];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.translatesAutoresizingMaskIntoConstraints = NO;
    self.progressView.hidden = YES;
    [self.view addSubview:self.progressView];

    self.privateBrowsingEnabled = NO;
    self.webView = [self newWebViewForPrivateMode:self.privateBrowsingEnabled];

    UIView *toolbar = [[UIView alloc] init];
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    toolbar.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    [self.view addSubview:toolbar];

    self.backButton = [self toolbarButton:@"‹" action:@selector(backTapped)];
    self.forwardButton = [self toolbarButton:@"›" action:@selector(forwardTapped)];
    self.reloadButton = [self toolbarButton:@"↻" action:@selector(reloadTapped)];
    self.diagnosticsButton = [self toolbarButton:@"ⓘ" action:@selector(showDiagnosticsTapped)];
    self.diagnosticsButton.accessibilityLabel = @"Page compatibility report";
    self.diagnosticsButton.accessibilityHint = @"Shows local WebKit capabilities for the current page.";
    self.privacyButton = [self toolbarButton:@"⋯" action:@selector(showPrivacyOptionsTapped)];
    self.privacyButton.accessibilityLabel = @"Browser menu";
    self.privacyButton.accessibilityHint = @"Opens bookmarks and privacy options.";
    self.tabsButton = [self toolbarButton:@"▢1" action:@selector(showTabsTapped)];
    self.tabsButton.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    self.tabsButton.accessibilityLabel = @"Tabs";
    self.tabsButton.accessibilityHint = @"Shows open tabs and lets you create, switch, or close a tab.";
    [toolbar addSubview:self.backButton];
    [toolbar addSubview:self.forwardButton];
    [toolbar addSubview:self.privacyButton];
    [toolbar addSubview:self.tabsButton];
    [toolbar addSubview:self.diagnosticsButton];
    [toolbar addSubview:self.reloadButton];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.font = [UIFont systemFontOfSize:11.0];
    self.statusLabel.textColor = [UIColor darkGrayColor];
    self.statusLabel.text = @"Ready";
    [self.view addSubview:self.statusLabel];
    [self installWebView:self.webView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.toolbarBottomConstraint = [toolbar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[
        [self.addressField.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [self.addressField.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.addressField.heightAnchor constraintEqualToConstant:40],
        [self.searchEngineButton.leadingAnchor constraintEqualToAnchor:self.addressField.trailingAnchor constant:5],
        [self.searchEngineButton.centerYAnchor constraintEqualToAnchor:self.addressField.centerYAnchor],
        [self.searchEngineButton.widthAnchor constraintEqualToConstant:58],
        [self.goButton.leadingAnchor constraintEqualToAnchor:self.searchEngineButton.trailingAnchor constant:3],
        [self.goButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.goButton.centerYAnchor constraintEqualToAnchor:self.addressField.centerYAnchor],
        [self.goButton.widthAnchor constraintEqualToConstant:34],
        [self.progressView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.progressView.topAnchor constraintEqualToAnchor:self.addressField.bottomAnchor constant:5],
        [toolbar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [toolbar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        self.toolbarBottomConstraint,
        [toolbar.heightAnchor constraintEqualToConstant:48],
        [self.backButton.leadingAnchor constraintEqualToAnchor:toolbar.leadingAnchor constant:20],
        [self.backButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.forwardButton.centerXAnchor constraintEqualToAnchor:toolbar.centerXAnchor constant:-96],
        [self.forwardButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.privacyButton.centerXAnchor constraintEqualToAnchor:toolbar.centerXAnchor constant:-36],
        [self.privacyButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.tabsButton.centerXAnchor constraintEqualToAnchor:toolbar.centerXAnchor constant:36],
        [self.tabsButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.diagnosticsButton.centerXAnchor constraintEqualToAnchor:toolbar.centerXAnchor constant:96],
        [self.diagnosticsButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.reloadButton.trailingAnchor constraintEqualToAnchor:toolbar.trailingAnchor constant:-20],
        [self.reloadButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.statusLabel.bottomAnchor constraintEqualToAnchor:toolbar.topAnchor constant:-3],
        [self.statusLabel.heightAnchor constraintEqualToConstant:14]
    ]];
    [self updateNavigationButtons];
    [self updateTabsButton];
}

- (WKWebView *)newWebViewForPrivateMode:(BOOL)privateMode {
    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    configuration.allowsInlineMediaPlayback = YES;

    WKUserContentController *contentController = [[WKUserContentController alloc] init];
    TBWeakScriptMessageHandler *messageHandler = [[TBWeakScriptMessageHandler alloc] init];
    messageHandler.target = self;
    [contentController addScriptMessageHandler:messageHandler name:@"twinNavigation"];

    // Main-frame-only, ES5-compatible bridge for URL changes inside single-page apps.
    // It never reads page text, cookies, form values, or JavaScript state.
    NSString *historySyncScript =
        @"(function(){try{"
         "var bridge=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.twinNavigation;"
         "var h=window.history;"
         "if(!bridge||!h||window.__twinHistorySyncInstalled){return;}"
         "window.__twinHistorySyncInstalled=true;"
         "function notify(action){try{bridge.postMessage({action:action});}catch(e){}}"
         "var push=h.pushState;"
         "if(typeof push==='function'){h.pushState=function(){var result=push.apply(this,arguments);notify('push');return result;};}"
         "var replace=h.replaceState;"
         "if(typeof replace==='function'){h.replaceState=function(){var result=replace.apply(this,arguments);notify('replace');return result;};}"
         "window.addEventListener('popstate',function(){notify('traverse');},false);"
         "window.addEventListener('hashchange',function(){notify('push');},false);"
         "}catch(e){}})();";
    WKUserScript *historySyncUserScript = [[WKUserScript alloc]
        initWithSource:historySyncScript
        injectionTime:WKUserScriptInjectionTimeAtDocumentStart
        forMainFrameOnly:YES];
    [contentController addUserScript:historySyncUserScript];
    configuration.userContentController = contentController;

    if (privateMode) {
        if (!self.privateWebsiteDataStore) {
            self.privateWebsiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
        }
        configuration.websiteDataStore = self.privateWebsiteDataStore;
    } else {
        configuration.websiteDataStore = [WKWebsiteDataStore defaultDataStore];
    }
    return [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
}

- (void)installWebView:(WKWebView *)webView {
    webView.translatesAutoresizingMaskIntoConstraints = NO;
    webView.navigationDelegate = self;
    webView.UIDelegate = self;
    webView.allowsBackForwardNavigationGestures = YES;
    [self.view addSubview:webView];

    self.webViewConstraints = @[
        [webView.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor constant:3],
        [webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [webView.bottomAnchor constraintEqualToAnchor:self.statusLabel.topAnchor constant:-3]
    ];
    [NSLayoutConstraint activateConstraints:self.webViewConstraints];
    [webView addObserver:self forKeyPath:@"estimatedProgress"
                options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew
                context:NULL];
    self.observingProgress = YES;
}

- (void)confirmPrivateBrowsingToggleTapped {
    BOOL enteringPrivateMode = !self.privateBrowsingEnabled;
    NSString *title = enteringPrivateMode ? @"Start Private Browsing?" : @"End Private Browsing?";
    NSString *message = enteringPrivateMode
        ? @"The current page will reopen in temporary website storage. TWIN will not add pages from this session to browsing history, and new bookmarks are disabled. Unsaved form data may be lost."
        : @"The temporary session will be discarded, including its cookies, cache, and website storage. The current page will reopen in normal browsing.";
    UIAlertController *confirmation = [UIAlertController alertControllerWithTitle:title
                                                                           message:message
                                                                    preferredStyle:UIAlertControllerStyleAlert];
    [confirmation addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                                      style:UIAlertActionStyleCancel
                                                    handler:nil]];
    __weak typeof(self) weakSelf = self;
    NSString *actionTitle = enteringPrivateMode ? @"Start private session" : @"End private session";
    [confirmation addAction:[UIAlertAction actionWithTitle:actionTitle
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(UIAlertAction *action) {
        [weakSelf applyPrivateBrowsingMode:enteringPrivateMode];
    }]];
    [self presentViewController:confirmation animated:YES completion:nil];
}

- (void)applyPrivateBrowsingMode:(BOOL)enabled {
    if (self.privateBrowsingEnabled == enabled) return;

    if (enabled) [self.fileDownloadManager cancelCurrentDownload];
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    NSURL *currentURL = self.webView.URL;
    if (enabled) {
        self.privateWebsiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
        self.privateTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:nil allowsSensitiveURLs:YES];
        [self.privateTabStore updateActiveTabWithTitle:(self.webView.title ?: @"Private Tab") URL:currentURL];
        [self.privateTabStore setActiveTabScrollOffsetY:self.webView.scrollView.contentOffset.y];
    } else {
        self.privateTabStore = nil;
        NSString *normalActiveID = self.normalTabStore.activeTabIdentifier;
        for (NSDictionary<NSString *, NSString *> *tab in [self.normalTabStore allTabs]) {
            if ([tab[@"id"] isEqualToString:normalActiveID]) {
                NSString *savedURL = tab[@"url"];
                currentURL = savedURL.length ? [NSURL URLWithString:savedURL] : nil;
                break;
            }
        }
    }
    BOOL canRestorePage = [self.addressParser isSupportedWebNavigationURL:currentURL];
    self.historySuppressedNavigation = nil;

    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;
    self.pendingWebContentRecovery = NO;
    self.recoveryAttemptedURL = nil;
    self.memoryWarningSinceLastNavigation = NO;

    self.privateBrowsingEnabled = enabled;
    [self replaceActiveWebView];
    if (!enabled) self.privateWebsiteDataStore = nil;

    self.statusLabel.text = enabled ? @"Private browsing started." : @"Private browsing ended.";
    self.statusLabel.accessibilityHint = enabled
        ? @"This session uses temporary website storage and is not added to local browsing history."
        : @"The temporary private session has been discarded.";

    if (canRestorePage) {
        self.addressField.text = currentURL.absoluteString;
        [self applyWebsitePreferencesForURL:currentURL];
        [self.compatibilityManager prepareWebView:self.webView forURL:currentURL];
        WKNavigation *restorationNavigation = [self.webView loadRequest:[NSURLRequest requestWithURL:currentURL]];
        self.historySuppressedNavigation = restorationNavigation;
    } else {
        self.addressField.text = @"";
        self.historySuppressedNavigation = [self.webView loadHTMLString:
            @"<!doctype html><html><head><meta name='viewport' content='width=device-width, initial-scale=1'></head><body></body></html>"
            baseURL:nil];
    }
    [self updateTabsButton];
    [self updateNavigationButtons];
}


- (TBBrowserTabStore *)activeTabStore {
    if (self.privateBrowsingEnabled) {
        if (!self.privateTabStore) {
            self.privateTabStore = [[TBBrowserTabStore alloc] initWithUserDefaults:nil allowsSensitiveURLs:YES];
        }
        return self.privateTabStore;
    }
    return self.normalTabStore;
}

- (void)replaceActiveWebView {
    self.liveHistoryTraversalNavigation = nil;
    self.liveHistoryTraversalPending = NO;
    self.liveHistoryTraversalTargetURL = nil;
    WKWebView *oldWebView = self.webView;
    if (oldWebView) {
        [oldWebView stopLoading];
        oldWebView.navigationDelegate = nil;
        oldWebView.UIDelegate = nil;
        [NSLayoutConstraint deactivateConstraints:self.webViewConstraints ?: @[]];
        self.webViewConstraints = @[];
        if (self.observingProgress) {
            [oldWebView removeObserver:self forKeyPath:@"estimatedProgress"];
            self.observingProgress = NO;
        }
        [oldWebView removeFromSuperview];
        self.webView = nil;
        oldWebView = nil;
    }
    self.webView = [self newWebViewForPrivateMode:self.privateBrowsingEnabled];
    [self installWebView:self.webView];
}

- (void)updateTabsButton {
    NSUInteger count = [self.activeTabStore allTabs].count;
    [self.tabsButton setTitle:[NSString stringWithFormat:@"▢%lu", (unsigned long)count]
                     forState:UIControlStateNormal];
    self.tabsButton.accessibilityLabel = [NSString stringWithFormat:@"Tabs, %lu open", (unsigned long)count];
    self.tabsButton.accessibilityHint = count >= TBBrowserTabStore.maximumTabCount
        ? @"The five-tab limit is reached. Open the tab list to switch or close a tab."
        : @"Open the tab list to switch tabs or create a new tab.";
}

- (void)saveCurrentTabSnapshot {
    if (!self.webView || !self.activeTabStore) return;
    NSURL *url = self.webView.URL;
    if ([self.addressParser isSupportedWebNavigationURL:url]) {
        [self.activeTabStore updateActiveTabWithTitle:(self.webView.title ?: @"Loading…") URL:url];
        [self.activeTabStore setActiveTabScrollOffsetY:self.webView.scrollView.contentOffset.y];
    } else {
        [self.activeTabStore updateActiveTabWithTitle:@"New Tab" URL:nil];
        [self.activeTabStore setActiveTabScrollOffsetY:0.0];
    }
    [self updateTabsButton];
}

- (void)showTabsTapped {
    [self saveCurrentTabSnapshot];
    TBBrowserTabStore *store = self.activeTabStore;
    NSArray<NSDictionary<NSString *, NSString *> *> *tabs = [store allTabs];
    NSString *activeID = store.activeTabIdentifier;
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Tabs"
                                                                  message:[NSString stringWithFormat:@"%lu of %lu tabs. Only the selected tab keeps a live web view to reduce memory use.", (unsigned long)tabs.count, (unsigned long)TBBrowserTabStore.maximumTabCount]
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    if (tabs.count < TBBrowserTabStore.maximumTabCount) {
        [menu addAction:[UIAlertAction actionWithTitle:@"＋ New Tab"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            [weakSelf createNewTabTapped];
        }]];
    }
    NSUInteger tabNumber = 0;
    for (NSDictionary<NSString *, NSString *> *tab in tabs) {
        tabNumber += 1;
        NSString *identifier = tab[@"id"];
        NSString *title = tab[@"title"].length ? tab[@"title"] : @"New Tab";
        NSString *prefix = [identifier isEqualToString:activeID] ? @"✓ " : @"";
        NSString *actionTitle = [NSString stringWithFormat:@"%@%lu. %@", prefix, (unsigned long)tabNumber, title];
        [menu addAction:[UIAlertAction actionWithTitle:actionTitle
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            [weakSelf switchToTabIdentifier:identifier];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Close Current Tab"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        [weakSelf closeCurrentTabTapped];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.tabsButton;
        menu.popoverPresentationController.sourceRect = self.tabsButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)createNewTabTapped {
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    NSString *identifier = [self.activeTabStore createTab];
    if (!identifier) {
        self.statusLabel.text = @"The maximum of five tabs is open.";
        [self updateTabsButton];
        return;
    }
    [self loadSelectedTab];
}

- (void)switchToTabIdentifier:(NSString *)identifier {
    if ([self.activeTabStore.activeTabIdentifier isEqualToString:identifier]) return;
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    if (![self.activeTabStore selectTabWithIdentifier:identifier]) return;
    [self loadSelectedTab];
}

- (void)closeCurrentTabTapped {
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    NSString *identifier = self.activeTabStore.activeTabIdentifier;
    if (![self.activeTabStore closeTabWithIdentifier:identifier]) return;
    [self loadSelectedTab];
}

- (void)loadSelectedTab {
    NSString *identifier = self.activeTabStore.activeTabIdentifier;
    NSDictionary<NSString *, NSString *> *selectedTab = nil;
    for (NSDictionary<NSString *, NSString *> *tab in [self.activeTabStore allTabs]) {
        if ([tab[@"id"] isEqualToString:identifier]) {
            selectedTab = tab;
            break;
        }
    }
    if (!selectedTab) return;

    self.pendingSafeUnsupportedResponseHandoff = NO;
    self.pendingWebContentRecovery = NO;
    self.recoveryAttemptedURL = nil;
    self.memoryWarningSinceLastNavigation = NO;
    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;
    self.historySuppressedNavigation = nil;
    [self replaceActiveWebView];

    NSString *urlString = selectedTab[@"url"];
    NSURL *url = urlString.length ? [NSURL URLWithString:urlString] : nil;
    BOOL canLoadURL = [self.addressParser isSupportedWebNavigationURL:url];
    if (canLoadURL && !self.privateBrowsingEnabled) {
        canLoadURL = [self.addressParser isSafeToShareURL:url];
    }
    if (canLoadURL) {
        self.addressField.text = url.absoluteString;
        [self applyWebsitePreferencesForURL:url];
        [self.compatibilityManager prepareWebView:self.webView forURL:url];
        self.historySuppressedNavigation = [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
    } else {
        self.addressField.text = @"";
        self.statusLabel.text = self.privateBrowsingEnabled ? @"Private · New Tab" : @"New Tab";
        self.historySuppressedNavigation = [self.webView loadHTMLString:
            @"<!doctype html><html><head><meta name='viewport' content='width=device-width, initial-scale=1'></head><body></body></html>"
            baseURL:nil];
    }
    [self updateTabsButton];
    [self updateNavigationButtons];
}

- (void)updateSearchEngineButton {
    [self.searchEngineButton setTitle:self.searchEngine forState:UIControlStateNormal];
    self.searchEngineButton.accessibilityLabel = [NSString stringWithFormat:@"Search engine: %@. Double tap to change.", self.searchEngine];
}

- (void)searchEngineTapped {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Search engine" message:@"Choose the search engine used for text searches." preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Google" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf setSearchEngine:@"Google"];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Yandex" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf setSearchEngine:@"Yandex"];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (alert.popoverPresentationController) {
        alert.popoverPresentationController.sourceView = self.searchEngineButton;
        alert.popoverPresentationController.sourceRect = self.searchEngineButton.bounds;
    }
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)setSearchEngine:(NSString *)searchEngine {
    _searchEngine = [searchEngine copy];
    [[NSUserDefaults standardUserDefaults] setObject:_searchEngine forKey:@"TBSearchEngine"];
    [self updateSearchEngineButton];
}

- (UIButton *)toolbarButton:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.titleLabel.font = [UIFont systemFontOfSize:27.0 weight:UIFontWeightRegular];
    [button setTitle:title forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)goTapped {
    [self.addressField resignFirstResponder];
    [self loadAddressOrSearch:self.addressField.text];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self goTapped];
    return YES;
}

- (void)keyboardFrameWillChange:(NSNotification *)notification {
    if (!self.toolbarBottomConstraint || !self.view.window) return;

    NSDictionary *userInfo = notification.userInfo;
    NSValue *frameValue = userInfo[UIKeyboardFrameEndUserInfoKey];
    CGRect keyboardFrameInView = CGRectNull;
    if ([frameValue respondsToSelector:@selector(CGRectValue)]) {
        keyboardFrameInView = [self.view convertRect:[frameValue CGRectValue] fromView:nil];
    }

    CGRect intersection = CGRectIsNull(keyboardFrameInView)
        ? CGRectNull
        : CGRectIntersection(self.view.bounds, keyboardFrameInView);
    BOOL keyboardIsDocked = !CGRectIsNull(intersection) &&
        CGRectGetHeight(intersection) > 0.0 &&
        CGRectGetWidth(intersection) >= CGRectGetWidth(self.view.bounds) * 0.8 &&
        CGRectGetMaxY(intersection) >= CGRectGetMaxY(self.view.bounds) - 1.0;

    CGFloat bottomOffset = 0.0;
    if (keyboardIsDocked) {
        CGFloat safeBottomY = CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom;
        bottomOffset = MIN(0.0, CGRectGetMinY(intersection) - safeBottomY);
    }

    self.toolbarBottomConstraint.constant = bottomOffset;
    NSTimeInterval duration = [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    if (duration <= 0.0) duration = 0.25;
    UIViewAnimationCurve curve = [userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];
    UIViewAnimationOptions options = (UIViewAnimationOptions)(curve << 16);
    options |= UIViewAnimationOptionBeginFromCurrentState;

    [UIView animateWithDuration:duration
                          delay:0.0
                        options:options
                     animations:^{
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)applicationDidEnterBackground:(NSNotification *)notification {
    self.applicationInBackground = YES;
    [self saveCurrentTabSnapshot];
}

- (void)applicationWillResignActive:(NSNotification *)notification {
    if (!self.privateBrowsingEnabled || !self.view.window || self.privateShieldView) return;

    UIView *shield = [[UIView alloc] initWithFrame:CGRectZero];
    shield.translatesAutoresizingMaskIntoConstraints = NO;
    shield.backgroundColor = [UIColor colorWithWhite:0.04 alpha:1.0];
    shield.accessibilityViewIsModal = YES;
    shield.accessibilityLabel = @"Private Browsing screen hidden";

    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"Private Browsing";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont systemFontOfSize:20.0 weight:UIFontWeightSemibold];
    title.textAlignment = NSTextAlignmentCenter;
    [shield addSubview:title];

    UIWindow *window = self.view.window;
    [window addSubview:shield];
    [NSLayoutConstraint activateConstraints:@[
        [shield.leadingAnchor constraintEqualToAnchor:window.leadingAnchor],
        [shield.trailingAnchor constraintEqualToAnchor:window.trailingAnchor],
        [shield.topAnchor constraintEqualToAnchor:window.topAnchor],
        [shield.bottomAnchor constraintEqualToAnchor:window.bottomAnchor],
        [title.centerXAnchor constraintEqualToAnchor:shield.centerXAnchor],
        [title.centerYAnchor constraintEqualToAnchor:shield.centerYAnchor]
    ]];
    self.privateShieldView = shield;
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    self.applicationInBackground = NO;
    [self.privateShieldView removeFromSuperview];
    self.privateShieldView = nil;
    if (!self.pendingWebContentRecovery) return;

    self.pendingWebContentRecovery = NO;
    if (self.memoryWarningSinceLastNavigation) {
        self.statusLabel.text = @"Memory is low. Tap Reload when the device is ready.";
        self.statusLabel.accessibilityHint = @"Automatic WebKit recovery was paused after an iOS memory warning.";
        [self updateNavigationButtons];
        return;
    }
    [self attemptWebContentRecoveryForWebView:self.webView];
}

- (void)loadAddressOrSearch:(NSString *)input {
    TBAddressInputKind inputKind = TBAddressInputKindInvalid;
    NSURL *url = [self.addressParser URLForInput:input searchEngine:self.searchEngine kind:&inputKind];

    if (!url || inputKind == TBAddressInputKindInvalid) {
        self.statusLabel.text = @"Invalid or unsupported address";
        self.statusLabel.accessibilityHint = @"Enter a website using HTTP or HTTPS, or enter search text.";
        return;
    }

    [self rollbackPendingTabHistoryTraversal];
    self.historySuppressedNavigation = nil;
    self.recoveryAttemptedURL = nil;
    self.pendingWebContentRecovery = NO;
    self.memoryWarningSinceLastNavigation = NO;
    [self applyWebsitePreferencesForURL:url];
    [self.compatibilityManager prepareWebView:self.webView forURL:url];
    [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
}

- (BOOL)traverseLiveWebViewHistoryToURL:(NSURL *)url direction:(NSString *)direction {
    if (self.liveHistoryTraversalPending ||
        !self.webView ||
        ![self.addressParser isSupportedWebNavigationURL:url]) return NO;

    BOOL movingBack = [direction isEqualToString:@"back"];
    BOOL movingForward = [direction isEqualToString:@"forward"];
    if (!movingBack && !movingForward) return NO;

    WKBackForwardListItem *targetItem = movingBack
        ? self.webView.backForwardList.backItem
        : self.webView.backForwardList.forwardItem;
    // Do not guess: the live WebKit stack must point to the exact URL selected
    // by the tab store, otherwise the safe loadRequest fallback is used.
    if (!targetItem || ![targetItem.URL isEqual:url]) return NO;

    self.recoveryAttemptedURL = nil;
    self.pendingWebContentRecovery = NO;
    self.memoryWarningSinceLastNavigation = NO;
    self.liveHistoryTraversalPending = YES;
    self.liveHistoryTraversalTargetURL = [url copy];
    WKNavigation *navigation = movingBack ? [self.webView goBack] : [self.webView goForward];
    if (!navigation) {
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
        return NO;
    }

    self.liveHistoryTraversalNavigation = navigation;
    return YES;
}

- (void)backTapped {
    if (self.liveHistoryTraversalPending) return;
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    NSURL *targetURL = [self.activeTabStore peekBackURL];
    if (!targetURL) {
        [self updateNavigationButtons];
        return;
    }
    if ([self traverseLiveWebViewHistoryToURL:targetURL direction:@"back"]) {
        [self updateNavigationButtons];
        return;
    }

    NSURL *committedTargetURL = [self.activeTabStore goBackURL];
    if (![committedTargetURL isEqual:targetURL]) {
        [self updateNavigationButtons];
        return;
    }
    [self loadURLFromCurrentTabHistory:targetURL direction:@"back"];
}

- (void)forwardTapped {
    if (self.liveHistoryTraversalPending) return;
    [self rollbackPendingTabHistoryTraversal];
    [self saveCurrentTabSnapshot];
    NSURL *targetURL = [self.activeTabStore peekForwardURL];
    if (!targetURL) {
        [self updateNavigationButtons];
        return;
    }
    if ([self traverseLiveWebViewHistoryToURL:targetURL direction:@"forward"]) {
        [self updateNavigationButtons];
        return;
    }

    NSURL *committedTargetURL = [self.activeTabStore goForwardURL];
    if (![committedTargetURL isEqual:targetURL]) {
        [self updateNavigationButtons];
        return;
    }
    [self loadURLFromCurrentTabHistory:targetURL direction:@"forward"];
}

- (void)loadURLFromCurrentTabHistory:(NSURL *)url direction:(NSString *)direction {
    if (![self.addressParser isSupportedWebNavigationURL:url]) return;
    self.pendingTabHistoryDirection = [direction copy];
    self.recoveryAttemptedURL = nil;
    self.pendingWebContentRecovery = NO;
    self.memoryWarningSinceLastNavigation = NO;
    [self applyWebsitePreferencesForURL:url];
    [self.compatibilityManager prepareWebView:self.webView forURL:url];
    self.historySuppressedNavigation = [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
}


- (void)rollbackPendingTabHistoryTraversal {
    if ([self.pendingTabHistoryDirection isEqualToString:@"back"]) {
        [self.activeTabStore goForwardURL];
    } else if ([self.pendingTabHistoryDirection isEqualToString:@"forward"]) {
        [self.activeTabStore goBackURL];
    }
    self.pendingTabHistoryDirection = nil;
}

- (void)reloadTapped {
    [self rollbackPendingTabHistoryTraversal];
    self.historySuppressedNavigation = nil;
    self.liveHistoryTraversalNavigation = nil;
    self.liveHistoryTraversalPending = NO;
    self.liveHistoryTraversalTargetURL = nil;
    self.pendingWebContentRecovery = NO;
    self.recoveryAttemptedURL = nil;
    if (self.webView.loading) {
        [self.webView stopLoading];
        self.progressView.hidden = YES;
        self.statusLabel.text = @"Loading stopped.";
        self.statusLabel.accessibilityHint = nil;
        [self updateNavigationButtons];
    } else {
        self.recoveryAttemptedURL = nil;
        self.memoryWarningSinceLastNavigation = NO;
        [self.webView reload];
    }
}

- (void)updateNavigationButtons {
    BOOL canStartHistoryTraversal = !self.liveHistoryTraversalPending;
    self.backButton.enabled = canStartHistoryTraversal && [self.activeTabStore canGoBack];
    self.forwardButton.enabled = canStartHistoryTraversal && [self.activeTabStore canGoForward];
    self.backButton.alpha = self.backButton.enabled ? 1.0 : 0.35;
    self.forwardButton.alpha = self.forwardButton.enabled ? 1.0 : 0.35;
    self.backButton.accessibilityLabel = @"Back";
    self.forwardButton.accessibilityLabel = @"Forward";
    BOOL isLoading = self.webView.loading;
    [self.reloadButton setTitle:isLoading ? @"×" : @"↻" forState:UIControlStateNormal];
    self.reloadButton.accessibilityLabel = isLoading ? @"Stop loading" : @"Reload page";
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (object == self.webView && [keyPath isEqualToString:@"estimatedProgress"]) {
        self.progressView.hidden = self.webView.estimatedProgress >= 1.0;
        [self.progressView setProgress:self.webView.estimatedProgress animated:YES];
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)userContentController:(WKUserContentController *)userContentController
      didReceiveScriptMessage:(WKScriptMessage *)message {
    if (![message.name isEqualToString:@"twinNavigation"] ||
        message.webView != self.webView ||
        !message.frameInfo.isMainFrame ||
        ![message.body isKindOfClass:[NSDictionary class]]) return;

    NSString *action = message.body[@"action"];
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url] ||
        url.absoluteString.length > 4096) return;

    if (self.liveHistoryTraversalPending &&
        [url isEqual:self.liveHistoryTraversalTargetURL]) {
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
    }

    BOOL updatedHistory = NO;
    if ([action isEqualToString:@"push"]) {
        updatedHistory = [self.activeTabStore recordNavigationURL:url];
    } else if ([action isEqualToString:@"replace"]) {
        updatedHistory = [self.activeTabStore replaceCurrentNavigationURL:url];
    } else if ([action isEqualToString:@"traverse"]) {
        updatedHistory = [self.activeTabStore moveHistoryIndexToURL:url];
        if (!updatedHistory) updatedHistory = [self.activeTabStore recordNavigationURL:url];
    } else {
        return;
    }
    if (!updatedHistory) return;

    NSString *pageTitle = self.webView.title.length ? self.webView.title : @"Loaded";
    [self.activeTabStore updateActiveTabWithTitle:pageTitle URL:url];
    self.addressField.text = url.absoluteString;

    // A previous capability report belongs to the old SPA route.
    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;

    TBCompatibilityProfile *profile = [self.compatibilityManager profileForURL:url];
    self.statusLabel.text = self.privateBrowsingEnabled
        ? [NSString stringWithFormat:@"Private · %@ · %@", pageTitle, profile.siteName]
        : [NSString stringWithFormat:@"%@ · %@", pageTitle, profile.siteName];
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    if (webView != self.webView) return;
    BOOL isLiveHistoryTraversal = self.liveHistoryTraversalNavigation != nil &&
        navigation == self.liveHistoryTraversalNavigation;
    if (navigation != self.historySuppressedNavigation && !isLiveHistoryTraversal) {
        self.historySuppressedNavigation = nil;
        self.liveHistoryTraversalNavigation = nil;
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
        [self rollbackPendingTabHistoryTraversal];
    }
    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;
    BOOL isRecoveryReload = self.recoveryAttemptedURL && [self.recoveryAttemptedURL isEqual:webView.URL];
    self.statusLabel.text = self.privateBrowsingEnabled
        ? (isRecoveryReload ? @"Private · Recovering…" : @"Private · Loading…")
        : (isRecoveryReload ? @"Recovering page…" : @"Loading…");
    self.statusLabel.accessibilityHint = nil;
    self.progressView.hidden = NO;
    self.progressView.progress = 0;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    if (webView != self.webView) return;
    self.pendingSafeUnsupportedResponseHandoff = NO;
    BOOL isWebPage = [self.addressParser isSupportedWebNavigationURL:webView.URL];
    self.addressField.text = isWebPage ? webView.URL.absoluteString : @"";
    if (self.recoveryAttemptedURL && ![self.recoveryAttemptedURL isEqual:webView.URL]) {
        self.recoveryAttemptedURL = nil;
    }
    if (!isWebPage) {
        [self.activeTabStore updateActiveTabWithTitle:@"New Tab" URL:nil];
        self.statusLabel.text = self.privateBrowsingEnabled ? @"Private · New Tab" : @"New Tab";
        self.progressView.hidden = YES;
        [self updateTabsButton];
        [self updateNavigationButtons];
        return;
    }
    TBCompatibilityProfile *profile = [self.compatibilityManager profileForURL:webView.URL];
    NSString *pageTitle = webView.title.length ? webView.title : @"Loaded";
    BOOL isLiveHistoryTraversal = self.liveHistoryTraversalNavigation != nil &&
        navigation == self.liveHistoryTraversalNavigation;
    if (isLiveHistoryTraversal) {
        self.liveHistoryTraversalNavigation = nil;
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
    }
    BOOL isTabRestoration = navigation == self.historySuppressedNavigation;
    BOOL isTabHistoryTraversal = isTabRestoration && self.pendingTabHistoryDirection.length > 0;
    if (isTabRestoration) self.historySuppressedNavigation = nil;
    self.pendingTabHistoryDirection = nil;
    if (!self.privateBrowsingEnabled && !isTabRestoration && !isLiveHistoryTraversal) {
        [self.historyStore recordTitle:pageTitle URL:webView.URL];
    }
    [self applySavedTextScaleToWebView:webView];
    [self.activeTabStore updateActiveTabWithTitle:pageTitle URL:webView.URL];
    [self.activeTabStore recordNavigationURL:webView.URL];
    if (isTabRestoration && !isTabHistoryTraversal) {
        double savedOffsetY = [self.activeTabStore scrollOffsetYForIdentifier:self.activeTabStore.activeTabIdentifier];
        if (savedOffsetY > 0.0) {
            __weak typeof(self) weakSelf = self;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!weakSelf || weakSelf.webView != webView) return;
                UIScrollView *scrollView = webView.scrollView;
                CGFloat maximumOffsetY = MAX(0.0, scrollView.contentSize.height - scrollView.bounds.size.height);
                CGFloat restoredOffsetY = MIN((CGFloat)savedOffsetY, maximumOffsetY);
                [scrollView setContentOffset:CGPointMake(scrollView.contentOffset.x, restoredOffsetY) animated:NO];
            });
        }
    } else if (isLiveHistoryTraversal) {
        [self.activeTabStore setActiveTabScrollOffsetY:webView.scrollView.contentOffset.y];
    } else {
        [self.activeTabStore setActiveTabScrollOffsetY:0.0];
    }
    [self updateTabsButton];
    self.statusLabel.text = self.privateBrowsingEnabled
        ? [NSString stringWithFormat:@"Private · %@ · %@", pageTitle, profile.siteName]
        : [NSString stringWithFormat:@"%@ · %@", pageTitle, profile.siteName];
    self.progressView.hidden = YES;
    [self updateNavigationButtons];

    // Capability detection is intentionally opt-in from the ⓘ button.
    // A saved non-default text-size preference is the only page script applied here;
    // no capability probe or compatibility rewrite runs during normal navigation.
}

- (NSString *)diagnosticTextForReport:(NSDictionary *)report key:(NSString *)key {
    id value = report[key];
    if ([value isKindOfClass:[NSNumber class]]) return [value boolValue] ? @"Available" : @"Unavailable";
    if ([value isKindOfClass:[NSString class]]) {
        NSString *text = [(NSString *)value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        return text.length > 0 ? text : @"Not declared";
    }
    return @"Not reported";
}

- (void)showPrivacyOptionsTapped {
    NSString *menuMessage = self.privateBrowsingEnabled ? @"Private Browsing is active" : @"Bookmarks and privacy";
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Browser menu"
                                                                  message:menuMessage
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    NSString *privateActionTitle = self.privateBrowsingEnabled ? @"End Private Browsing…" : @"Start Private Browsing…";
    [menu addAction:[UIAlertAction actionWithTitle:privateActionTitle
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        [weakSelf confirmPrivateBrowsingToggleTapped];
    }]];
    NSURL *currentURL = self.webView.URL;
    NSString *currentHost = currentURL.host;
    if (currentHost.length > 0 && !self.privateBrowsingEnabled) {
        BOOL desktopEnabled = [self.websitePreferencesStore isDesktopSiteEnabledForHost:currentHost];
        NSString *displayModeTitle = desktopEnabled ? @"Request Mobile Site" : @"Request Desktop Site";
        [menu addAction:[UIAlertAction actionWithTitle:displayModeTitle
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf toggleCurrentSiteDisplayModeTapped];
        }]];
    }
    if (currentHost.length > 0 && !self.privateBrowsingEnabled) {
        NSInteger textScale = [self.websitePreferencesStore textScalePercentageForHost:currentHost];
        [menu addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Text size (%ld%%)…", (long)textScale]
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf showTextSizeOptionsTapped];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Find on this page…"
                                             style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *action) {
        [weakSelf findOnCurrentPageTapped];
    }]];
    if (!self.privateBrowsingEnabled) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Share page…"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf shareCurrentPageTapped];
        }]];
    }
    if (!self.privateBrowsingEnabled && [self.addressParser isSafeToShareURL:currentURL]) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Copy page address"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf copyCurrentPageAddressTapped];
        }]];
    }
    if (!self.privateBrowsingEnabled &&
        [self.addressParser isSafeToShareURL:currentURL]) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Open in Safari"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf openCurrentPageInSafariTapped];
        }]];
    }
    if (!self.privateBrowsingEnabled) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Bookmark this page"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf bookmarkCurrentPage];
        }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Show bookmarks"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf showBookmarksTapped];
        }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Show history"
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf showHistoryTapped];
        }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Clear browsing history…"
                                                 style:UIAlertActionStyleDestructive
                                               handler:^(UIAlertAction *action) {
            [weakSelf confirmClearHistoryTapped];
        }]];

    }
    if (!self.privateBrowsingEnabled && self.fileDownloadManager.isDownloading) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Cancel file download"
                                                 style:UIAlertActionStyleDestructive
                                               handler:^(UIAlertAction *action) {
            [weakSelf.fileDownloadManager cancelCurrentDownload];
            weakSelf.statusLabel.text = @"Canceling file download…";
        }]];
    }
    if (currentHost.length > 0) {
        [menu addAction:[UIAlertAction actionWithTitle:@"Clear data for this website…"
                                                 style:UIAlertActionStyleDestructive
                                               handler:^(UIAlertAction *action) {
            [weakSelf confirmClearCurrentWebsiteDataTapped];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Clear website data…"
                                             style:UIAlertActionStyleDestructive
                                           handler:^(UIAlertAction *action) {
        [weakSelf confirmClearWebsiteDataTapped];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.privacyButton;
        menu.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)applyWebsitePreferencesForURL:(NSURL *)url {
    NSString *scheme = url.scheme.lowercaseString;
    BOOL isWebURL = [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"];
    if (!isWebURL || url.host.length == 0) {
        self.webView.customUserAgent = nil;
        return;
    }

    if ([self.websitePreferencesStore isDesktopSiteEnabledForHost:url.host]) {
        // This is a user-selected desktop request for this exact host only.
        // The default path leaves WKWebView's native iOS user agent untouched.
        self.webView.customUserAgent = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/13.0 Safari/605.1.15";
    } else {
        self.webView.customUserAgent = nil;
    }
}

- (void)toggleCurrentSiteDisplayModeTapped {
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url] || url.host.length == 0) {
        self.statusLabel.text = @"Open a website before changing its display mode.";
        return;
    }

    BOOL enableDesktop = ![self.websitePreferencesStore isDesktopSiteEnabledForHost:url.host];
    if (![self.websitePreferencesStore setDesktopSiteEnabled:enableDesktop forHost:url.host]) {
        self.statusLabel.text = @"Could not save this site's display preference.";
        return;
    }

    [self applyWebsitePreferencesForURL:url];
    self.statusLabel.text = enableDesktop ? @"Requesting desktop site…" : @"Requesting mobile site…";
    self.statusLabel.accessibilityHint = @"The preference is saved for this hostname only.";
    self.memoryWarningSinceLastNavigation = NO;
    self.recoveryAttemptedURL = nil;
    [self.webView reload];
}

- (void)showTextSizeOptionsTapped {
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url] || url.host.length == 0) return;

    NSInteger currentScale = [self.websitePreferencesStore textScalePercentageForHost:url.host];
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Page text size"
                                                                  message:@"The setting is saved separately for this website."
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    NSArray<NSNumber *> *choices = @[@85, @100, @115, @130, @150];
    for (NSNumber *choice in choices) {
        NSInteger percentage = choice.integerValue;
        NSString *title = [NSString stringWithFormat:@"%@%ld%%",
                           percentage == currentScale ? @"✓ " : @"",
                           (long)percentage];
        [menu addAction:[UIAlertAction actionWithTitle:title
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf setCurrentSiteTextScalePercentage:percentage];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.privacyButton;
        menu.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)setCurrentSiteTextScalePercentage:(NSInteger)percentage {
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url] || url.host.length == 0) return;
    if (![self.websitePreferencesStore setTextScalePercentage:percentage forHost:url.host]) {
        self.statusLabel.text = @"Could not save this site's text size.";
        return;
    }
    self.statusLabel.text = [NSString stringWithFormat:@"Text size set to %ld%%.", (long)percentage];
    self.statusLabel.accessibilityHint = @"This text-size preference is saved for the current hostname only.";
    self.memoryWarningSinceLastNavigation = NO;
    self.recoveryAttemptedURL = nil;
    [self.webView reload];
}

- (void)applySavedTextScaleToWebView:(WKWebView *)webView {
    NSString *host = webView.URL.host;
    if (host.length == 0) return;
    NSInteger percentage = [self.websitePreferencesStore textScalePercentageForHost:host];
    if (percentage == 100) return;

    NSString *script = [NSString stringWithFormat:
        @"(function(){var root=document.documentElement;if(root){root.style.setProperty('-webkit-text-size-adjust','%ld%%');}})();",
        (long)percentage];
    [webView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        if (error) {
            NSLog(@"[TWIN Text Size] Could not apply text-size setting: %@", error.localizedDescription);
        }
    }];
}

- (void)findOnCurrentPageTapped {
    if (!self.webView.URL || self.webView.loading) {
        self.statusLabel.text = @"Wait for a page to finish loading before searching.";
        return;
    }
    UIAlertController *prompt = [UIAlertController alertControllerWithTitle:@"Find on this page"
                                                                    message:@"Search for text in the current page."
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [prompt addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"Text to find";
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.returnKeyType = UIReturnKeySearch;
    }];
    __weak typeof(self) weakSelf = self;
    [prompt addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [prompt addAction:[UIAlertAction actionWithTitle:@"Find next" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *query = prompt.textFields.firstObject.text ?: @"";
        [weakSelf findTextOnCurrentPage:query];
    }]];
    [self presentViewController:prompt animated:YES completion:nil];
}

- (void)findTextOnCurrentPage:(NSString *)query {
    NSString *cleanQuery = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanQuery.length == 0) {
        self.statusLabel.text = @"Enter text to search for.";
        return;
    }
    NSData *encoded = [NSJSONSerialization dataWithJSONObject:@[cleanQuery] options:0 error:nil];
    if (!encoded) {
        self.statusLabel.text = @"Could not prepare the page search.";
        return;
    }
    NSString *json = [[NSString alloc] initWithData:encoded encoding:NSUTF8StringEncoding];
    NSString *script = [NSString stringWithFormat:
        @"(function(q){if(typeof window.find!=='function'){return 'unsupported';}"
         "return window.find(q,false,false,true,false,true,false)?'found':'not-found';})(%@[0]);", json];
    __weak typeof(self) weakSelf = self;
    [self.webView evaluateJavaScript:script completionHandler:^(id result, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf) return;
            if (error || ![result isKindOfClass:[NSString class]]) {
                weakSelf.statusLabel.text = @"Page search is unavailable on this site.";
            } else if ([result isEqualToString:@"found"]) {
                weakSelf.statusLabel.text = [NSString stringWithFormat:@"Found: %@", cleanQuery];
                weakSelf.statusLabel.accessibilityHint = @"The next matching text is selected in the page.";
            } else if ([result isEqualToString:@"unsupported"]) {
                weakSelf.statusLabel.text = @"This page does not support in-page search.";
            } else {
                weakSelf.statusLabel.text = [NSString stringWithFormat:@"No match for: %@", cleanQuery];
            }
        });
    }];
}

- (void)openCurrentPageInSafariTapped {
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url]) {
        self.statusLabel.text = @"Open a website before switching to Safari.";
        return;
    }
    if (![self.addressParser isSafeToShareURL:url]) {
        self.statusLabel.text = @"This page URL contains sensitive sign-in data.";
        self.statusLabel.accessibilityHint = @"The external browser was not opened to avoid exposing authentication or session values.";
        return;
    }

    __weak typeof(self) weakSelf = self;
    [[UIApplication sharedApplication] openURL:url
                                       options:@{}
                             completionHandler:^(BOOL success) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf) return;
            weakSelf.statusLabel.text = success
                ? @"Page opened outside TWIN Browser."
                : @"Could not open this page in Safari.";
        });
    }];
}

- (void)copyCurrentPageAddressTapped {
    NSURL *url = self.webView.URL;
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Copying page addresses is disabled in Private Browsing.";
        self.statusLabel.accessibilityHint = @"Private session URLs are not copied to the system clipboard.";
        return;
    }
    if (![self.addressParser isSupportedWebNavigationURL:url]) {
        self.statusLabel.text = @"Open a website before copying its address.";
        return;
    }
    if (![self.addressParser isSafeToShareURL:url]) {
        self.statusLabel.text = @"This page URL contains sensitive sign-in data.";
        self.statusLabel.accessibilityHint = @"The address was not copied to avoid exposing authentication or session values.";
        return;
    }

    UIPasteboard.generalPasteboard.string = url.absoluteString;
    self.statusLabel.text = @"Page address copied.";
    self.statusLabel.accessibilityHint = @"The current page address was copied to the system clipboard.";
}

- (void)shareCurrentPageTapped {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Sharing is disabled in Private Browsing.";
        return;
    }
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url]) {
        self.statusLabel.text = @"Open a website before sharing.";
        return;
    }
    if (![self.addressParser isSafeToShareURL:url]) {
        self.statusLabel.text = @"This page URL contains sensitive sign-in data.";
        self.statusLabel.accessibilityHint = @"The share sheet was not opened to avoid exposing authentication or session values.";
        return;
    }
    NSString *title = self.webView.title.length ? self.webView.title : url.host;
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[title, url]
                                                                           applicationActivities:nil];
    if (activity.popoverPresentationController) {
        activity.popoverPresentationController.sourceView = self.privacyButton;
        activity.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:activity animated:YES completion:nil];
}

- (void)bookmarkCurrentPage {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Bookmarks are disabled in Private Browsing.";
        self.statusLabel.accessibilityHint = @"Pages from a private session are not saved to the local bookmark list.";
        return;
    }
    NSURL *url = self.webView.URL;
    if (![self.addressParser isSupportedWebNavigationURL:url]) {
        self.statusLabel.text = @"Open a website before bookmarking.";
        self.statusLabel.accessibilityHint = @"Only HTTP and HTTPS pages can be saved.";
        return;
    }

    NSString *title = self.webView.title.length ? self.webView.title : url.host;
    if ([self.bookmarkStore addBookmarkWithTitle:title URL:url]) {
        self.statusLabel.text = @"Bookmark saved.";
        self.statusLabel.accessibilityHint = [NSString stringWithFormat:@"Saved %@ to bookmarks.", title];
    } else {
        self.statusLabel.text = @"Bookmark not added.";
        self.statusLabel.accessibilityHint = @"This page may already be bookmarked, or the 30-bookmark limit was reached.";
    }
}

- (void)showBookmarksTapped {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Bookmarks are unavailable in Private Browsing.";
        return;
    }
    NSArray<NSDictionary<NSString *, NSString *> *> *bookmarks = [self.bookmarkStore allBookmarks];
    if (bookmarks.count == 0) {
        UIAlertController *empty = [UIAlertController alertControllerWithTitle:@"Bookmarks"
                                                                         message:@"No bookmarks yet. Open a page and choose “Bookmark this page” from the browser menu."
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [empty addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:empty animated:YES completion:nil];
        return;
    }

    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Bookmarks"
                                                                  message:@"Choose a page to open."
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [bookmarks enumerateObjectsUsingBlock:^(NSDictionary<NSString *,NSString *> *bookmark, NSUInteger index, BOOL *stop) {
        NSString *title = bookmark[@"title"] ?: bookmark[@"url"];
        NSString *url = bookmark[@"url"];
        [menu addAction:[UIAlertAction actionWithTitle:title
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf loadAddressOrSearch:url];
        }]];
    }];
    [menu addAction:[UIAlertAction actionWithTitle:@"Remove a bookmark…"
                                             style:UIAlertActionStyleDestructive
                                           handler:^(UIAlertAction *action) {
        [weakSelf showRemoveBookmarkMenuTapped];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.privacyButton;
        menu.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)showRemoveBookmarkMenuTapped {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Bookmarks cannot be changed in Private Browsing.";
        return;
    }
    NSArray<NSDictionary<NSString *, NSString *> *> *bookmarks = [self.bookmarkStore allBookmarks];
    if (bookmarks.count == 0) return;

    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Remove bookmark"
                                                                  message:@"Select the saved page to remove."
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [bookmarks enumerateObjectsUsingBlock:^(NSDictionary<NSString *,NSString *> *bookmark, NSUInteger index, BOOL *stop) {
        NSString *title = bookmark[@"title"] ?: bookmark[@"url"];
        [menu addAction:[UIAlertAction actionWithTitle:title
                                                 style:UIAlertActionStyleDestructive
                                               handler:^(UIAlertAction *action) {
            if (!weakSelf || weakSelf.privateBrowsingEnabled) return;
            if ([weakSelf.bookmarkStore removeBookmarkAtIndex:index]) {
                weakSelf.statusLabel.text = @"Bookmark removed.";
                weakSelf.statusLabel.accessibilityHint = [NSString stringWithFormat:@"%@ was removed from bookmarks.", title];
            }
        }]];
    }];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.privacyButton;
        menu.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)showHistoryTapped {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Browsing history is unavailable in Private Browsing.";
        return;
    }
    NSArray<NSDictionary<NSString *, id> *> *entries = [self.historyStore allHistory];
    if (entries.count == 0) {
        UIAlertController *empty = [UIAlertController alertControllerWithTitle:@"History"
                                                                         message:@"No browsing history yet."
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [empty addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:empty animated:YES completion:nil];
        return;
    }

    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"History"
                                                                  message:@"Recent pages saved on this device."
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    NSUInteger count = MIN(entries.count, 20);
    for (NSUInteger index = 0; index < count; index++) {
        NSDictionary<NSString *, id> *entry = entries[index];
        NSString *title = entry[@"title"] ?: @"Website";
        NSString *url = entry[@"url"];
        if (![url isKindOfClass:[NSString class]]) continue;
        [menu addAction:[UIAlertAction actionWithTitle:title
                                                 style:UIAlertActionStyleDefault
                                               handler:^(UIAlertAction *action) {
            [weakSelf loadAddressOrSearch:url];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (menu.popoverPresentationController) {
        menu.popoverPresentationController.sourceView = self.privacyButton;
        menu.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)confirmClearHistoryTapped {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"Browsing history cannot be changed in Private Browsing.";
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Clear browsing history?"
                                                                   message:@"This removes TWIN Browser's locally saved list of visited pages. Cookies, website storage, bookmarks, and Safari history are not changed."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Clear history"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        if (!weakSelf || weakSelf.privateBrowsingEnabled) return;
        [weakSelf.historyStore clearHistory];
        weakSelf.statusLabel.text = @"Browsing history cleared.";
        weakSelf.statusLabel.accessibilityHint = @"Website data and saved bookmarks were not changed.";
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirmClearCurrentWebsiteDataTapped {
    NSURL *url = self.webView.URL;
    NSString *host = url.host;
    if (![self.addressParser isSupportedWebNavigationURL:url] || host.length == 0) {
        self.statusLabel.text = @"Open a website before clearing its data.";
        return;
    }

    NSString *message = [NSString stringWithFormat:
        @"This removes stored website data for the matching %@ website record in TWIN Browser. You may be signed out. Other site records, bookmarks, browsing history, search preference, and Safari data are not changed. Reload this page after clearing.",
        host];
    UIAlertController *confirmation = [UIAlertController alertControllerWithTitle:@"Clear data for this website?"
                                                                           message:message
                                                                    preferredStyle:UIAlertControllerStyleAlert];
    [confirmation addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [confirmation addAction:[UIAlertAction actionWithTitle:@"Clear site data"
                                                      style:UIAlertActionStyleDestructive
                                                    handler:^(UIAlertAction *action) {
        [weakSelf clearWebsiteDataForHost:host];
    }]];
    [self presentViewController:confirmation animated:YES completion:nil];
}

- (void)clearWebsiteDataForHost:(NSString *)host {
    NSString *normalizedHost = host.lowercaseString;
    if ([normalizedHost hasSuffix:@"."]) {
        normalizedHost = [normalizedHost substringToIndex:normalizedHost.length - 1];
    }
    if (normalizedHost.length == 0) return;

    self.statusLabel.text = @"Finding stored data for this website…";
    WKWebsiteDataStore *dataStore = self.webView.configuration.websiteDataStore;
    NSSet<NSString *> *dataTypes = [WKWebsiteDataStore allWebsiteDataTypes];
    __weak typeof(self) weakSelf = self;
    [dataStore fetchDataRecordsOfTypes:dataTypes completionHandler:^(NSArray<WKWebsiteDataRecord *> *records) {
        NSMutableArray<WKWebsiteDataRecord *> *matchingRecords = [NSMutableArray array];
        for (WKWebsiteDataRecord *record in records) {
            NSString *recordName = record.displayName.lowercaseString;
            BOOL exactMatch = [normalizedHost isEqualToString:recordName];
            NSString *domainSuffix = [@"." stringByAppendingString:recordName];
            BOOL subdomainMatch = recordName.length > 0 && [normalizedHost hasSuffix:domainSuffix];
            if (exactMatch || subdomainMatch) [matchingRecords addObject:record];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf) return;
            if (matchingRecords.count == 0) {
                weakSelf.statusLabel.text = @"No stored data was found for this website.";
                weakSelf.statusLabel.accessibilityHint = @"Other websites and browser preferences were not changed.";
                return;
            }

            [dataStore removeDataOfTypes:dataTypes forDataRecords:matchingRecords completionHandler:^{
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!weakSelf) return;
                    weakSelf.latestCapabilityReport = nil;
                    weakSelf.latestDiagnosticsURL = nil;
                    weakSelf.statusLabel.text = @"Website data cleared.";
                    weakSelf.statusLabel.accessibilityHint = @"Only matching website data records were removed. Reload the current page to refresh its session.";
                });
            }];
        });
    }];
}

- (void)confirmClearWebsiteDataTapped {
    NSString *message = self.privateBrowsingEnabled
        ? @"This removes cookies, cached files, local storage, and website databases for every site in the current Private Browsing session. Normal browsing data, bookmarks, history, and Safari data are not changed."
        : @"This removes cookies, cached files, local storage, and website databases for every site in TWIN Browser. You may be signed out. The current page stays open; reload it to refresh its session. Your Google/Yandex search preference is kept. Safari data is not affected.";
    UIAlertController *confirmation = [UIAlertController alertControllerWithTitle:@"Clear all website data?"
                                                                           message:message
                                                                    preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [confirmation addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [confirmation addAction:[UIAlertAction actionWithTitle:@"Clear data"
                                                      style:UIAlertActionStyleDestructive
                                                    handler:^(UIAlertAction *action) {
        [weakSelf clearAllWebsiteData];
    }]];
    [self presentViewController:confirmation animated:YES completion:nil];
}

- (void)clearAllWebsiteData {
    WKWebsiteDataStore *dataStore = self.webView.configuration.websiteDataStore;
    NSSet<NSString *> *dataTypes = [WKWebsiteDataStore allWebsiteDataTypes];
    __weak typeof(self) weakSelf = self;
    [dataStore removeDataOfTypes:dataTypes
                     modifiedSince:[NSDate distantPast]
                 completionHandler:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf) return;
            weakSelf.latestCapabilityReport = nil;
            weakSelf.latestDiagnosticsURL = nil;
            weakSelf.statusLabel.text = weakSelf.privateBrowsingEnabled
                ? @"Private session data cleared."
                : @"Website data cleared.";
            weakSelf.statusLabel.accessibilityHint = weakSelf.privateBrowsingEnabled
                ? @"Temporary cookies, caches, local storage, and website databases were removed from the current private session."
                : @"Cookies, caches, local storage, and website databases were removed. Reload the current page to refresh its session.";
        });
    }];
}

- (void)showDiagnosticsTapped {
    NSURL *pageURL = self.webView.URL;
    if (!pageURL) {
        self.statusLabel.text = @"Open a website before requesting diagnostics.";
        self.statusLabel.accessibilityHint = @"No page is currently loaded.";
        return;
    }
    if (self.webView.loading) {
        self.statusLabel.text = @"Wait for the page to finish before checking compatibility.";
        self.statusLabel.accessibilityHint = @"Diagnostics are not run while a page is loading.";
        return;
    }

    BOOL reportMatchesPage = self.latestCapabilityReport &&
        self.latestDiagnosticsURL && [pageURL isEqual:self.latestDiagnosticsURL];
    if (reportMatchesPage) {
        [self presentDiagnosticsForURL:pageURL report:self.latestCapabilityReport];
        return;
    }

    if (self.diagnosticsInProgress) return;
    self.diagnosticsInProgress = YES;
    self.diagnosticsButton.enabled = NO;
    self.statusLabel.text = @"Checking local browser capabilities…";
    self.statusLabel.accessibilityHint = @"The compatibility report runs only after you request it.";

    NSUInteger generation = self.diagnosticsGeneration;
    __weak typeof(self) weakSelf = self;
    [self.compatibilityManager diagnoseWebView:self.webView completion:^(NSDictionary *capabilities) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf || weakSelf.diagnosticsGeneration != generation) return;

            weakSelf.diagnosticsInProgress = NO;
            weakSelf.diagnosticsButton.enabled = YES;
            if (![weakSelf.webView.URL isEqual:pageURL]) return;

            if (!capabilities) {
                weakSelf.statusLabel.text = @"Could not read browser capabilities.";
                weakSelf.statusLabel.accessibilityHint = @"Try again after the page is stable.";
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Page compatibility"
                                                                               message:@"TWIN Browser could not complete the local capability check. The page itself has not been modified."
                                                                        preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
                [weakSelf presentViewController:alert animated:YES completion:nil];
                return;
            }

            weakSelf.latestCapabilityReport = capabilities;
            weakSelf.latestDiagnosticsURL = pageURL;
            [weakSelf presentDiagnosticsForURL:pageURL report:capabilities];
        });
    }];
}

- (void)presentDiagnosticsForURL:(NSURL *)pageURL report:(NSDictionary *)report {
    TBCompatibilityProfile *profile = [self.compatibilityManager profileForURL:pageURL];
    NSMutableString *message = [NSMutableString stringWithFormat:
        @"Site: %@\nProfile: %@ (%@)\niOS: %@\nEngine: WKWebView / system WebKit",
        profile.siteName, profile.strategy, profile.profileVersion, [UIDevice currentDevice].systemVersion];
    if (pageURL.host.length) [message appendFormat:@"\nHost: %@", pageURL.host];

    NSArray<NSString *> *potentialLimitations =
        [self.compatibilityManager potentialLimitationsForReport:report profile:profile];
    [message appendString:@"\n\nPotential compatibility limitations (API signals only)"];
    for (NSString *limitation in potentialLimitations) {
        [message appendFormat:@"\n• %@", limitation];
    }

    [message appendFormat:
        @"\n\nJavaScript / APIs\nFetch: %@\nPromise: %@\nURLSearchParams: %@\nWebAssembly: %@\nIntersectionObserver: %@\nResizeObserver: %@\nMutationObserver: %@\nrequestAnimationFrame: %@\nCSS.supports: %@\nHistory API: %@\nWebGL 1: %@\nWebGL 2: %@\nlocalStorage: %@\nsessionStorage: %@\nService Worker: %@\nIndexedDB: %@"
        @"\n\nVideo / streaming signals\nVideo element: %@\nInline playback: %@\nNative fullscreen API: %@\nPicture in Picture: %@\nVideo frame callback: %@\nMediaRecorder: %@\nWebRTC: %@\nMedia Session: %@"
        @"\n\nNative codec declarations\nHLS: %@\nHLS alternate MIME: %@\nMP4 H.264 baseline: %@\nMP4 H.264 high: %@\nAAC in MP4: %@\nWebM VP8: %@\nWebM VP9: %@"
        @"\n\nMedia Source Extensions\nMSE: %@\nMSE H.264 baseline: %@\nMSE H.264 high: %@\nMSE AAC: %@\nMSE VP9 in MP4: %@\nMSE VP9 in WebM: %@"
        @"\n\nRuntime video snapshot (main document only)\nVideo elements found: %@\nSelected video readyState: %@\nSelected video networkState: %@\nSelected video error: %@\nPaused: %@\nEnded: %@\nHas decoded dimensions: %@\nPlayback time advanced: %@\nMuted: %@\nAutoplay requested: %@\nProbe scope: %@"
        @"\n\nRuntime state is a one-time snapshot. It does not inspect media URLs, page text, cookies, or credentials. Players inside iframes or shadow roots may not be visible."
        @"\nThese are browser capability declarations only. Runtime playback state is a one-time snapshot. Neither type of signal proves that a website or a particular stream will play.",
        [self diagnosticTextForReport:report key:@"fetch"],
        [self diagnosticTextForReport:report key:@"promise"],
        [self diagnosticTextForReport:report key:@"urlSearchParams"],
        [self diagnosticTextForReport:report key:@"webAssembly"],
        [self diagnosticTextForReport:report key:@"intersectionObserver"],
        [self diagnosticTextForReport:report key:@"resizeObserver"],
        [self diagnosticTextForReport:report key:@"mutationObserver"],
        [self diagnosticTextForReport:report key:@"requestAnimationFrame"],
        [self diagnosticTextForReport:report key:@"cssSupports"],
        [self diagnosticTextForReport:report key:@"historyPushState"],
        [self diagnosticTextForReport:report key:@"webgl"],
        [self diagnosticTextForReport:report key:@"webgl2"],
        [self diagnosticTextForReport:report key:@"localStorage"],
        [self diagnosticTextForReport:report key:@"sessionStorage"],
        [self diagnosticTextForReport:report key:@"serviceWorker"],
        [self diagnosticTextForReport:report key:@"indexedDB"],
        [self diagnosticTextForReport:report key:@"videoElement"],
        [self diagnosticTextForReport:report key:@"playsInline"],
        [self diagnosticTextForReport:report key:@"webkitEnterFullscreen"],
        [self diagnosticTextForReport:report key:@"pictureInPicture"],
        [self diagnosticTextForReport:report key:@"requestVideoFrameCallback"],
        [self diagnosticTextForReport:report key:@"mediaRecorder"],
        [self diagnosticTextForReport:report key:@"webRTC"],
        [self diagnosticTextForReport:report key:@"mediaSession"],
        [self diagnosticTextForReport:report key:@"hls"],
        [self diagnosticTextForReport:report key:@"hlsXmpegurl"],
        [self diagnosticTextForReport:report key:@"mp4"],
        [self diagnosticTextForReport:report key:@"mp4H264High"],
        [self diagnosticTextForReport:report key:@"aac"],
        [self diagnosticTextForReport:report key:@"webmVP8"],
        [self diagnosticTextForReport:report key:@"webmVP9"],
        [self diagnosticTextForReport:report key:@"mediaSource"],
        [self diagnosticTextForReport:report key:@"mseH264"],
        [self diagnosticTextForReport:report key:@"mseH264High"],
        [self diagnosticTextForReport:report key:@"mseAAC"],
        [self diagnosticTextForReport:report key:@"mseVP9"],
        [self diagnosticTextForReport:report key:@"mseWebMVP9"],
        [self diagnosticTextForReport:report key:@"runtimeVideoCount"],
        [self diagnosticTextForReport:report key:@"runtimeVideoReadyState"],
        [self diagnosticTextForReport:report key:@"runtimeVideoNetworkState"],
        [self diagnosticTextForReport:report key:@"runtimeVideoError"],
        [self diagnosticTextForReport:report key:@"runtimeVideoPaused"],
        [self diagnosticTextForReport:report key:@"runtimeVideoEnded"],
        [self diagnosticTextForReport:report key:@"runtimeVideoHasDimensions"],
        [self diagnosticTextForReport:report key:@"runtimeVideoHasAdvanced"],
        [self diagnosticTextForReport:report key:@"runtimeVideoMuted"],
        [self diagnosticTextForReport:report key:@"runtimeVideoAutoplay"],
        [self diagnosticTextForReport:report key:@"runtimeVideoScope"]];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Page compatibility"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Copy report"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        UIPasteboard.generalPasteboard.string = message;
        weakSelf.statusLabel.text = @"Compatibility report copied.";
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (webView != self.webView) return;
    self.pendingSafeUnsupportedResponseHandoff = NO;
    if (navigation == self.liveHistoryTraversalNavigation) {
        self.liveHistoryTraversalNavigation = nil;
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
    }
    if (navigation == self.historySuppressedNavigation) {
        self.historySuppressedNavigation = nil;
        [self rollbackPendingTabHistoryTraversal];
    }
    [self showNavigationError:error];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (webView != self.webView) return;
    self.pendingSafeUnsupportedResponseHandoff = NO;
    if (navigation == self.liveHistoryTraversalNavigation) {
        self.liveHistoryTraversalNavigation = nil;
        self.liveHistoryTraversalPending = NO;
        self.liveHistoryTraversalTargetURL = nil;
    }
    if (navigation == self.historySuppressedNavigation) {
        self.historySuppressedNavigation = nil;
        if ([self.pendingTabHistoryDirection isEqualToString:@"back"]) [self.activeTabStore goForwardURL];
        else if ([self.pendingTabHistoryDirection isEqualToString:@"forward"]) [self.activeTabStore goBackURL];
        self.pendingTabHistoryDirection = nil;
    }
    [self showNavigationError:error];
}

- (void)showNavigationError:(NSError *)error {
    if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled) {
        [self.progressView setProgress:0.0 animated:NO];
        self.progressView.hidden = YES;
        [self updateNavigationButtons];
        return;
    }

    NSString *message = @"Could not load this page.";
    if ([error.domain isEqualToString:NSURLErrorDomain]) {
        switch (error.code) {
            case NSURLErrorNotConnectedToInternet:
                message = @"No internet connection.";
                break;
            case NSURLErrorTimedOut:
                message = @"Connection timed out.";
                break;
            case NSURLErrorCannotFindHost:
            case NSURLErrorDNSLookupFailed:
                message = @"Website address could not be found.";
                break;
            case NSURLErrorCannotConnectToHost:
                message = @"Could not connect to the website.";
                break;
            case NSURLErrorNetworkConnectionLost:
                message = @"Network connection was lost.";
                break;
            case NSURLErrorSecureConnectionFailed:
            case NSURLErrorServerCertificateUntrusted:
            case NSURLErrorServerCertificateHasBadDate:
            case NSURLErrorServerCertificateHasUnknownRoot:
            case NSURLErrorServerCertificateNotYetValid:
                message = @"Secure connection failed. Check the website certificate and device date.";
                break;
            case NSURLErrorAppTransportSecurityRequiresSecureConnection:
                message = @"This website requires a secure HTTPS connection.";
                break;
            default:
                break;
        }
    }

    NSLog(@"[TWIN Navigation] %@ (%ld): %@", error.domain, (long)error.code, error.localizedDescription);
    self.statusLabel.text = message;
    self.statusLabel.accessibilityHint = error.localizedDescription;
    self.progressView.hidden = YES;
    [self updateNavigationButtons];
}

- (void)attemptWebContentRecoveryForWebView:(WKWebView *)webView {
    if (self.memoryWarningSinceLastNavigation) {
        self.statusLabel.text = @"Memory is low. Tap Reload when the device is ready.";
        self.statusLabel.accessibilityHint = @"Automatic recovery is paused after an iOS memory warning.";
        [self.progressView setHidden:YES];
        [self updateNavigationButtons];
        return;
    }

    NSURL *failedURL = webView.URL;
    if (!failedURL || [self.recoveryAttemptedURL isEqual:failedURL]) {
        self.statusLabel.text = @"Page process stopped. Tap Reload to retry.";
        self.statusLabel.accessibilityHint = @"Automatic recovery has already been attempted for this page. Tap Reload to retry manually.";
        [self.progressView setHidden:YES];
        [self updateNavigationButtons];
        return;
    }

    // Only one automatic recovery is attempted per URL, preventing crash loops.
    self.recoveryAttemptedURL = failedURL;
    self.statusLabel.text = @"Page stopped. Trying one recovery reload…";
    self.statusLabel.accessibilityHint = @"WebKit's content process stopped. TWIN Browser will try one reload.";
    [self.progressView setHidden:NO];
    self.progressView.progress = 0.0;
    [self updateNavigationButtons];
    [webView reload];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    // A callback from a replaced WebView must not recover or mutate the active one.
    if (webView != self.webView) return;

    self.diagnosticsGeneration += 1;
    self.diagnosticsInProgress = NO;
    self.diagnosticsButton.enabled = YES;
    self.latestCapabilityReport = nil;
    self.latestDiagnosticsURL = nil;
    [self.progressView setHidden:YES];

    if (self.memoryWarningSinceLastNavigation) {
        self.pendingWebContentRecovery = NO;
        self.statusLabel.text = @"Page stopped after a memory warning. Tap Reload to retry.";
        self.statusLabel.accessibilityHint = @"Automatic recovery is paused to avoid repeating memory pressure.";
        [self updateNavigationButtons];
        return;
    }

    UIApplicationState state = UIApplication.sharedApplication.applicationState;
    if (self.applicationInBackground || state != UIApplicationStateActive) {
        self.pendingWebContentRecovery = YES;
        self.statusLabel.text = @"Page stopped. Recovery is paused until TWIN Browser is active.";
        self.statusLabel.accessibilityHint = @"The WebKit content process stopped while the app was inactive. Recovery will be attempted when the app becomes active.";
        [self updateNavigationButtons];
        return;
    }

    [self attemptWebContentRecoveryForWebView:webView];
}

- (void)webView:(WKWebView *)webView
 decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
 decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    if (webView != self.webView) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    BOOL isMainFrameNavigation = !navigationAction.targetFrame || navigationAction.targetFrame.isMainFrame;
    if (isMainFrameNavigation) self.pendingSafeUnsupportedResponseHandoff = NO;

    NSString *scheme = navigationAction.request.URL.scheme.lowercaseString;
    BOOL isExternalAppLink = [@[@"mailto", @"tel", @"sms"] containsObject:scheme];

    if (isExternalAppLink) {
        if (self.privateBrowsingEnabled) {
            decisionHandler(WKNavigationActionPolicyCancel);
            self.statusLabel.text = @"External app links are disabled in Private Browsing.";
            self.statusLabel.accessibilityHint = @"Mail, phone, and SMS links are blocked during a private session.";
            return;
        }

        // Only a direct user click may hand off to another application.
        if (navigationAction.navigationType != WKNavigationTypeLinkActivated) {
            decisionHandler(WKNavigationActionPolicyCancel);
            return;
        }

        NSURL *externalURL = navigationAction.request.URL;
        __weak typeof(self) weakSelf = self;
        [[UIApplication sharedApplication] openURL:externalURL
                                           options:@{}
                                 completionHandler:^(BOOL success) {
            if (success || !weakSelf) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                weakSelf.statusLabel.text = @"No app can open this link.";
            });
        }];
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }

    BOOL isSupportedWebScheme = [self.addressParser isSupportedWebNavigationURL:navigationAction.request.URL];
    if (!isSupportedWebScheme) {
        // Only web pages may navigate inside the browser. Custom URI schemes are
        // blocked unless they are one of the explicit, user-clicked handoffs above.
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }

    if (isMainFrameNavigation) {
        NSString *httpMethod = navigationAction.request.HTTPMethod;
        BOOL isGET = httpMethod.length == 0 || [httpMethod caseInsensitiveCompare:@"GET"] == NSOrderedSame;
        self.pendingSafeUnsupportedResponseHandoff = navigationAction.navigationType == WKNavigationTypeLinkActivated && isGET;
        [self applyWebsitePreferencesForURL:navigationAction.request.URL];
    }
    BOOL isUserNavigation = navigationAction.navigationType == WKNavigationTypeLinkActivated ||
        navigationAction.navigationType == WKNavigationTypeFormSubmitted ||
        navigationAction.navigationType == WKNavigationTypeFormResubmitted ||
        navigationAction.navigationType == WKNavigationTypeBackForward;
    BOOL targetChanged = navigationAction.request.URL &&
        ![navigationAction.request.URL isEqual:webView.URL];

    if (isMainFrameNavigation && (isUserNavigation || targetChanged)) {
        self.recoveryAttemptedURL = nil;
    }
    if (isMainFrameNavigation && isUserNavigation) {
        self.memoryWarningSinceLastNavigation = NO;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}

- (void)webView:(WKWebView *)webView
 decidePolicyForNavigationResponse:(WKNavigationResponse *)navigationResponse
 decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
    // Ignore delayed callbacks from a WebView that has already been replaced.
    if (webView != self.webView) {
        decisionHandler(WKNavigationResponsePolicyCancel);
        return;
    }

    NSHTTPURLResponse *httpResponse = [navigationResponse.response isKindOfClass:[NSHTTPURLResponse class]]
        ? (NSHTTPURLResponse *)navigationResponse.response
        : nil;
    BOOL serverRequestsAttachment = [TBFileDownloadManager responseRequiresAttachmentHandling:httpResponse];
    BOOL responseCanBePresentedInline = navigationResponse.canShowMIMEType && !serverRequestsAttachment;

    if (navigationResponse.isForMainFrame && !responseCanBePresentedInline) {
        NSURL *responseURL = navigationResponse.response.URL;
        BOOL mayOfferSafari = self.pendingSafeUnsupportedResponseHandoff;
        self.pendingSafeUnsupportedResponseHandoff = NO;
        decisionHandler(WKNavigationResponsePolicyCancel);
        [self.progressView setProgress:0.0 animated:NO];
        self.progressView.hidden = YES;
        [self updateNavigationButtons];
        [self presentUnsupportedResponseForURL:responseURL mayOfferSafari:mayOfferSafari];
        return;
    }

    if (navigationResponse.isForMainFrame) self.pendingSafeUnsupportedResponseHandoff = NO;
    decisionHandler(WKNavigationResponsePolicyAllow);
}

- (void)presentDownloadedFileAtURL:(NSURL *)fileURL {
    if (!fileURL || !self.view.window || self.privateBrowsingEnabled) {
        [self.fileDownloadManager removeDownloadedFileAtURL:fileURL];
        if (!self.privateBrowsingEnabled) self.statusLabel.text = @"The downloaded file could not be opened.";
        return;
    }

    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[fileURL]
                                                                           applicationActivities:nil];
    __weak typeof(self) weakSelf = self;
    __weak TBFileDownloadManager *weakDownloadManager = self.fileDownloadManager;
    activity.completionWithItemsHandler = ^(UIActivityType activityType, BOOL completed, NSArray *returnedItems, NSError *activityError) {
        [weakDownloadManager removeDownloadedFileAtURL:fileURL];
        if (!weakSelf) return;
        weakSelf.statusLabel.text = activityError
            ? @"The file could not be shared."
            : (completed ? @"The downloaded file was shared." : @"The downloaded file was not shared.");
    };
    if (activity.popoverPresentationController) {
        activity.popoverPresentationController.sourceView = self.privacyButton;
        activity.popoverPresentationController.sourceRect = self.privacyButton.bounds;
    }
    [self presentViewController:activity animated:YES completion:nil];
}

- (void)presentUnsupportedResponseForURL:(NSURL *)url mayOfferSafari:(BOOL)mayOfferSafari {
    if (self.privateBrowsingEnabled) {
        self.statusLabel.text = @"This file type cannot be previewed in Private Browsing.";
        self.statusLabel.accessibilityHint = @"Downloads and external browser handoff are disabled during a private session.";
        return;
    }

    if (!mayOfferSafari) {
        self.statusLabel.text = @"This file type cannot be previewed. Only direct, user-tapped GET links can be downloaded or opened externally.";
        self.statusLabel.accessibilityHint = @"Form submissions and script-initiated downloads are not handed off.";
        return;
    }

    if (![self.addressParser isSupportedWebNavigationURL:url] ||
        ![self.addressParser isSafeToShareURL:url]) {
        self.statusLabel.text = @"This file cannot be downloaded or opened externally because its URL is unsafe.";
        self.statusLabel.accessibilityHint = @"The file URL is unsupported or contains sensitive sign-in data.";
        return;
    }

    if (!self.view.window) {
        self.statusLabel.text = @"This file type cannot be previewed in TWIN Browser.";
        self.statusLabel.accessibilityHint = nil;
        return;
    }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Can't preview this file"
                                                                   message:@"Download a public file in TWIN Browser (up to 25 MB), or open it in Safari. TWIN does not send website cookies or saved credentials with downloads."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    __weak typeof(self) weakSelf = self;
    NSURL *safeURL = [url copy];
    [alert addAction:[UIAlertAction actionWithTitle:@"Download in TWIN"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        TBBrowserViewController *strongSelf = weakSelf;
        if (!strongSelf ||
            strongSelf.privateBrowsingEnabled ||
            ![strongSelf.addressParser isSupportedWebNavigationURL:safeURL] ||
            ![strongSelf.addressParser isSafeToShareURL:safeURL]) {
            if (strongSelf) strongSelf.statusLabel.text = @"Download was blocked for safety.";
            return;
        }

        strongSelf.statusLabel.text = @"Downloading file (25 MB maximum)…";
        __weak TBFileDownloadManager *weakDownloadManager = strongSelf.fileDownloadManager;
        [strongSelf.fileDownloadManager downloadFileAtURL:safeURL completion:^(NSURL *fileURL, NSError *error) {
            TBBrowserViewController *currentSelf = weakSelf;
            if (!currentSelf) {
                [weakDownloadManager removeDownloadedFileAtURL:fileURL];
                return;
            }
            if (currentSelf.privateBrowsingEnabled) {
                [currentSelf.fileDownloadManager removeDownloadedFileAtURL:fileURL];
                currentSelf.statusLabel.text = @"The download was canceled when Private Browsing started.";
                return;
            }
            if (error || !fileURL) {
                currentSelf.statusLabel.text = error.localizedDescription ?: @"The file could not be downloaded.";
                currentSelf.statusLabel.accessibilityHint = @"Check the connection, redirect destination, and 25 MB size limit.";
                return;
            }
            currentSelf.statusLabel.text = @"Download complete. Choose where to save or open the file.";
            [currentSelf presentDownloadedFileAtURL:fileURL];
        }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Open in Safari"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        TBBrowserViewController *strongSelf = weakSelf;
        if (!strongSelf ||
            strongSelf.privateBrowsingEnabled ||
            ![strongSelf.addressParser isSupportedWebNavigationURL:safeURL] ||
            ![strongSelf.addressParser isSafeToShareURL:safeURL]) {
            if (strongSelf) strongSelf.statusLabel.text = @"External opening was blocked for safety.";
            return;
        }

        [[UIApplication sharedApplication] openURL:safeURL
                                           options:@{}
                                 completionHandler:^(BOOL success) {
            dispatch_async(dispatch_get_main_queue(), ^{
                TBBrowserViewController *currentSelf = weakSelf;
                if (!currentSelf) return;
                currentSelf.statusLabel.text = success
                    ? @"Opened the file in Safari."
                    : @"Safari could not open this file.";
            });
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - WKUIDelegate

- (WKWebView *)webView:(WKWebView *)webView
 createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration
 forNavigationAction:(WKNavigationAction *)navigationAction
      windowFeatures:(WKWindowFeatures *)windowFeatures {
    // Keep a single active tab in the low-memory iPhone 6 build.
    // Links that request a new window are loaded in the existing browser view.
    if (!navigationAction.targetFrame) {
        [webView loadRequest:navigationAction.request];
    }
    return nil;
}

- (void)webView:(WKWebView *)webView
 runJavaScriptAlertPanelWithMessage:(NSString *)message
 initiatedByFrame:(WKFrameInfo *)frame
 completionHandler:(void (^)(void))completionHandler {
    if (!self.view.window) {
        completionHandler();
        return;
    }

    NSString *title = frame.request.URL.host.length ? frame.request.URL.host : (webView.URL.host.length ? webView.URL.host : @"Website");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *action) { completionHandler(); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView
 runJavaScriptConfirmPanelWithMessage:(NSString *)message
 initiatedByFrame:(WKFrameInfo *)frame
 completionHandler:(void (^)(BOOL result))completionHandler {
    if (!self.view.window) {
        completionHandler(NO);
        return;
    }

    NSString *title = frame.request.URL.host.length ? frame.request.URL.host : (webView.URL.host.length ? webView.URL.host : @"Website");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel
                                           handler:^(UIAlertAction *action) { completionHandler(NO); }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *action) { completionHandler(YES); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView
 runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt
 defaultText:(NSString *)defaultText
 initiatedByFrame:(WKFrameInfo *)frame
 completionHandler:(void (^)(NSString * _Nullable result))completionHandler {
    if (!self.view.window) {
        completionHandler(nil);
        return;
    }

    NSString *title = frame.request.URL.host.length ? frame.request.URL.host : (webView.URL.host.length ? webView.URL.host : @"Website");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:prompt
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.text = defaultText;
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel
                                           handler:^(UIAlertAction *action) { completionHandler(nil); }]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *action) {
        completionHandler(weakAlert.textFields.firstObject.text);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

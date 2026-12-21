#import "BrowserViewController.h"

@interface BrowserViewController ()
@property (nonatomic, strong) UITextField *addressField;
@property (nonatomic, strong) UIButton *searchEngineButton;
@property (nonatomic, assign) BOOL usesYandexSearch;
@property (nonatomic, assign) BOOL didRecoverFromProcessTermination;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *forwardButton;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) UIButton *stopButton;
@property (nonatomic, strong) UIView *bottomToolbar;
@property (nonatomic, assign) BOOL observingProgress;
@end

@implementation BrowserViewController

// First compatibility baseline: preserve the iOS system WebKit runtime.

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.965 green:0.965 blue:0.98 alpha:1.0];
    self.title = @"TWIN Browser";
    [self buildInterface];

    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    configuration.allowsInlineMediaPlayback = YES;
    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    self.webView.navigationDelegate = self;
    self.webView.UIDelegate = self;
    self.webView.allowsBackForwardNavigationGestures = YES;
    [self.view insertSubview:self.webView belowSubview:self.progressView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.webView.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor],
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.bottomToolbar.topAnchor]
    ]];

    [self.webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew context:NULL];
    self.observingProgress = YES;
    [self loadAddressOrSearch:@"https://www.google.com"];
    [self updateNavigationButtons];
}

- (void)dealloc {
    if (self.observingProgress) {
        @try { [self.webView removeObserver:self forKeyPath:@"estimatedProgress"]; } @catch (NSException *exception) {}
        self.observingProgress = NO;
    }
}

- (void)buildInterface {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.addressField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.addressField.translatesAutoresizingMaskIntoConstraints = NO;
    self.addressField.borderStyle = UITextBorderStyleRoundedRect;
    self.addressField.backgroundColor = UIColor.whiteColor;
    self.addressField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.addressField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.addressField.keyboardType = UIKeyboardTypeURL;
    self.addressField.returnKeyType = UIReturnKeyGo;
    self.addressField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.addressField.placeholder = @"Поиск или адрес сайта";
    self.addressField.delegate = self;
    [self.view addSubview:self.addressField];

    self.searchEngineButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.searchEngineButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchEngineButton.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    self.searchEngineButton.tintColor = [UIColor colorWithRed:0.42 green:0.25 blue:0.78 alpha:1.0];
    [self.searchEngineButton addTarget:self action:@selector(toggleSearchEngine) forControlEvents:UIControlEventTouchUpInside];
    self.searchEngineButton.accessibilityLabel = @"Search engine";
    [self.view addSubview:self.searchEngineButton];
    [self updateSearchEngineButton];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.translatesAutoresizingMaskIntoConstraints = NO;
    self.progressView.progressTintColor = [UIColor colorWithRed:0.42 green:0.25 blue:0.78 alpha:1.0];
    self.progressView.trackTintColor = UIColor.clearColor;
    [self.view addSubview:self.progressView];

    self.bottomToolbar = [[UIView alloc] initWithFrame:CGRectZero];
    self.bottomToolbar.translatesAutoresizingMaskIntoConstraints = NO;
    self.bottomToolbar.backgroundColor = UIColor.whiteColor;
    [self.view addSubview:self.bottomToolbar];

    self.backButton = [self buttonWithTitle:@"‹" action:@selector(goBack)];
    self.forwardButton = [self buttonWithTitle:@"›" action:@selector(goForward)];
    self.reloadButton = [self buttonWithTitle:@"↻" action:@selector(reloadPage)];
    self.stopButton = [self buttonWithTitle:@"×" action:@selector(stopLoading)];
    for (UIButton *button in @[self.backButton, self.forwardButton, self.reloadButton, self.stopButton]) {
        [self.bottomToolbar addSubview:button];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.addressField.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.addressField.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [self.addressField.trailingAnchor constraintEqualToAnchor:self.searchEngineButton.leadingAnchor constant:-6],
        [self.searchEngineButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [self.searchEngineButton.centerYAnchor constraintEqualToAnchor:self.addressField.centerYAnchor],
        [self.searchEngineButton.widthAnchor constraintEqualToConstant:34],
        [self.searchEngineButton.heightAnchor constraintEqualToConstant:38],
        [self.addressField.heightAnchor constraintEqualToConstant:38],
        [self.progressView.topAnchor constraintEqualToAnchor:self.addressField.bottomAnchor constant:7],
        [self.progressView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.progressView.heightAnchor constraintEqualToConstant:2],
        [self.bottomToolbar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.bottomToolbar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.bottomToolbar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [self.bottomToolbar.heightAnchor constraintEqualToConstant:48],
        [self.backButton.leadingAnchor constraintEqualToAnchor:toolbar.leadingAnchor constant:18],
        [self.backButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.forwardButton.leadingAnchor constraintEqualToAnchor:self.backButton.trailingAnchor constant:30],
        [self.forwardButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.reloadButton.trailingAnchor constraintEqualToAnchor:self.stopButton.leadingAnchor constant:-30],
        [self.reloadButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [self.stopButton.trailingAnchor constraintEqualToAnchor:toolbar.trailingAnchor constant:-18],
        [self.stopButton.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor]
    ]];
}

- (UIButton *)buttonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:28 weight:UIFontWeightRegular];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)updateSearchEngineButton {
    [self.searchEngineButton setTitle:(self.usesYandexSearch ? @"Я" : @"G") forState:UIControlStateNormal];
    self.searchEngineButton.accessibilityValue = self.usesYandexSearch ? @"Yandex" : @"Google";
}

- (void)toggleSearchEngine {
    self.usesYandexSearch = !self.usesYandexSearch;
    [self updateSearchEngineButton];
}

- (void)loadAddressOrSearch:(NSString *)input {
    NSString *trimmed = [input stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return;

    NSURLComponents *components = [NSURLComponents componentsWithString:trimmed];
    BOOL hasScheme = components.scheme.length > 0;
    BOOL looksLikeHost = [trimmed containsString:@"."] && ![trimmed containsString:@" "];
    NSString *candidate = trimmed;
    if (!hasScheme && looksLikeHost) candidate = [@"https://" stringByAppendingString:trimmed];

    NSURL *url = [NSURL URLWithString:candidate];
    if (url && url.host.length > 0 && ([url.scheme.lowercaseString isEqualToString:@"http"] || [url.scheme.lowercaseString isEqualToString:@"https"])) {
        [self.webView loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:30.0]];
    } else {
        NSCharacterSet *queryCharacters = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"];
        NSString *encoded = [trimmed stringByAddingPercentEncodingWithAllowedCharacters:queryCharacters];
        NSString *search = self.usesYandexSearch
            ? [NSString stringWithFormat:@"https://yandex.com/search/?text=%@", encoded ?: @""]
            : [NSString stringWithFormat:@"https://www.google.com/search?q=%@", encoded ?: @""];
        NSURL *searchURL = [NSURL URLWithString:search];
        if (searchURL) [self.webView loadRequest:[NSURLRequest requestWithURL:searchURL cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:30.0]];
    }
    [self.addressField resignFirstResponder];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self loadAddressOrSearch:textField.text ?: @""];
    return YES;
}

- (void)goBack { if (self.webView.canGoBack) [self.webView goBack]; }
- (void)goForward { if (self.webView.canGoForward) [self.webView goForward]; }
- (void)reloadPage { [self.webView reload]; }
- (void)stopLoading { [self.webView stopLoading]; self.progressView.hidden = YES; }

- (void)updateNavigationButtons {
    self.backButton.enabled = self.webView.canGoBack;
    self.forwardButton.enabled = self.webView.canGoForward;
    self.backButton.alpha = self.backButton.enabled ? 1.0 : 0.35;
    self.forwardButton.alpha = self.forwardButton.enabled ? 1.0 : 0.35;
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    self.progressView.hidden = NO;
    [self.progressView setProgress:0.08 animated:NO];
    self.addressField.text = webView.URL.absoluteString;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didCommitNavigation:(WKNavigation *)navigation {
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    self.didRecoverFromProcessTermination = NO;
    self.addressField.text = webView.URL.absoluteString;
    [self.progressView setProgress:1.0 animated:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self.progressView.hidden = YES;
        [self.progressView setProgress:0.0 animated:NO];
    });
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self showNavigationError:error];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self showNavigationError:error];
}

- (void)showNavigationError:(NSError *)error {
    if (error.code == NSURLErrorCancelled) return;
    self.progressView.hidden = YES;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Не удалось открыть страницу" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    NSURL *url = webView.URL;
    if (url && !self.didRecoverFromProcessTermination) {
        self.didRecoverFromProcessTermination = YES;
        [webView loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:30.0]];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Страница завершила работу" message:@"WebKit остановил содержимое страницы. Попробуйте перезагрузить её." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Перезагрузить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { self.didRecoverFromProcessTermination = NO; [webView reload]; }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (object == self.webView && [keyPath isEqualToString:@"estimatedProgress"]) {
        double progress = self.webView.estimatedProgress;
        [self.progressView setProgress:progress animated:YES];
        if (progress >= 1.0) self.progressView.hidden = YES;
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:(frame.request.URL.host ?: @"Сайт") message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { completionHandler(); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

#import "BrowserViewController.h"

static void *TWINEstimatedProgressContext = &TWINEstimatedProgressContext;

@interface BrowserViewController ()
@property (nonatomic, strong) UITextField *addressField;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *forwardButton;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) id progressObserver;
@end

@implementation BrowserViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    [self buildInterface];
    [self loadAddress:@"https://www.google.com"];
}

- (void)dealloc {
    if (self.progressObserver && self.webView) {
        [self.webView removeObserver:self forKeyPath:@"estimatedProgress" context:TWINEstimatedProgressContext];
        self.progressObserver = nil;
    }
}

- (void)buildInterface {
    self.addressField = [[UITextField alloc] initWithFrame:CGRectZero];
    self.addressField.translatesAutoresizingMaskIntoConstraints = NO;
    self.addressField.borderStyle = UITextBorderStyleRoundedRect;
    self.addressField.placeholder = @"Search or enter website";
    self.addressField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.addressField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.addressField.keyboardType = UIKeyboardTypeURL;
    self.addressField.returnKeyType = UIReturnKeyGo;
    self.addressField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.addressField.delegate = self;
    [self.view addSubview:self.addressField];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.progressView];

    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    self.webView.navigationDelegate = self;
    [self.view addSubview:self.webView];
    [self.webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:TWINEstimatedProgressContext];
    self.progressObserver = @YES;

    UIStackView *toolbar = [[UIStackView alloc] initWithFrame:CGRectZero];
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    toolbar.axis = UILayoutConstraintAxisHorizontal;
    toolbar.distribution = UIStackViewDistributionEqualSpacing;
    toolbar.alignment = UIStackViewAlignmentCenter;
    toolbar.layoutMargins = UIEdgeInsetsMake(6, 18, 6, 18);
    toolbar.layoutMarginsRelativeArrangement = YES;
    [self.view addSubview:toolbar];

    self.backButton = [self buttonWithTitle:@"‹" action:@selector(goBack)];
    self.forwardButton = [self buttonWithTitle:@"›" action:@selector(goForward)];
    self.reloadButton = [self buttonWithTitle:@"↻" action:@selector(reloadPage)];
    [toolbar addArrangedSubview:self.backButton];
    [toolbar addArrangedSubview:self.forwardButton];
    [toolbar addArrangedSubview:self.reloadButton];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.addressField.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.addressField.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [self.addressField.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [self.addressField.heightAnchor constraintEqualToConstant:40],
        [self.progressView.topAnchor constraintEqualToAnchor:self.addressField.bottomAnchor constant:6],
        [self.progressView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.webView.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor constant:2],
        [self.webView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [toolbar.topAnchor constraintEqualToAnchor:self.webView.bottomAnchor],
        [toolbar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [toolbar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [toolbar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [toolbar.heightAnchor constraintEqualToConstant:48]
    ]];
    [self updateNavigationButtons];
}

- (UIButton *)buttonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:27 weight:UIFontWeightRegular];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)loadAddress:(NSString *)input {
    NSString *value = [input stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length == 0) return;

    NSURLComponents *components = [NSURLComponents componentsWithString:value];
    BOOL hasScheme = components.scheme.length > 0;
    BOOL looksLikeHost = [value containsString:@"."] && ![value containsString:@" "];
    NSURL *url = nil;
    if (hasScheme) {
        url = components.URL;
    } else if (looksLikeHost) {
        url = [NSURL URLWithString:[@"https://" stringByAppendingString:value]];
    } else {
        NSURLComponents *search = [NSURLComponents componentsWithString:@"https://www.google.com/search"];
        search.queryItems = @[[NSURLQueryItem queryItemWithName:@"q" value:value]];
        url = search.URL;
    }
    if (!url || !url.host.length || ![@[@"http", @"https"] containsObject:url.scheme.lowercaseString]) {
        [self showNavigationError:@"Enter a valid HTTP or HTTPS address."];
        return;
    }
    self.addressField.text = url.absoluteString;
    [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
    [self.addressField resignFirstResponder];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self loadAddress:textField.text];
    return YES;
}

- (void)goBack { if (self.webView.canGoBack) [self.webView goBack]; }
- (void)goForward { if (self.webView.canGoForward) [self.webView goForward]; }
- (void)reloadPage { if (self.webView.URL) [self.webView reload]; }

- (void)updateNavigationButtons {
    self.backButton.enabled = self.webView.canGoBack;
    self.forwardButton.enabled = self.webView.canGoForward;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (context == TWINEstimatedProgressContext && object == self.webView && [keyPath isEqualToString:@"estimatedProgress"]) {
        self.progressView.progress = self.webView.estimatedProgress;
        self.progressView.hidden = self.webView.estimatedProgress >= 1.0;
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    self.progressView.hidden = NO;
    self.progressView.progress = 0;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didCommitNavigation:(WKNavigation *)navigation {
    self.addressField.text = webView.URL.absoluteString;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    self.addressField.text = webView.URL.absoluteString;
    self.progressView.hidden = YES;
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    self.progressView.hidden = YES;
    if (error.code != NSURLErrorCancelled) [self showNavigationError:error.localizedDescription];
    [self updateNavigationButtons];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    self.progressView.hidden = YES;
    [self showNavigationError:error.localizedDescription];
    [self updateNavigationButtons];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    [self showNavigationError:@"The page process stopped unexpectedly. Reload the page to continue."];
    [self updateNavigationButtons];
}

- (void)showNavigationError:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Page couldn't be loaded" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

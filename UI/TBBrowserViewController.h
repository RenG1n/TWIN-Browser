#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

@interface TBBrowserViewController : UIViewController <WKNavigationDelegate, WKUIDelegate, UITextFieldDelegate, WKScriptMessageHandler>
@end

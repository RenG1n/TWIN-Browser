#import <Foundation/Foundation.h>

@interface BrowserMediaCompatibility : NSObject

/// JavaScript that opts existing and dynamically inserted HTML video elements
/// into inline playback on iPhone. It never starts playback automatically.
+ (NSString *)inlinePlaybackUserScript;

/// Adds a mobile viewport only when the page does not define one already.
+ (NSString *)responsiveViewportUserScript;

/// JavaScript expression returning a JSON capability snapshot for the current WebKit engine.
+ (NSString *)capabilityReportScript;

@end

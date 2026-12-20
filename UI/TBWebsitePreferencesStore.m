#import "TBWebsitePreferencesStore.h"

static NSString * const TBWebsitePreferencesDefaultsKey = @"TBWebsitePreferences.v1";
static NSString * const TBWebsiteTextScaleDefaultsKey = @"TBWebsiteTextScale.v1";
static const NSUInteger TBWebsitePreferencesMaximumHosts = 100;

@interface TBWebsitePreferencesStore ()
@property (nonatomic, strong) NSUserDefaults *userDefaults;
@end

@implementation TBWebsitePreferencesStore

- (instancetype)init {
    return [self initWithUserDefaults:[NSUserDefaults standardUserDefaults]];
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults {
    self = [super init];
    if (self) {
        _userDefaults = userDefaults ?: [NSUserDefaults standardUserDefaults];
    }
    return self;
}

- (nullable NSString *)normalizedHost:(NSString *)host {
    if (![host isKindOfClass:[NSString class]]) return nil;
    NSString *value = [[host stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    if ([value hasSuffix:@"."]) value = [value substringToIndex:value.length - 1];
    if (value.length == 0 || value.length > 253 || [value containsString:@".."]) return nil;

    NSArray<NSString *> *labels = [value componentsSeparatedByString:@"."];
    for (NSString *label in labels) {
        if (label.length == 0 || label.length > 63 ||
            [label hasPrefix:@"-"] || [label hasSuffix:@"-"]) return nil;
        for (NSUInteger index = 0; index < label.length; index++) {
            unichar character = [label characterAtIndex:index];
            BOOL isLowercaseLetter = character >= 'a' && character <= 'z';
            BOOL isDigit = character >= '0' && character <= '9';
            BOOL isHyphen = character == '-';
            if (!isLowercaseLetter && !isDigit && !isHyphen) return nil;
        }
    }
    return value;
}

- (NSDictionary<NSString *, NSNumber *> *)storedPreferences {
    id stored = [self.userDefaults objectForKey:TBWebsitePreferencesDefaultsKey];
    if (![stored isKindOfClass:[NSDictionary class]]) return @{};
    return (NSDictionary *)stored;
}

- (BOOL)isDesktopSiteEnabledForHost:(NSString *)host {
    NSString *normalizedHost = [self normalizedHost:host];
    if (!normalizedHost) return NO;
    id value = [self storedPreferences][normalizedHost];
    return [value isKindOfClass:[NSNumber class]] && [value boolValue];
}

- (NSDictionary<NSString *, NSNumber *> *)storedTextScales {
    id stored = [self.userDefaults objectForKey:TBWebsiteTextScaleDefaultsKey];
    if (![stored isKindOfClass:[NSDictionary class]]) return @{};
    return (NSDictionary *)stored;
}

- (NSInteger)textScalePercentageForHost:(NSString *)host {
    NSString *normalizedHost = [self normalizedHost:host];
    if (!normalizedHost) return 100;
    id value = [self storedTextScales][normalizedHost];
    if (![value isKindOfClass:[NSNumber class]]) return 100;
    NSInteger percentage = [value integerValue];
    return (percentage == 85 || percentage == 100 || percentage == 115 ||
            percentage == 130 || percentage == 150) ? percentage : 100;
}

- (BOOL)setTextScalePercentage:(NSInteger)percentage forHost:(NSString *)host {
    NSString *normalizedHost = [self normalizedHost:host];
    if (!normalizedHost) return NO;
    if (percentage != 85 && percentage != 100 && percentage != 115 &&
        percentage != 130 && percentage != 150) return NO;

    NSMutableDictionary<NSString *, NSNumber *> *updated = [[self storedTextScales] mutableCopy];
    if (percentage == 100) {
        [updated removeObjectForKey:normalizedHost];
    } else {
        if (!updated[normalizedHost] && updated.count >= TBWebsitePreferencesMaximumHosts) return NO;
        updated[normalizedHost] = @(percentage);
    }
    [self.userDefaults setObject:updated forKey:TBWebsiteTextScaleDefaultsKey];
    return YES;
}

- (BOOL)setDesktopSiteEnabled:(BOOL)enabled forHost:(NSString *)host {
    NSString *normalizedHost = [self normalizedHost:host];
    if (!normalizedHost) return NO;

    NSMutableDictionary<NSString *, NSNumber *> *updated = [[self storedPreferences] mutableCopy];
    if (enabled) {
        if (!updated[normalizedHost] && updated.count >= TBWebsitePreferencesMaximumHosts) return NO;
        updated[normalizedHost] = @YES;
    } else {
        [updated removeObjectForKey:normalizedHost];
    }
    [self.userDefaults setObject:updated forKey:TBWebsitePreferencesDefaultsKey];
    return YES;
}

@end

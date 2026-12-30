#import "PLUI.h"

static NSString* const kThemeKey = @"playlight.theme";
static NSString* const kLinkPrefix = @"playlight.link.";
static NSString* const kReleasesApi = @"https://api.github.com/repos/GamingBoiYT/Playlight/releases/latest";

@implementation PLUI

static UIColor* rgb(int value, CGFloat alpha) {
    return [UIColor colorWithRed:((value >> 16) & 0xFF) / 255.0
                           green:((value >> 8) & 0xFF) / 255.0
                            blue:(value & 0xFF) / 255.0
                           alpha:alpha];
}

static UIColor* themed(int dark, int light) {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* traits) {
        return rgb(traits.userInterfaceStyle == UIUserInterfaceStyleLight ? light : dark, 1.0);
    }];
}

+ (UIColor*)bg { return themed(0x1C1C1E, 0xF5F5F7); }
+ (UIColor*)text { return themed(0xF5F5F7, 0x1D1D1F); }
+ (UIColor*)text2 { return themed(0xAEAEB2, 0x55555A); }
+ (UIColor*)card { return themed(0x2A2A2C, 0xFFFFFF); }
+ (UIColor*)control { return themed(0x3A3A3C, 0xECECEE); }
+ (UIColor*)accent { return themed(0xF5F5F7, 0x3D5CB8); }
+ (UIColor*)onAccent { return themed(0x1C1C1E, 0xFFFFFF); }
+ (UIColor*)ok { return themed(0x4AD17A, 0x1F8A47); }
+ (UIColor*)off { return themed(0x77777C, 0x9A9AA0); }
+ (UIColor*)danger { return themed(0xFF7B74, 0xC42B22); }

+ (UIFont*)font:(CGFloat)size weight:(UIFontWeight)weight {
    NSString* name = @"Inter-Regular";
    if (weight >= UIFontWeightBold) {
        name = @"Inter-Bold";
    }
    else if (weight >= UIFontWeightSemibold) {
        name = @"Inter-SemiBold";
    }
    else if (weight >= UIFontWeightMedium) {
        name = @"Inter-Medium";
    }
    return [UIFont fontWithName:name size:size] ?: [UIFont systemFontOfSize:size weight:weight];
}

+ (UIImage*)icon:(NSString*)name size:(CGFloat)size {
    UIImage* source = [UIImage imageNamed:[@"pl_" stringByAppendingString:name]];
    if (source == nil) {
        return nil;
    }
    UIGraphicsImageRenderer* renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size)];
    UIImage* scaled = [renderer imageWithActions:^(UIGraphicsImageRendererContext* context) {
        [source drawInRect:CGRectMake(0, 0, size, size)];
    }];
    return [scaled imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (UILabel*)label:(NSString*)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor*)color {
    UILabel* label = [[UILabel alloc] init];
    label.text = text;
    label.font = [self font:size weight:weight];
    label.textColor = color;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

+ (UIButton*)button:(NSString*)title icon:(NSString*)icon style:(PLStyle)style size:(CGFloat)size action:(void (^)(void))action {
    UIButtonConfiguration* config = [UIButtonConfiguration filledButtonConfiguration];
    config.baseBackgroundColor = style == PLStylePrimary ? [self accent] : [self control];
    config.baseForegroundColor = style == PLStylePrimary ? [self onAccent] : (style == PLStyleDanger ? [self danger] : [self text]);
    config.cornerStyle = UIButtonConfigurationCornerStyleFixed;
    config.background.cornerRadius = size * 0.75;
    config.contentInsets = NSDirectionalEdgeInsetsMake(size * 0.55, size * 0.85, size * 0.55, size * 0.85);
    config.imagePadding = size * 0.5;
    if (icon != nil) {
        config.image = [self icon:icon size:size * 1.25];
    }
    if (title != nil) {
        UIFont* font = [self font:size weight:UIFontWeightSemibold];
        config.attributedTitle = [[NSAttributedString alloc] initWithString:title attributes:@{ NSFontAttributeName: font }];
        config.titleLineBreakMode = NSLineBreakByTruncatingTail;
    }

    UIButton* button = [UIButton buttonWithConfiguration:config primaryAction:[UIAction actionWithHandler:^(UIAction* a) {
        action();
    }]];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    return button;
}

+ (NSInteger)theme {
    return [[NSUserDefaults standardUserDefaults] integerForKey:kThemeKey];
}

+ (void)setTheme:(NSInteger)theme {
    [[NSUserDefaults standardUserDefaults] setInteger:theme forKey:kThemeKey];
}

+ (void)applyTheme:(UIWindow*)window {
    NSInteger theme = [self theme];
    window.overrideUserInterfaceStyle = theme == 1 ? UIUserInterfaceStyleDark
        : (theme == 2 ? UIUserInterfaceStyleLight : UIUserInterfaceStyleUnspecified);
}

+ (NSString*)link:(NSString*)key {
    return [[NSUserDefaults standardUserDefaults] stringForKey:[kLinkPrefix stringByAppendingString:key]] ?: @"";
}

+ (void)setLink:(NSString*)value forKey:(NSString*)key {
    NSString* trimmed = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [[NSUserDefaults standardUserDefaults] setObject:trimmed forKey:[kLinkPrefix stringByAppendingString:key]];
}

+ (void)openLink:(NSString*)key done:(void (^)(BOOL))done {
    NSURL* url = [NSURL URLWithString:[self link:key]];
    if (url == nil || url.scheme == nil) {
        done(NO);
        return;
    }
    NSURLRequest* request = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10];
    [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData* data, NSURLResponse* response, NSError* error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse*)response).statusCode : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            done(error == nil && status < 400);
        });
    }] resume];
}

+ (NSString*)version {
    return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.0.0";
}

+ (void)checkForUpdate:(void (^)(NSString*, NSURL*, BOOL))done {
    NSURLRequest* request = [NSURLRequest requestWithURL:[NSURL URLWithString:kReleasesApi]
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:10];
    [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData* data, NSURLResponse* response, NSError* error) {
        NSDictionary* json = data != nil ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSString* tag = [json isKindOfClass:[NSDictionary class]] ? json[@"tag_name"] : nil;
        NSString* page = [json isKindOfClass:[NSDictionary class]] ? json[@"html_url"] : nil;
        NSString* latest = [tag isKindOfClass:[NSString class]] ? [tag stringByReplacingOccurrencesOfString:@"v" withString:@""] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (latest == nil) {
                done(nil, nil, NO);
            }
            else if ([latest compare:[self version] options:NSNumericSearch] == NSOrderedDescending && [page isKindOfClass:[NSString class]]) {
                done(latest, [NSURL URLWithString:page], YES);
            }
            else {
                done(nil, nil, YES);
            }
        });
    }] resume];
}

+ (void)toast:(NSString*)text in:(UIView*)view {
    PLCard* card = [[PLCard alloc] initWithRadius:14];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.userInteractionEnabled = NO;
    UILabel* label = [self label:text size:15 weight:UIFontWeightMedium color:[self text]];
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    [card addSubview:label];
    [view addSubview:card];
    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [label.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
        [label.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [label.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [card.centerXAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.centerXAnchor],
        [card.topAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.topAnchor constant:12],
        [card.widthAnchor constraintLessThanOrEqualToAnchor:view.widthAnchor multiplier:0.8],
    ]];
    card.alpha = 0;
    [UIView animateWithDuration:0.2 animations:^{ card.alpha = 1; }];
    [UIView animateWithDuration:0.3 delay:3.0 options:0 animations:^{ card.alpha = 0; }
                     completion:^(BOOL finished) { [card removeFromSuperview]; }];
}

@end

@implementation PLCard

- (instancetype)initWithRadius:(CGFloat)radius {
    self = [super initWithFrame:CGRectZero];
    self.backgroundColor = [PLUI card];
    self.layer.cornerRadius = radius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.18;
    self.layer.shadowRadius = 10;
    self.layer.shadowOffset = CGSizeMake(0, 4);
    return self;
}

@end

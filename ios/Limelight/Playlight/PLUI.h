// Playlight's shared look: colours, fonts, icons, cards, buttons, links and version.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, PLStyle) {
    PLStyleNormal,
    PLStylePrimary,
    PLStyleDanger,
};

@interface PLUI : NSObject

+ (UIColor*)bg;
+ (UIColor*)text;
+ (UIColor*)text2;
+ (UIColor*)card;
+ (UIColor*)control;
+ (UIColor*)accent;
+ (UIColor*)onAccent;
+ (UIColor*)ok;
+ (UIColor*)off;
+ (UIColor*)danger;

+ (UIFont*)font:(CGFloat)size weight:(UIFontWeight)weight;
+ (nullable UIImage*)icon:(NSString*)name size:(CGFloat)size;
+ (UILabel*)label:(NSString*)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor*)color;
+ (UIButton*)button:(nullable NSString*)title icon:(nullable NSString*)icon style:(PLStyle)style size:(CGFloat)size action:(void (^)(void))action;

// 0 follows the system, 1 is dark, 2 is light
+ (NSInteger)theme;
+ (void)setTheme:(NSInteger)theme;
+ (void)applyTheme:(nullable UIWindow*)window;

// PC buttons. Keys are "wake", "game" and "work".
+ (NSString*)link:(NSString*)key;
+ (void)setLink:(NSString*)value forKey:(NSString*)key;
+ (void)openLink:(NSString*)key done:(void (^)(BOOL ok))done;

+ (NSString*)version;
// Calls back with the newer version's number and page, or nil when up to date or unreachable
+ (void)checkForUpdate:(void (^)(NSString* _Nullable version, NSURL* _Nullable page, BOOL reached))done;

+ (void)toast:(NSString*)text in:(UIView*)view;

@end

// A card with smooth "squircle" corners and a soft small shadow
@interface PLCard : UIView
- (instancetype)initWithRadius:(CGFloat)radius;
@end

NS_ASSUME_NONNULL_END

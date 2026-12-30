// The in-stream menu. Works by touch or with a controller.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, PLNav) {
    PLNavUp,
    PLNavDown,
    PLNavLeft,
    PLNavRight,
    PLNavSelect,
    PLNavBack,
};

@interface PLMenuItem : NSObject
@property (nonatomic, copy) NSString* title;
@property (nonatomic, copy) NSString* icon;
@property (nonatomic, copy, nullable) NSString* value;
@property (nonatomic) BOOL danger;
@property (nonatomic, copy) void (^action)(void);
+ (PLMenuItem*)title:(NSString*)title icon:(NSString*)icon action:(void (^)(void))action;
@end

@interface PLStreamMenu : UIView

// Called when the dimmed area is tapped or Back is pressed on the first page
@property (nonatomic, copy) void (^onClose)(void);

// Outline the current item, for controller users
@property (nonatomic) BOOL showsFocus;

// Replaces what the menu shows. "back" is nil on the first page.
- (void)showTitle:(NSString*)title items:(NSArray<PLMenuItem*>*)items focus:(NSInteger)focus back:(nullable void (^)(void))back;
- (void)nav:(PLNav)nav;

@end

NS_ASSUME_NONNULL_END

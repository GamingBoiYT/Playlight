// Playlight's settings screen. Stores the same settings the streaming code reads.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface PLSettingsViewController : UIViewController <UITextFieldDelegate>

@property (nonatomic, copy, nullable) void (^onClose)(void);

@end

NS_ASSUME_NONNULL_END

// Playlight's home screen (your computers) and computer screen (its apps).
// It only draws; MainFrameViewController keeps doing the discovery, pairing and launching.
#import <UIKit/UIKit.h>
#import "TemporaryHost.h"
#import "TemporaryApp.h"

NS_ASSUME_NONNULL_BEGIN

@protocol PLHomeDelegate <NSObject>
- (void)plSettings;
- (void)plAdd;
- (void)plBack;
- (void)plHost:(TemporaryHost*)host view:(UIView*)view;
- (void)plHostOptions:(TemporaryHost*)host view:(UIView*)view;
- (void)plApp:(TemporaryApp*)app view:(UIView*)view;
- (void)plAppOptions:(TemporaryApp*)app view:(UIView*)view;
- (void)plWake:(nullable TemporaryHost*)host;
// key is "game" or "work"
- (void)plSwitch:(NSString*)key;
@end

@interface PLHomeView : UIView

@property (nonatomic, weak) id<PLHomeDelegate> delegate;

// Rebuilds only when something visible changed
- (void)showHosts:(NSArray<TemporaryHost*>*)hosts
         selected:(nullable TemporaryHost*)selected
             apps:(nullable NSArray<TemporaryApp*>*)apps
              art:(NSCache*)art;

@end

NS_ASSUME_NONNULL_END

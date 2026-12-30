//
//  StreamFrameViewController.m
//  Moonlight
//
//  Created by Diego Waxemberg on 1/18/14.
//  Copyright (c) 2015 Moonlight Stream. All rights reserved.
//

#import "StreamFrameViewController.h"
#import "MainFrameViewController.h"
#import "VideoDecoderRenderer.h"
#import "StreamManager.h"
#import "ControllerSupport.h"
#import "DataManager.h"

#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <Limelight.h>

#if TARGET_OS_TV
#import <AVFoundation/AVDisplayCriteria.h>
#import <AVKit/AVDisplayManager.h>
#import <AVKit/UIWindow.h>
#endif

@interface AVDisplayCriteria()
@property(readonly) int videoDynamicRange;
@property(readonly, nonatomic) float refreshRate;
- (id)initWithRefreshRate:(float)arg1 videoDynamicRange:(int)arg2;
@end

#if !TARGET_OS_TV
// How far a swipe from the left edge must go to end the stream. Taps and short
// drags near the edge (like on a dock at the side of the host's desktop) stay
// well under this, while a deliberate swipe easily covers it.
static const CGFloat MIN_EXIT_SWIPE_DISTANCE = 100;
#endif

#if !TARGET_OS_TV
#import "PLUI.h"
#import "PLStreamMenu.h"
#import "HttpManager.h"
#endif

@implementation StreamFrameViewController {
    ControllerSupport *_controllerSupport;
    StreamManager *_streamMan;
    TemporarySettings *_settings;
    NSTimer *_inactivityTimer;
    NSTimer *_statsUpdateTimer;
    UITapGestureRecognizer *_menuTapGestureRecognizer;
    UITapGestureRecognizer *_menuDoubleTapGestureRecognizer;
    UITapGestureRecognizer *_playPauseTapGestureRecognizer;
    UITextView *_overlayView;
    UILabel *_stageLabel;
    UILabel *_tipLabel;
    UIActivityIndicatorView *_spinner;
    StreamView *_streamView;
    UIScrollView *_scrollView;
    BOOL _userIsInteracting;
    CGSize _keyboardSize;
    
#if !TARGET_OS_TV
    UIScreenEdgePanGestureRecognizer *_exitSwipeRecognizer;
    PLStreamMenu *_menu;
    UIButton *_menuButton;
    BOOL _connected;
    BOOL _quitting;
#endif
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    
#if !TARGET_OS_TV
    [[self revealViewController] setPrimaryViewController:self];
#endif
}

#if TARGET_OS_TV
- (void)controllerPauseButtonPressed:(id)sender { }
- (void)controllerPauseButtonDoublePressed:(id)sender {
    Log(LOG_I, @"Menu double-pressed -- backing out of stream");
    [self returnToMainFrame];
}
- (void)controllerPlayPauseButtonPressed:(id)sender {
    Log(LOG_I, @"Play/Pause button pressed -- backing out of stream");
    [self returnToMainFrame];
}
#endif


- (void)viewDidLoad
{
    [super viewDidLoad];
    
    [self.navigationController setNavigationBarHidden:YES animated:YES];
    
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    
    _settings = [[[DataManager alloc] init] getSettings];
    
    _stageLabel = [[UILabel alloc] init];
    [_stageLabel setUserInteractionEnabled:NO];
    [_stageLabel setText:[NSString stringWithFormat:@"Starting %@...", self.streamConfig.appName]];
    [_stageLabel sizeToFit];
    _stageLabel.textAlignment = NSTextAlignmentCenter;
    _stageLabel.textColor = [UIColor whiteColor];
    _stageLabel.center = CGPointMake(self.view.frame.size.width / 2, self.view.frame.size.height / 2);
    
    _spinner = [[UIActivityIndicatorView alloc] init];
    [_spinner setUserInteractionEnabled:NO];
#if TARGET_OS_TV
    [_spinner setActivityIndicatorViewStyle:UIActivityIndicatorViewStyleLarge];
#else
    [_spinner setActivityIndicatorViewStyle:UIActivityIndicatorViewStyleMedium];
#endif
    [_spinner setColor:[UIColor whiteColor]];
    [_spinner sizeToFit];
    [_spinner startAnimating];
    _spinner.center = CGPointMake(self.view.frame.size.width / 2, self.view.frame.size.height / 2 - _stageLabel.frame.size.height - _spinner.frame.size.height);
    
    _controllerSupport = [[ControllerSupport alloc] initWithConfig:self.streamConfig delegate:self];
    _inactivityTimer = nil;
    
    _streamView = [[StreamView alloc] initWithFrame:self.view.frame];
    [_streamView setupStreamView:_controllerSupport interactionDelegate:self config:self.streamConfig];
    
#if TARGET_OS_TV
    if (!_menuTapGestureRecognizer || !_menuDoubleTapGestureRecognizer || !_playPauseTapGestureRecognizer) {
        _menuTapGestureRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(controllerPauseButtonPressed:)];
        _menuTapGestureRecognizer.allowedPressTypes = @[@(UIPressTypeMenu)];

        _playPauseTapGestureRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(controllerPlayPauseButtonPressed:)];
        _playPauseTapGestureRecognizer.allowedPressTypes = @[@(UIPressTypePlayPause)];
        
        _menuDoubleTapGestureRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(controllerPauseButtonDoublePressed:)];
        _menuDoubleTapGestureRecognizer.numberOfTapsRequired = 2;
        [_menuTapGestureRecognizer requireGestureRecognizerToFail:_menuDoubleTapGestureRecognizer];
        _menuDoubleTapGestureRecognizer.allowedPressTypes = @[@(UIPressTypeMenu)];
    }
    
    [self.view addGestureRecognizer:_menuTapGestureRecognizer];
    [self.view addGestureRecognizer:_menuDoubleTapGestureRecognizer];
    [self.view addGestureRecognizer:_playPauseTapGestureRecognizer];

#else
    _exitSwipeRecognizer = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(edgeSwiped:)];
    _exitSwipeRecognizer.edges = UIRectEdgeLeft;
    
    // Only a finger can swipe to end the stream, so dragging a mouse
    // along the edge of the screen won't end it
    _exitSwipeRecognizer.allowedTouchTypes = @[@(UITouchTypeDirect)];
    
    _exitSwipeRecognizer.delaysTouchesBegan = NO;
    _exitSwipeRecognizer.delaysTouchesEnded = NO;
    
    [self.view addGestureRecognizer:_exitSwipeRecognizer];
#endif
    
    _tipLabel = [[UILabel alloc] init];
    [_tipLabel setUserInteractionEnabled:NO];
    
#if TARGET_OS_TV
    [_tipLabel setText:@"Tip: Tap the Play/Pause button on the Apple TV Remote to disconnect from your PC"];
#else
    [_tipLabel setText:@"Tip: Hold Start+Select, or swipe from the left edge, for the menu"];
#endif
    
    [_tipLabel sizeToFit];
    _tipLabel.textColor = [UIColor whiteColor];
    _tipLabel.textAlignment = NSTextAlignmentCenter;
    _tipLabel.center = CGPointMake(self.view.frame.size.width / 2, self.view.frame.size.height * 0.9);
    
    _streamMan = [[StreamManager alloc] initWithConfig:self.streamConfig
                                            renderView:_streamView
                                   connectionCallbacks:self];
    NSOperationQueue* opQueue = [[NSOperationQueue alloc] init];
    [opQueue addOperation:_streamMan];
    
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applicationWillResignActive:)
                                                 name:UIApplicationWillResignActiveNotification
                                               object:nil];
    
    [[NSNotificationCenter defaultCenter] addObserver: self
                                             selector: @selector(applicationDidBecomeActive:)
                                                 name: UIApplicationDidBecomeActiveNotification
                                               object: nil];
    
    [[NSNotificationCenter defaultCenter] addObserver: self
                                             selector: @selector(applicationDidEnterBackground:)
                                                 name: UIApplicationDidEnterBackgroundNotification
                                               object: nil];

#if 0
    // FIXME: This doesn't work reliably on iPad for some reason. Showing and hiding the keyboard
    // several times in a row will not correctly restore the state of the UIScrollView.
    [[NSNotificationCenter defaultCenter] addObserver: self
                                             selector: @selector(keyboardWillShow:)
                                                 name: UIKeyboardWillShowNotification
                                               object: nil];
    
    [[NSNotificationCenter defaultCenter] addObserver: self
                                             selector: @selector(keyboardWillHide:)
                                                 name: UIKeyboardWillHideNotification
                                               object: nil];
#endif
    
    // Only enable scroll and zoom in absolute touch mode
    if (_settings.absoluteTouchMode) {
        _scrollView = [[UIScrollView alloc] initWithFrame:self.view.frame];
#if !TARGET_OS_TV
        // A top-edge tap should click the host without moving the zoomed viewport.
        _scrollView.scrollsToTop = NO;
        [_scrollView.panGestureRecognizer setMinimumNumberOfTouches:2];
#endif
        [_scrollView setShowsHorizontalScrollIndicator:NO];
        [_scrollView setShowsVerticalScrollIndicator:NO];
        [_scrollView setDelegate:self];
        [_scrollView setMaximumZoomScale:10.0f];
        
        // Add StreamView inside a UIScrollView for absolute mode
        [_scrollView addSubview:_streamView];
        [self.view addSubview:_scrollView];
    }
    else {
        // Add StreamView directly in relative mode
        [self.view addSubview:_streamView];
    }
    
    [self.view addSubview:_stageLabel];
    [self.view addSubview:_spinner];
    [self.view addSubview:_tipLabel];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];

    // Our view can change size mid-stream (rotation, iPad multitasking, or
    // folding and unfolding a foldable like iPhone Duo), so keep the stream
    // filling it. The StreamView will adapt the video and on-screen controls.
    CGRect bounds = self.view.bounds;
    if (_scrollView != nil) {
        if (!CGRectEqualToRect(_scrollView.frame, bounds)) {
            [_scrollView setZoomScale:1.0f animated:NO];
            _scrollView.frame = bounds;
            _streamView.frame = bounds;
            _scrollView.contentSize = bounds.size;
        }
    }
    else if (!CGRectEqualToRect(_streamView.frame, bounds)) {
        _streamView.frame = bounds;
    }

    _stageLabel.center = CGPointMake(bounds.size.width / 2, bounds.size.height / 2);
    _spinner.center = CGPointMake(bounds.size.width / 2, bounds.size.height / 2 - _stageLabel.frame.size.height - _spinner.frame.size.height);
    _tipLabel.center = CGPointMake(bounds.size.width / 2, bounds.size.height * 0.9);
    if (_overlayView != nil) {
        _overlayView.center = CGPointMake(bounds.size.width / 2, _overlayView.frame.size.height / 2);
    }
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return _streamView;
}

- (void)willMoveToParentViewController:(UIViewController *)parent {
    // Only cleanup when we're being destroyed
    if (parent == nil) {
        [self updatePreferredDisplayMode:NO];
        [_statsUpdateTimer invalidate];
        _statsUpdateTimer = nil;
        [_streamMan stopStream];
        [_controllerSupport cleanup];
        [UIApplication sharedApplication].idleTimerDisabled = NO;
        if (_inactivityTimer != nil) {
            [_inactivityTimer invalidate];
            _inactivityTimer = nil;
        }
        [[NSNotificationCenter defaultCenter] removeObserver:self];
    }
}

#if 0
- (void)keyboardWillShow:(NSNotification *)notification {
    _keyboardSize = [[[notification userInfo] objectForKey:UIKeyboardFrameBeginUserInfoKey] CGRectValue].size;

    [UIView animateWithDuration:0.3 animations:^{
        CGRect frame = self->_scrollView.frame;
        frame.size.height -= self->_keyboardSize.height;
        self->_scrollView.frame = frame;
    }];
}

-(void)keyboardWillHide:(NSNotification *)notification {
    // NOTE: UIKeyboardFrameEndUserInfoKey returns a different keyboard size
    // than UIKeyboardFrameBeginUserInfoKey, so it's unsuitable for use here
    // to undo the changes made by keyboardWillShow.
    
    [UIView animateWithDuration:0.3 animations:^{
        CGRect frame = self->_scrollView.frame;
        frame.size.height += self->_keyboardSize.height;
        self->_scrollView.frame = frame;
    }];
}
#endif

- (void)updateStatsOverlay {
    NSString* overlayText = [_streamMan getStatsOverlayText];
    [self updateOverlayText:overlayText];
}

- (void)updateOverlayText:(NSString*)text {
    if (_overlayView == nil) {
        _overlayView = [[UITextView alloc] init];
#if !TARGET_OS_TV
        [_overlayView setEditable:NO];
#endif
        [_overlayView setUserInteractionEnabled:NO];
        [_overlayView setSelectable:NO];
        [_overlayView setScrollEnabled:NO];
        
        // HACK: If not using stats overlay, center the text
        if (_statsUpdateTimer == nil) {
            [_overlayView setTextAlignment:NSTextAlignmentCenter];
        }
        
        [_overlayView setTextColor:[UIColor lightGrayColor]];
        [_overlayView setBackgroundColor:[UIColor blackColor]];
#if TARGET_OS_TV
        [_overlayView setFont:[UIFont systemFontOfSize:24]];
#else
        [_overlayView setFont:[UIFont systemFontOfSize:12]];
#endif
        [_overlayView setAlpha:0.5];
        [self.view addSubview:_overlayView];
    }
    
    if (text != nil) {
        // We set our bounds to the maximum width in order to work around a bug where
        // sizeToFit interacts badly with the UITextView's line breaks, causing the
        // width to get smaller and smaller each time as more line breaks are inserted.
        [_overlayView setBounds:CGRectMake(self.view.frame.origin.x,
                                           _overlayView.frame.origin.y,
                                           self.view.frame.size.width,
                                           _overlayView.frame.size.height)];
        [_overlayView setText:text];
        [_overlayView sizeToFit];
        [_overlayView setCenter:CGPointMake(self.view.frame.size.width / 2, _overlayView.frame.size.height / 2)];
        [_overlayView setHidden:NO];
    }
    else {
        [_overlayView setHidden:YES];
    }
}

- (void) returnToMainFrame {
    [self.navigationController popToRootViewControllerAnimated:YES];
}

// This will fire if the user opens control center or gets a low battery message
- (void)applicationWillResignActive:(NSNotification *)notification {
    if (_inactivityTimer != nil) {
        [_inactivityTimer invalidate];
    }
    
#if !TARGET_OS_TV
    // Terminate the stream if the app is inactive for 60 seconds
    Log(LOG_I, @"Starting inactivity termination timer");
    _inactivityTimer = [NSTimer scheduledTimerWithTimeInterval:60
                                                      target:self
                                                    selector:@selector(inactiveTimerExpired:)
                                                    userInfo:nil
                                                     repeats:NO];
#endif
}

- (void)inactiveTimerExpired:(NSTimer*)timer {
    Log(LOG_I, @"Terminating stream after inactivity");

    [self returnToMainFrame];
    
    _inactivityTimer = nil;
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    // Stop the background timer, since we're foregrounded again
    if (_inactivityTimer != nil) {
        Log(LOG_I, @"Stopping inactivity timer after becoming active again");
        [_inactivityTimer invalidate];
        _inactivityTimer = nil;
    }
}

// This fires when the home button is pressed
- (void)applicationDidEnterBackground:(UIApplication *)application {
    Log(LOG_I, @"Terminating stream immediately for backgrounding");

    if (_inactivityTimer != nil) {
        [_inactivityTimer invalidate];
        _inactivityTimer = nil;
    }
    
    [self returnToMainFrame];
}

#if !TARGET_OS_TV
- (void)edgeSwiped:(UIScreenEdgePanGestureRecognizer*)gesture {
    // Wait for a deliberate swipe, so a tap or short drag near the edge of
    // the screen (like on a dock at the side of the host's desktop) doesn't
    // end the stream
    if (gesture.state != UIGestureRecognizerStateEnded ||
        [gesture translationInView:self.view].x < MIN_EXIT_SWIPE_DISTANCE) {
        return;
    }
    
    if (_connected) {
        [self openMenu];
    }
    else {
        // Still connecting, so a swipe cancels
        [self returnToMainFrame];
    }
}

#pragma mark - Playlight menu

- (void)updateMenuButton {
    if (_menuButton == nil) {
        __weak typeof(self) weakSelf = self;
        _menuButton = [PLUI button:nil icon:@"squares_four" style:PLStyleNormal size:13 action:^{
            [weakSelf openMenu];
        }];
        _menuButton.accessibilityLabel = @"Menu";
        _menuButton.alpha = 0.35;
        [self.view addSubview:_menuButton];
        [NSLayoutConstraint activateConstraints:@[
            [_menuButton.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:6],
            [_menuButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        ]];
    }
    // Controller users hold Start+Select instead
    _menuButton.hidden = !_connected || [_controllerSupport getConnectedGamepadCount] > 0;
}

- (void)openMenu {
    if (_menu != nil || !_connected) {
        return;
    }
    [_controllerSupport setMenuOpen:YES];
    
    __weak typeof(self) weakSelf = self;
    _menu = [[PLStreamMenu alloc] initWithFrame:self.view.bounds];
    _menu.showsFocus = [_controllerSupport getConnectedGamepadCount] > 0;
    _menu.onClose = ^{
        [weakSelf closeMenu];
    };
    [self.view addSubview:_menu];
    [self showMainPage:-1];
}

- (void)closeMenu {
    [_menu removeFromSuperview];
    _menu = nil;
    [_controllerSupport setMenuOpen:NO];
}

- (void)showMainPage:(NSInteger)focus {
    __weak typeof(self) weakSelf = self;
    NSMutableArray<PLMenuItem*>* items = [NSMutableArray array];
    
    [items addObject:[PLMenuItem title:@"Return to stream" icon:@"play" action:^{
        [weakSelf closeMenu];
    }]];
    [items addObject:[PLMenuItem title:@"On-screen keyboard" icon:@"keyboard" action:^{
        [weakSelf closeMenu];
        [weakSelf showKeyboard];
    }]];
    
    PLMenuItem* overlay = [PLMenuItem title:@"Overlay" icon:@"chart_bar" action:^{
        [weakSelf toggleStats];
        [weakSelf showMainPage:2];
    }];
    overlay.value = _statsUpdateTimer != nil ? @"On" : @"Off";
    [items addObject:overlay];
    
    PLMenuItem* picture = [PLMenuItem title:@"Picture" icon:@"image" action:^{
        [weakSelf showPicturePage];
    }];
    picture.value = [NSString stringWithFormat:@"%d Mbps", self.streamConfig.bitRate / 1000];
    [items addObject:picture];
    
    PLMenuItem* controller = [PLMenuItem title:@"On-screen controller" icon:@"game_controller" action:^{
        [weakSelf toggleScreenButtons];
        [weakSelf showMainPage:4];
    }];
    controller.value = [_streamView onScreenButtonsShown] ? @"On" : @"Off";
    [items addObject:controller];
    
    [items addObject:[PLMenuItem title:@"Shortcuts" icon:@"command" action:^{
        [weakSelf showShortcutsPage];
    }]];
    
    PLMenuItem* leave = [PLMenuItem title:@"Leave" icon:@"sign_out" action:^{
        [weakSelf closeMenu];
        [weakSelf returnToMainFrame];
    }];
    leave.value = @"Keep game on";
    [items addObject:leave];
    
    PLMenuItem* quit = [PLMenuItem title:@"Quit game" icon:@"power" action:^{
        [weakSelf showQuitPage];
    }];
    quit.danger = YES;
    [items addObject:quit];
    
    [_menu showTitle:self.streamConfig.appName ?: @"Playlight" items:items focus:MAX(focus, 0) back:nil];
}

- (PLMenuItem*)backItem:(NSString*)title focus:(NSInteger)focus {
    __weak typeof(self) weakSelf = self;
    return [PLMenuItem title:title icon:@"caret_left" action:^{
        [weakSelf showMainPage:focus];
    }];
}

- (void)showPicturePage {
    __weak typeof(self) weakSelf = self;
    NSMutableArray<PLMenuItem*>* items = [NSMutableArray arrayWithObject:[self backItem:@"Back" focus:3]];
    static const int kRates[] = { 10, 20, 40, 60, 80, 100, 150 };
    for (int i = 0; i < 7; i++) {
        int mbps = kRates[i];
        PLMenuItem* item = [PLMenuItem title:[NSString stringWithFormat:@"%d Mbps", mbps] icon:@"gauge" action:^{
            [weakSelf applyBitrate:mbps * 1000];
            [weakSelf showMainPage:3];
        }];
        item.value = self.streamConfig.bitRate / 1000 == mbps ? @"Current" : nil;
        [items addObject:item];
    }
    [_menu showTitle:@"Picture" items:items focus:0 back:^{
        [weakSelf showMainPage:3];
    }];
}

- (void)showShortcutsPage {
    __weak typeof(self) weakSelf = self;
    PLMenuItem* (^shortcut)(NSString*, NSString*, NSString*, NSArray<NSNumber*>*) =
        ^PLMenuItem*(NSString* title, NSString* value, NSString* icon, NSArray<NSNumber*>* keys) {
        PLMenuItem* item = [PLMenuItem title:title icon:icon action:^{
            [weakSelf closeMenu];
            [weakSelf sendKeys:keys];
        }];
        item.value = value;
        return item;
    };
    NSArray<PLMenuItem*>* items = @[
        [self backItem:@"Back" focus:5],
        shortcut(@"Alt + Tab", @"Switch", @"squares_four", @[@0xA4, @0x09]),
        shortcut(@"Alt + F4", @"Close", @"x", @[@0xA4, @0x73]),
        shortcut(@"Win + D", @"Desktop", @"monitor", @[@0x5B, @0x44]),
        shortcut(@"Windows", @"Key", @"command", @[@0x5B]),
        shortcut(@"Esc", @"Key", @"keyboard", @[@0x1B]),
    ];
    [_menu showTitle:@"Shortcuts" items:items focus:0 back:^{
        [weakSelf showMainPage:5];
    }];
}

- (void)showQuitPage {
    __weak typeof(self) weakSelf = self;
    PLMenuItem* quit = [PLMenuItem title:@"Quit game" icon:@"power" action:^{
        [weakSelf quitGame];
    }];
    quit.value = @"Unsaved is lost";
    quit.danger = YES;
    [_menu showTitle:@"Quit game?" items:@[[self backItem:@"Keep playing" focus:7], quit] focus:0 back:^{
        [weakSelf showMainPage:7];
    }];
}

- (void)sendKeys:(NSArray<NSNumber*>*)keys {
    char (^modifier)(int) = ^char(int key) {
        return key == 0xA4 ? MODIFIER_ALT : (key == 0x5B ? MODIFIER_META : 0);
    };
    char held = 0;
    for (NSNumber* key in keys) {
        held |= modifier(key.intValue);
        LiSendKeyboardEvent(0x8000 | key.intValue, KEY_ACTION_DOWN, held);
    }
    for (NSNumber* key in keys.reverseObjectEnumerator) {
        held &= ~modifier(key.intValue);
        LiSendKeyboardEvent(0x8000 | key.intValue, KEY_ACTION_UP, held);
    }
}

- (void)showKeyboard {
    [_streamView toggleKeyboard];
}

- (void)toggleStats {
    if (_statsUpdateTimer != nil) {
        [_statsUpdateTimer invalidate];
        _statsUpdateTimer = nil;
        [self updateOverlayText:nil];
    }
    else {
        [_overlayView setTextAlignment:NSTextAlignmentLeft];
        [self startStats];
        [self updateStatsOverlay];
    }
    if (_menu != nil) {
        [self.view bringSubviewToFront:_menu];
    }
}

- (void)toggleScreenButtons {
    [_streamView setOnScreenButtonsShown:![_streamView onScreenButtonsShown]];
}

- (HttpManager*)streamHttp {
    return [[HttpManager alloc] initWithAddress:self.streamConfig.host
                                      httpsPort:self.streamConfig.httpsPort
                                     serverCert:self.streamConfig.serverCert];
}

- (void)applyBitrate:(int)kbps {
    __weak typeof(self) weakSelf = self;
    HttpManager* http = [self streamHttp];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        HttpResponse* response = [[HttpResponse alloc] init];
        [http executeRequestSynchronously:[HttpRequest requestForResponse:response withUrlRequest:[http newBitrateRequest:kbps]]];
        BOOL ok = [response isStatusOk];
        dispatch_async(dispatch_get_main_queue(), ^{
            StreamFrameViewController* strongSelf = weakSelf;
            if (strongSelf == nil) {
                return;
            }
            if (ok) {
                strongSelf.streamConfig.bitRate = kbps;
                [PLUI toast:[NSString stringWithFormat:@"Picture set to %d Mbps", kbps / 1000] in:strongSelf.view];
            }
            else {
                [PLUI toast:@"This PC can't change it during a stream. Change Bitrate in Settings." in:strongSelf.view];
            }
        });
    });
}

- (void)quitGame {
    [self closeMenu];
    _quitting = YES;
    __weak typeof(self) weakSelf = self;
    HttpManager* http = [self streamHttp];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        HttpResponse* response = [[HttpResponse alloc] init];
        [http executeRequestSynchronously:[HttpRequest requestForResponse:response withUrlRequest:[http newQuitAppRequest]]];
        BOOL ok = [response isStatusOk];
        dispatch_async(dispatch_get_main_queue(), ^{
            StreamFrameViewController* strongSelf = weakSelf;
            if (strongSelf == nil) {
                return;
            }
            if (ok) {
                [strongSelf returnToMainFrame];
            }
            else {
                strongSelf->_quitting = NO;
                [PLUI toast:@"Couldn't quit. It may have been started by another device." in:strongSelf.view];
            }
        });
    });
}

- (void)streamMenuRequested {
    [self openMenu];
}

- (void)streamMenuNavigate:(NSInteger)nav {
    [_menu nav:(PLNav)nav];
}
#endif

- (void) connectionStarted {
    Log(LOG_I, @"Connection started");

    // Leave the spinner spinning until it's obscured by
    // the first frame of video.
    _stageLabel.hidden = YES;
    _tipLabel.hidden = YES;
    
    [_streamView showOnScreenControls];
    
    [_controllerSupport connectionEstablished];
    
    if (_settings.statsOverlay) {
        [self startStats];
    }
    
#if !TARGET_OS_TV
    _connected = YES;
    [self updateMenuButton];
#endif
}

- (void) startStats {
    [_statsUpdateTimer invalidate];
    __weak typeof(self) weakSelf = self;
    _statsUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:1.0f
                                                        repeats:YES
                                                          block:^(NSTimer *timer) {
        StreamFrameViewController* strongSelf = weakSelf;
        if (strongSelf == nil) {
            [timer invalidate];
            return;
        }
        [strongSelf updateStatsOverlay];
    }];
}

- (void)connectionTerminated:(int)errorCode portTestResults:(unsigned int)portTestResults {
    Log(LOG_I, @"Connection terminated: %d", errorCode);

    // Allow the display to go to sleep now
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    
#if !TARGET_OS_TV
    // Quitting the game from the menu ends the stream on purpose
    if (_quitting) {
        [self returnToMainFrame];
        return;
    }
    [self closeMenu];
#endif
    
    NSString* title;
    NSString* message;
    unsigned int portFlags = LiGetPortFlagsFromTerminationErrorCode(errorCode);
    
    if (portTestResults != ML_TEST_RESULT_INCONCLUSIVE && portTestResults != 0) {
        title = @"Connection Error";
        message = @"Your device's network connection is blocking Playlight. Streaming may not work while connected to this network.";
    }
    else {
        switch (errorCode) {
            case ML_ERROR_GRACEFUL_TERMINATION:
                [self returnToMainFrame];
                return;
                
            case ML_ERROR_NO_VIDEO_TRAFFIC:
                title = @"Connection Error";
                message = @"No video received from host.";
                if (portFlags != 0) {
                    char failingPorts[256];
                    LiStringifyPortFlags(portFlags, "\n", failingPorts, sizeof(failingPorts));
                    message = [message stringByAppendingString:[NSString stringWithFormat:@"\n\nCheck your firewall and port forwarding rules for port(s):\n%s", failingPorts]];
                }
                break;
                
            case ML_ERROR_NO_VIDEO_FRAME:
                title = @"Connection Error";
                message = @"Your network connection isn't performing well. Reduce your video bitrate setting or try a faster connection.";
                break;
                
            case ML_ERROR_UNEXPECTED_EARLY_TERMINATION:
            case ML_ERROR_PROTECTED_CONTENT:
                title = @"Connection Error";
                message = @"Something went wrong on your host PC when starting the stream.\n\nMake sure you don't have any DRM-protected content open on your host PC. You can also try restarting your host PC.\n\nIf the issue persists, try reinstalling your GPU drivers and GeForce Experience.";
                break;
                
            case ML_ERROR_FRAME_CONVERSION:
                title = @"Connection Error";
                message = @"The host PC reported a fatal video encoding error.\n\nTry disabling HDR mode, changing the streaming resolution, or changing your host PC's display resolution.";
                break;
                
            default:
            {
                NSString* errorString;
                if (abs(errorCode) > 1000) {
                    // We'll assume large errors are hex values
                    errorString = [NSString stringWithFormat:@"%08X", (uint32_t)errorCode];
                }
                else {
                    // Smaller values will just be printed as decimal (probably errno.h values)
                    errorString = [NSString stringWithFormat:@"%d", errorCode];
                }
                
                title = @"Connection Terminated";
                message = [NSString stringWithFormat: @"The connection was terminated\n\nError code: %@", errorString];
                break;
            }
        }
    }
    
    UIAlertController* conTermAlert = [UIAlertController alertControllerWithTitle:title
                                                                          message:message
                                                                   preferredStyle:UIAlertControllerStyleAlert];
    [Utils addHelpOptionToDialog:conTermAlert];
    [conTermAlert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action){
        [self returnToMainFrame];
    }]];
    [self presentViewController:conTermAlert animated:YES completion:nil];
}

- (void) stageStarting:(const char*)stageName {
    Log(LOG_I, @"Starting %s", stageName);
    NSString* lowerCase = [NSString stringWithFormat:@"%s in progress...", stageName];
    NSString* titleCase = [[[lowerCase substringToIndex:1] uppercaseString] stringByAppendingString:[lowerCase substringFromIndex:1]];
    [_stageLabel setText:titleCase];
    [_stageLabel sizeToFit];
    _stageLabel.center = CGPointMake(self.view.frame.size.width / 2, _stageLabel.center.y);
}

- (void) stageComplete:(const char*)stageName {
}

- (void) stageFailed:(const char*)stageName withError:(int)errorCode portTestFlags:(int)portTestFlags portTestResults:(unsigned int)portTestResults {
    Log(LOG_I, @"Stage %s failed: %d", stageName, errorCode);

    // Allow the display to go to sleep now
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    
    NSString* message = [NSString stringWithFormat:@"%s failed with error %d", stageName, errorCode];
    if (portTestFlags != 0) {
        char failingPorts[256];
        LiStringifyPortFlags(portTestFlags, "\n", failingPorts, sizeof(failingPorts));
        message = [message stringByAppendingString:[NSString stringWithFormat:@"\n\nCheck your firewall and port forwarding rules for port(s):\n%s", failingPorts]];
    }
    if (portTestResults != ML_TEST_RESULT_INCONCLUSIVE && portTestResults != 0) {
        message = [message stringByAppendingString:@"\n\nYour device's network connection is blocking Playlight. Streaming may not work while connected to this network."];
    }
    
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Connection Failed"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [Utils addHelpOptionToDialog:alert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action){
        [self returnToMainFrame];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void) launchFailed:(NSString*)message {
    Log(LOG_I, @"Launch failed: %@", message);

    // Allow the display to go to sleep now
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Connection Error"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [Utils addHelpOptionToDialog:alert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action){
        [self returnToMainFrame];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)rumble:(unsigned short)controllerNumber lowFreqMotor:(unsigned short)lowFreqMotor highFreqMotor:(unsigned short)highFreqMotor {
    Log(LOG_I, @"Rumble on gamepad %d: %04x %04x", controllerNumber, lowFreqMotor, highFreqMotor);
    
    [_controllerSupport rumble:controllerNumber lowFreqMotor:lowFreqMotor highFreqMotor:highFreqMotor];
}

- (void) rumbleTriggers:(uint16_t)controllerNumber leftTrigger:(uint16_t)leftTrigger rightTrigger:(uint16_t)rightTrigger {
    Log(LOG_I, @"Trigger rumble on gamepad %d: %04x %04x", controllerNumber, leftTrigger, rightTrigger);
    
    [_controllerSupport rumbleTriggers:controllerNumber leftTrigger:leftTrigger rightTrigger:rightTrigger];
}

- (void) setMotionEventState:(uint16_t)controllerNumber motionType:(uint8_t)motionType reportRateHz:(uint16_t)reportRateHz {
    Log(LOG_I, @"Set motion state on gamepad %d: %02x %u Hz", controllerNumber, motionType, reportRateHz);
    
    [_controllerSupport setMotionEventState:controllerNumber motionType:motionType reportRateHz:reportRateHz];
}

- (void) setControllerLed:(uint16_t)controllerNumber r:(uint8_t)r g:(uint8_t)g b:(uint8_t)b {
    Log(LOG_I, @"Set controller LED on gamepad %d: l%02x%02x%02x", controllerNumber, r, g, b);
    
    [_controllerSupport setControllerLed:controllerNumber r:r g:g b:b];
}

- (void)connectionStatusUpdate:(int)status {
    Log(LOG_W, @"Connection status update: %d", status);

    // The stats overlay takes precedence over these warnings
    if (_statsUpdateTimer != nil) {
        return;
    }
    
    switch (status) {
        case CONN_STATUS_OKAY:
            [self updateOverlayText:nil];
            break;
            
        case CONN_STATUS_POOR:
            if (_streamConfig.bitRate > 5000) {
                [self updateOverlayText:@"Slow connection to PC\nReduce your bitrate"];
            }
            else {
                [self updateOverlayText:@"Poor connection to PC"];
            }
            break;
    }
}

- (void) updatePreferredDisplayMode:(BOOL)streamActive {
#if TARGET_OS_TV
    UIWindow* window = self.view.window;
    if (window == nil) {
        window = [[[UIApplication sharedApplication] delegate] window];
    }
    if (window == nil) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                window = ((UIWindowScene*)scene).windows.firstObject;
                if (window != nil) {
                    break;
                }
            }
        }
    }
    AVDisplayManager* displayManager = [window avDisplayManager];
    
    // This logic comes from Kodi and MrMC
    if (streamActive) {
        int dynamicRange;
        
        if (LiGetCurrentHostDisplayHdrMode()) {
            dynamicRange = 2; // HDR10
        }
        else {
            dynamicRange = 0; // SDR
        }
        
        AVDisplayCriteria* displayCriteria = [[AVDisplayCriteria alloc] initWithRefreshRate:[_settings.framerate floatValue]
                                                                          videoDynamicRange:dynamicRange];
        displayManager.preferredDisplayCriteria = displayCriteria;
    }
    else {
        // Switch back to the default display mode
        displayManager.preferredDisplayCriteria = nil;
    }
#endif
}

- (void) setHdrMode:(bool)enabled {
    Log(LOG_I, @"HDR is now: %s", enabled ? "active" : "inactive");
    [self updatePreferredDisplayMode:YES];
}

- (void) videoContentShown {
    [_spinner stopAnimating];
    [self.view setBackgroundColor:[UIColor blackColor]];
}

- (void)didReceiveMemoryWarning
{
    [super didReceiveMemoryWarning];
    // Dispose of any resources that can be recreated.
}

- (void)gamepadPresenceChanged {
#if !TARGET_OS_TV
    [self updateMenuButton];
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
#endif
}

- (void)mousePresenceChanged {
#if !TARGET_OS_TV
    [self setNeedsUpdateOfPrefersPointerLocked];
#endif
}

- (void) streamExitRequested {
    Log(LOG_I, @"Gamepad combo requested stream exit");
    
    [self returnToMainFrame];
}

- (void)userInteractionBegan {
    // Disable hiding home bar when user is interacting.
    // iOS will force it to be shown anyway, but it will
    // also discard our edges deferring system gestures unless
    // we willingly give up home bar hiding preference.
    _userIsInteracting = YES;
#if !TARGET_OS_TV
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
#endif
}

- (void)userInteractionEnded {
    // Enable home bar hiding again if conditions allow
    _userIsInteracting = NO;
#if !TARGET_OS_TV
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
#endif
}

#if !TARGET_OS_TV
// Require a confirmation when streaming to activate a system gesture
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures {
    return UIRectEdgeAll;
}

- (BOOL)prefersHomeIndicatorAutoHidden {
    if ([_controllerSupport getConnectedGamepadCount] > 0 &&
        [_streamView getCurrentOscState] == OnScreenControlsLevelOff &&
        _userIsInteracting == NO) {
        // Autohide the home bar when a gamepad is connected
        // and the on-screen controls are disabled. We can't
        // do this all the time because any touch on the display
        // will cause the home indicator to reappear, and our
        // preferredScreenEdgesDeferringSystemGestures will also
        // be suppressed (leading to possible errant exits of the
        // stream).
        return YES;
    }
    
    return NO;
}

- (UIVerticalBarBehavior)preferredVerticalBarBehavior API_AVAILABLE(ios(27.1)) {
    // The stream is fullscreen video, so keep the vertical bar on
    // displays like the inner display of iPhone Duo out of the way
    return UIVerticalBarBehaviorDisabled;
}

- (BOOL)prefersPointerLocked {
    // Pointer lock breaks the UIKit mouse APIs, which is a problem because
    // GCMouse is horribly broken on iOS 14.0 for certain mice. Only lock
    // the cursor if there is a GCMouse present.
    return [GCMouse mice].count > 0;
}
#endif

@end

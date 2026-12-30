#import "PLSettingsViewController.h"
#import "PLUI.h"
#import "DataManager.h"
#import "TemporarySettings.h"
#import "Utils.h"

#import <AVFoundation/AVFoundation.h>
#import <VideoToolbox/VideoToolbox.h>

static const int kBitrates[] = {
    500, 1000, 1500, 2000, 2500, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000,
    12000, 15000, 18000, 20000, 30000, 40000, 50000, 60000, 70000, 80000, 100000, 120000, 150000,
};
static const int kBitrateCount = sizeof(kBitrates) / sizeof(*kBitrates);

@implementation PLSettingsViewController {
    UIStackView* _content;
    UIStackView* _rows;
    UILabel* _bitrateLabel;
    UISlider* _bitrateSlider;

    NSInteger _bitrate;
    NSInteger _framerate;
    NSInteger _width;
    NSInteger _height;
    ResolutionMode _resolutionMode;
    NSInteger _audioConfig;
    NSInteger _onscreenControls;
    BOOL _optimizeGames;
    BOOL _multiController;
    BOOL _swapABXY;
    BOOL _audioOnPC;
    uint32_t _codec;
    BOOL _framePacing;
    BOOL _hdr;
    BOOL _absoluteTouch;
    BOOL _statsOverlay;
    uint32_t _scaling;

    NSMutableDictionary<NSString*, UITextField*>* _linkFields;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PLUI bg];
    [self load];

    UILabel* title = [PLUI label:@"Settings" size:26 weight:UIFontWeightSemibold color:[PLUI text]];
    [self.view addSubview:title];
    __weak typeof(self) weakSelf = self;
    UIButton* done = [PLUI button:@"Done" icon:nil style:PLStylePrimary size:15 action:^{
        [weakSelf close];
    }];
    [self.view addSubview:done];

    UIScrollView* scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];

    _content = [[UIStackView alloc] init];
    _content.axis = UILayoutConstraintAxisVertical;
    _content.spacing = 10;
    _content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:_content];

    UILayoutGuide* safe = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint* wide = [_content.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-32];
    wide.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:safe.topAnchor constant:14],
        [title.leadingAnchor constraintEqualToAnchor:_content.leadingAnchor],
        [done.centerYAnchor constraintEqualToAnchor:title.centerYAnchor],
        [done.trailingAnchor constraintEqualToAnchor:_content.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:14],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [_content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:4],
        [_content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [_content.centerXAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.centerXAnchor],
        [scroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
        [_content.widthAnchor constraintLessThanOrEqualToConstant:720],
        wide,
    ]];

    [self buildRows];
}

- (void)load {
    TemporarySettings* settings = [[[DataManager alloc] init] getSettings];
    _bitrate = settings.bitrate.integerValue;
    _framerate = settings.framerate.integerValue;
    _width = settings.width.integerValue;
    _height = settings.height.integerValue;
    _resolutionMode = settings.resolutionMode;
    _audioConfig = settings.audioConfig.integerValue;
    _onscreenControls = settings.onscreenControls.integerValue;
    _optimizeGames = settings.optimizeGames;
    _multiController = settings.multiController;
    _swapABXY = settings.swapABXYButtons;
    _audioOnPC = settings.playAudioOnPC;
    _codec = settings.preferredCodec;
    _framePacing = settings.useFramePacing;
    _hdr = settings.enableHdr;
    _absoluteTouch = settings.absoluteTouchMode;
    _statsOverlay = settings.statsOverlay;
    _scaling = settings.videoScalingMode;
}

- (void)save {
    for (NSString* key in _linkFields) {
        [PLUI setLink:_linkFields[key].text ?: @"" forKey:key];
    }
    [[[DataManager alloc] init] saveSettingsWithBitrate:_bitrate
                                              framerate:_framerate
                                                 height:_height
                                                  width:_width
                                         resolutionMode:_resolutionMode
                                            audioConfig:_audioConfig
                                       onscreenControls:_onscreenControls
                                          optimizeGames:_optimizeGames
                                        multiController:_multiController
                                        swapABXYButtons:_swapABXY
                                              audioOnPC:_audioOnPC
                                         preferredCodec:_codec
                                         useFramePacing:_framePacing
                                              enableHdr:_hdr
                                      absoluteTouchMode:_absoluteTouch
                                           statsOverlay:_statsOverlay
                                       videoScalingMode:_scaling];
}

- (void)close {
    [self.view endEditing:YES];
    [self save];
    void (^onClose)(void) = self.onClose;
    [self dismissViewControllerAnimated:YES completion:^{
        if (onClose) {
            onClose();
        }
    }];
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

#pragma mark - Building blocks

- (void)section:(NSString*)name {
    UILabel* label = [PLUI label:name size:13 weight:UIFontWeightSemibold color:[PLUI text2]];
    [_content addArrangedSubview:label];
    PLCard* card = [[PLCard alloc] initWithRadius:16];
    _rows = [[UIStackView alloc] init];
    _rows.axis = UILayoutConstraintAxisVertical;
    _rows.spacing = 14;
    _rows.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_rows];
    [NSLayoutConstraint activateConstraints:@[
        [_rows.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [_rows.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
        [_rows.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [_rows.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
    ]];
    [_content addArrangedSubview:card];
    [_content setCustomSpacing:20 afterView:card];
}

- (void)row:(NSString*)title hint:(nullable NSString*)hint control:(UIView*)control {
    UILabel* label = [PLUI label:title size:16 weight:UIFontWeightMedium color:[PLUI text]];
    label.numberOfLines = 0;
    UIStackView* texts = [[UIStackView alloc] initWithArrangedSubviews:@[label]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.spacing = 2;
    if (hint != nil) {
        UILabel* small = [PLUI label:hint size:12 weight:UIFontWeightRegular color:[PLUI text2]];
        small.numberOfLines = 0;
        [texts addArrangedSubview:small];
    }
    UIStackView* row = [[UIStackView alloc] initWithArrangedSubviews:@[texts, control]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 16;
    [control setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [control setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_rows addArrangedSubview:row];
}

- (void)choose:(NSString*)title hint:(nullable NSString*)hint options:(NSArray<NSString*>*)options selected:(NSInteger)selected change:(void (^)(NSInteger index))change {
    UISegmentedControl* control = [[UISegmentedControl alloc] initWithItems:options];
    control.selectedSegmentIndex = MAX(0, MIN(selected, (NSInteger)options.count - 1));
    [control setTitleTextAttributes:@{ NSFontAttributeName: [PLUI font:13 weight:UIFontWeightMedium] } forState:UIControlStateNormal];
    [control addAction:[UIAction actionWithHandler:^(UIAction* action) {
        change(((UISegmentedControl*)action.sender).selectedSegmentIndex);
    }] forControlEvents:UIControlEventValueChanged];
    [self row:title hint:hint control:control];
}

- (void)toggle:(NSString*)title hint:(nullable NSString*)hint value:(BOOL)value change:(void (^)(BOOL on))change {
    UISwitch* control = [[UISwitch alloc] init];
    control.on = value;
    [control addAction:[UIAction actionWithHandler:^(UIAction* action) {
        change(((UISwitch*)action.sender).on);
    }] forControlEvents:UIControlEventValueChanged];
    [self row:title hint:hint control:control];
}

- (void)linkRow:(NSString*)title key:(NSString*)key {
    UITextField* field = [[UITextField alloc] init];
    field.text = [PLUI link:key];
    field.placeholder = @"https://…";
    field.font = [PLUI font:14 weight:UIFontWeightRegular];
    field.textColor = [PLUI text];
    field.backgroundColor = [PLUI control];
    field.layer.cornerRadius = 10;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    field.leftViewMode = UITextFieldViewModeAlways;
    field.keyboardType = UIKeyboardTypeURL;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.returnKeyType = UIReturnKeyDone;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.delegate = self;
    field.translatesAutoresizingMaskIntoConstraints = NO;
    [field.widthAnchor constraintEqualToConstant:360].active = YES;
    [field.heightAnchor constraintEqualToConstant:36].active = YES;
    _linkFields[key] = field;
    [self row:title hint:nil control:field];
    // Narrow screens shrink the box rather than the label
    [field setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    for (NSLayoutConstraint* constraint in field.constraints) {
        if (constraint.firstAttribute == NSLayoutAttributeWidth) {
            constraint.priority = UILayoutPriorityDefaultHigh;
        }
    }
}

- (BOOL)textFieldShouldReturn:(UITextField*)textField {
    [textField resignFirstResponder];
    return YES;
}

#pragma mark - Rows

- (NSInteger)bitrateIndex:(NSInteger)bitrate {
    for (int i = 0; i < kBitrateCount; i++) {
        if (bitrate <= kBitrates[i]) {
            return i;
        }
    }
    return kBitrateCount - 1;
}

- (void)showBitrate {
    _bitrateLabel.text = [NSString stringWithFormat:@"%g Mbps", _bitrate / 1000.0];
}

- (CGSize)streamSize {
    if (_resolutionMode == RESOLUTION_MODE_FIXED) {
        return CGSizeMake(_width, _height);
    }
    return [Utils getDisplayResolutionForWindow:self.view.window safeArea:_resolutionMode == RESOLUTION_MODE_SAFE_AREA];
}

// The same starting bitrate Moonlight picks for a resolution and frame rate
- (void)suggestBitrate {
    float frames = (_framerate <= 60 ? _framerate : (sqrtf(_framerate / 60.f) * 60.f)) / 30.f;
    CGSize size = [self streamSize];
    float pixels = size.width * size.height;
    static const float kPixels[] = { 640 * 360, 854 * 480, 1280 * 720, 1920 * 1080, 2560 * 1440, 3840 * 2160 };
    static const float kFactor[] = { 1, 2, 5, 10, 20, 40 };
    float factor = kFactor[5];
    if (pixels <= kPixels[0]) {
        factor = kFactor[0];
    }
    else {
        for (int i = 1; i < 6; i++) {
            if (pixels <= kPixels[i]) {
                factor = kFactor[i - 1] + (pixels - kPixels[i - 1]) / (kPixels[i] - kPixels[i - 1]) * (kFactor[i] - kFactor[i - 1]);
                break;
            }
        }
    }
    _bitrate = MIN((NSInteger)roundf(factor * frames) * 1000, 100000);
    _bitrateSlider.value = [self bitrateIndex:_bitrate];
    [self showBitrate];
}

- (void)buildRows {
    for (UIView* view in [_content.arrangedSubviews copy]) {
        [view removeFromSuperview];
    }
    _linkFields = [NSMutableDictionary dictionary];
    __weak typeof(self) weakSelf = self;

    [self section:@"Picture"];

    // Fixed sizes first, then the two that follow the screen
    static const int kWidths[] = { 1280, 1920, 2560, 3840 };
    static const int kHeights[] = { 720, 1080, 1440, 2160 };
    NSInteger resolution = 0;
    if (_resolutionMode == RESOLUTION_MODE_FULL) {
        resolution = 4;
    }
    else if (_resolutionMode == RESOLUTION_MODE_SAFE_AREA) {
        resolution = 5;
    }
    else {
        for (int i = 0; i < 4; i++) {
            if (_height >= kHeights[i]) {
                resolution = i;
            }
        }
    }
    [self choose:@"Resolution" hint:nil options:@[@"720p", @"1080p", @"1440p", @"4K", @"Screen", @"Safe area"] selected:resolution change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        if (index < 4) {
            self->_resolutionMode = RESOLUTION_MODE_FIXED;
            self->_width = kWidths[index];
            self->_height = kHeights[index];
        }
        else {
            self->_resolutionMode = index == 4 ? RESOLUTION_MODE_FULL : RESOLUTION_MODE_SAFE_AREA;
        }
        [self suggestBitrate];
    }];

    BOOL fast = UIScreen.mainScreen.maximumFramesPerSecond > 62;
    NSArray* rates = fast ? @[@"30", @"60", @"120"] : @[@"30", @"60"];
    NSInteger rate = _framerate >= 120 && fast ? 2 : (_framerate >= 60 ? 1 : 0);
    [self choose:@"Frame rate" hint:nil options:rates selected:rate change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_framerate = index == 0 ? 30 : (index == 1 ? 60 : 120);
        [self suggestBitrate];
    }];

    _bitrateLabel = [PLUI label:@"" size:14 weight:UIFontWeightSemibold color:[PLUI text]];
    _bitrateSlider = [[UISlider alloc] init];
    _bitrateSlider.minimumValue = 0;
    _bitrateSlider.maximumValue = kBitrateCount - 1;
    _bitrateSlider.value = [self bitrateIndex:_bitrate];
    _bitrateSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [_bitrateSlider.widthAnchor constraintEqualToConstant:260].active = YES;
    [_bitrateSlider addAction:[UIAction actionWithHandler:^(UIAction* action) {
        __strong typeof(self) self = weakSelf;
        self->_bitrate = kBitrates[(int)roundf(self->_bitrateSlider.value)];
        [self showBitrate];
    }] forControlEvents:UIControlEventValueChanged];
    UIStackView* bitrate = [[UIStackView alloc] initWithArrangedSubviews:@[_bitrateLabel, _bitrateSlider]];
    bitrate.spacing = 12;
    bitrate.alignment = UIStackViewAlignmentCenter;
    [self row:@"Bitrate" hint:@"Higher looks better and needs a stronger network" control:bitrate];
    [self showBitrate];

    [self choose:@"Frame pacing" hint:@"Low delay, or smoother motion" options:@[@"Low delay", @"Smooth"] selected:_framePacing ? 1 : 0 change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_framePacing = index == 1;
    }];

    NSMutableArray<NSString*>* codecs = [NSMutableArray arrayWithObject:@"Auto"];
    NSMutableArray<NSNumber*>* codecValues = [NSMutableArray arrayWithObject:@(CODEC_PREF_AUTO)];
    [codecs addObject:@"H.264"];
    [codecValues addObject:@(CODEC_PREF_H264)];
    if (VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC)) {
        [codecs addObject:@"HEVC"];
        [codecValues addObject:@(CODEC_PREF_HEVC)];
    }
    if (VTIsHardwareDecodeSupported(kCMVideoCodecType_AV1)) {
        [codecs addObject:@"AV1"];
        [codecValues addObject:@(CODEC_PREF_AV1)];
    }
    NSUInteger codec = [codecValues indexOfObject:@(_codec)];
    [self choose:@"Video codec" hint:nil options:codecs selected:codec == NSNotFound ? 0 : codec change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_codec = codecValues[index].unsignedIntValue;
    }];

    if (VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC) && (AVPlayer.availableHDRModes & AVPlayerHDRModeHDR10) != 0) {
        [self toggle:@"HDR" hint:nil value:_hdr change:^(BOOL on) {
            __strong typeof(self) self = weakSelf;
            self->_hdr = on;
        }];
    }
    [self toggle:@"Statistics overlay" hint:nil value:_statsOverlay change:^(BOOL on) {
        __strong typeof(self) self = weakSelf;
        self->_statsOverlay = on;
    }];
    [self choose:@"Screen fit" hint:nil options:@[@"Fit", @"Fill", @"Stretch"] selected:_scaling change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_scaling = (uint32_t)index;
    }];

    [self section:@"Appearance"];
    [self choose:@"Theme" hint:nil options:@[@"System", @"Dark", @"Light"] selected:[PLUI theme] change:^(NSInteger index) {
        [PLUI setTheme:index];
        [PLUI applyTheme:weakSelf.view.window];
    }];

    [self section:@"Controller and sound"];
    [self choose:@"Controller the PC sees" hint:@"Auto matches the controller you're holding" options:@[@"Auto", @"Xbox", @"PlayStation"]
        selected:[[NSUserDefaults standardUserDefaults] integerForKey:@"playlight.padType"] change:^(NSInteger index) {
        [[NSUserDefaults standardUserDefaults] setInteger:index forKey:@"playlight.padType"];
    }];
    [self choose:@"Audio" hint:@"Surround needs speakers or headphones that support it" options:@[@"Stereo", @"5.1", @"7.1"]
        selected:_audioConfig >= 8 ? 2 : (_audioConfig >= 6 ? 1 : 0) change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_audioConfig = index == 2 ? 8 : (index == 1 ? 6 : 2);
    }];
    [self toggle:@"Play sound on the PC too" hint:nil value:_audioOnPC change:^(BOOL on) {
        __strong typeof(self) self = weakSelf;
        self->_audioOnPC = on;
    }];
    [self choose:@"Touch screen" hint:nil options:@[@"Trackpad", @"Direct"] selected:_absoluteTouch ? 1 : 0 change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_absoluteTouch = index == 1;
    }];
    [self choose:@"On-screen buttons" hint:nil options:@[@"Off", @"Auto", @"Simple", @"Full"] selected:_onscreenControls change:^(NSInteger index) {
        __strong typeof(self) self = weakSelf;
        self->_onscreenControls = index;
    }];
    [self toggle:@"Swap A/B and X/Y" hint:nil value:_swapABXY change:^(BOOL on) {
        __strong typeof(self) self = weakSelf;
        self->_swapABXY = on;
    }];

    [self section:@"PC buttons"];
    [self linkRow:@"Wake PC link" key:@"wake"];
    [self linkRow:@"Game Mode link" key:@"game"];
    [self linkRow:@"Work Mode link" key:@"work"];

    [self section:@"About"];
    UIButton* check = [PLUI button:@"Check for updates" icon:@"arrows_clockwise" style:PLStyleNormal size:14 action:^{
        [PLUI checkForUpdate:^(NSString* version, NSURL* page, BOOL reached) {
            UIView* view = weakSelf.view;
            if (view == nil) {
                return;
            }
            if (version != nil) {
                [[UIApplication sharedApplication] openURL:page options:@{} completionHandler:nil];
            }
            else {
                [PLUI toast:reached ? @"You have the newest version." : @"Couldn't reach GitHub. Try again later." in:view];
            }
        }];
    }];
    [self row:[NSString stringWithFormat:@"Version %@", [PLUI version]] hint:@"Playlight is built on Moonlight (GPL-3.0)" control:check];
}

@end

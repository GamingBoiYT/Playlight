#import "PLHomeView.h"
#import "PLUI.h"
#import "AppAssetManager.h"

// A tappable card that dims while pressed and offers options on long press
@interface PLTile : UIControl
@property (nonatomic, copy) void (^onTap)(UIView* view);
@property (nonatomic, copy) void (^onHold)(UIView* view);
@end

@implementation PLTile

- (instancetype)init {
    self = [super initWithFrame:CGRectZero];
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.backgroundColor = [PLUI card];
    self.layer.cornerRadius = 20;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.18;
    self.layer.shadowRadius = 10;
    self.layer.shadowOffset = CGSizeMake(0, 4);
    [self addTarget:self action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
    [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
    return self;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.alpha = highlighted ? 0.6 : 1.0;
}

- (void)tapped {
    if (self.onTap) {
        self.onTap(self);
    }
}

- (void)held:(UILongPressGestureRecognizer*)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan && self.onHold) {
        self.highlighted = NO;
        self.onHold(self);
    }
}

@end

@implementation PLHomeView {
    UILabel* _title;
    UIButton* _back;
    UIButton* _add;
    UIScrollView* _scroll;
    UIStackView* _row;
    UIStackView* _empty;
    UILabel* _emptyTitle;
    UILabel* _emptySub;
    PLCard* _bar;
    NSString* _signature;
    CGFloat _scale;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.backgroundColor = [PLUI bg];
    return self;
}

// Sizes are written for an iPhone held sideways and grow on bigger screens
- (CGFloat)wantedScale {
    return MIN(MAX(MIN(self.bounds.size.height / 400.0, self.bounds.size.width / 800.0), 1.0), 1.6);
}

- (CGFloat)px:(CGFloat)value {
    return round(value * _scale);
}

- (void)build {
    for (UIView* view in [self.subviews copy]) {
        [view removeFromSuperview];
    }
    __weak typeof(self) weakSelf = self;
    UILayoutGuide* safe = self.safeAreaLayoutGuide;

    _back = [PLUI button:nil icon:@"caret_left" style:PLStyleNormal size:[self px:15] action:^{
        [weakSelf.delegate plBack];
    }];
    _back.accessibilityLabel = @"Back";
    _title = [PLUI label:@"Computers" size:[self px:26] weight:UIFontWeightSemibold color:[PLUI text]];

    UIStackView* left = [[UIStackView alloc] initWithArrangedSubviews:@[_back, _title]];
    left.spacing = [self px:14];
    left.alignment = UIStackViewAlignmentCenter;
    left.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:left];

    _add = [PLUI button:nil icon:@"plus" style:PLStyleNormal size:[self px:15] action:^{
        [weakSelf.delegate plAdd];
    }];
    _add.accessibilityLabel = @"Add a computer";
    UIButton* settings = [PLUI button:nil icon:@"gear_six" style:PLStyleNormal size:[self px:15] action:^{
        [weakSelf.delegate plSettings];
    }];
    settings.accessibilityLabel = @"Settings";
    UIStackView* right = [[UIStackView alloc] initWithArrangedSubviews:@[_add, settings]];
    right.spacing = [self px:10];
    right.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:right];

    _scroll = [[UIScrollView alloc] init];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    _scroll.showsHorizontalScrollIndicator = NO;
    _scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _scroll.clipsToBounds = NO;
    _scroll.delaysContentTouches = NO;
    [self insertSubview:_scroll atIndex:0];

    _row = [[UIStackView alloc] init];
    _row.translatesAutoresizingMaskIntoConstraints = NO;
    _row.spacing = [self px:20];
    _row.alignment = UIStackViewAlignmentCenter;
    [_scroll addSubview:_row];

    _emptyTitle = [PLUI label:@"" size:[self px:19] weight:UIFontWeightSemibold color:[PLUI text]];
    _emptySub = [PLUI label:@"" size:[self px:14] weight:UIFontWeightRegular color:[PLUI text2]];
    _empty = [[UIStackView alloc] initWithArrangedSubviews:@[_emptyTitle, _emptySub]];
    _empty.axis = UILayoutConstraintAxisVertical;
    _empty.alignment = UIStackViewAlignmentCenter;
    _empty.spacing = [self px:8];
    _empty.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_empty];

    // Wake, Game Mode and Work Mode under the apps
    _bar = [[PLCard alloc] initWithRadius:[self px:18]];
    _bar.translatesAutoresizingMaskIntoConstraints = NO;
    UIButton* wake = [PLUI button:@"Wake PC" icon:@"power" style:PLStyleNormal size:[self px:14] action:^{
        [weakSelf.delegate plWake:nil];
    }];
    UIButton* game = [PLUI button:@"Game Mode" icon:@"game_controller" style:PLStyleNormal size:[self px:14] action:^{
        [weakSelf.delegate plSwitch:@"game"];
    }];
    UIButton* work = [PLUI button:@"Work Mode" icon:@"briefcase" style:PLStyleNormal size:[self px:14] action:^{
        [weakSelf.delegate plSwitch:@"work"];
    }];
    UIStackView* modes = [[UIStackView alloc] initWithArrangedSubviews:@[wake, game, work]];
    modes.translatesAutoresizingMaskIntoConstraints = NO;
    modes.distribution = UIStackViewDistributionFillEqually;
    modes.spacing = [self px:8];
    [_bar addSubview:modes];
    [self addSubview:_bar];

    CGFloat margin = [self px:20];
    [NSLayoutConstraint activateConstraints:@[
        [left.topAnchor constraintEqualToAnchor:safe.topAnchor constant:[self px:14]],
        [left.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:margin],
        [left.trailingAnchor constraintLessThanOrEqualToAnchor:right.leadingAnchor constant:-margin],
        [right.centerYAnchor constraintEqualToAnchor:left.centerYAnchor],
        [right.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-margin],
        [_back.widthAnchor constraintEqualToConstant:[self px:42]],
        [_back.heightAnchor constraintEqualToConstant:[self px:42]],

        [_bar.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_bar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-[self px:10]],
        [_bar.widthAnchor constraintEqualToConstant:[self px:520]],
        [modes.topAnchor constraintEqualToAnchor:_bar.topAnchor constant:[self px:8]],
        [modes.bottomAnchor constraintEqualToAnchor:_bar.bottomAnchor constant:-[self px:8]],
        [modes.leadingAnchor constraintEqualToAnchor:_bar.leadingAnchor constant:[self px:8]],
        [modes.trailingAnchor constraintEqualToAnchor:_bar.trailingAnchor constant:-[self px:8]],

        [_scroll.topAnchor constraintEqualToAnchor:left.bottomAnchor constant:[self px:12]],
        [_scroll.bottomAnchor constraintEqualToAnchor:_bar.topAnchor constant:-[self px:12]],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

        [_row.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor constant:[self px:48]],
        [_row.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor constant:-[self px:48]],
        [_row.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor],
        [_row.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor],
        [_row.heightAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.heightAnchor],
        [_scroll.contentLayoutGuide.widthAnchor constraintGreaterThanOrEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor],

        [_empty.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_empty.centerYAnchor constraintEqualToAnchor:_scroll.centerYAnchor],
    ]];
    // Keep a short row of cards in the middle of the screen
    NSLayoutConstraint* center = [_row.centerXAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.centerXAnchor];
    center.priority = UILayoutPriorityDefaultHigh;
    center.active = YES;
}


static NSString* stateText(TemporaryHost* host) {
    if (host.state == StateOnline) {
        return host.pairState == PairStatePaired ? @"Online" : @"Online · not paired yet";
    }
    return host.state == StateOffline ? @"Offline" : @"Checking…";
}

- (void)showHosts:(NSArray<TemporaryHost*>*)hosts
         selected:(TemporaryHost*)selected
             apps:(NSArray<TemporaryApp*>*)apps
              art:(NSCache*)art {
    if (self.bounds.size.height <= 0) {
        return;
    }

    NSMutableString* signature = [NSMutableString stringWithFormat:@"%.0fx%.0f|%@|", self.bounds.size.width, self.bounds.size.height, selected.uuid];
    if (selected == nil) {
        for (TemporaryHost* host in hosts) {
            [signature appendFormat:@"%@,%@,%@;", host.uuid, host.name, stateText(host)];
        }
    }
    else {
        [signature appendFormat:@"%@,%@;", selected.name, selected.currentGame];
        for (TemporaryApp* app in apps) {
            BOOL hasArt = [art objectForKey:app] != nil || [[NSFileManager defaultManager] fileExistsAtPath:[AppAssetManager boxArtPathForApp:app]];
            [signature appendFormat:@"%@,%@,%d,%d;", app.id, app.name, hasArt, app.hidden];
        }
    }
    if ([signature isEqualToString:_signature]) {
        return;
    }

    CGFloat wanted = [self wantedScale];
    if (_row == nil || wanted != _scale) {
        _scale = wanted;
        [self build];
    }
    BOOL sameScreen = _signature != nil && [_signature containsString:[NSString stringWithFormat:@"|%@|", selected.uuid]];
    _signature = signature;

    for (UIView* view in [_row.arrangedSubviews copy]) {
        [view removeFromSuperview];
    }
    if (!sameScreen) {
        _scroll.contentOffset = CGPointZero;
    }

    BOOL root = selected == nil;
    _title.text = root ? @"Computers" : selected.name;
    _back.hidden = root;
    _add.hidden = !root;
    _bar.hidden = root;

    if (root) {
        for (TemporaryHost* host in hosts) {
            [_row addArrangedSubview:[self hostTile:host]];
        }
        _empty.hidden = hosts.count > 0;
        _emptyTitle.text = @"Looking for your computer…";
        _emptySub.text = @"Keep the PC on and on the same network, or press + to type its address.";
    }
    else {
        for (TemporaryApp* app in apps) {
            [_row addArrangedSubview:[self appTile:app art:art]];
        }
        _empty.hidden = apps.count > 0;
        _emptyTitle.text = @"Getting the apps…";
        _emptySub.text = @"";
    }
}

- (UIView*)iconSquare:(NSString*)icon size:(CGFloat)size {
    UIView* square = [[UIView alloc] init];
    square.translatesAutoresizingMaskIntoConstraints = NO;
    square.userInteractionEnabled = NO;
    square.backgroundColor = [PLUI control];
    square.layer.cornerRadius = size * 0.22;
    square.layer.cornerCurve = kCACornerCurveContinuous;
    UIImageView* image = [[UIImageView alloc] initWithImage:[PLUI icon:icon size:size * 0.55]];
    image.translatesAutoresizingMaskIntoConstraints = NO;
    image.tintColor = [PLUI text];
    [square addSubview:image];
    [NSLayoutConstraint activateConstraints:@[
        [square.widthAnchor constraintEqualToConstant:size],
        [square.heightAnchor constraintEqualToConstant:size],
        [image.centerXAnchor constraintEqualToAnchor:square.centerXAnchor],
        [image.centerYAnchor constraintEqualToAnchor:square.centerYAnchor],
    ]];
    return square;
}

- (UIView*)hostTile:(TemporaryHost*)host {
    __weak typeof(self) weakSelf = self;
    PLTile* tile = [[PLTile alloc] init];
    tile.onTap = ^(UIView* view) { [weakSelf.delegate plHost:host view:view]; };
    tile.onHold = ^(UIView* view) { [weakSelf.delegate plHostOptions:host view:view]; };
    tile.accessibilityLabel = host.name;

    UIView* square = [self iconSquare:@"desktop_tower" size:[self px:128]];
    [tile addSubview:square];

    UILabel* name = [PLUI label:host.name size:[self px:24] weight:UIFontWeightSemibold color:[PLUI text]];
    UIView* dot = [[UIView alloc] init];
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    dot.backgroundColor = host.state == StateOnline ? [PLUI ok] : [PLUI off];
    dot.layer.cornerRadius = 4;
    UILabel* state = [PLUI label:stateText(host) size:[self px:14] weight:UIFontWeightRegular color:[PLUI text2]];
    UIStackView* status = [[UIStackView alloc] initWithArrangedSubviews:@[dot, state]];
    status.spacing = 8;
    status.alignment = UIStackViewAlignmentCenter;
    UILabel* hint = [PLUI label:@"Press and hold for more options" size:[self px:12] weight:UIFontWeightRegular color:[PLUI text2]];
    UIStackView* texts = [[UIStackView alloc] initWithArrangedSubviews:@[name, status, hint]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.alignment = UIStackViewAlignmentLeading;
    texts.spacing = [self px:6];
    texts.translatesAutoresizingMaskIntoConstraints = NO;
    texts.userInteractionEnabled = NO;
    [tile addSubview:texts];

    BOOL online = host.state == StateOnline;
    UIButton* first = online
        ? [PLUI button:(host.pairState == PairStatePaired ? @"Open" : @"Pair") icon:@"play" style:PLStylePrimary size:[self px:14] action:^{
              [weakSelf.delegate plHost:host view:tile];
          }]
        : [PLUI button:@"Wake PC" icon:@"power" style:PLStylePrimary size:[self px:14] action:^{
              [weakSelf.delegate plWake:host];
          }];
    UIButton* game = [PLUI button:@"Game Mode" icon:@"game_controller" style:PLStyleNormal size:[self px:14] action:^{
        [weakSelf.delegate plSwitch:@"game"];
    }];
    UIStackView* buttons = [[UIStackView alloc] initWithArrangedSubviews:@[first, game]];
    buttons.spacing = [self px:8];
    buttons.distribution = UIStackViewDistributionFillEqually;
    buttons.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:buttons];

    CGFloat pad = [self px:20];
    [NSLayoutConstraint activateConstraints:@[
        [tile.widthAnchor constraintEqualToConstant:[self px:500]],
        [square.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:pad],
        [square.topAnchor constraintEqualToAnchor:tile.topAnchor constant:pad],
        [square.bottomAnchor constraintLessThanOrEqualToAnchor:tile.bottomAnchor constant:-pad],
        [texts.leadingAnchor constraintEqualToAnchor:square.trailingAnchor constant:pad],
        [texts.trailingAnchor constraintLessThanOrEqualToAnchor:tile.trailingAnchor constant:-pad],
        [texts.topAnchor constraintEqualToAnchor:square.topAnchor],
        [buttons.leadingAnchor constraintEqualToAnchor:texts.leadingAnchor],
        [buttons.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-pad],
        [buttons.topAnchor constraintEqualToAnchor:texts.bottomAnchor constant:[self px:14]],
        [buttons.bottomAnchor constraintLessThanOrEqualToAnchor:tile.bottomAnchor constant:-pad],
        [tile.heightAnchor constraintEqualToConstant:[self px:168]],
    ]];
    return tile;
}

- (UIView*)appTile:(TemporaryApp*)app art:(NSCache*)cache {
    __weak typeof(self) weakSelf = self;
    PLTile* tile = [[PLTile alloc] init];
    tile.onTap = ^(UIView* view) { [weakSelf.delegate plApp:app view:view]; };
    tile.onHold = ^(UIView* view) { [weakSelf.delegate plAppOptions:app view:view]; };
    tile.accessibilityLabel = app.name;
    BOOL running = [app.id isEqualToString:app.host.currentGame];

    UIImage* art = [cache objectForKey:app] ?: [UIImage imageWithContentsOfFile:[AppAssetManager boxArtPathForApp:app]];
    // GameStream hosts send these sizes when an app has no artwork
    if (art != nil && ((art.size.width == 130 && art.size.height == 180) || (art.size.width == 628 && art.size.height == 888))) {
        art = nil;
    }

    NSString* icon = @"game_controller";
    if ([app.name localizedCaseInsensitiveContainsString:@"desktop"]) {
        icon = @"monitor";
    }
    else if ([app.name localizedCaseInsensitiveContainsString:@"display"]) {
        icon = @"squares_four";
    }

    UIView* top;
    if (art != nil) {
        UIImageView* image = [[UIImageView alloc] initWithImage:art];
        image.translatesAutoresizingMaskIntoConstraints = NO;
        image.contentMode = UIViewContentModeScaleAspectFill;
        image.clipsToBounds = YES;
        image.layer.cornerRadius = [self px:12];
        image.layer.cornerCurve = kCACornerCurveContinuous;
        [NSLayoutConstraint activateConstraints:@[
            [image.widthAnchor constraintEqualToConstant:[self px:105]],
            [image.heightAnchor constraintEqualToConstant:[self px:140]],
        ]];
        top = image;
    }
    else {
        top = [self iconSquare:icon size:[self px:88]];
    }
    UILabel* name = [PLUI label:app.name size:[self px:16] weight:UIFontWeightSemibold color:[PLUI text]];
    name.textAlignment = NSTextAlignmentCenter;
    UILabel* state = [PLUI label:(running ? @"Running" : @"") size:[self px:12] weight:UIFontWeightMedium color:[PLUI ok]];

    UIStackView* column = [[UIStackView alloc] initWithArrangedSubviews:@[top, name, state]];
    column.axis = UILayoutConstraintAxisVertical;
    column.alignment = UIStackViewAlignmentCenter;
    column.spacing = [self px:8];
    column.translatesAutoresizingMaskIntoConstraints = NO;
    column.userInteractionEnabled = NO;
    [tile addSubview:column];
    tile.alpha = app.hidden ? 0.45 : 1.0;

    [NSLayoutConstraint activateConstraints:@[
        [tile.widthAnchor constraintEqualToConstant:[self px:170]],
        [tile.heightAnchor constraintEqualToConstant:[self px:204]],
        [column.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
        [column.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [name.widthAnchor constraintLessThanOrEqualToAnchor:tile.widthAnchor constant:-16],
    ]];
    return tile;
}

@end

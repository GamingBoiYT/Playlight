#import "PLStreamMenu.h"
#import "PLUI.h"

@implementation PLMenuItem
+ (PLMenuItem*)title:(NSString*)title icon:(NSString*)icon action:(void (^)(void))action {
    PLMenuItem* item = [[PLMenuItem alloc] init];
    item.title = title;
    item.icon = icon;
    item.action = action;
    return item;
}
@end

@implementation PLStreamMenu {
    PLCard* _card;
    UIScrollView* _scroll;
    UIStackView* _list;
    NSArray<PLMenuItem*>* _items;
    NSMutableArray<UIButton*>* _buttons;
    void (^_back)(void);
    NSInteger _selected;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    UIControl* outside = [[UIControl alloc] initWithFrame:self.bounds];
    outside.autoresizingMask = self.autoresizingMask;
    outside.accessibilityLabel = @"Return to stream";
    [outside addTarget:self action:@selector(tappedOutside) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:outside];

    _card = [[PLCard alloc] initWithRadius:20];
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_card];

    _scroll = [[UIScrollView alloc] init];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [_card addSubview:_scroll];

    _list = [[UIStackView alloc] init];
    _list.axis = UILayoutConstraintAxisVertical;
    _list.spacing = 6;
    _list.translatesAutoresizingMaskIntoConstraints = NO;
    [_scroll addSubview:_list];

    UILayoutGuide* safe = self.safeAreaLayoutGuide;
    NSLayoutConstraint* fit = [_scroll.heightAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.heightAnchor];
    fit.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [_card.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_card.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [_card.widthAnchor constraintEqualToConstant:340],
        [_card.heightAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor constant:-16],
        [_scroll.topAnchor constraintEqualToAnchor:_card.topAnchor constant:12],
        [_scroll.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-12],
        [_scroll.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:12],
        [_scroll.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-12],
        [_list.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor],
        [_list.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor],
        [_list.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor],
        [_list.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor],
        [_list.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor],
        fit,
    ]];
    return self;
}

- (void)tappedOutside {
    if (self.onClose) {
        self.onClose();
    }
}

- (void)showTitle:(NSString*)title items:(NSArray<PLMenuItem*>*)items focus:(NSInteger)focus back:(void (^)(void))back {
    _items = items;
    _back = back;
    _selected = MAX(0, MIN(focus, (NSInteger)items.count - 1));
    _buttons = [NSMutableArray array];
    for (UIView* view in [_list.arrangedSubviews copy]) {
        [view removeFromSuperview];
    }

    UILabel* label = [PLUI label:title size:17 weight:UIFontWeightSemibold color:[PLUI text]];
    label.textAlignment = NSTextAlignmentCenter;
    [_list addArrangedSubview:label];
    [_list setCustomSpacing:10 afterView:label];

    for (PLMenuItem* item in items) {
        NSString* text = item.value != nil ? [NSString stringWithFormat:@"%@  ·  %@", item.title, item.value] : item.title;
        UIButton* button = [PLUI button:text icon:item.icon style:item.danger ? PLStyleDanger : PLStyleNormal size:15 action:^{
            item.action();
        }];
        button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        [_buttons addObject:button];
        [_list addArrangedSubview:button];
    }
    _scroll.contentOffset = CGPointZero;
    if (self.showsFocus) {
        [self highlight];
    }
}

// Outline the item the controller is on
- (void)highlight {
    for (NSUInteger i = 0; i < _buttons.count; i++) {
        UIButtonConfiguration* config = _buttons[i].configuration;
        BOOL on = (NSInteger)i == _selected;
        config.background.strokeWidth = on ? 2 : 0;
        config.background.strokeColor = on ? [PLUI text] : nil;
        _buttons[i].configuration = config;
    }
    if (_selected < (NSInteger)_buttons.count) {
        [self layoutIfNeeded];
        [_scroll scrollRectToVisible:_buttons[_selected].frame animated:YES];
    }
}

- (void)nav:(PLNav)nav {
    if (_items.count == 0) {
        return;
    }
    NSInteger count = _items.count;
    // The first press only shows where you are
    if (!self.showsFocus && nav != PLNavBack) {
        self.showsFocus = YES;
        [self highlight];
        return;
    }
    switch (nav) {
        case PLNavUp:
        case PLNavLeft:
            _selected = (_selected + count - 1) % count;
            [self highlight];
            break;
        case PLNavDown:
        case PLNavRight:
            _selected = (_selected + 1) % count;
            [self highlight];
            break;
        case PLNavSelect:
            _items[_selected].action();
            break;
        case PLNavBack:
            if (_back) {
                _back();
            }
            else {
                [self tappedOutside];
            }
            break;
    }
}

@end

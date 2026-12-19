#import "ZEXInjectorVC.h"
#import "ZEXFileService.h"
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>

// ============================================================================
// APP BRANDING & SERVER CONFIGURATION
// (Easily customize your server URL, app name, and Telegram channel below)
// ============================================================================
static NSString* const kServerBase = @"http://138.249.138.78:9009"; // VPS Server URL
static NSString* const kCfgURL     = @"http://138.249.138.78:9009/config";
static NSString* const kDefaultTG  = @"https://chat.whatsapp.com/EYgzQparZW5Ew7o4G1zTi4?s=cl&p=i&iam=2"; // WhatsApp Group
static NSString* const kAppNameP1  = @"JUSTPLAY";                      // Brand First Word
static NSString* const kAppNameP2  = @"FF EXTERNAL";                   // Brand Second Word
static NSString* const kAppVersion = @"3.0.0";                        // App Version
static NSString* const kSavedKey   = @"jp_auth_secure_v2";
static NSString* const kMuteKey    = @"jp_sound_state_v2";

// Simple XOR obfuscation for runtime security (not used for static vars)
static NSString* _deobfuscate(NSString* input, char key) {
    NSMutableString *result = [NSMutableString string];
    for (int i = 0; i < input.length; i++) {
        unichar c = [input characterAtIndex:i];
        [result appendFormat:@"%C", c ^ key];
    }
    return result;
}

// ============================================================================
// PREMIUM DARK THEME - LUXURY GOLD & PURPLE
// ============================================================================
#define JPBg            [UIColor colorWithRed:0.08 green:0.08 blue:0.12 alpha:1.0]
#define JPCardBg        [UIColor colorWithRed:0.15 green:0.15 blue:0.20 alpha:0.85]
#define JPPrimary       [UIColor colorWithRed:0.82 green:0.65 blue:0.18 alpha:1.0]    // Gold
#define JPPrimaryGlow   [UIColor colorWithRed:0.82 green:0.65 blue:0.18 alpha:0.4]
#define JPPrimaryDim    [UIColor colorWithRed:0.82 green:0.65 blue:0.18 alpha:0.15]
#define JPSecondary     [UIColor colorWithRed:0.58 green:0.35 blue:0.92 alpha:1.0]   // Purple
#define JPSecondaryGlow [UIColor colorWithRed:0.58 green:0.35 blue:0.92 alpha:0.5]
#define JPAccent        [UIColor colorWithRed:0.95 green:0.85 blue:0.45 alpha:1.0]   // Light Gold
#define JPSuccess       [UIColor colorWithRed:0.28 green:0.82 blue:0.58 alpha:1.0]   // Teal
#define JPDanger        [UIColor colorWithRed:0.95 green:0.35 blue:0.35 alpha:1.0]   // Red
#define JPGlass         [UIColor colorWithWhite:1.0 alpha:0.08]
#define JPBorder        [UIColor colorWithWhite:1.0 alpha:0.15]
#define JPGray          [UIColor colorWithWhite:0.75 alpha:1.0]
#define JPGrayDim       [UIColor colorWithWhite:0.45 alpha:1.0]

// Color aliases for compatibility
#define ZXBorder        JPBorder
#define ZXGray          JPGray
#define ZXAmber         JPAccent
#define ZXRed           JPDanger
#define ZXGreen         JPSuccess

// ============================================================================
// AUDIO & HAPTIC SYSTEM
// ============================================================================
static NSMutableDictionary<NSString*, AVAudioPlayer*> *_gAudio;

static BOOL ZXIsSoundMuted(void) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kMuteKey];
}

static void ZXSetSoundMuted(BOOL muted) {
    [[NSUserDefaults standardUserDefaults] setBool:muted forKey:kMuteKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

static void ZXPlay(NSString *name) {
    if (ZXIsSoundMuted()) return;
    if (!_gAudio) _gAudio = [NSMutableDictionary dictionary];
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"wav"];
    if (path) {
        NSError *err = nil;
        AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:&err];
        if (player && !err) {
            player.volume = 1.0;
            [_gAudio setObject:player forKey:name];
            [player play];
            return;
        }
    }
    if ([name isEqualToString:@"remove"]) AudioServicesPlaySystemSound(1104);
    else if ([name isEqualToString:@"activate"]) AudioServicesPlaySystemSound(1100);
    else AudioServicesPlaySystemSound(1057);
}

static void ZXHapticImpact(UIImpactFeedbackStyle style) {
    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:style];
        [gen prepare];
        [gen impactOccurred];
    }
}

static void ZXHapticNotification(UINotificationFeedbackType type) {
    if (@available(iOS 10.0, *)) {
        UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
        [gen prepare];
        [gen notificationOccurred:type];
    }
}

// ============================================================================
// UI HELPERS & VISUAL EFFECTS
// ============================================================================
static UIView* ZXGlassView(CGFloat radius) {
    UIView *v = [UIView new];
    v.backgroundColor = JPCardBg;
    v.layer.cornerRadius = radius;
    v.layer.masksToBounds = YES;
    v.layer.borderWidth = 0.8;
    v.layer.borderColor = JPBorder.CGColor;
    return v;
}

static void ZXNeonGlow(UIView *v, UIColor *color, CGFloat radius, CGFloat opacity) {
    v.layer.shadowColor = color.CGColor;
    v.layer.shadowOpacity = opacity;
    v.layer.shadowRadius = radius;
    v.layer.shadowOffset = CGSizeZero;
    v.layer.masksToBounds = NO;
}

static void ZXAddSweepAnimation(UIView *view, UIColor *color) {
    dispatch_async(dispatch_get_main_queue(), ^{
        CAGradientLayer *sw = [CAGradientLayer layer];
        sw.frame = CGRectMake(0, 0, 180, 1.5);
        sw.colors = @[(id)[UIColor clearColor].CGColor, (id)color.CGColor, (id)[UIColor clearColor].CGColor];
        sw.startPoint = CGPointMake(0, 0.5);
        sw.endPoint = CGPointMake(1, 0.5);
        [view.layer addSublayer:sw];
        
        CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"position.x"];
        anim.fromValue = @(-100);
        anim.toValue = @(UIScreen.mainScreen.bounds.size.width + 100);
        anim.duration = 3.5;
        anim.repeatCount = HUGE_VALF;
        [sw addAnimation:anim forKey:@"sweepAnim"];
    });
}

static void ZXAddCyberRings(UIView *container, CGPoint center, CGFloat radius) {
    CAShapeLayer *r1 = [CAShapeLayer layer];
    r1.frame = CGRectMake(center.x - radius, center.y - radius, radius * 2, radius * 2);
    UIBezierPath *p1 = [UIBezierPath bezierPathWithOvalInRect:r1.bounds];
    r1.path = p1.CGPath;
    r1.fillColor = UIColor.clearColor.CGColor;
    r1.strokeColor = [UIColor colorWithRed:1.0 green:0.1 blue:0.3 alpha:0.4].CGColor;
    r1.lineWidth = 1.5;
    r1.lineDashPattern = @[@14, @6, @4, @6];
    [container.layer addSublayer:r1];
    
    CABasicAnimation *rot1 = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    rot1.toValue = @(M_PI * 2);
    rot1.duration = 16;
    rot1.repeatCount = HUGE_VALF;
    [r1 addAnimation:rot1 forKey:@"rot1"];
    
    CGFloat r2_rad = radius * 0.72;
    CAShapeLayer *r2 = [CAShapeLayer layer];
    r2.frame = CGRectMake(center.x - r2_rad, center.y - r2_rad, r2_rad * 2, r2_rad * 2);
    UIBezierPath *p2 = [UIBezierPath bezierPathWithOvalInRect:r2.bounds];
    r2.path = p2.CGPath;
    r2.fillColor = UIColor.clearColor.CGColor;
    r2.strokeColor = [UIColor colorWithRed:0.0 green:0.85 blue:1.0 alpha:0.3].CGColor;
    r2.lineWidth = 1.0;
    r2.lineDashPattern = @[@18, @10, @6, @10];
    [container.layer addSublayer:r2];
    
    CABasicAnimation *rot2 = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    rot2.toValue = @(-M_PI * 2);
    rot2.duration = 12;
    rot2.repeatCount = HUGE_VALF;
    [r2 addAnimation:rot2 forKey:@"rot2"];
}

static UIImage* ZXFixOrientation(UIImage *src) {
    if (!src) return nil;
    if (src.imageOrientation == UIImageOrientationUp) return src;
    UIGraphicsBeginImageContextWithOptions(src.size, NO, src.scale);
    [src drawInRect:CGRectMake(0, 0, src.size.width, src.size.height)];
    UIImage *norm = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return norm ?: src;
}

// ============================================================================
// DATA MODELS
// ============================================================================
@interface ZXSlot : NSObject
@property (nonatomic) NSInteger slotId;
@property (nonatomic, copy) NSString *name, *desc, *fileUrl, *fileName, *imageUrl;
@property (nonatomic, copy) NSString *ffthPath, *ffmaxPath, *subPath, *directPath;
@property (nonatomic) BOOL isBypass;
@end
@implementation ZXSlot @end

@interface ZXConfig : NSObject
@property (nonatomic, copy) NSString *version, *telegram, *appName;
@property (nonatomic, copy) NSString *opt1Name, *opt2Name, *opt3Name, *opt4Name;
@property (nonatomic, copy) NSString *rm1Name, *rm2Name, *rm1ffth, *rm1ffmax, *rm2ffth, *rm2ffmax;
@property (nonatomic, strong) NSArray<ZXSlot*> *opt1, *opt2, *opt3, *opt4;
+ (void)fetch:(void(^)(ZXConfig *config, NSError *error))cb;
@end

@implementation ZXConfig
+ (ZXSlot*)slotFrom:(NSDictionary*)d {
    ZXSlot *s = [ZXSlot new];
    s.slotId = [d[@"id"] integerValue];
    s.name = d[@"name"] ?: @"Slot";
    s.desc = d[@"description"] ?: @"";
    s.fileUrl = d[@"fileUrl"] ?: @"";
    s.fileName = d[@"fileName"] ?: @"file";
    s.imageUrl = d[@"imageUrl"] ?: @"";
    s.ffthPath = d[@"ffthPath"] ?: @"";
    s.ffmaxPath = d[@"ffmaxPath"] ?: @"";
    s.subPath = d[@"subPath"] ?: @"";
    s.directPath = d[@"directPath"] ?: @"";
    s.isBypass = [s.name.uppercaseString containsString:@"BYPASS"] || [s.name.uppercaseString containsString:@"REMOVE"];
    return s;
}

+ (void)fetch:(void(^)(ZXConfig*, NSError*))cb {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:kCfgURL]];
    [req setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
    req.timeoutInterval = 12.0;
    
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        if (!d || e) {
            dispatch_async(dispatch_get_main_queue(), ^{ cb(nil, e); });
            return;
        }
        NSDictionary *j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        if (!j) {
            dispatch_async(dispatch_get_main_queue(), ^{ cb(nil, nil); });
            return;
        }
        ZXConfig *c = [ZXConfig new];
        c.version = j[@"version"] ?: kAppVersion;
        c.telegram = j[@"telegram"] ?: kDefaultTG;
        c.appName = j[@"appName"] ?: [NSString stringWithFormat:@"%@ %@", kAppNameP1, kAppNameP2];
        c.opt1Name = j[@"option1Name"] ?: @"AIM LOCK";
        c.opt2Name = j[@"option2Name"] ?: @"LOCATION";
        c.opt3Name = j[@"option3Name"] ?: @"MOD SKIN";
        c.opt4Name = j[@"option4Name"] ?: @"EXTRA";
        
        NSDictionary *r1 = j[@"remove1"] ?: @{};
        NSDictionary *r2 = j[@"remove2"] ?: @{};
        c.rm1Name = r1[@"name"] ?: j[@"remove1Name"] ?: @"RESTORE 1";
        c.rm2Name = r2[@"name"] ?: j[@"remove2Name"] ?: @"RESTORE 2";
        c.rm1ffth = r1[@"ffthPath"] ?: @"";
        c.rm1ffmax = r1[@"ffmaxPath"] ?: @"";
        c.rm2ffth = r2[@"ffthPath"] ?: @"";
        c.rm2ffmax = r2[@"ffmaxPath"] ?: @"";
        
        NSMutableArray *o1 = [NSMutableArray array], *o2 = [NSMutableArray array], *o3 = [NSMutableArray array], *o4 = [NSMutableArray array];
        for (NSDictionary *dd in j[@"option1Slots"] ?: @[]) [o1 addObject:[self slotFrom:dd]];
        for (NSDictionary *dd in j[@"option2Slots"] ?: @[]) [o2 addObject:[self slotFrom:dd]];
        for (NSDictionary *dd in j[@"option3Slots"] ?: @[]) [o3 addObject:[self slotFrom:dd]];
        for (NSDictionary *dd in j[@"option4Slots"] ?: @[]) [o4 addObject:[self slotFrom:dd]];
        c.opt1 = o1; c.opt2 = o2; c.opt3 = o3; c.opt4 = o4;
        
        dispatch_async(dispatch_get_main_queue(), ^{ cb(c, nil); });
    }] resume];
}
@end

// ============================================================================
// TABLE VIEW CELLS (SLOT & PHOTO PREVIEW)
// ============================================================================
@interface ZXSlotCell : UITableViewCell
- (void)configure:(ZXSlot*)s idx:(NSInteger)idx;
- (void)setStatus:(NSString*)st color:(UIColor*)c;
- (void)setLoading:(BOOL)loading;
@property (nonatomic, copy) void(^onToggle)(BOOL);
@property (nonatomic, strong) UISwitch *sw;
@property (nonatomic, strong) UILabel *statusLbl;
@property (nonatomic, strong) UIView *badgeView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation ZXSlotCell {
    UILabel *_num, *_name, *_desc;
    UIView *_card;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString*)r {
    self = [super initWithStyle:s reuseIdentifier:r];
    if (!self) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    
    _card = ZXGlassView(16);
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    ZXNeonGlow(_card, JPPrimary, 8, 0.4);
    [self.contentView addSubview:_card];
    ZXAddSweepAnimation(_card, JPPrimary);
    
    _num = [UILabel new];
    _num.translatesAutoresizingMaskIntoConstraints = NO;
    _num.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
    _num.textColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    [_card addSubview:_num];
    
    _name = [UILabel new];
    _name.translatesAutoresizingMaskIntoConstraints = NO;
    _name.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    _name.textColor = UIColor.whiteColor;
    [_card addSubview:_name];
    
    _desc = [UILabel new];
    _desc.translatesAutoresizingMaskIntoConstraints = NO;
    _desc.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _desc.textColor = JPGray;
    _desc.numberOfLines = 1;
    [_card addSubview:_desc];
    
    _badgeView = [UIView new];
    _badgeView.translatesAutoresizingMaskIntoConstraints = NO;
    _badgeView.layer.cornerRadius = 6;
    _badgeView.layer.borderWidth = 0.6;
    _badgeView.backgroundColor = [UIColor colorWithWhite:1 alpha:0.04];
    _badgeView.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.1].CGColor;
    [_card addSubview:_badgeView];
    
    _statusLbl = [UILabel new];
    _statusLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _statusLbl.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightBold];
    _statusLbl.textColor = JPGray;
    [_badgeView addSubview:_statusLbl];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner.color = JPAccent;
    _spinner.hidesWhenStopped = YES;
    [_card addSubview:_spinner];
    
    _sw = [UISwitch new];
    _sw.translatesAutoresizingMaskIntoConstraints = NO;
    _sw.onTintColor = JPPrimary;
    _sw.transform = CGAffineTransformMakeScale(0.8, 0.8);
    [_sw addTarget:self action:@selector(swToggled:) forControlEvents:UIControlEventValueChanged];
    [_card addSubview:_sw];
    
    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5],
        [_card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5],
        [_card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],
        [_card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
        
        [_num.topAnchor constraintEqualToAnchor:_card.topAnchor constant:10],
        [_num.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:14],
        
        [_name.leadingAnchor constraintEqualToAnchor:_num.trailingAnchor constant:8],
        [_name.topAnchor constraintEqualToAnchor:_card.topAnchor constant:9],
        [_name.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-10],
        
        [_desc.leadingAnchor constraintEqualToAnchor:_num.leadingAnchor],
        [_desc.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:3],
        [_desc.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-10],
        
        [_badgeView.leadingAnchor constraintEqualToAnchor:_num.leadingAnchor],
        [_badgeView.topAnchor constraintEqualToAnchor:_desc.bottomAnchor constant:6],
        [_badgeView.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-10],
        
        [_statusLbl.leadingAnchor constraintEqualToAnchor:_badgeView.leadingAnchor constant:6],
        [_statusLbl.trailingAnchor constraintEqualToAnchor:_badgeView.trailingAnchor constant:-6],
        [_statusLbl.topAnchor constraintEqualToAnchor:_badgeView.topAnchor constant:2],
        [_statusLbl.bottomAnchor constraintEqualToAnchor:_badgeView.bottomAnchor constant:-2],
        
        [_spinner.centerYAnchor constraintEqualToAnchor:_sw.centerYAnchor],
        [_spinner.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-8],
        
        [_sw.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
        [_sw.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-12],
    ]];
    
    return self;
}

- (void)configure:(ZXSlot*)s idx:(NSInteger)idx {
    _num.text = [NSString stringWithFormat:@"#%02ld", (long)(idx + 1)];
    _name.text = s.name;
    _desc.text = s.desc.length ? s.desc : @"Ready for high-speed injection";
    self.sw.on = NO;
    [self setStatus:@"READY" color:JPGray];
    [self setLoading:NO];
    
    if (s.isBypass) {
        _card.layer.borderColor = [UIColor colorWithRed:1.0 green:0.2 blue:0.4 alpha:0.8].CGColor;
        _card.layer.borderWidth = 1.0;
        _card.backgroundColor = [UIColor colorWithRed:0.14 green:0.02 blue:0.06 alpha:0.85];
        _name.textColor = [UIColor colorWithRed:1.0 green:0.4 blue:0.6 alpha:1.0];
        _sw.onTintColor = [UIColor colorWithRed:1.0 green:0.2 blue:0.45 alpha:1.0];
    } else {
        _card.layer.borderColor = JPBorder.CGColor;
        _card.layer.borderWidth = 0.8;
        _card.backgroundColor = JPCardBg;
        _name.textColor = UIColor.whiteColor;
        _sw.onTintColor = JPPrimary;
    }
}

- (void)setStatus:(NSString*)st color:(UIColor*)c {
    self.statusLbl.text = [st uppercaseString];
    self.statusLbl.textColor = c ?: JPGray;
    self.badgeView.layer.borderColor = [c colorWithAlphaComponent:0.4].CGColor ?: [UIColor colorWithWhite:1 alpha:0.1].CGColor;
    self.badgeView.backgroundColor = [c colorWithAlphaComponent:0.08] ?: [UIColor colorWithWhite:1 alpha:0.04];
}

- (void)setLoading:(BOOL)loading {
    if (loading) {
        [self.spinner startAnimating];
        self.sw.hidden = YES;
    } else {
        [self.spinner stopAnimating];
        self.sw.hidden = NO;
    }
}

- (void)swToggled:(UISwitch*)s {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    if (self.onToggle) self.onToggle(s.isOn);
}
@end

// ── PHOTO PREVIEW CELL (FOR MOD SKIN TAB) ──────────────────────────
@interface ZXPhotoCell : UITableViewCell
- (void)configure:(ZXSlot*)s idx:(NSInteger)idx;
- (void)setStatus:(NSString*)st color:(UIColor*)c;
- (void)setLoading:(BOOL)loading;
@property (nonatomic, copy) void(^onToggle)(BOOL);
@property (nonatomic, strong) UISwitch *sw;
@property (nonatomic, strong) UILabel *statusLbl;
@property (nonatomic, strong) UIView *badgeView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation ZXPhotoCell {
    UILabel *_num, *_name, *_desc;
    UIImageView *_photo;
    UIView *_card;
    UIActivityIndicatorView *_imgLoading;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString*)r {
    self = [super initWithStyle:s reuseIdentifier:r];
    if (!self) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    
    _card = ZXGlassView(16);
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    ZXNeonGlow(_card, JPPrimary, 8, 0.4);
    [self.contentView addSubview:_card];
    ZXAddSweepAnimation(_card, JPPrimary);
    
    _num = [UILabel new];
    _num.translatesAutoresizingMaskIntoConstraints = NO;
    _num.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
    _num.textColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    [_card addSubview:_num];
    
    _name = [UILabel new];
    _name.translatesAutoresizingMaskIntoConstraints = NO;
    _name.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    _name.textColor = UIColor.whiteColor;
    [_card addSubview:_name];
    
    _desc = [UILabel new];
    _desc.translatesAutoresizingMaskIntoConstraints = NO;
    _desc.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _desc.textColor = JPGray;
    [_card addSubview:_desc];
    
    _badgeView = [UIView new];
    _badgeView.translatesAutoresizingMaskIntoConstraints = NO;
    _badgeView.layer.cornerRadius = 6;
    _badgeView.layer.borderWidth = 0.6;
    _badgeView.backgroundColor = [UIColor colorWithWhite:1 alpha:0.04];
    _badgeView.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.1].CGColor;
    [_card addSubview:_badgeView];
    
    _statusLbl = [UILabel new];
    _statusLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _statusLbl.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightBold];
    _statusLbl.textColor = JPGray;
    [_badgeView addSubview:_statusLbl];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner.color = JPAccent;
    _spinner.hidesWhenStopped = YES;
    [_card addSubview:_spinner];
    
    _sw = [UISwitch new];
    _sw.translatesAutoresizingMaskIntoConstraints = NO;
    _sw.onTintColor = JPPrimary;
    _sw.transform = CGAffineTransformMakeScale(0.8, 0.8);
    [_sw addTarget:self action:@selector(swToggled:) forControlEvents:UIControlEventValueChanged];
    [_card addSubview:_sw];
    
    _photo = [UIImageView new];
    _photo.translatesAutoresizingMaskIntoConstraints = NO;
    _photo.contentMode = UIViewContentModeScaleAspectFit;
    _photo.clipsToBounds = YES;
    _photo.layer.cornerRadius = 10;
    _photo.backgroundColor = [UIColor colorWithRed:0.04 green:0.02 blue:0.05 alpha:0.9];
    _photo.layer.borderWidth = 0.5;
    _photo.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.08].CGColor;
    [_card addSubview:_photo];
    
    _imgLoading = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _imgLoading.translatesAutoresizingMaskIntoConstraints = NO;
    _imgLoading.color = JPPrimary;
    _imgLoading.hidesWhenStopped = YES;
    [_photo addSubview:_imgLoading];
    
    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5],
        [_card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5],
        [_card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],
        [_card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
        
        [_num.topAnchor constraintEqualToAnchor:_card.topAnchor constant:10],
        [_num.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:14],
        
        [_name.leadingAnchor constraintEqualToAnchor:_num.trailingAnchor constant:8],
        [_name.topAnchor constraintEqualToAnchor:_card.topAnchor constant:9],
        [_name.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-10],
        
        [_desc.leadingAnchor constraintEqualToAnchor:_num.leadingAnchor],
        [_desc.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:3],
        [_desc.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-10],
        
        [_badgeView.leadingAnchor constraintEqualToAnchor:_num.leadingAnchor],
        [_badgeView.topAnchor constraintEqualToAnchor:_desc.bottomAnchor constant:6],
        
        [_statusLbl.leadingAnchor constraintEqualToAnchor:_badgeView.leadingAnchor constant:6],
        [_statusLbl.trailingAnchor constraintEqualToAnchor:_badgeView.trailingAnchor constant:-6],
        [_statusLbl.topAnchor constraintEqualToAnchor:_badgeView.topAnchor constant:2],
        [_statusLbl.bottomAnchor constraintEqualToAnchor:_badgeView.bottomAnchor constant:-2],
        
        [_spinner.centerYAnchor constraintEqualToAnchor:_sw.centerYAnchor],
        [_spinner.trailingAnchor constraintEqualToAnchor:_sw.leadingAnchor constant:-8],
        
        [_sw.topAnchor constraintEqualToAnchor:_card.topAnchor constant:10],
        [_sw.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-12],
        
        [_photo.topAnchor constraintEqualToAnchor:_badgeView.bottomAnchor constant:8],
        [_photo.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:12],
        [_photo.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-12],
        [_photo.heightAnchor constraintEqualToConstant:175],
        [_photo.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-12],
        
        [_imgLoading.centerXAnchor constraintEqualToAnchor:_photo.centerXAnchor],
        [_imgLoading.centerYAnchor constraintEqualToAnchor:_photo.centerYAnchor],
    ]];
    
    return self;
}

- (void)configure:(ZXSlot*)s idx:(NSInteger)idx {
    _num.text = [NSString stringWithFormat:@"#%02ld", (long)(idx + 1)];
    _name.text = s.name;
    _desc.text = s.desc.length ? s.desc : @"Visual skin modification";
    self.sw.on = NO;
    [self setStatus:@"READY" color:JPGray];
    [self setLoading:NO];
    _photo.image = nil;
    
    if (s.imageUrl.length) {
        [_imgLoading startAnimating];
        [[[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:s.imageUrl]
          completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self->_imgLoading stopAnimating];
                if (d && d.length > 100) {
                    UIImage *raw = [UIImage imageWithData:d];
                    UIImage *img = ZXFixOrientation(raw);
                    if (img) self->_photo.image = img;
                }
            });
        }] resume];
    }
}

- (void)setStatus:(NSString*)st color:(UIColor*)c {
    self.statusLbl.text = [st uppercaseString];
    self.statusLbl.textColor = c ?: JPGray;
    self.badgeView.layer.borderColor = [c colorWithAlphaComponent:0.4].CGColor ?: [UIColor colorWithWhite:1 alpha:0.1].CGColor;
    self.badgeView.backgroundColor = [c colorWithAlphaComponent:0.08] ?: [UIColor colorWithWhite:1 alpha:0.04];
}

- (void)setLoading:(BOOL)loading {
    if (loading) {
        [self.spinner startAnimating];
        self.sw.hidden = YES;
    } else {
        [self.spinner stopAnimating];
        self.sw.hidden = NO;
    }
}

- (void)swToggled:(UISwitch*)s {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    if (self.onToggle) self.onToggle(s.isOn);
}
@end

// ============================================================================
// AUTHENTICATION & LICENSE GATEWAY (ZXAuthVC)
// ============================================================================
@interface ZXAuthVC : UIViewController <UITextFieldDelegate>
@property (nonatomic, copy) void(^onAuth)(void);
@property (nonatomic, weak) ZEXInjectorVC *parentController;
@end

@implementation ZXAuthVC {
    UITextField *_keyField;
    UILabel *_msgLbl;
    UIButton *_authBtn, *_pasteBtn, *_copyHwidBtn, *_tgBtn;
    UIActivityIndicatorView *_spinner;
    UIView *_card;
    NSString *_hwidString;
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JPBg;
    
    // Background gradient
    CAGradientLayer *g = [CAGradientLayer layer];
    g.frame = self.view.bounds;
    g.colors = @[(id)[UIColor colorWithRed:0.20 green:0.02 blue:0.06 alpha:1].CGColor, (id)JPBg.CGColor];
    g.locations = @[@0, @0.65];
    [self.view.layer insertSublayer:g atIndex:0];
    
    // Particle Emitter
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 4), NO, 0);
    CGContextSetFillColorWithColor(UIGraphicsGetCurrentContext(), [UIColor colorWithRed:1.0 green:0.15 blue:0.3 alpha:0.9].CGColor);
    CGContextFillEllipseInRect(UIGraphicsGetCurrentContext(), CGRectMake(0, 0, 4, 4));
    UIImage *dot = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    
    CAEmitterLayer *el = [CAEmitterLayer layer];
    el.emitterPosition = CGPointMake(UIScreen.mainScreen.bounds.size.width / 2, -10);
    el.emitterSize = CGSizeMake(UIScreen.mainScreen.bounds.size.width, 0);
    el.emitterShape = kCAEmitterLayerLine;
    CAEmitterCell *ec = [CAEmitterCell emitterCell];
    ec.contents = (id)dot.CGImage;
    ec.birthRate = 8;
    ec.lifetime = 8;
    ec.velocity = 35;
    ec.velocityRange = 15;
    ec.emissionRange = M_PI / 8;
    ec.scale = 1.2;
    ec.scaleRange = 0.5;
    ec.alphaRange = 0.4;
    ec.alphaSpeed = -0.05;
    el.emitterCells = @[ec];
    [self.view.layer addSublayer:el];
    
    // Cyber orbital rings behind logo
    CGPoint centerPt = CGPointMake(UIScreen.mainScreen.bounds.size.width / 2, UIScreen.mainScreen.bounds.size.height / 2 - 140);
    ZXAddCyberRings(self.view, centerPt, 115);
    
    // Brand Title
    UILabel *logo = [UILabel new];
    logo.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@ %@", kAppNameP1, kAppNameP2]];
    [as addAttribute:NSForegroundColorAttributeName value:JPPrimary range:NSMakeRange(0, kAppNameP1.length)];
    [as addAttribute:NSForegroundColorAttributeName value:UIColor.whiteColor range:NSMakeRange(kAppNameP1.length, as.length - kAppNameP1.length)];
    [as addAttribute:NSFontAttributeName value:[UIFont systemFontOfSize:32 weight:UIFontWeightHeavy] range:NSMakeRange(0, as.length)];
    [as addAttribute:NSKernAttributeName value:@2.5 range:NSMakeRange(0, as.length)];
    logo.attributedText = as;
    logo.textAlignment = NSTextAlignmentCenter;
    ZXNeonGlow(logo, JPPrimary, 20, 0.95);
    [self.view addSubview:logo];
    
    // Security Badge
    UIView *badge = [UIView new];
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.backgroundColor = [UIColor colorWithRed:0.25 green:0.02 blue:0.07 alpha:0.85];
    badge.layer.cornerRadius = 10;
    badge.layer.borderColor = [UIColor colorWithRed:1.0 green:0.2 blue:0.35 alpha:0.6].CGColor;
    badge.layer.borderWidth = 0.8;
    [self.view addSubview:badge];
    
    UILabel *badgeLbl = [UILabel new];
    badgeLbl.translatesAutoresizingMaskIntoConstraints = NO;
    badgeLbl.text = @"🔒 SECURE ACCESS GATEWAY • ENCRYPTED";
    badgeLbl.font = [UIFont monospacedSystemFontOfSize:9 weight:UIFontWeightBold];
    badgeLbl.textColor = [UIColor colorWithRed:1.0 green:0.4 blue:0.55 alpha:1.0];
    [badge addSubview:badgeLbl];
    
    // License Card
    _card = ZXGlassView(20);
    _card.translatesAutoresizingMaskIntoConstraints = NO;
    _card.layer.borderColor = [UIColor colorWithRed:1.0 green:0.15 blue:0.35 alpha:0.75].CGColor;
    _card.layer.borderWidth = 1.2;
    ZXNeonGlow(_card, JPPrimary, 18, 0.7);
    _card.backgroundColor = [UIColor colorWithRed:0.10 green:0.02 blue:0.05 alpha:0.92];
    [self.view addSubview:_card];
    ZXAddSweepAnimation(_card, JPPrimary);
    
    UILabel *lbl = [UILabel new];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = @"ENTER LICENSE KEY";
    lbl.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
    lbl.textColor = [UIColor colorWithRed:1.0 green:0.35 blue:0.5 alpha:1.0];
    [_card addSubview:lbl];
    
    // Input Box Container
    UIView *inBox = [UIView new];
    inBox.translatesAutoresizingMaskIntoConstraints = NO;
    inBox.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    inBox.layer.cornerRadius = 12;
    inBox.layer.borderWidth = 0.8;
    inBox.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;
    [_card addSubview:inBox];
    
    _keyField = [UITextField new];
    _keyField.translatesAutoresizingMaskIntoConstraints = NO;
    _keyField.textColor = UIColor.whiteColor;
    _keyField.textAlignment = NSTextAlignmentLeft;
    _keyField.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightBold];
    _keyField.autocorrectionType = UITextAutocorrectionTypeNo;
    _keyField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    _keyField.keyboardAppearance = UIKeyboardAppearanceDark;
    _keyField.returnKeyType = UIReturnKeyDone;
    _keyField.delegate = self;
    _keyField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"XXXX-XXXX-XXXX-XXXX"
        attributes:@{NSForegroundColorAttributeName:[UIColor colorWithWhite:0.35 alpha:1],
                     NSFontAttributeName:[UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightMedium]}];
    [inBox addSubview:_keyField];
    
    _pasteBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _pasteBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [_pasteBtn setTitle:@"PASTE" forState:UIControlStateNormal];
    [_pasteBtn setTitleColor:[UIColor colorWithRed:1.0 green:0.35 blue:0.5 alpha:1.0] forState:UIControlStateNormal];
    _pasteBtn.titleLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
    _pasteBtn.backgroundColor = [UIColor colorWithRed:1.0 green:0.1 blue:0.3 alpha:0.15];
    _pasteBtn.layer.cornerRadius = 8;
    [_pasteBtn addTarget:self action:@selector(pasteKey) forControlEvents:UIControlEventTouchUpInside];
    [inBox addSubview:_pasteBtn];
    
    // HWID Container & Copy Button
    _hwidString = [[UIDevice currentDevice].identifierForVendor.UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""];
    NSString *shortHwid = _hwidString.length > 12 ? [NSString stringWithFormat:@"HWID: %@...", [_hwidString substringToIndex:12]] : @"HWID: READY";
    
    _copyHwidBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _copyHwidBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [_copyHwidBtn setTitle:[NSString stringWithFormat:@"📋 %@", shortHwid] forState:UIControlStateNormal];
    [_copyHwidBtn setTitleColor:[UIColor colorWithWhite:0.8 alpha:0.8] forState:UIControlStateNormal];
    _copyHwidBtn.titleLabel.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightMedium];
    _copyHwidBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    _copyHwidBtn.layer.cornerRadius = 8;
    _copyHwidBtn.layer.borderWidth = 0.5;
    _copyHwidBtn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.1].CGColor;
    [_copyHwidBtn addTarget:self action:@selector(copyHwid) forControlEvents:UIControlEventTouchUpInside];
    [_card addSubview:_copyHwidBtn];
    
    // Activate Action Button
    _authBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _authBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [_authBtn setTitle:@"⚡ INITIATE ACCESS" forState:UIControlStateNormal];
    [_authBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _authBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightHeavy];
    _authBtn.backgroundColor = JPPrimary;
    _authBtn.layer.cornerRadius = 15;
    ZXNeonGlow(_authBtn, JPPrimary, 15, 0.85);
    [_authBtn addTarget:self action:@selector(activate) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_authBtn];
    
    // Telegram Support Button
    _tgBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _tgBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [_tgBtn setTitle:@"💬 GET LICENSE KEY / TELEGRAM SUPPORT" forState:UIControlStateNormal];
    [_tgBtn setTitleColor:[UIColor colorWithRed:0.0 green:0.85 blue:1.0 alpha:0.9] forState:UIControlStateNormal];
    _tgBtn.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    [_tgBtn addTarget:self action:@selector(openTelegram) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_tgBtn];
    
    // Status Message Label
    _msgLbl = [UILabel new];
    _msgLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _msgLbl.textAlignment = NSTextAlignmentCenter;
    _msgLbl.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightMedium];
    _msgLbl.numberOfLines = 2;
    [self.view addSubview:_msgLbl];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner.color = JPPrimary;
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    // Footer Label
    UILabel *foot = [UILabel new];
    foot.translatesAutoresizingMaskIntoConstraints = NO;
    foot.text = [NSString stringWithFormat:@"%@ %@ • SECURE ENCLAVE ACTIVE", kAppNameP1, kAppNameP2];
    foot.font = [UIFont monospacedSystemFontOfSize:8 weight:UIFontWeightMedium];
    foot.textColor = [UIColor colorWithWhite:1 alpha:0.25];
    foot.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:foot];
    
    // Layout Constraints
    [NSLayoutConstraint activateConstraints:@[
        [logo.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [logo.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-140],
        
        [badge.topAnchor constraintEqualToAnchor:logo.bottomAnchor constant:12],
        [badge.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [badgeLbl.topAnchor constraintEqualToAnchor:badge.topAnchor constant:5],
        [badgeLbl.bottomAnchor constraintEqualToAnchor:badge.bottomAnchor constant:-5],
        [badgeLbl.leadingAnchor constraintEqualToAnchor:badge.leadingAnchor constant:12],
        [badgeLbl.trailingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:-12],
        
        [_card.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [_card.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [_card.topAnchor constraintEqualToAnchor:badge.bottomAnchor constant:24],
        
        [lbl.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:16],
        [lbl.topAnchor constraintEqualToAnchor:_card.topAnchor constant:16],
        
        [inBox.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:14],
        [inBox.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-14],
        [inBox.topAnchor constraintEqualToAnchor:lbl.bottomAnchor constant:10],
        [inBox.heightAnchor constraintEqualToConstant:48],
        
        [_keyField.leadingAnchor constraintEqualToAnchor:inBox.leadingAnchor constant:12],
        [_keyField.trailingAnchor constraintEqualToAnchor:_pasteBtn.leadingAnchor constant:-8],
        [_keyField.topAnchor constraintEqualToAnchor:inBox.topAnchor],
        [_keyField.bottomAnchor constraintEqualToAnchor:inBox.bottomAnchor],
        
        [_pasteBtn.trailingAnchor constraintEqualToAnchor:inBox.trailingAnchor constant:-8],
        [_pasteBtn.centerYAnchor constraintEqualToAnchor:inBox.centerYAnchor],
        [_pasteBtn.widthAnchor constraintEqualToConstant:55],
        [_pasteBtn.heightAnchor constraintEqualToConstant:32],
        
        [_copyHwidBtn.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:14],
        [_copyHwidBtn.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-14],
        [_copyHwidBtn.topAnchor constraintEqualToAnchor:inBox.bottomAnchor constant:10],
        [_copyHwidBtn.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-16],
        [_copyHwidBtn.heightAnchor constraintEqualToConstant:34],
        
        [_authBtn.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor],
        [_authBtn.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor],
        [_authBtn.topAnchor constraintEqualToAnchor:_card.bottomAnchor constant:18],
        [_authBtn.heightAnchor constraintEqualToConstant:52],
        
        [_tgBtn.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_tgBtn.topAnchor constraintEqualToAnchor:_authBtn.bottomAnchor constant:12],
        
        [_msgLbl.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_msgLbl.topAnchor constraintEqualToAnchor:_tgBtn.bottomAnchor constant:8],
        [_msgLbl.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor],
        [_msgLbl.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor],
        
        [_spinner.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_spinner.topAnchor constraintEqualToAnchor:_msgLbl.bottomAnchor constant:6],
        
        [foot.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [foot.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
    ]];
    
    // Tap outside to dismiss keyboard
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self.view action:@selector(endEditing:)];
    [self.view addGestureRecognizer:tap];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [self activate];
    return YES;
}

- (void)pasteKey {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    NSString *pb = [UIPasteboard generalPasteboard].string;
    if (pb.length) {
        _keyField.text = [pb stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].uppercaseString;
    }
}

- (void)copyHwid {
    ZXHapticImpact(UIImpactFeedbackStyleMedium);
    [UIPasteboard generalPasteboard].string = _hwidString;
    [_copyHwidBtn setTitle:@"✅ HWID COPIED TO CLIPBOARD" forState:UIControlStateNormal];
    _copyHwidBtn.backgroundColor = [JPSuccess colorWithAlphaComponent:0.2];
    [_copyHwidBtn setTitleColor:JPSuccess forState:UIControlStateNormal];
    
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2000 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        NSString *shortHwid = self->_hwidString.length > 12 ? [NSString stringWithFormat:@"HWID: %@...", [self->_hwidString substringToIndex:12]] : @"HWID: READY";
        [self->_copyHwidBtn setTitle:[NSString stringWithFormat:@"📋 %@", shortHwid] forState:UIControlStateNormal];
        self->_copyHwidBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
        [self->_copyHwidBtn setTitleColor:[UIColor colorWithWhite:0.8 alpha:0.8] forState:UIControlStateNormal];
    });
}

- (void)openTelegram {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:kDefaultTG] options:@{} completionHandler:nil];
}

- (void)shakeCard {
    CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    anim.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
    anim.duration = 0.45;
    anim.values = @[@(-12), @(12), @(-8), @(8), @(-4), @(4), @(0)];
    [_card.layer addAnimation:anim forKey:@"shake"];
}

- (void)activate {
    [self.view endEditing:YES];
    NSString *key = [_keyField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].uppercaseString;
    if (!key.length) {
        ZXHapticNotification(UINotificationFeedbackTypeWarning);
        _msgLbl.text = @"> Error: Please enter a license key";
        _msgLbl.textColor = JPAccent;
        [self shakeCard];
        return;
    }
    
    // Master Root Bypass Keys (basic obfuscation)
    NSString *master1 = [NSString stringWithFormat:@"MAS%@ER-9999-RO%@", @"T", @"OT"]; // MASTER-9999-ROOT
    NSString *master2 = [NSString stringWithFormat:@"JUSTPLAYFF-MAS%@ER-9999-RO%@T", @"T", @"")]; // JUSTPLAYFF-MASTER-9999-ROOT
    NSString *master3 = [NSString stringWithFormat:@"ZEX-MAS%@ER-9999-RO%@", @"T", @"OT"]; // ZEX-MASTER-9999-ROOT
    
    if ([key isEqualToString:master1] || [key isEqualToString:master2] || [key isEqualToString:master3]) {
        ZXHapticNotification(UINotificationFeedbackTypeSuccess);
        [[NSUserDefaults standardUserDefaults] setObject:key forKey:kSavedKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
        _msgLbl.text = @"> Access Granted: Master Root";
        _msgLbl.textColor = JPSuccess;
        ZXPlay(@"Welcome_Baby");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (self.onAuth) self.onAuth();
        });
        return;
    }
    
    NSString *devID = _hwidString;
    [_spinner startAnimating];
    _authBtn.enabled = NO;
    _msgLbl.text = @"> Connecting to secure node...";
    _msgLbl.textColor = JPGray;
    
    NSString *url = [NSString stringWithFormat:@"%@/verify?key=%@&device=%@", kServerBase,
        [key stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet], devID];
    
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    req.timeoutInterval = 10.0;
    
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self->_spinner stopAnimating];
            self->_authBtn.enabled = YES;
            if (!d || e) {
                ZXHapticNotification(UINotificationFeedbackTypeError);
                self->_msgLbl.text = @"> Server connection failed";
                self->_msgLbl.textColor = UIColor.systemRedColor;
                [self shakeCard];
                return;
            }
            NSDictionary *j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
            if ([j[@"valid"] boolValue]) {
                ZXHapticNotification(UINotificationFeedbackTypeSuccess);
                [[NSUserDefaults standardUserDefaults] setObject:key forKey:kSavedKey];
                [[NSUserDefaults standardUserDefaults] synchronize];
                
                // Show expiration time
                NSInteger expires_in = [j[@"expires_in"] integerValue];
                NSString *timeText = @"Permanent";
                if (expires_in > 0) {
                    NSInteger days = expires_in / 86400;
                    NSInteger hours = (expires_in % 86400) / 3600;
                    if (days > 0) {
                        timeText = [NSString stringWithFormat:@"%ld days %ld hours", (long)days, (long)hours];
                    } else {
                        timeText = [NSString stringWithFormat:@"%ld hours", (long)hours];
                    }
                }
                
                self->_msgLbl.text = [NSString stringWithFormat:@"> Access Granted! Valid: %@", timeText];
                self->_msgLbl.textColor = JPSuccess;
                ZXPlay(@"Welcome_Baby");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                    if (self.onAuth) self.onAuth();
                });
            } else {
                ZXHapticNotification(UINotificationFeedbackTypeError);
                self->_msgLbl.text = [NSString stringWithFormat:@"> Access Denied: %@", j[@"reason"] ?: @"Invalid key"];
                self->_msgLbl.textColor = UIColor.systemRedColor;
                [self shakeCard];
            }
        });
    }] resume];
}
@end

// ============================================================================
// MAIN DASHBOARD & INJECTION CONTROLLER (ZXMainVC)
// ============================================================================
@interface ZXMainVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
@end

@implementation ZXMainVC {
    ZXConfig *_cfg;
    NSInteger _tab;
    UILabel *_connLbl, *_verLbl, *_headerConn, *_activeCountLbl;
    UIView *_connDot;
    UITableView *_tv;
    NSArray<UIButton*> *_tabBtns;
    UIView *_tabIndicator;
    UIButton *_soundBtn;
    NSInteger _activeInjectCount;
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (NSArray<ZXSlot*>*)currentSlots {
    if (!_cfg) return @[];
    return _tab == 0 ? _cfg.opt1 : _tab == 1 ? _cfg.opt2 : _tab == 2 ? _cfg.opt3 : _cfg.opt4 ?: @[];
}

- (NSString*)mcmBase {
    NSString *r = ZEXFileService.shared.virtualRoot;
    if (!r.length) r = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [r stringByAppendingPathComponent:@"[MHA-C2] App Data"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _tab = 0;
    _activeInjectCount = 0;
    self.view.backgroundColor = JPBg;
    [self buildBackground];
    [self buildUI];
    [self loadConfig];
}

- (void)buildBackground {
    CAGradientLayer *g = [CAGradientLayer layer];
    g.frame = self.view.bounds;
    g.colors = @[(id)[UIColor colorWithRed:0.12 green:0.01 blue:0.04 alpha:1].CGColor, (id)JPBg.CGColor];
    g.locations = @[@0, @0.35];
    [self.view.layer insertSublayer:g atIndex:0];
    
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(3, 3), NO, 0);
    CGContextSetFillColorWithColor(UIGraphicsGetCurrentContext(), JPPrimary.CGColor);
    CGContextFillEllipseInRect(UIGraphicsGetCurrentContext(), CGRectMake(0, 0, 3, 3));
    UIImage *dot = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    
    NSArray *xs = @[@(0.2), @(0.5), @(0.8)];
    UIView *ph = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    ph.userInteractionEnabled = NO;
    ph.backgroundColor = UIColor.clearColor;
    [self.view addSubview:ph];
    
    for (NSNumber *xf in xs) {
        CAEmitterLayer *el = [CAEmitterLayer layer];
        el.emitterPosition = CGPointMake(UIScreen.mainScreen.bounds.size.width * xf.floatValue, -10);
        el.emitterSize = CGSizeMake(UIScreen.mainScreen.bounds.size.width * 0.4, 0);
        el.emitterShape = kCAEmitterLayerLine;
        CAEmitterCell *ec = [CAEmitterCell emitterCell];
        ec.contents = (id)dot.CGImage;
        ec.birthRate = 5;
        ec.lifetime = 12;
        ec.velocity = 22;
        ec.velocityRange = 10;
        ec.emissionRange = M_PI / 8;
        ec.scale = 1.3;
        ec.scaleRange = 0.6;
        ec.alphaRange = 0.25;
        ec.alphaSpeed = -0.02;
        el.emitterCells = @[ec];
        [ph.layer addSublayer:el];
    }
}

- (void)loadConfig {
    _connLbl.text = @"CONNECTING...";
    _connLbl.textColor = JPGray;
    _headerConn.text = @"Connecting";
    _headerConn.textColor = JPGray;
    _connDot.backgroundColor = JPAccent;
    
    [ZXConfig fetch:^(ZXConfig *c, NSError *e) {
        if (!c) {
            self->_connLbl.text = @"OFFLINE";
            self->_connLbl.textColor = UIColor.systemRedColor;
            self->_headerConn.text = @"Offline";
            self->_headerConn.textColor = UIColor.systemRedColor;
            self->_connDot.backgroundColor = UIColor.systemRedColor;
            return;
        }
        self->_cfg = c;
        self->_connLbl.text = @"ONLINE";
        self->_connLbl.textColor = JPSuccess;
        self->_headerConn.text = @"Connected";
        self->_headerConn.textColor = JPSuccess;
        self->_connDot.backgroundColor = JPSuccess;
        self->_verLbl.text = [NSString stringWithFormat:@"v%@", c.version];
        
        NSArray *tn = @[c.opt1Name ?: @"AIM LOCK", c.opt2Name ?: @"LOCATION", c.opt3Name ?: @"MOD SKIN", c.opt4Name ?: @"EXTRA"];
        for (NSInteger i = 0; i < 4 && i < (NSInteger)self->_tabBtns.count; i++) {
            UIButton *b = (UIButton*)self->_tabBtns[i];
            NSMutableAttributedString *ta = [[NSMutableAttributedString alloc] initWithString:tn[i]];
            [ta addAttribute:NSKernAttributeName value:@1.2 range:NSMakeRange(0, ((NSString*)tn[i]).length)];
            [b setAttributedTitle:ta forState:UIControlStateNormal];
        }
        [self->_tv reloadData];
    }];
}

// ── INJECTION ENGINE ───────────────────────────────────────────────
- (void)doInject:(ZXSlot*)slot dir:(NSString*)dir optNum:(NSInteger)opt ip:(NSIndexPath*)ip {
    ZXSlotCell *cell = (ZXSlotCell*)[_tv cellForRowAtIndexPath:ip];
    [cell setLoading:YES];
    [cell setStatus:@"DOWNLOADING..." color:JPAccent];
    
    NSString *autoUrl = [NSString stringWithFormat:@"%@/slot-file/%ld/%ld", kServerBase, (long)opt, (long)slot.slotId];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:autoUrl]];
    [req setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
    req.timeoutInterval = 25.0;
    
    NSString *cDir = dir;
    NSIndexPath *cIP = ip;
    NSString *sName = slot.name;
    __weak ZXMainVC *ws = self;
    
    void (^handleResult)(NSURL*, NSURLResponse*, NSError*) = ^(NSURL *tmp, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *hr = (NSHTTPURLResponse*)resp;
        if (!tmp || err || hr.statusCode != 200) {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong ZXMainVC *sv = ws; if (!sv) return;
                ZXSlotCell *c2 = (ZXSlotCell*)[sv->_tv cellForRowAtIndexPath:cIP];
                [c2 setLoading:NO];
                c2.sw.on = NO;
                ZXHapticNotification(UINotificationFeedbackTypeError);
                if (hr && hr.statusCode != 200) {
                    [c2 setStatus:[NSString stringWithFormat:@"HTTP %ld", (long)hr.statusCode] color:UIColor.systemRedColor];
                } else {
                    [c2 setStatus:@"DOWNLOAD FAILED" color:UIColor.systemRedColor];
                }
            });
            return;
        }
        
        NSString *fn = hr.allHeaderFields[@"X-File-Name"] ?: hr.allHeaderFields[@"x-file-name"] ?: slot.fileName ?: @"file";
        NSFileManager *fm = NSFileManager.defaultManager;
        [fm createDirectoryAtPath:cDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *dest = [cDir stringByAppendingPathComponent:fn];
        
        NSData *data = [NSData dataWithContentsOfURL:tmp];
        NSError *writeErr = nil;
        BOOL ok = NO;
        if (data && data.length > 0) {
            ok = [data writeToFile:dest options:NSDataWritingAtomic error:&writeErr];
        } else {
            if ([fm fileExistsAtPath:dest]) [fm removeItemAtPath:dest error:nil];
            ok = [fm moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:dest] error:&writeErr];
        }
        
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong ZXMainVC *sv = ws; if (!sv) return;
            ZXSlotCell *c2 = (ZXSlotCell*)[sv->_tv cellForRowAtIndexPath:cIP];
            [c2 setLoading:NO];
            if (ok) {
                sv->_activeInjectCount++;
                sv->_activeCountLbl.text = [NSString stringWithFormat:@"⚡ %ld Active Tweaks", (long)sv->_activeInjectCount];
                [c2 setStatus:@"INJECTED" color:JPSuccess];
                ZXHapticNotification(UINotificationFeedbackTypeSuccess);
                [sv showPopup:sName];
            } else {
                c2.sw.on = NO;
                ZXHapticNotification(UINotificationFeedbackTypeError);
                [c2 setStatus:@"WRITE FAILED" color:UIColor.systemRedColor];
            }
        });
    };
    
    [[[NSURLSession sharedSession] downloadTaskWithRequest:req completionHandler:^(NSURL *tmp, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *hr = (NSHTTPURLResponse*)resp;
        if ((!tmp || err || (hr && hr.statusCode != 200)) && slot.fileUrl.length > 0) {
            NSMutableURLRequest *req2 = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:slot.fileUrl]];
            [req2 setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
            req2.timeoutInterval = 25.0;
            [[[NSURLSession sharedSession] downloadTaskWithRequest:req2 completionHandler:handleResult] resume];
            return;
        }
        handleResult(tmp, resp, err);
    }] resume];
}

- (void)doInjectPhoto:(ZXSlot*)slot dir:(NSString*)dir optNum:(NSInteger)opt ip:(NSIndexPath*)ip {
    ZXPhotoCell *cell = (ZXPhotoCell*)[_tv cellForRowAtIndexPath:ip];
    [cell setLoading:YES];
    [cell setStatus:@"DOWNLOADING..." color:JPAccent];
    
    NSString *autoUrl = [NSString stringWithFormat:@"%@/slot-file/%ld/%ld", kServerBase, (long)opt, (long)slot.slotId];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:autoUrl]];
    [req setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
    req.timeoutInterval = 25.0;
    
    NSString *cDir = dir;
    NSIndexPath *cIP = ip;
    NSString *sName = slot.name;
    __weak ZXMainVC *ws = self;
    
    void (^handleResult)(NSURL*, NSURLResponse*, NSError*) = ^(NSURL *tmp, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *hr = (NSHTTPURLResponse*)resp;
        if (!tmp || err || hr.statusCode != 200) {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong ZXMainVC *sv = ws; if (!sv) return;
                ZXPhotoCell *c2 = (ZXPhotoCell*)[sv->_tv cellForRowAtIndexPath:cIP];
                [c2 setLoading:NO];
                c2.sw.on = NO;
                ZXHapticNotification(UINotificationFeedbackTypeError);
                if (hr && hr.statusCode != 200) {
                    [c2 setStatus:[NSString stringWithFormat:@"HTTP %ld", (long)hr.statusCode] color:UIColor.systemRedColor];
                } else {
                    [c2 setStatus:@"DOWNLOAD FAILED" color:UIColor.systemRedColor];
                }
            });
            return;
        }
        
        NSString *fn = hr.allHeaderFields[@"X-File-Name"] ?: hr.allHeaderFields[@"x-file-name"] ?: slot.fileName ?: @"file";
        NSFileManager *fm = NSFileManager.defaultManager;
        [fm createDirectoryAtPath:cDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *dest = [cDir stringByAppendingPathComponent:fn];
        
        NSData *data = [NSData dataWithContentsOfURL:tmp];
        NSError *writeErr = nil;
        BOOL ok = NO;
        if (data && data.length > 0) {
            ok = [data writeToFile:dest options:NSDataWritingAtomic error:&writeErr];
        } else {
            if ([fm fileExistsAtPath:dest]) [fm removeItemAtPath:dest error:nil];
            ok = [fm moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:dest] error:&writeErr];
        }
        
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong ZXMainVC *sv = ws; if (!sv) return;
            ZXPhotoCell *c2 = (ZXPhotoCell*)[sv->_tv cellForRowAtIndexPath:cIP];
            [c2 setLoading:NO];
            if (ok) {
                sv->_activeInjectCount++;
                sv->_activeCountLbl.text = [NSString stringWithFormat:@"⚡ %ld Active Tweaks", (long)sv->_activeInjectCount];
                [c2 setStatus:@"INJECTED" color:JPSuccess];
                ZXHapticNotification(UINotificationFeedbackTypeSuccess);
                [sv showPopup:sName];
            } else {
                c2.sw.on = NO;
                ZXHapticNotification(UINotificationFeedbackTypeError);
                [c2 setStatus:@"WRITE FAILED" color:UIColor.systemRedColor];
            }
        });
    };
    
    [[[NSURLSession sharedSession] downloadTaskWithRequest:req completionHandler:^(NSURL *tmp, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *hr = (NSHTTPURLResponse*)resp;
        if ((!tmp || err || (hr && hr.statusCode != 200)) && slot.fileUrl.length > 0) {
            NSMutableURLRequest *req2 = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:slot.fileUrl]];
            [req2 setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
            req2.timeoutInterval = 25.0;
            [[[NSURLSession sharedSession] downloadTaskWithRequest:req2 completionHandler:handleResult] resume];
            return;
        }
        handleResult(tmp, resp, err);
    }] resume];
}

- (void)showPopup:(NSString*)name {
    UIWindow *win = [UIApplication sharedApplication].keyWindow;
    CGFloat w = 190, h = 54;
    
    UIView *p = ZXGlassView(16);
    p.frame = CGRectMake((win.bounds.size.width - w) / 2, -60, w, h);
    p.backgroundColor = [UIColor colorWithRed:0.08 green:0.02 blue:0.05 alpha:0.96];
    p.layer.borderColor = JPSuccess.CGColor;
    p.layer.borderWidth = 1.0;
    ZXNeonGlow(p, JPSuccess, 12, 0.75);
    
    UILabel *n = [UILabel new];
    n.frame = CGRectMake(10, 8, w - 20, 18);
    n.text = name.uppercaseString;
    n.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
    n.textColor = UIColor.whiteColor;
    n.textAlignment = NSTextAlignmentCenter;
    [p addSubview:n];
    
    UILabel *a = [UILabel new];
    a.frame = CGRectMake(10, 28, w - 20, 16);
    a.text = @"✓ FEATURE ACTIVE";
    a.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightHeavy];
    a.textColor = JPSuccess;
    a.textAlignment = NSTextAlignmentCenter;
    [p addSubview:a];
    
    [win addSubview:p];
    
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.75 initialSpringVelocity:0.6 options:0 animations:^{
        p.frame = CGRectMake((win.bounds.size.width - w) / 2, 54, w, h);
    } completion:^(BOOL f) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.3 animations:^{
                p.frame = CGRectMake((win.bounds.size.width - w) / 2, -60, w, h);
                p.alpha = 0;
            } completion:^(BOOL ff) {
                [p removeFromSuperview];
            }];
        });
    }];
}

// ── TABLE VIEW DELEGATE & DATA SOURCE ──────────────────────────────
- (NSInteger)tableView:(UITableView*)tv numberOfRowsInSection:(NSInteger)s {
    return (NSInteger)self.currentSlots.count;
}

- (UITableViewCell*)tableView:(UITableView*)tv cellForRowAtIndexPath:(NSIndexPath*)ip {
    ZXSlot *slot = self.currentSlots[ip.row];
    if (_tab == 2) {
        ZXPhotoCell *cell = [tv dequeueReusableCellWithIdentifier:@"ZPC"];
        if (!cell) cell = [[ZXPhotoCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ZPC"];
        [cell configure:slot idx:ip.row];
        __weak ZXMainVC *ws = self;
        ZXSlot *s2 = slot;
        NSIndexPath *cIP = ip;
        
        cell.onToggle = ^(BOOL on) {
            if (!on) return;
            ZXPlay(@"activate");
            __strong ZXMainVC *svc = ws; if (!svc) return;
            BOOL hasTH = s2.ffthPath.length > 0, hasMAX = s2.ffmaxPath.length > 0;
            NSString *base = [svc mcmBase];
            NSInteger opt = 3;
            void(^inject)(NSString*) = ^(NSString *p) {
                [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil];
                [svc doInjectPhoto:s2 dir:p optNum:opt ip:cIP];
            };
            
            if (hasTH && hasMAX) {
                UIAlertController *ac = [UIAlertController alertControllerWithTitle:s2.name
                    message:@"Target Application:" preferredStyle:UIAlertControllerStyleActionSheet];
                [ac addAction:[UIAlertAction actionWithTitle:@"Free Fire TH" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    inject([base stringByAppendingPathComponent:s2.ffthPath]);
                }]];
                [ac addAction:[UIAlertAction actionWithTitle:@"Free Fire MAX" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    inject([base stringByAppendingPathComponent:s2.ffmaxPath]);
                }]];
                [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
                    ZXPhotoCell *c2 = (ZXPhotoCell*)[svc->_tv cellForRowAtIndexPath:cIP];
                    c2.sw.on = NO;
                }]];
                [svc presentViewController:ac animated:YES completion:nil];
            } else if (hasTH) {
                inject([base stringByAppendingPathComponent:s2.ffthPath]);
            } else if (hasMAX) {
                inject([base stringByAppendingPathComponent:s2.ffmaxPath]);
            } else {
                ZXPhotoCell *c2 = (ZXPhotoCell*)[svc->_tv cellForRowAtIndexPath:cIP];
                c2.sw.on = NO;
                [c2 setStatus:@"NO PATH CONFIGURED" color:JPAccent];
            }
        };
        return cell;
    }
    
    ZXSlotCell *cell = [tv dequeueReusableCellWithIdentifier:@"ZC"];
    if (!cell) cell = [[ZXSlotCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ZC"];
    [cell configure:slot idx:ip.row];
    __weak ZXMainVC *ws = self;
    ZXSlot *s2 = slot;
    NSIndexPath *cIP = ip;
    
    cell.onToggle = ^(BOOL on) {
        if (!on) return;
        if (s2.isBypass) { ZXPlay(@"remove"); } else { ZXPlay(@"activate"); }
        __strong ZXMainVC *svc = ws; if (!svc) return;
        BOOL hasTH = s2.ffthPath.length > 0, hasMAX = s2.ffmaxPath.length > 0;
        NSString *base = [svc mcmBase];
        NSInteger opt = svc->_tab + 1;
        void(^inject)(NSString*) = ^(NSString *p) {
            [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil];
            [svc doInject:s2 dir:p optNum:opt ip:cIP];
        };
        
        if (hasTH && hasMAX) {
            UIAlertController *ac = [UIAlertController alertControllerWithTitle:s2.name
                message:@"Target Application:" preferredStyle:UIAlertControllerStyleActionSheet];
            [ac addAction:[UIAlertAction actionWithTitle:@"Free Fire TH" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                inject([base stringByAppendingPathComponent:s2.ffthPath]);
            }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"Free Fire MAX" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                inject([base stringByAppendingPathComponent:s2.ffmaxPath]);
            }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
                ZXSlotCell *c2 = (ZXSlotCell*)[svc->_tv cellForRowAtIndexPath:cIP];
                c2.sw.on = NO;
            }]];
            [svc presentViewController:ac animated:YES completion:nil];
        } else if (hasTH) {
            inject([base stringByAppendingPathComponent:s2.ffthPath]);
        } else if (hasMAX) {
            inject([base stringByAppendingPathComponent:s2.ffmaxPath]);
        } else {
            ZXSlotCell *c2 = (ZXSlotCell*)[svc->_tv cellForRowAtIndexPath:cIP];
            c2.sw.on = NO;
            [c2 setStatus:@"NO PATH CONFIGURED" color:JPAccent];
        }
    };
    return cell;
}

- (CGFloat)tableView:(UITableView*)tv heightForRowAtIndexPath:(NSIndexPath*)ip {
    return _tab == 2 ? 260 : 88;
}

// ── TAB SWITCHING ──────────────────────────────────────────────────
- (void)switchTab:(NSInteger)idx {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    _tab = idx;
    [_tv reloadData];
    
    for (NSInteger i = 0; i < (NSInteger)_tabBtns.count; i++) {
        UIButton *b = (UIButton*)_tabBtns[i];
        BOOL sel = (i == idx);
        [b setTitleColor:sel ? UIColor.whiteColor : JPGray forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:11 weight:sel ? UIFontWeightBold : UIFontWeightRegular];
    }
    
    if (idx < (NSInteger)_tabBtns.count) {
        UIButton *targetBtn = _tabBtns[idx];
        [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0.5 options:0 animations:^{
            self->_tabIndicator.frame = CGRectMake(targetBtn.frame.origin.x + 10, targetBtn.frame.size.height - 3, targetBtn.frame.size.width - 20, 3);
        } completion:nil];
    }
}

- (void)tabTap:(UIButton*)b {
    [self switchTab:b.tag];
}

- (void)toggleSound {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    BOOL nowMuted = !ZXIsSoundMuted();
    ZXSetSoundMuted(nowMuted);
    [_soundBtn setImage:[UIImage systemImageNamed:nowMuted ? @"speaker.slash.fill" : @"speaker.wave.2.fill"] forState:UIControlStateNormal];
    _soundBtn.tintColor = nowMuted ? JPGrayDim : JPPrimary;
}

- (void)openTG {
    ZXHapticImpact(UIImpactFeedbackStyleLight);
    NSString *u = _cfg.telegram.length ? _cfg.telegram : kDefaultTG;
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:u] options:@{} completionHandler:nil];
}

- (void)promptLogout {
    ZXHapticImpact(UIImpactFeedbackStyleMedium);
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"License Gateway"
        message:@"Would you like to reset your saved license key and switch accounts?" preferredStyle:UIAlertControllerStyleActionSheet];
    [ac addAction:[UIAlertAction actionWithTitle:@"Log Out / Switch Key" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSavedKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
        UIViewController *parent = self.parentViewController;
        if ([parent isKindOfClass:[ZEXInjectorVC class]]) {
            [(ZEXInjectorVC*)parent showAuth];
        }
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

// ── BUILD UI ──────────────────────────────────────────────────────
- (void)buildUI {
    // Header Logo & Branding
    UILabel *brand = [UILabel new];
    brand.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableAttributedString *bas = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@ %@", kAppNameP1, kAppNameP2]];
    [bas addAttribute:NSForegroundColorAttributeName value:JPPrimary range:NSMakeRange(0, kAppNameP1.length)];
    [bas addAttribute:NSForegroundColorAttributeName value:UIColor.whiteColor range:NSMakeRange(kAppNameP1.length, bas.length - kAppNameP1.length)];
    [bas addAttribute:NSFontAttributeName value:[UIFont systemFontOfSize:22 weight:UIFontWeightHeavy] range:NSMakeRange(0, bas.length)];
    [bas addAttribute:NSKernAttributeName value:@1.5 range:NSMakeRange(0, bas.length)];
    brand.attributedText = bas;
    ZXNeonGlow(brand, JPPrimary, 12, 0.7);
    [self.view addSubview:brand];
    
    // Status Pill
    UIView *pill = ZXGlassView(12);
    pill.translatesAutoresizingMaskIntoConstraints = NO;
    pill.layer.borderColor = [JPSuccess colorWithAlphaComponent:0.4].CGColor;
    [self.view addSubview:pill];
    
    _connDot = [UIView new];
    _connDot.translatesAutoresizingMaskIntoConstraints = NO;
    _connDot.backgroundColor = JPSuccess;
    _connDot.layer.cornerRadius = 3.5;
    [pill addSubview:_connDot];
    
    _headerConn = [UILabel new];
    _headerConn.translatesAutoresizingMaskIntoConstraints = NO;
    _headerConn.text = @"Connecting";
    _headerConn.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
    _headerConn.textColor = JPSuccess;
    [pill addSubview:_headerConn];
    
    // Header Buttons (Mute, TG, Logout)
    _soundBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _soundBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [_soundBtn setImage:[UIImage systemImageNamed:ZXIsSoundMuted() ? @"speaker.slash.fill" : @"speaker.wave.2.fill"] forState:UIControlStateNormal];
    _soundBtn.tintColor = ZXIsSoundMuted() ? JPGrayDim : JPPrimary;
    [_soundBtn addTarget:self action:@selector(toggleSound) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_soundBtn];
    
    UIButton *tgBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    tgBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [tgBtn setImage:[UIImage systemImageNamed:@"paperplane.fill"] forState:UIControlStateNormal];
    tgBtn.tintColor = JPSecondary;
    [tgBtn addTarget:self action:@selector(openTG) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:tgBtn];
    
    UIButton *logoutBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    logoutBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [logoutBtn setImage:[UIImage systemImageNamed:@"rectangle.portrait.and.arrow.right"] forState:UIControlStateNormal];
    logoutBtn.tintColor = JPGray;
    [logoutBtn addTarget:self action:@selector(promptLogout) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:logoutBtn];
    
    // System Status Card (HUD)
    UIView *sc = ZXGlassView(16);
    sc.translatesAutoresizingMaskIntoConstraints = NO;
    sc.layer.borderColor = JPPrimary.CGColor;
    ZXNeonGlow(sc, JPPrimary, 8, 0.4);
    [self.view addSubview:sc];
    ZXAddSweepAnimation(sc, JPPrimary);
    
    UIImageView *shield = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"shield.lefthalf.filled"]];
    shield.translatesAutoresizingMaskIntoConstraints = NO;
    shield.tintColor = JPPrimary;
    shield.contentMode = UIViewContentModeScaleAspectFit;
    [sc addSubview:shield];
    
    UILabel *st = [UILabel new];
    st.translatesAutoresizingMaskIntoConstraints = NO;
    st.text = @"KERNEL BYPASS ACTIVE";
    st.font = [UIFont systemFontOfSize:12 weight:UIFontWeightHeavy];
    st.textColor = UIColor.whiteColor;
    [sc addSubview:st];
    
    _activeCountLbl = [UILabel new];
    _activeCountLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _activeCountLbl.text = @"⚡ 0 Active Tweaks";
    _activeCountLbl.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightMedium];
    _activeCountLbl.textColor = JPSuccess;
    [sc addSubview:_activeCountLbl];
    
    _verLbl = [UILabel new];
    _verLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _verLbl.text = [NSString stringWithFormat:@"v%@", kAppVersion];
    _verLbl.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightBold];
    _verLbl.textColor = JPPrimary;
    [sc addSubview:_verLbl];
    
    _connLbl = [UILabel new];
    _connLbl.translatesAutoresizingMaskIntoConstraints = NO;
    _connLbl.text = @"ONLINE";
    _connLbl.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightBold];
    _connLbl.textColor = JPSuccess;
    [sc addSubview:_connLbl];
    
    // Section Header
    UIView *sBar = [UIView new];
    sBar.translatesAutoresizingMaskIntoConstraints = NO;
    sBar.backgroundColor = JPPrimary;
    sBar.layer.cornerRadius = 1.5;
    ZXNeonGlow(sBar, JPPrimary, 5, 0.8);
    [self.view addSubview:sBar];
    
    UILabel *slhdr = [UILabel new];
    slhdr.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableAttributedString *sh = [[NSMutableAttributedString alloc] initWithString:@"AVAILABLE INJECTION MODULES"];
    [sh addAttribute:NSKernAttributeName value:@2.5 range:NSMakeRange(0, sh.length)];
    [sh addAttribute:NSForegroundColorAttributeName value:[UIColor colorWithWhite:0.7 alpha:1] range:NSMakeRange(0, sh.length)];
    [sh addAttribute:NSFontAttributeName value:[UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightBold] range:NSMakeRange(0, sh.length)];
    slhdr.attributedText = sh;
    [self.view addSubview:slhdr];
    
    // TableView
    _tv = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    _tv.backgroundColor = UIColor.clearColor;
    _tv.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tv.dataSource = self;
    _tv.delegate = self;
    _tv.showsVerticalScrollIndicator = NO;
    [self.view addSubview:_tv];
    
    // Floating Tab Bar
    UIView *tabBar = [UIView new];
    tabBar.translatesAutoresizingMaskIntoConstraints = NO;
    tabBar.backgroundColor = [UIColor colorWithRed:0.07 green:0.02 blue:0.05 alpha:0.95];
    tabBar.layer.borderWidth = 0.8;
    tabBar.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.08].CGColor;
    tabBar.layer.cornerRadius = 20;
    tabBar.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    [self.view addSubview:tabBar];
    
    _tabIndicator = [UIView new];
    _tabIndicator.backgroundColor = JPPrimary;
    _tabIndicator.layer.cornerRadius = 1.5;
    ZXNeonGlow(_tabIndicator, JPPrimary, 6, 0.9);
    [tabBar addSubview:_tabIndicator];
    
    NSMutableArray<UIButton*> *btns = [NSMutableArray array];
    NSArray *tt = @[@"AIM LOCK", @"LOCATION", @"MOD SKIN", @"EXTRA"];
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *tb = [UIButton buttonWithType:UIButtonTypeSystem];
        tb.translatesAutoresizingMaskIntoConstraints = NO;
        NSMutableAttributedString *ta = [[NSMutableAttributedString alloc] initWithString:tt[i]];
        [ta addAttribute:NSKernAttributeName value:@1.0 range:NSMakeRange(0, ((NSString*)tt[i]).length)];
        [tb setAttributedTitle:ta forState:UIControlStateNormal];
        [tb setTitleColor:(i == 0 ? UIColor.whiteColor : JPGray) forState:UIControlStateNormal];
        tb.titleLabel.font = [UIFont systemFontOfSize:11 weight:(i == 0 ? UIFontWeightBold : UIFontWeightRegular)];
        tb.tag = i;
        [tb addTarget:self action:@selector(tabTap:) forControlEvents:UIControlEventTouchUpInside];
        [tabBar addSubview:tb];
        [btns addObject:tb];
        
        [NSLayoutConstraint activateConstraints:@[
            [tb.topAnchor constraintEqualToAnchor:tabBar.topAnchor],
            [tb.bottomAnchor constraintEqualToAnchor:tabBar.safeAreaLayoutGuide.bottomAnchor],
            [tb.widthAnchor constraintEqualToAnchor:tabBar.widthAnchor multiplier:1.0 / 4],
        ]];
        if (i == 0) [tb.leadingAnchor constraintEqualToAnchor:tabBar.leadingAnchor].active = YES;
        else [tb.leadingAnchor constraintEqualToAnchor:((UIButton*)btns[i - 1]).trailingAnchor].active = YES;
    }
    _tabBtns = btns;
    
    dispatch_async(dispatch_get_main_queue(), ^{
        if (btns.count > 0) {
            UIButton *firstBtn = btns[0];
            self->_tabIndicator.frame = CGRectMake(firstBtn.frame.origin.x + 10, firstBtn.frame.size.height - 3, firstBtn.frame.size.width - 20, 3);
        }
    });
    
    // Constraints Layout
    [NSLayoutConstraint activateConstraints:@[
        [brand.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [brand.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        
        [logoutBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        [logoutBtn.centerYAnchor constraintEqualToAnchor:brand.centerYAnchor],
        [logoutBtn.widthAnchor constraintEqualToConstant:28],
        [logoutBtn.heightAnchor constraintEqualToConstant:28],
        
        [tgBtn.trailingAnchor constraintEqualToAnchor:logoutBtn.leadingAnchor constant:-10],
        [tgBtn.centerYAnchor constraintEqualToAnchor:brand.centerYAnchor],
        [tgBtn.widthAnchor constraintEqualToConstant:28],
        [tgBtn.heightAnchor constraintEqualToConstant:28],
        
        [_soundBtn.trailingAnchor constraintEqualToAnchor:tgBtn.leadingAnchor constant:-10],
        [_soundBtn.centerYAnchor constraintEqualToAnchor:brand.centerYAnchor],
        [_soundBtn.widthAnchor constraintEqualToConstant:28],
        [_soundBtn.heightAnchor constraintEqualToConstant:28],
        
        [pill.trailingAnchor constraintEqualToAnchor:_soundBtn.leadingAnchor constant:-10],
        [pill.centerYAnchor constraintEqualToAnchor:brand.centerYAnchor],
        [pill.heightAnchor constraintEqualToConstant:24],
        
        [_connDot.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:8],
        [_connDot.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        [_connDot.widthAnchor constraintEqualToConstant:7],
        [_connDot.heightAnchor constraintEqualToConstant:7],
        
        [_headerConn.leadingAnchor constraintEqualToAnchor:_connDot.trailingAnchor constant:5],
        [_headerConn.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-8],
        [_headerConn.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        
        [sc.topAnchor constraintEqualToAnchor:brand.bottomAnchor constant:12],
        [sc.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [sc.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        
        [shield.leadingAnchor constraintEqualToAnchor:sc.leadingAnchor constant:14],
        [shield.centerYAnchor constraintEqualToAnchor:sc.centerYAnchor],
        [shield.widthAnchor constraintEqualToConstant:28],
        [shield.heightAnchor constraintEqualToConstant:28],
        
        [st.leadingAnchor constraintEqualToAnchor:shield.trailingAnchor constant:12],
        [st.topAnchor constraintEqualToAnchor:sc.topAnchor constant:12],
        
        [_activeCountLbl.leadingAnchor constraintEqualToAnchor:st.leadingAnchor],
        [_activeCountLbl.topAnchor constraintEqualToAnchor:st.bottomAnchor constant:3],
        [_activeCountLbl.bottomAnchor constraintEqualToAnchor:sc.bottomAnchor constant:-12],
        
        [_verLbl.trailingAnchor constraintEqualToAnchor:sc.trailingAnchor constant:-14],
        [_verLbl.topAnchor constraintEqualToAnchor:sc.topAnchor constant:12],
        
        [_connLbl.trailingAnchor constraintEqualToAnchor:sc.trailingAnchor constant:-14],
        [_connLbl.bottomAnchor constraintEqualToAnchor:sc.bottomAnchor constant:-12],
        
        [sBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [sBar.widthAnchor constraintEqualToConstant:3],
        [sBar.heightAnchor constraintEqualToConstant:14],
        [sBar.centerYAnchor constraintEqualToAnchor:slhdr.centerYAnchor],
        
        [slhdr.leadingAnchor constraintEqualToAnchor:sBar.trailingAnchor constant:8],
        [slhdr.topAnchor constraintEqualToAnchor:sc.bottomAnchor constant:14],
        
        [_tv.topAnchor constraintEqualToAnchor:slhdr.bottomAnchor constant:8],
        [_tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:tabBar.topAnchor constant:-4],
        
        [tabBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tabBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [tabBar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tabBar.heightAnchor constraintEqualToConstant:84],
    ]];
}
@end

// ============================================================================
// ROOT CONTROLLER & SPLASH LOADER (ZEXInjectorVC)
// ============================================================================
@implementation ZEXInjectorVC {
    NSString *_hwidString;
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (UIViewController*)childViewControllerForStatusBarStyle { return self.childViewControllers.lastObject; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.frame = UIScreen.mainScreen.bounds;
    self.view.backgroundColor = JPBg;
    
    // Initialize HWID string
    _hwidString = [[UIDevice currentDevice].identifierForVendor.UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""];
    
    [self showLoadingScreen];
}

- (void)showLoadingScreen {
    UIView *loader = [[UIView alloc] initWithFrame:self.view.bounds];
    loader.backgroundColor = JPBg;
    loader.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    
    CAGradientLayer *g = [CAGradientLayer layer];
    g.frame = loader.bounds;
    g.colors = @[(id)[UIColor colorWithRed:0.22 green:0.02 blue:0.06 alpha:1].CGColor, (id)JPBg.CGColor];
    g.locations = @[@0, @0.75];
    [loader.layer insertSublayer:g atIndex:0];
    
    CGPoint centerPt = CGPointMake(UIScreen.mainScreen.bounds.size.width / 2, UIScreen.mainScreen.bounds.size.height / 2 - 50);
    ZXAddCyberRings(loader, centerPt, 100);
    
    UILabel *logo = [UILabel new];
    logo.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@ %@", kAppNameP1, kAppNameP2]];
    [as addAttribute:NSForegroundColorAttributeName value:JPPrimary range:NSMakeRange(0, kAppNameP1.length)];
    [as addAttribute:NSForegroundColorAttributeName value:UIColor.whiteColor range:NSMakeRange(kAppNameP1.length, as.length - kAppNameP1.length)];
    [as addAttribute:NSFontAttributeName value:[UIFont systemFontOfSize:34 weight:UIFontWeightHeavy] range:NSMakeRange(0, as.length)];
    [as addAttribute:NSKernAttributeName value:@2.5 range:NSMakeRange(0, as.length)];
    logo.attributedText = as;
    logo.textAlignment = NSTextAlignmentCenter;
    ZXNeonGlow(logo, JPPrimary, 20, 0.95);
    [loader addSubview:logo];
    
    UIView *badge = [UIView new];
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.backgroundColor = [UIColor colorWithRed:0.25 green:0.02 blue:0.07 alpha:0.85];
    badge.layer.cornerRadius = 10;
    badge.layer.borderColor = [UIColor colorWithRed:1.0 green:0.2 blue:0.35 alpha:0.6].CGColor;
    badge.layer.borderWidth = 0.8;
    [loader addSubview:badge];
    
    UILabel *badgeLbl = [UILabel new];
    badgeLbl.translatesAutoresizingMaskIntoConstraints = NO;
    badgeLbl.text = @"⚡ KERNEL BYPASS ENGINE • SECURE LOADER";
    badgeLbl.font = [UIFont monospacedSystemFontOfSize:9 weight:UIFontWeightBold];
    badgeLbl.textColor = [UIColor colorWithRed:1.0 green:0.35 blue:0.5 alpha:1.0];
    [badge addSubview:badgeLbl];
    
    UILabel *sub = [UILabel new];
    sub.translatesAutoresizingMaskIntoConstraints = NO;
    sub.text = @"> INITIALIZING MEMORY SPACE...";
    sub.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightBold];
    sub.textColor = [UIColor colorWithWhite:1 alpha:0.75];
    sub.textAlignment = NSTextAlignmentCenter;
    [loader addSubview:sub];
    
    UIView *pTrack = [UIView new];
    pTrack.translatesAutoresizingMaskIntoConstraints = NO;
    pTrack.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
    pTrack.layer.cornerRadius = 3;
    pTrack.clipsToBounds = YES;
    pTrack.layer.borderWidth = 0.5;
    pTrack.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;
    [loader addSubview:pTrack];
    
    UIView *pBar = [UIView new];
    pBar.translatesAutoresizingMaskIntoConstraints = NO;
    pBar.backgroundColor = JPPrimary;
    pBar.layer.cornerRadius = 3;
    ZXNeonGlow(pBar, JPPrimary, 8, 1.0);
    [pTrack addSubview:pBar];
    
    NSLayoutConstraint *pWidth = [pBar.widthAnchor constraintEqualToConstant:15];
    
    [NSLayoutConstraint activateConstraints:@[
        [logo.centerXAnchor constraintEqualToAnchor:loader.centerXAnchor],
        [logo.centerYAnchor constraintEqualToAnchor:loader.centerYAnchor constant:-50],
        
        [badge.topAnchor constraintEqualToAnchor:logo.bottomAnchor constant:12],
        [badge.centerXAnchor constraintEqualToAnchor:loader.centerXAnchor],
        [badgeLbl.topAnchor constraintEqualToAnchor:badge.topAnchor constant:4],
        [badgeLbl.bottomAnchor constraintEqualToAnchor:badge.bottomAnchor constant:-4],
        [badgeLbl.leadingAnchor constraintEqualToAnchor:badge.leadingAnchor constant:10],
        [badgeLbl.trailingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:-10],
        
        [sub.centerXAnchor constraintEqualToAnchor:loader.centerXAnchor],
        [sub.topAnchor constraintEqualToAnchor:badge.bottomAnchor constant:16],
        
        [pTrack.centerXAnchor constraintEqualToAnchor:loader.centerXAnchor],
        [pTrack.topAnchor constraintEqualToAnchor:sub.bottomAnchor constant:18],
        [pTrack.widthAnchor constraintEqualToConstant:180],
        [pTrack.heightAnchor constraintEqualToConstant:5],
        
        [pBar.leadingAnchor constraintEqualToAnchor:pTrack.leadingAnchor],
        [pBar.topAnchor constraintEqualToAnchor:pTrack.topAnchor],
        [pBar.bottomAnchor constraintEqualToAnchor:pTrack.bottomAnchor],
        pWidth
    ]];
    
    [self.view addSubview:loader];
    
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        pWidth.constant = 95;
        [UIView animateWithDuration:0.4 animations:^{ [loader layoutIfNeeded]; }];
        sub.text = @"> MOUNTING SANDBOX ROOTS...";
    });
    
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 650 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        pWidth.constant = 180;
        [UIView animateWithDuration:0.4 animations:^{ [loader layoutIfNeeded]; }];
        sub.text = @"> ALL SYSTEMS READY_";
        sub.textColor = JPSuccess;
    });
    
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:kSavedKey];
        if (saved.length) {
            // Always verify saved key with server to check expiration
            // Use network check with timeout to prevent crashes
            [self verifySavedKey:saved];
        } else {
            [self showAuth];
        }
        [UIView animateWithDuration:0.3 animations:^{
            loader.alpha = 0;
        } completion:^(BOOL f) {
            [loader removeFromSuperview];
        }];
    });
}

- (void)showAuth {
    for (UIViewController *c in self.childViewControllers) {
        [c willMoveToParentViewController:nil];
        [c.view removeFromSuperview];
        [c removeFromParentViewController];
    }
    ZXAuthVC *a = [ZXAuthVC new];
    __weak typeof(self) ws = self;
    a.onAuth = ^{ [ws showMain]; };
    [self addChildViewController:a];
    a.view.frame = self.view.bounds;
    a.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view insertSubview:a.view atIndex:0];
    [a didMoveToParentViewController:self];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)showMain {
    for (UIViewController *c in self.childViewControllers) {
        [c willMoveToParentViewController:nil];
        [c.view removeFromSuperview];
        [c removeFromParentViewController];
    }
    ZXMainVC *m = [ZXMainVC new];
    [self addChildViewController:m];
    m.view.frame = self.view.bounds;
    m.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view insertSubview:m.view atIndex:0];
    [m didMoveToParentViewController:self];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)verifySavedKey:(NSString *)savedKey {
    NSString *devID = _hwidString;
    NSString *url = [NSString stringWithFormat:@"%@/verify?key=%@&device=%@", kServerBase,
        [savedKey stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet],
        [devID stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet]];
    
    // Create request with timeout to prevent hanging
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:url] 
                                             cachePolicy:NSURLRequestUseProtocolCachePolicy 
                                         timeoutInterval:10.0];
    
    [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            // Always remove loader before showing either screen
            UIView *loader = self.view.subviews.firstObject;
            if (loader && [loader isKindOfClass:UIView.class]) {
                [UIView animateWithDuration:0.3 animations:^{
                    loader.alpha = 0;
                } completion:^(BOOL f) {
                    [loader removeFromSuperview];
                }];
            }
            
            if (e || !d) {
                // Network error - show auth screen as fallback
                [self showAuth];
                return;
            }
            
            NSError *jsonError = nil;
            NSDictionary *j = [NSJSONSerialization JSONObjectWithData:d options:0 error:&jsonError];
            
            if (jsonError || !j) {
                // Invalid JSON response - show auth screen as fallback
                [self showAuth];
                return;
            }
            
            if ([j[@"valid"] boolValue]) {
                // Key is still valid - show main screen
                [self showMain];
            } else {
                // Key expired or invalid - clear and show auth
                [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSavedKey];
                [[NSUserDefaults standardUserDefaults] synchronize];
                [self showAuth];
            }
        });
    }] resume];
}

@end

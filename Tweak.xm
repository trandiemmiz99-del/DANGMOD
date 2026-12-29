// DANGMOD Menu - Liên Quân Mobile 1.64.11810130 (com.garena.game.kgvn1)
// build: Theos (iphoneos-arm64), inject vào IPA hoặc cài qua jailbreak

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <sys/mman.h>
#import <string.h>
#import <stdint.h>

// ================= OFFSET =================
// OFF_UNLOCK_SKIN = ModSkin[1] IsCanUseSkin
//   (bảng hook __HOOK_DATA của UnityFramework, record #12)
#define OFF_UNLOCK_SKIN 0x47f30a4

// OFF_MAP_HACK: bảng hook 19 record của bản này CHỈ có 12 antiban + 7 modskin,
//   không có hàm map/vision nào -> để 0 (toggle sẽ không patch gì).
#define OFF_MAP_HACK    0x0
// ==========================================

static BOOL g_hackMap    = NO;
static BOOL g_unlockSkin = NO;

typedef struct { uintptr_t addr; uint8_t orig[8]; size_t len; BOOL saved; } DMPatch;

static DMPatch g_patchSkin = {0};
static DMPatch g_patchMap  = {0};

static void dm_patch(DMPatch *p, uintptr_t base, uintptr_t off, const uint8_t *bytes, size_t len) {
    if (!off || !base || len > 8) return;
    uintptr_t addr = base + off;
    if (!p->saved) {
        memcpy(p->orig, (const void *)addr, len);
        p->addr = addr; p->len = len; p->saved = YES;
    }
    kern_return_t kr = vm_protect(mach_task_self(), (vm_address_t)addr, len, 0,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) return;
    memcpy((void *)addr, bytes, len);
    vm_protect(mach_task_self(), (vm_address_t)addr, len, 0,
               VM_PROT_READ | VM_PROT_EXECUTE);
    __builtin___clear_cache((char *)addr, (char *)addr + len);
}

static void dm_restore(DMPatch *p) {
    if (!p->saved) return;
    kern_return_t kr = vm_protect(mach_task_self(), (vm_address_t)p->addr, p->len, 0,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) return;
    memcpy((void *)p->addr, p->orig, p->len);
    vm_protect(mach_task_self(), (vm_address_t)p->addr, p->len, 0,
               VM_PROT_READ | VM_PROT_EXECUTE);
    __builtin___clear_cache((char *)p->addr, (char *)p->addr + p->len);
}

// __TEXT vmaddr = 0x0 -> slide + offset là ra địa chỉ thật
static uintptr_t unity_base(void) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, "UnityFramework"))
            return (uintptr_t)_dyld_get_image_vmaddr_slide(i);
    }
    return 0;
}

// mov w0,#1 ; ret
static const uint8_t kRetTrue[8] = {0x20, 0x00, 0x80, 0x52, 0xC0, 0x03, 0x5F, 0xD6};

static void dm_apply(void) {
    uintptr_t base = unity_base();
    if (!base) return;

    if (g_unlockSkin && OFF_UNLOCK_SKIN) dm_patch(&g_patchSkin, base, OFF_UNLOCK_SKIN, kRetTrue, 8);
    else                                 dm_restore(&g_patchSkin);

    if (g_hackMap && OFF_MAP_HACK) dm_patch(&g_patchMap, base, OFF_MAP_HACK, kRetTrue, 8);
    else                           dm_restore(&g_patchMap);
}

// ================= MENU =================
@interface DANGMODMenu : UIWindow
@property(nonatomic, strong) UIView *panel;
@property(nonatomic, strong) UIButton *fab;
- (void)reloadState;
@end

@implementation DANGMODMenu

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.windowLevel = UIWindowLevelAlert + 999;
    self.rootViewController = [UIViewController new];
    self.backgroundColor = [UIColor clearColor];
    self.hidden = NO;
    [self buildMenu];
    [self makeKeyAndVisible];
    return self;
}

// chỉ nhận touch trong panel / nút -> không chặn thao tác game
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    if (v == self || v == self.rootViewController.view) return nil;
    return v;
}

- (void)buildMenu {
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(20, 100, 220, 210)];
    panel.backgroundColor = [UIColor colorWithRed:0.02 green:0.03 blue:0.06 alpha:0.92];
    panel.layer.cornerRadius = 16;
    panel.layer.borderColor = [UIColor colorWithRed:0.0 green:1.0 blue:0.9 alpha:1.0].CGColor;
    panel.layer.borderWidth = 2.0;
    panel.userInteractionEnabled = YES;
    [self addSubview:panel];
    self.panel = panel;

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onDrag:)];
    [panel addGestureRecognizer:pan];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(10, 10, 200, 30)];
    title.text = @"DANGMOD";
    title.textColor = [UIColor colorWithRed:0 green:1 blue:0.9 alpha:1];
    title.font = [UIFont boldSystemFontOfSize:24];
    title.textAlignment = NSTextAlignmentCenter;
    [panel addSubview:title];

    NSArray *labels = @[@"HackMap", @"Unlock Skin"];
    CGFloat y = 52;
    for (int i = 0; i < (int)labels.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(20, y, 180, 42);
        [btn setTitle:labels[i] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0 green:1 blue:0.9 alpha:1] forState:UIControlStateSelected];
        [btn setBackgroundColor:[UIColor colorWithWhite:0.15 alpha:0.8]];
        btn.layer.cornerRadius = 8;
        btn.layer.borderColor = [UIColor colorWithWhite:0.3 alpha:1].CGColor;
        btn.layer.borderWidth = 1;
        btn.tag = i;
        [btn addTarget:self action:@selector(onToggle:) forControlEvents:UIControlEventTouchUpInside];
        [panel addSubview:btn];
        y += 48;
    }

    UIButton *hide = [UIButton buttonWithType:UIButtonTypeCustom];
    hide.frame = CGRectMake(20, y + 6, 180, 38);
    [hide setTitle:@"Hide Menu" forState:UIControlStateNormal];
    [hide setTitleColor:[UIColor orangeColor] forState:UIControlStateNormal];
    [hide setBackgroundColor:[UIColor colorWithWhite:0.12 alpha:0.9]];
    hide.layer.cornerRadius = 8;
    [hide addTarget:self action:@selector(onToggle:) forControlEvents:UIControlEventTouchUpInside];
    hide.tag = 99;
    [panel addSubview:hide];

    UIButton *fab = [UIButton buttonWithType:UIButtonTypeCustom];
    fab.frame = CGRectMake(8, 60, 44, 44);
    fab.layer.cornerRadius = 22;
    fab.backgroundColor = [UIColor colorWithRed:0.02 green:0.03 blue:0.06 alpha:0.85];
    fab.layer.borderColor = [UIColor colorWithRed:0 green:1 blue:0.9 alpha:1].CGColor;
    fab.layer.borderWidth = 1.5;
    [fab setTitle:@"DM" forState:UIControlStateNormal];
    [fab setTitleColor:[UIColor colorWithRed:0 green:1 blue:0.9 alpha:1] forState:UIControlStateNormal];
    fab.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    fab.hidden = YES;
    [fab addTarget:self action:@selector(onFab:) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:fab];
    self.fab = fab;

    [self reloadState];
}

- (void)reloadState {
    for (UIView *v in self.panel.subviews) {
        if (![v isKindOfClass:[UIButton class]]) continue;
        UIButton *b = (UIButton *)v;
        if (b.tag == 0) b.selected = g_hackMap;
        if (b.tag == 1) b.selected = g_unlockSkin;
    }
}

- (void)onToggle:(UIButton *)sender {
    switch (sender.tag) {
        case 0: g_hackMap = !g_hackMap;         break;
        case 1: g_unlockSkin = !g_unlockSkin;   break;
        case 99:
            self.fab.hidden = NO;
            self.panel.hidden = YES;
            return;
    }
    sender.selected = !sender.selected;
    dm_apply();
}

- (void)onFab:(UIButton *)sender {
    self.fab.hidden = YES;
    self.panel.hidden = NO;
}

- (void)onDrag:(UIPanGestureRecognizer *)g {
    UIView *p = self.panel;
    CGPoint t = [g translationInView:self];
    p.center = CGPointMake(p.center.x + t.x, p.center.y + t.y);
    [g setTranslation:CGPointZero inView:self];
}

+ (instancetype)shared {
    static DANGMODMenu *w = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        w = [[DANGMODMenu alloc] initWithFrame:[UIScreen mainScreen].bounds];
    });
    return w;
}

@end

__attribute__((constructor))
static void dm_init(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [DANGMODMenu shared];
    });
}

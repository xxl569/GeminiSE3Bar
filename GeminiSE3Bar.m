// GeminiSE3Bar.m — 专为 iPhone SE3 (375pt 窄屏) 优化 Gemini 顶部模型选择器胶囊宽度与字号
// 仅作用于 com.google.gemini，纯 ObjC Runtime 无外部 Hook 依赖，支持 /private/var/tmp/gemini_se3bar.json 热调参。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>

static NSString *const kConfigPath = @"/private/var/tmp/gemini_se3bar.json";
static NSString *const kDumpFlagPath = @"/private/var/tmp/gemini_se3bar_dump";
static const char *const kContainerClassName =
    "_TtC77googlemac_iPhone_Gemini_Shared_ModelPicker_Button_Implementation_Impl_ImplLib29ModePickerButtonContainerView";
static const char *const kHostingVCClassName =
    "_TtC77googlemac_iPhone_Gemini_Shared_ModelPicker_Button_Implementation_Impl_ImplLib33ModePickerButtonHostingController";
static const char *const kHostingNeedle = "ModePickerButtonView";

typedef struct {
    BOOL enabled;
    CGFloat minWidth;
    CGFloat maxWidth;
    CGFloat horizontalPad;
    CGFloat scale;
    BOOL expandSuperviews;
    int dynamicTypeLevel; // 0=不改(推荐，避免影响 SwiftUI 私有 trait), 1=L, 2=XL, 3=XXL, 4=XXXL
    CFAbsoluteTime loadedAt;
} SE3BarConfig;

static SE3BarConfig gCfg = {
    .enabled = YES,
    .minWidth = 236.0,
    .maxWidth = 276.0,
    .horizontalPad = 4.0,
    .scale = 1.14,
    .expandSuperviews = YES,
    .dynamicTypeLevel = 0,
    .loadedAt = 0,
};

static SE3BarConfig SE3LoadConfig(void) {
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (gCfg.loadedAt > 0 && (now - gCfg.loadedAt) < 1.5) {
        return gCfg;
    }
    gCfg.loadedAt = now;
    NSData *data = [NSData dataWithContentsOfFile:kConfigPath];
    if (!data) return gCfg;
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![dict isKindOfClass:NSDictionary.class]) return gCfg;

    if ([dict[@"enabled"] respondsToSelector:@selector(boolValue)])
        gCfg.enabled = [dict[@"enabled"] boolValue];
    if ([dict[@"minWidth"] respondsToSelector:@selector(doubleValue)])
        gCfg.minWidth = (CGFloat)[dict[@"minWidth"] doubleValue];
    if ([dict[@"maxWidth"] respondsToSelector:@selector(doubleValue)])
        gCfg.maxWidth = (CGFloat)[dict[@"maxWidth"] doubleValue];
    if ([dict[@"horizontalPad"] respondsToSelector:@selector(doubleValue)])
        gCfg.horizontalPad = (CGFloat)[dict[@"horizontalPad"] doubleValue];
    if ([dict[@"scale"] respondsToSelector:@selector(doubleValue)])
        gCfg.scale = (CGFloat)[dict[@"scale"] doubleValue];
    if ([dict[@"expandSuperviews"] respondsToSelector:@selector(boolValue)])
        gCfg.expandSuperviews = [dict[@"expandSuperviews"] boolValue];
    id dt = dict[@"dynamicType"];
    if ([dt isKindOfClass:NSString.class]) {
        NSString *s = [(NSString *)dt uppercaseString];
        if ([s isEqualToString:@""] || [s isEqualToString:@"NONE"] || [s isEqualToString:@"OFF"]) gCfg.dynamicTypeLevel = 0;
        else if ([s isEqualToString:@"L"]) gCfg.dynamicTypeLevel = 1;
        else if ([s isEqualToString:@"XL"]) gCfg.dynamicTypeLevel = 2;
        else if ([s isEqualToString:@"XXL"]) gCfg.dynamicTypeLevel = 3;
        else if ([s isEqualToString:@"XXXL"]) gCfg.dynamicTypeLevel = 4;
    } else if ([dt respondsToSelector:@selector(intValue)]) {
        gCfg.dynamicTypeLevel = [dt intValue];
    }
    return gCfg;
}

static UIContentSizeCategory SE3SizeCategoryForLevel(int level) {
    switch (level) {
        case 1: return UIContentSizeCategoryLarge;
        case 2: return UIContentSizeCategoryExtraLarge;
        case 3: return UIContentSizeCategoryExtraExtraLarge;
        case 4: return UIContentSizeCategoryExtraExtraExtraLarge;
        default: return nil;
    }
}

static Class gCachedHostingCls = Nil;
static BOOL SE3IsModePickerHostingView(UIView *view) {
    if (!view) return NO;
    Class c = object_getClass(view);
    if (gCachedHostingCls) return c == gCachedHostingCls;
    const char *cls = class_getName(c);
    // 非 Swift 泛型视图首字节快路径跳过，零额外开销
    if (!cls || cls[0] != '_' || cls[1] != 'T') return NO;
    if (strstr(cls, "_UIHostingView") && strstr(cls, kHostingNeedle)) {
        gCachedHostingCls = c;
        return YES;
    }
    return NO;
}

static UIView *SE3FindHeaderBar(UIView *container) {
    UIWindow *win = container.window;
    if (!win) return container.superview;
    CGFloat winW = win.bounds.size.width;
    UIView *best = container.superview;
    UIView *cur = container.superview;
    for (int depth = 0; depth < 7 && cur && cur != win; depth++) {
        CGRect f = [cur convertRect:cur.bounds toView:win];
        if (f.size.width >= winW - 24.0 && f.size.height > 20.0 && f.size.height <= 140.0) {
            best = cur;
            break;
        }
        cur = cur.superview;
    }
    return best;
}

// 递归收集顶栏内位于 container 左右两侧的可见交互按钮，得出中间真正可用的净宽区间
static void SE3CollectSideBounds(UIView *node, UIView *container, UIWindow *win,
                                 CGRect containerWinFrame, CGFloat winW,
                                 CGFloat *outLeftMaxX, CGFloat *outRightMinX, int depth) {
    if (!node || depth > 5 || node.hidden || node.alpha < 0.05) return;
    if (node == container || [node isDescendantOfView:container]) return;
    if ([container isDescendantOfView:node]) {
        for (UIView *sub in node.subviews) {
            SE3CollectSideBounds(sub, container, win, containerWinFrame, winW, outLeftMaxX, outRightMinX, depth + 1);
        }
        return;
    }
    CGRect f = [node convertRect:node.bounds toView:win];
    if (f.size.width < 12.0 || f.size.height < 12.0) return;

    CGFloat midY = CGRectGetMidY(containerWinFrame);
    if (midY > 1.0 && (CGRectGetMaxY(f) < CGRectGetMinY(containerWinFrame) - 8.0 ||
                       CGRectGetMinY(f) > CGRectGetMaxY(containerWinFrame) + 8.0)) {
        return;
    }

    BOOL isSmallCluster = (f.size.width <= 96.0 && f.size.height <= 64.0);
    const char *cname = object_getClassName(node);
    BOOL isControl = [node isKindOfClass:UIControl.class] ||
                     (cname && (strstr(cname, "Button") || strstr(cname, "Avatar") || strstr(cname, "OneGoogle")));
    if (isSmallCluster && (isControl || node.subviews.count == 0)) {
        CGFloat cx = CGRectGetMidX(f);
        CGFloat targetMid = (containerWinFrame.size.width > 1.0) ? CGRectGetMidX(containerWinFrame) : (winW * 0.5);
        if (cx < targetMid && CGRectGetMaxX(f) < winW * 0.45) {
            if (CGRectGetMaxX(f) > *outLeftMaxX) *outLeftMaxX = CGRectGetMaxX(f);
        } else if (cx >= targetMid && CGRectGetMinX(f) > winW * 0.55) {
            if (CGRectGetMinX(f) < *outRightMinX) *outRightMinX = CGRectGetMinX(f);
        }
        return;
    }
    for (UIView *sub in node.subviews) {
        SE3CollectSideBounds(sub, container, win, containerWinFrame, winW, outLeftMaxX, outRightMinX, depth + 1);
    }
}

static void SE3ComputeSafeSpan(UIView *container, CGFloat *outMinX, CGFloat *outMaxX) {
    UIWindow *win = container.window;
    CGFloat winW = win ? win.bounds.size.width : UIScreen.mainScreen.bounds.size.width;
    CGFloat leftMaxX = 52.0;
    CGFloat rightMinX = winW - 52.0;
    if (win) {
        UIView *header = SE3FindHeaderBar(container);
        CGRect cf = [container convertRect:container.bounds toView:win];
        CGFloat scanLeft = 8.0;
        CGFloat scanRight = winW - 8.0;
        SE3CollectSideBounds(header, container, win, cf, winW, &scanLeft, &scanRight, 0);
        if (scanLeft > 16.0 && scanLeft < winW * 0.42) leftMaxX = scanLeft;
        if (scanRight < winW - 16.0 && scanRight > winW * 0.58) rightMinX = scanRight;
    }
    SE3BarConfig cfg = SE3LoadConfig();
    CGFloat pad = cfg.horizontalPad;
    CGFloat minX = leftMaxX + pad;
    CGFloat maxX = rightMinX - pad;
    if (maxX - minX < 140.0) {
        minX = 48.0;
        maxX = winW - 48.0;
    }
    *outMinX = minX;
    *outMaxX = maxX;
}

// 放宽祖先链上小于 targetW 的宽度约束与裁剪，避免把加宽后的胶囊裁断
static void SE3RelaxWidthConstraints(UIView *container, CGFloat targetW) {
    SE3BarConfig cfg = SE3LoadConfig();
    if (!cfg.expandSuperviews) return;
    UIWindow *win = container.window;
    CGFloat winW = win ? win.bounds.size.width : 375.0;

    UIView *cur = container;
    for (int depth = 0; depth < 4 && cur && cur != win; depth++) {
        cur.clipsToBounds = NO;
        [cur setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [cur setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        for (NSLayoutConstraint *c in cur.constraints) {
            if (!c.active) continue;
            if (c.firstItem == cur && c.secondItem == nil && c.firstAttribute == NSLayoutAttributeWidth) {
                if (c.constant > 20.0 && c.constant < targetW &&
                    (c.relation == NSLayoutRelationLessThanOrEqual || c.relation == NSLayoutRelationEqual)) {
                    c.constant = targetW;
                }
            }
        }
        UIView *sup = cur.superview;
        if (sup && sup.bounds.size.width > 0 && sup.bounds.size.width < winW - 16.0) {
            for (NSLayoutConstraint *c in sup.constraints) {
                if (!c.active) continue;
                if (c.firstItem == cur && c.secondItem == nil && c.firstAttribute == NSLayoutAttributeWidth) {
                    if (c.constant > 20.0 && c.constant < targetW &&
                        (c.relation == NSLayoutRelationLessThanOrEqual || c.relation == NSLayoutRelationEqual)) {
                        c.constant = targetW;
                    }
                }
            }
        }
        cur = sup;
    }
}

// 按需转储顶部导航栏与 ModePicker 完整视图树、约束与文案，写入沙盒 tmp/se3bar_dump.txt
static void SE3DumpSubtree(UIView *v, UIWindow *win, NSMutableString *out, int indent, int maxDepth) {
    if (!v || indent > maxDepth) return;
    NSMutableString *pad = [NSMutableString string];
    for (int i = 0; i < indent; i++) [pad appendString:@"  "];
    CGRect gf = win ? [v convertRect:v.bounds toView:win] : v.frame;
    CGSize ic = v.intrinsicContentSize;
    NSString *extra = @"";
    if ([v isKindOfClass:UILabel.class]) {
        UILabel *l = (UILabel *)v;
        extra = [NSString stringWithFormat:@" txt=\"%@\" font=%.1f", l.text ?: @"", l.font ? l.font.pointSize : 0.0];
    } else if ([v isKindOfClass:UIButton.class]) {
        UIButton *b = (UIButton *)v;
        extra = [NSString stringWithFormat:@" title=\"%@\"", b.currentTitle ?: @""];
    }
    if (v.accessibilityLabel.length > 0) {
        extra = [extra stringByAppendingFormat:@" a11y=\"%@\"", v.accessibilityLabel];
    }
    [out appendFormat:@"%@%s frame=(%.1f,%.1f %.1fx%.1f) win=(%.1f,%.1f %.1fx%.1f) ic=(%.1f,%.1f) clip=%d hid=%d%@\n",
        pad, object_getClassName(v),
        v.frame.origin.x, v.frame.origin.y, v.frame.size.width, v.frame.size.height,
        gf.origin.x, gf.origin.y, gf.size.width, gf.size.height,
        ic.width, ic.height, (int)v.clipsToBounds, (int)v.hidden, extra];
    for (UIView *sub in v.subviews) {
        SE3DumpSubtree(sub, win, out, indent + 1, maxDepth);
    }
}

static void SE3MaybeDump(UIView *container, CGFloat safeMinX, CGFloat safeMaxX, CGFloat targetW) {
    static CFAbsoluteTime lastDump = 0;
    if (access(kDumpFlagPath.UTF8String, F_OK) != 0) return;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - lastDump < 1.5) return;
    lastDump = now;

    UIWindow *win = container.window;
    NSMutableString *out = [NSMutableString string];
    [out appendFormat:@"=== GeminiSE3Bar Dump (winW=%.1f safe=[%.1f..%.1f] span=%.1f targetW=%.1f) ===\n",
        win ? win.bounds.size.width : 0.0, safeMinX, safeMaxX, safeMaxX - safeMinX, targetW];
    [out appendString:@"--- ANCESTORS ---\n"];
    UIView *cur = container;
    for (int i = 0; i < 8 && cur; i++) {
        CGRect gf = win ? [cur convertRect:cur.bounds toView:win] : cur.frame;
        [out appendFormat:@"  [%d] %s frame=(%.1f,%.1f %.1fx%.1f) win=(%.1f,%.1f %.1fx%.1f) clip=%d\n",
            i, object_getClassName(cur),
            cur.frame.origin.x, cur.frame.origin.y, cur.frame.size.width, cur.frame.size.height,
            gf.origin.x, gf.origin.y, gf.size.width, gf.size.height, (int)cur.clipsToBounds];
        for (NSLayoutConstraint *c in cur.constraints) {
            if (c.active && (c.firstAttribute == NSLayoutAttributeWidth ||
                             c.firstAttribute == NSLayoutAttributeLeading ||
                             c.firstAttribute == NSLayoutAttributeTrailing)) {
                [out appendFormat:@"      constraint: %@\n", c.description];
            }
        }
        cur = cur.superview;
    }
    UIView *header = SE3FindHeaderBar(container);
    [out appendString:@"--- HEADER SUBTREE ---\n"];
    SE3DumpSubtree(header, win, out, 0, 7);

    NSString *dst = [NSTemporaryDirectory() stringByAppendingPathComponent:@"se3bar_dump.txt"];
    [out writeToFile:dst atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// ============================================================
// Swizzled IMPs
// ============================================================
static CGSize (*orig_container_intrinsicContentSize)(id, SEL) = NULL;
static void (*orig_container_layoutSubviews)(id, SEL) = NULL;
static void (*orig_hostingvc_viewWillLayoutSubviews)(id, SEL) = NULL;
static void (*orig_uiview_layoutSubviews)(id, SEL) = NULL;

static CGSize se3_container_intrinsicContentSize(UIView *self, SEL _cmd) {
    CGSize orig = orig_container_intrinsicContentSize
        ? orig_container_intrinsicContentSize(self, _cmd)
        : CGSizeMake(UIViewNoIntrinsicMetric, UIViewNoIntrinsicMetric);
    SE3BarConfig cfg = SE3LoadConfig();
    if (!cfg.enabled) return orig;

    CGFloat minX = 0, maxX = 0;
    SE3ComputeSafeSpan(self, &minX, &maxX);
    CGFloat safeW = floor(MIN(maxX - minX, cfg.maxWidth));
    if (safeW < 140.0) safeW = 210.0;

    CGFloat wantedW = orig.width;
    if (wantedW < 0 || wantedW < cfg.minWidth) {
        wantedW = MIN(cfg.minWidth, safeW);
    }
    if (wantedW > safeW) wantedW = safeW;
    CGFloat wantedH = (orig.height > 0 && orig.height >= 40.0) ? orig.height : 44.0;
    return CGSizeMake(wantedW, wantedH);
}

static void se3_apply_hosting_layout(UIView *container) {
    SE3BarConfig cfg = SE3LoadConfig();
    if (!cfg.enabled || !container.window) return;

    CGFloat safeMinX = 0, safeMaxX = 0;
    SE3ComputeSafeSpan(container, &safeMinX, &safeMaxX);
    CGFloat safeW = floor(MIN(safeMaxX - safeMinX, cfg.maxWidth));
    if (safeW < 140.0) safeW = 210.0;
    CGFloat targetW = MIN(MAX(cfg.minWidth, container.bounds.size.width), safeW);

    SE3RelaxWidthConstraints(container, targetW);

    // 若容器在父视图中仍被挤压成过窄宽度，主动扩展并居中到安全净宽区间
    UIView *sup = container.superview;
    UIWindow *win = container.window;
    if (sup && win && container.bounds.size.width < targetW - 2.0) {
        CGRect curWin = [container convertRect:container.bounds toView:win];
        CGFloat centerX = (safeMinX + safeMaxX) * 0.5;
        CGRect desiredWin = CGRectMake(floor(centerX - targetW * 0.5), curWin.origin.y,
                                       targetW, MAX(curWin.size.height, 44.0));
        CGRect desiredInSup = [win convertRect:desiredWin toView:sup];
        if (fabs(desiredInSup.size.width - container.frame.size.width) > 1.5 ||
            fabs(desiredInSup.origin.x - container.frame.origin.x) > 1.5) {
            container.frame = desiredInSup;
        }
    }

    // 同步扩宽内部 ModePickerButtonView 的 _UIHostingView，并按安全比例清晰放大
    CGFloat containerW = container.bounds.size.width;
    CGFloat containerH = MAX(container.bounds.size.height, 44.0);
    CGFloat scale = (cfg.scale >= 0.85 && cfg.scale <= 1.35) ? cfg.scale : 1.0;

    for (UIView *sub in container.subviews) {
        sub.clipsToBounds = NO;
        if (fabs(scale - 1.0) > 0.01) {
            CGFloat unscaledW = floor(containerW / scale);
            sub.transform = CGAffineTransformIdentity;
            sub.bounds = CGRectMake(0, 0, unscaledW, containerH);
            sub.center = CGPointMake(containerW * 0.5, containerH * 0.5);
            sub.transform = CGAffineTransformMakeScale(scale, scale);
        } else {
            sub.transform = CGAffineTransformIdentity;
            sub.frame = CGRectMake(0, 0, containerW, containerH);
        }
        if (SE3IsModePickerHostingView(sub)) {
            [sub setNeedsLayout];
        }
    }

    SE3MaybeDump(container, safeMinX, safeMaxX, targetW);
}

static void se3_container_layoutSubviews(UIView *self, SEL _cmd) {
    if (orig_container_layoutSubviews) orig_container_layoutSubviews(self, _cmd);
    static BOOL inLayout = NO;
    if (inLayout) return;
    inLayout = YES;
    se3_apply_hosting_layout(self);
    inLayout = NO;
}

// 若配置开启 dynamicType，则通过 UIViewController 原生 overrideTraitCollection 安全传递，不破坏私有环境
static void se3_hostingvc_viewWillLayoutSubviews(UIViewController *self, SEL _cmd) {
    SE3BarConfig cfg = SE3LoadConfig();
    if (cfg.enabled && cfg.dynamicTypeLevel > 0 && self.parentViewController) {
        UIContentSizeCategory cat = SE3SizeCategoryForLevel(cfg.dynamicTypeLevel);
        if (cat) {
            UITraitCollection *cur = [self.parentViewController overrideTraitCollectionForChildViewController:self];
            if (!cur || ![cur.preferredContentSizeCategory isEqualToString:cat]) {
                UITraitCollection *ov = [UITraitCollection traitCollectionWithPreferredContentSizeCategory:cat];
                [self.parentViewController setOverrideTraitCollection:ov forChildViewController:self];
            }
        }
    }
    if (orig_hostingvc_viewWillLayoutSubviews) orig_hostingvc_viewWillLayoutSubviews(self, _cmd);
}

static void se3_uiview_layoutSubviews(UIView *self, SEL _cmd) {
    if (orig_uiview_layoutSubviews) orig_uiview_layoutSubviews(self, _cmd);
    if (SE3IsModePickerHostingView(self)) {
        self.clipsToBounds = NO;
    }
}

static void SE3SwizzleInstance(Class cls, SEL sel, IMP replacement, IMP *outOrig, const char *types) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) {
        IMP prev = method_getImplementation(m);
        if (prev == replacement) return;
        if (class_addMethod(cls, sel, replacement, method_getTypeEncoding(m))) {
            *outOrig = prev;
        } else {
            *outOrig = method_setImplementation(m, replacement);
        }
    } else if (types) {
        class_addMethod(cls, sel, replacement, types);
    }
}

static BOOL gContainerHooked = NO;
static BOOL gHostingVCHooked = NO;
static BOOL gUIViewHooked = NO;

static void SE3InstallHooks(void) {
    if (!gContainerHooked) {
        Class containerCls = objc_getClass(kContainerClassName);
        if (containerCls) {
            SE3SwizzleInstance(containerCls, @selector(intrinsicContentSize),
                               (IMP)se3_container_intrinsicContentSize,
                               (IMP *)&orig_container_intrinsicContentSize, "{CGSize=dd}@:");
            SE3SwizzleInstance(containerCls, @selector(layoutSubviews),
                               (IMP)se3_container_layoutSubviews,
                               (IMP *)&orig_container_layoutSubviews, "v@:");
            gContainerHooked = YES;
        }
    }
    if (!gHostingVCHooked) {
        Class hvcCls = objc_getClass(kHostingVCClassName);
        if (hvcCls) {
            SE3SwizzleInstance(hvcCls, @selector(viewWillLayoutSubviews),
                               (IMP)se3_hostingvc_viewWillLayoutSubviews,
                               (IMP *)&orig_hostingvc_viewWillLayoutSubviews, "v@:");
            gHostingVCHooked = YES;
        }
    }
    if (!gUIViewHooked) {
        SE3SwizzleInstance(UIView.class, @selector(layoutSubviews),
                           (IMP)se3_uiview_layoutSubviews,
                           (IMP *)&orig_uiview_layoutSubviews, "v@:");
        gUIViewHooked = YES;
    }
}

__attribute__((constructor))
static void GeminiSE3BarInit(void) {
    @autoreleasepool {
        NSString *bid = NSBundle.mainBundle.bundleIdentifier;
        if (![bid isEqualToString:@"com.google.gemini"]) return;
        SE3InstallHooks();
        dispatch_async(dispatch_get_main_queue(), ^{
            SE3InstallHooks();
        });
    }
}

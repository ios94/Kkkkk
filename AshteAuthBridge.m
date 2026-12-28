#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kAshteSite = @"https://www.ashtemobile.site";
static NSString *const kAshteTelegram = @"https://t.me/ashtemobile";

static BOOL AshteIsAuthController(UIViewController *vc) {
    if (!vc) return NO;
    NSString *clsName = NSStringFromClass([vc class]) ?: @"";
    NSString *title = vc.title ?: vc.navigationItem.title ?: @"";
    return ([clsName rangeOfString:@"Auth" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [clsName rangeOfString:@"Login" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [title rangeOfString:@"Authentication" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [title rangeOfString:@"iKurd" options:NSCaseInsensitiveSearch].location != NSNotFound);
}

static UIWindow *AshteActiveKeyWindow(void) {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
            if (ws.windows.firstObject) return ws.windows.firstObject;
        }
    }
    return nil;
}

static void AshteTryOpenMenu(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = AshteActiveKeyWindow();
        UIViewController *root = keyWindow.rootViewController;
        if (!root) return;

        if (root.presentedViewController && AshteIsAuthController(root.presentedViewController)) {
            [root dismissViewControllerAnimated:NO completion:nil];
        }

        NSArray<NSString *> *candidates = @[
            @"AshteWelcomeViewController",
            @"MenuViewController",
            @"ModMenuViewController"
        ];

        for (NSString *name in candidates) {
            Class cls = NSClassFromString(name);
            if (cls && [cls isSubclassOfClass:[UIViewController class]] &&
                ![root isKindOfClass:cls] &&
                ![root.presentedViewController isKindOfClass:cls]) {
                UIViewController *menuVC = [[cls alloc] init];
                if (menuVC) {
                    [root presentViewController:menuVC animated:YES completion:nil];
                    break;
                }
            }
        }
    });
}

static void AshteHookPresent(void) {
    Class cls = [UIViewController class];
    SEL sel = @selector(presentViewController:animated:completion:);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^void(UIViewController *self,
                                                UIViewController *vcToPresent,
                                                BOOL flag,
                                                void (^completion)(void)) {
        if (AshteIsAuthController(vcToPresent)) {
            AshteTryOpenMenu();
            if (completion) completion();
            return;
        }
        ((void (*)(id, SEL, UIViewController *, BOOL, id))orig)(self, sel, vcToPresent, flag, completion);
    });
    method_setImplementation(m, hook);
}

static void AshteHookOpenURL(void) {
    Class cls = [UIApplication class];
    SEL sel = @selector(openURL:options:completionHandler:);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^void(UIApplication *self,
                                                NSURL *url,
                                                NSDictionary *opts,
                                                void (^handler)(BOOL)) {
        NSString *s = url.absoluteString ?: @"";
        NSURL *target = url;
        if ([s rangeOfString:@"ikurd" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            target = [NSURL URLWithString:kAshteSite] ?: url;
        } else if ([s containsString:@"t.me/"] && ![s containsString:@"ashtemobile"]) {
            target = [NSURL URLWithString:kAshteTelegram] ?: url;
        }
        ((void (*)(id, SEL, NSURL *, NSDictionary *, id))orig)(self, sel, target, opts, handler);
    });
    method_setImplementation(m, hook);
}

__attribute__((constructor))
static void AshteBypassInit(void) {
    AshteHookPresent();
    AshteHookOpenURL();
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification * _Nonnull note) {
        AshteTryOpenMenu();
    }];
}

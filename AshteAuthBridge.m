#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kAshteSite = @"https://www.ashtemobile.site";
static NSString *const kAshteTelegram = @"https://t.me/ashtemobile";

static BOOL AshteIsAuthVC(UIViewController *vc) {
    if (!vc) return NO;
    NSString *cls = NSStringFromClass([vc class]) ?: @"";
    NSString *title = vc.title ?: vc.navigationItem.title ?: @"";
    return ([cls rangeOfString:@"Auth" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [cls rangeOfString:@"Login" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [title rangeOfString:@"Authentication" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [title rangeOfString:@"iKurd" options:NSCaseInsensitiveSearch].location != NSNotFound);
}

static void AshteDismissAuth(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = nil;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (w.isKeyWindow) { win = w; break; }
                }
                if (!win) win = ws.windows.firstObject;
            }
        }
        UIViewController *root = win.rootViewController;
        if (root.presentedViewController && AshteIsAuthVC(root.presentedViewController)) {
            [root dismissViewControllerAnimated:NO completion:nil];
        }
    });
}

__attribute__((constructor))
static void AshteInit(void) {
    Class cls = [UIViewController class];
    SEL sel = @selector(presentViewController:animated:completion:);
    Method m = class_getInstanceMethod(cls, sel);
    if (m) {
        IMP orig = method_getImplementation(m);
        IMP hook = imp_implementationWithBlock(^void(UIViewController *self,
                                                    UIViewController *vc,
                                                    BOOL flag,
                                                    void (^done)(void)) {
            if (AshteIsAuthVC(vc)) {
                AshteDismissAuth();
                if (done) done();
                return;
            }
            ((void (*)(id, SEL, UIViewController *, BOOL, id))orig)(self, sel, vc, flag, done);
        });
        method_setImplementation(m, hook);
    }

    Class appCls = [UIApplication class];
    SEL urlSel = @selector(openURL:options:completionHandler:);
    Method urlM = class_getInstanceMethod(appCls, urlSel);
    if (urlM) {
        IMP origURL = method_getImplementation(urlM);
        IMP hookURL = imp_implementationWithBlock(^void(UIApplication *self,
                                                       NSURL *url,
                                                       NSDictionary *opts,
                                                       void (^done)(BOOL)) {
            NSString *s = url.absoluteString ?: @"";
            if ([s rangeOfString:@"ikurd" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                url = [NSURL URLWithString:kAshteSite] ?: url;
            } else if ([s containsString:@"t.me/"] && ![s containsString:@"ashtemobile"]) {
                url = [NSURL URLWithString:kAshteTelegram] ?: url;
            }
            ((void (*)(id, SEL, NSURL *, NSDictionary *, id))origURL)(self, urlSel, url, opts, done);
        });
        method_setImplementation(urlM, hookURL);
    }
}

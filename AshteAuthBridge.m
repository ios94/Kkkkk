#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kAshteSite     = @"https://www.ashtemobile.site";
static NSString *const kAshteTelegram = @"https://t.me/ashtemobile";

static BOOL AshteIsAuthAlert(UIViewController *vc) {
    if (![vc isKindOfClass:[UIAlertController class]]) return NO;
    UIAlertController *alert = (UIAlertController *)vc;
    NSString *title = alert.title ?: @"";
    NSString *msg   = alert.message ?: @"";
    NSString *all   = [NSString stringWithFormat:@"%@ %@", title, msg];

    return ([all rangeOfString:@"iOSGods" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [all rangeOfString:@"Sign In Required" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [all rangeOfString:@"iKurd" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [all rangeOfString:@"Authentication" options:NSCaseInsensitiveSearch].location != NSNotFound);
}

static NSURL *AshteRewriteURL(NSURL *url) {
    if (!url) return url;
    NSString *abs = url.absoluteString ?: @"";

    if ([abs rangeOfString:@"iosgods" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [abs rangeOfString:@"ikurd" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return [NSURL URLWithString:kAshteSite] ?: url;
    }
    if ([abs containsString:@"t.me/"] &&
        [abs rangeOfString:@"ashtemobile" options:NSCaseInsensitiveSearch].location == NSNotFound) {
        return [NSURL URLWithString:kAshteTelegram] ?: url;
    }
    return url;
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
        if (AshteIsAuthAlert(vcToPresent)) {
            if (completion) completion();
            return;
        }
        ((void (*)(id, SEL, UIViewController *, BOOL, id))orig)(self, sel, vcToPresent, flag, completion);
    });
    method_setImplementation(m, hook);
}

static void AshteHookWebView(void) {
    Class cls = [WKWebView class];
    SEL sel = @selector(loadRequest:);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^id(WKWebView *self, NSURLRequest *req) {
        NSURLRequest *targetReq = req;
        if (req.URL) {
            NSURL *rewritten = AshteRewriteURL(req.URL);
            if (rewritten && ![rewritten isEqual:req.URL]) {
                NSMutableURLRequest *mReq = [req mutableCopy];
                mReq.URL = rewritten;
                targetReq = mReq;
            }
        }
        id (*origFn)(id, SEL, NSURLRequest *) = (id (*)(id, SEL, NSURLRequest *))orig;
        return origFn(self, sel, targetReq);
    });
    method_setImplementation(m, hook);
}

__attribute__((constructor))
static void AshteAuthBridgeInit(void) {
    AshteHookPresent();
    AshteHookWebView();
}

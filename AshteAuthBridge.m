#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kAshteBrand = @"AshteMobile";
static NSString *const kAshteSite = @"https://www.ashtemobile.site";
static NSString *const kAshteTelegram = @"https://t.me/ashtemobile";

static NSURL *AshteRewriteURL(NSURL *url) {
    if (!url) return url;
    NSString *abs = url.absoluteString;

    if ([abs containsString:@"ikurd.store"] || [abs containsString:@"ikurd"]) {
        return [NSURL URLWithString:kAshteSite];
    }
    if ([abs containsString:@"t.me/"] && ![abs containsString:@"t.me/ashtemobile"]) {
        return [NSURL URLWithString:kAshteTelegram];
    }
    return url;
}

static NSString *AshteInjectScript(void) {
    return @"(function() {"
            "  const brand = 'AshteMobile';"
            "  const site = 'https://www.ashtemobile.site';"
            "  const tg = 'https://t.me/ashtemobile';"
            "  function patch() {"
            "    document.title = document.title.replace(/iKurd Store/gi, brand);"
            "    const walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT);"
            "    let n;"
            "    while ((n = walker.nextNode())) {"
            "      if (/ikurd\\s*store|ikurd\\.store/i.test(n.nodeValue)) {"
            "        n.nodeValue = n.nodeValue"
            "          .replace(/ikurd\\.store/gi, 'www.ashtemobile.site')"
            "          .replace(/iKurd Store/gi, brand);"
            "      }"
            "    }"
            "    document.querySelectorAll('a, button').forEach(el => {"
            "      const txt = (el.textContent || '').trim();"
            "      if (/ikurd/i.test(txt)) {"
            "        el.textContent = txt.replace(/ikurd\\.store/gi, 'ashtemobile.site').replace(/iKurd Store/gi, brand);"
            "      }"
            "      if (el.href && /ikurd/i.test(el.href)) {"
            "        el.href = site;"
            "      }"
            "      if (el.href && /t\\.me\\//i.test(el.href) && !/ashtemobile/i.test(el.href)) {"
            "        el.href = tg;"
            "      }"
            "    });"
            "  }"
            "  patch();"
            "  new MutationObserver(patch).observe(document.documentElement, { childList: true, subtree: true });"
            "})();";
}

static void AshteSwizzleLoadRequest(void) {
    Class cls = [WKWebView class];
    SEL origSel = @selector(loadRequest:);
    Method origMethod = class_getInstanceMethod(cls, origSel);
    if (!origMethod) return;

    IMP origIMP = method_getImplementation(origMethod);
    IMP newIMP = imp_implementationWithBlock(^void(WKWebView *self, NSURLRequest *req) {
        NSMutableURLRequest *mReq = [req mutableCopy];
        NSURL *rewritten = AshteRewriteURL(mReq.URL);
        if (rewritten) {
            mReq.URL = rewritten;
        }
        ((void (*)(id, SEL, NSURLRequest *))origIMP)(self, origSel, mReq);
    });
    method_setImplementation(origMethod, newIMP);
}

static void AshteSwizzleInitWithFrameConfig(void) {
    Class cls = [WKWebView class];
    SEL origSel = @selector(initWithFrame:configuration:);
    Method origMethod = class_getInstanceMethod(cls, origSel);
    if (!origMethod) return;

    IMP origIMP = method_getImplementation(origMethod);
    IMP newIMP = imp_implementationWithBlock(^WKWebView *(WKWebView *self, CGRect frame, WKWebViewConfiguration *config) {
        WKWebViewConfiguration *cfg = config ? [config copy] : [[WKWebViewConfiguration alloc] init];
        if (!cfg.userContentController) {
            cfg.userContentController = [[WKUserContentController alloc] init];
        }
        WKUserScript *script = [[WKUserScript alloc] initWithSource:AshteInjectScript()
                                                     injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
                                                  forMainFrameOnly:NO];
        [cfg.userContentController addUserScript:script];
        return ((WKWebView *(*)(id, SEL, CGRect, WKWebViewConfiguration *))origIMP)(self, origSel, frame, cfg);
    });
    method_setImplementation(origMethod, newIMP);
}

__attribute__((constructor))
static void AshteAuthBridgeInit(void) {
    AshteSwizzleLoadRequest();
    AshteSwizzleInitWithFrameConfig();
}

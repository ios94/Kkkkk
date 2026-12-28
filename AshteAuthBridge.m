#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *const kAshteBrand    = @"AshteMobile";
static NSString *const kAshteSite     = @"https://www.ashtemobile.site";
static NSString *const kAshteTelegram = @"https://t.me/ashtemobile";

static NSURL *AshteRewriteURL(NSURL *url) {
    if (!url) return url;
    NSString *abs = url.absoluteString ?: @"";

    if ([abs rangeOfString:@"ikurd" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return [NSURL URLWithString:kAshteSite] ?: url;
    }
    if ([abs containsString:@"t.me/"] &&
        [abs rangeOfString:@"ashtemobile" options:NSCaseInsensitiveSearch].location == NSNotFound) {
        return [NSURL URLWithString:kAshteTelegram] ?: url;
    }
    return url;
}

static NSString *AshteInjectScript(void) {
    return @"(function() {"
            "  const brand = 'AshteMobile';"
            "  const site = 'https://www.ashtemobile.site';"
            "  const tg = 'https://t.me/ashtemobile';"
            "  function patch() {"
            "    try {"
            "      document.title = (document.title || '').replace(/iKurd Store/gi, brand);"
            "      const root = document.body || document.documentElement;"
            "      if (!root) return;"
            "      const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);"
            "      let n;"
            "      while ((n = walker.nextNode())) {"
            "        if (n.nodeValue && /ikurd\\s*store|ikurd\\.store/i.test(n.nodeValue)) {"
            "          n.nodeValue = n.nodeValue"
            "            .replace(/ikurd\\.store/gi, 'www.ashtemobile.site')"
            "            .replace(/iKurd Store/gi, brand);"
            "        }"
            "      }"
            "      document.querySelectorAll('a, button').forEach(el => {"
            "        const txt = (el.textContent || '').trim();"
            "        if (/ikurd/i.test(txt)) {"
            "          el.textContent = txt.replace(/ikurd\\.store/gi, 'ashtemobile.site').replace(/iKurd Store/gi, brand);"
            "        }"
            "        if (el.href && /ikurd/i.test(el.href)) el.href = site;"
            "        if (el.href && /t\\.me\\//i.test(el.href) && !/ashtemobile/i.test(el.href)) el.href = tg;"
            "      });"
            "    } catch (e) {}"
            "  }"
            "  patch();"
            "  if (document.documentElement) {"
            "    new MutationObserver(patch).observe(document.documentElement, { childList: true, subtree: true });"
            "  }"
            "})();";
}

static void AshteAttachScriptToWebView(WKWebView *webView) {
    if (![webView isKindOfClass:[WKWebView class]]) return;
    WKUserContentController *ucc = webView.configuration.userContentController;
    if (!ucc) return;

    NSString *marker = @"ashte_auth_bridge_injected";
    if ([ucc.userScripts valueForKeyPath:@"source"] &&
        [[ucc.userScripts valueForKeyPath:@"source"] containsObject:marker]) {
        return;
    }

    NSString *wrapped = [NSString stringWithFormat:@"/* %@ */\n%@", marker, AshteInjectScript()];
    WKUserScript *script = [[WKUserScript alloc] initWithSource:wrapped
                                                 injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
                                              forMainFrameOnly:NO];
    [ucc addUserScript:script];
}

static void AshteHookWebView(void) {
    Class cls = [WKWebView class];

    SEL loadSel = @selector(loadRequest:);
    Method loadMethod = class_getInstanceMethod(cls, loadSel);
    if (loadMethod) {
        IMP origIMP = method_getImplementation(loadMethod);
        IMP newIMP = imp_implementationWithBlock(^id(WKWebView *self, NSURLRequest *req) {
            AshteAttachScriptToWebView(self);
            NSURLRequest *targetReq = req;
            if (req.URL) {
                NSURL *rewritten = AshteRewriteURL(req.URL);
                if (rewritten && ![rewritten isEqual:req.URL]) {
                    NSMutableURLRequest *mReq = [req mutableCopy];
                    mReq.URL = rewritten;
                    targetReq = mReq;
                }
            }
            id (*origFn)(id, SEL, NSURLRequest *) = (id (*)(id, SEL, NSURLRequest *))origIMP;
            return origFn(self, loadSel, targetReq);
        });
        method_setImplementation(loadMethod, newIMP);
    }
}

__attribute__((constructor))
static void AshteAuthBridgeInit(void) {
    AshteHookWebView();
}

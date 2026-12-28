#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <Security/Security.h>
#import <objc/runtime.h>

// MARK: - Models & Bridge Helpers

@interface JulbStoredSession : NSObject
@property (nonatomic, copy) NSString *sessionStart;
@property (nonatomic, copy) NSString *julAPH;
@property (nonatomic, copy) NSString *julAPUSH;
@end

@implementation JulbStoredSession
@end

// MARK: - AuthWebViewController (Objective-C)

@interface JulbAuthWebViewController : UIViewController <WKNavigationDelegate>
@property (nonatomic, strong) NSURL *targetURL;
@property (nonatomic, copy) void (^completionHandler)(NSURL * _Nullable);
@property (nonatomic, strong) WKWebView *webView;
- (instancetype)initWithURL:(NSURL *)url completion:(void (^)(NSURL * _Nullable))completion;
@end

@implementation JulbAuthWebViewController

- (instancetype)initWithURL:(NSURL *)url completion:(void (^)(NSURL * _Nullable))completion {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _targetURL = url;
        _completionHandler = [completion copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Auth Web";
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                               target:self
                               action:@selector(closeTapped)];

    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    self.webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.webView.navigationDelegate = self;
    [self.view addSubview:self.webView];

    if (self.targetURL) {
        [self.webView loadRequest:[NSURLRequest requestWithURL:self.targetURL]];
    }
}

- (void)closeTapped {
    void (^done)(NSURL * _Nullable) = self.completionHandler;
    [self dismissViewControllerAnimated:YES completion:^{
        if (done) done(nil);
    }];
}

- (void)webView:(WKWebView *)webView
decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *url = navigationAction.request.URL;
    if (url && ![url.scheme isEqualToString:@"http"] && ![url.scheme isEqualToString:@"https"]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    decisionHandler(WKNavigationActionPolicyAllow);
}

@end

// MARK: - Direct Menu ViewController (No Login Required)

@interface JulbMenuViewController : UIViewController
- (void)openAuthWebView;
@end

@implementation JulbMenuViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"AshteMobile • Julb";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                               target:self
                               action:@selector(closeMenu)];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = @"مێنیوی Julb چالاک کرا";
    titleLabel.font = [UIFont boldSystemFontOfSize:22];
    titleLabel.textAlignment = NSTextAlignmentCenter;

    UILabel *subLabel = [[UILabel alloc] init];
    subLabel.text = @"داوای چوونە ژوورەوە و پشکنینی واژوو لابراوە و دایەلۆگەکە بە شێوەی ڕاستەوخۆ کرایەوە.";
    subLabel.font = [UIFont systemFontOfSize:14];
    subLabel.textColor = [UIColor secondaryLabelColor];
    subLabel.textAlignment = NSTextAlignmentCenter;
    subLabel.numberOfLines = 0;

    UIButton *webBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [webBtn setTitle:@"کردنەوەی AuthWebViewController" forState:UIControlStateNormal];
    webBtn.backgroundColor = [UIColor systemBlueColor];
    [webBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    webBtn.layer.cornerRadius = 12;
    webBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [webBtn.heightAnchor constraintEqualToConstant:46].active = YES;
    [webBtn addTarget:self action:@selector(openAuthWebView) forControlEvents:UIControlEventTouchUpInside];

    [stack addArrangedSubview:titleLabel];
    [stack addArrangedSubview:subLabel];
    [stack addArrangedSubview:webBtn];

    [self.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24]
    ]];
}

- (void)closeMenu {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)openAuthWebView {
    NSURL *url = [NSURL URLWithString:@"https://ashtemobile.site/"];
    JulbAuthWebViewController *vc = [[JulbAuthWebViewController alloc] initWithURL:url completion:nil];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [self presentViewController:nav animated:YES completion:nil];
}

@end

// MARK: - AshteAuthBridge (Direct Menu / Bypass Login)

@interface AshteAuthBridge : NSObject
+ (UIViewController *)topViewController;
+ (void)presentMenuDirect;
+ (void)signatureResponseWithPayload:(NSDictionary *)payload
                          completion:(void (^)(BOOL valid, NSString *token, NSError * _Nullable error))completion;
@end

@implementation AshteAuthBridge

+ (UIViewController *)topViewController {
    UIViewController *root = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] &&
            scene.activationState == UISceneActivationStateForegroundActive) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) {
                    root = w.rootViewController;
                    break;
                }
            }
            if (!root && ws.windows.count > 0) {
                root = ws.windows.firstObject.rootViewController;
            }
            break;
        }
    }
    while (root.presentedViewController) {
        root = root.presentedViewController;
    }
    if ([root isKindOfClass:[UINavigationController class]]) {
        return ((UINavigationController *)root).visibleViewController;
    }
    if ([root isKindOfClass:[UITabBarController class]]) {
        return ((UITabBarController *)root).selectedViewController;
    }
    return root;
}

+ (void)presentMenuDirect {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *host = [self topViewController];
        if (!host) return;
        JulbMenuViewController *menu = [[JulbMenuViewController alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:menu];
        nav.modalPresentationStyle = UIModalPresentationPageSheet;
        [host presentViewController:nav animated:YES completion:nil];
    });
}

+ (void)signatureResponseWithPayload:(NSDictionary *)payload
                          completion:(void (^)(BOOL valid, NSString *token, NSError * _Nullable error))completion {
    [self presentMenuDirect];
    if (completion) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(YES, @"BYPASSED", nil);
        });
    }
}

@end

// MARK: - Constructor Entry

__attribute__((constructor))
static void AshteAuthBridgeInit(void) {
    // ئەگەر دەتەوێت لە کاتی لۆدبوونی dylib ڕاستەوخۆ مێنیوەکە بکرێتەوە، ئەم دێڕە چالاک بهێڵە:
    // dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
    //     [AshteAuthBridge presentMenuDirect];
    // });
}

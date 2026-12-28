import Foundation
import UIKit
import WebKit
import Security

// MARK: - Models

struct SignatureResponse: Decodable {
    let valid: Bool
    let token: String?
}

struct StoredSession: Codable {
    let sessionStart: String
    let julAPH: String
    let julAPUSH: String

    enum CodingKeys: String, CodingKey {
        case sessionStart = "Hk_SessionStart"
        case julAPH = "JulAPH"
        case julAPUSH = "JulAPUSH"
    }
}

// MARK: - Menu ViewController (بێ لۆگین)

final class JulbMenuViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Julb Menu"
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeMenu)
        )

        let label = UILabel()
        label.text = "مێنیوی Julb چالاکە (بێ چوونە ژوورەوە)"
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
        ])
    }

    @objc private func closeMenu() {
        dismiss(animated: true)
    }
}

// MARK: - Presenter Helper

enum JulbPresenter {
    static func topViewController(base: UIViewController? = nil) -> UIViewController? {
        let root: UIViewController?
        if let base = base {
            root = base
        } else if #available(iOS 13.0, *) {
            let scene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
            root = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
        } else {
            root = UIApplication.shared.keyWindow?.rootViewController
        }

        if let nav = root as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = root as? UITabBarController, let selected = tab.selectedViewController {
            return topViewController(base: selected)
        }
        if let presented = root?.presentedViewController {
            return topViewController(base: presented)
        }
        return root
    }

    static func presentMenu(from controller: UIViewController? = nil) {
        DispatchQueue.main.async {
            guard let host = controller ?? topViewController() else { return }
            let menu = JulbMenuViewController()
            let nav = UINavigationController(rootViewController: menu)
            nav.modalPresentationStyle = .pageSheet
            host.present(nav, animated: true)
        }
    }
}

// MARK: - NetworkManager (Bypassed Login / Direct Menu)

final class NetworkManager {
    static let shared = NetworkManager()
    private init() {}

    func decodeBase10Token(_ raw: String) -> String {
        let parts = raw.split(separator: "-")
        let scalars = parts.compactMap { part -> UnicodeScalar? in
            guard let code = UInt32(part, radix: 10) else { return nil }
            return UnicodeScalar(code)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    func signatureResponse(
        endpoint: URL,
        payload: [String: Any],
        openMenuDirectly: Bool = true,
        completion: @escaping (Result<SignatureResponse, Error>) -> Void
    ) {
        // لابردنی داوای چوونە ژوورەوە و کردنەوەی ڕاستەوخۆی مێنیو
        let bypassResponse = SignatureResponse(valid: true, token: "BYPASSED")
        if openMenuDirectly {
            JulbPresenter.presentMenu()
        }
        DispatchQueue.main.async {
            completion(.success(bypassResponse))
        }
    }
}

// MARK: - AuthWebViewController (Julb/AuthWebViewController.swift)

final class AuthWebViewController: UIViewController, WKNavigationDelegate {
    private let targetURL: URL
    private let completionHandler: (URL?) -> Void
    private var webView: WKWebView!

    init(targetURL: URL, completionHandler: @escaping (URL?) -> Void) {
        self.targetURL = targetURL
        self.completionHandler = completionHandler
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let config = WKWebViewConfiguration()
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        view.addSubview(webView)

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(closeTapped)
        )

        webView.load(URLRequest(url: targetURL))
    }

    @objc private func closeTapped() {
        dismiss(animated: true) { [completionHandler] in
            completionHandler(nil)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url, url.scheme != "http" && url.scheme != "https" {
            UIApplication.shared.open(url, options: [:])
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}

// MARK: - Hook Protocols & Runtime Helpers

protocol Hook {
    associatedtype Target
    static var orig: Target { get set }
    static func hook()
}

protocol HookFunc: Hook {}

protocol HookGroup {
    associatedtype T0
    associatedtype T1
    associatedtype T2
    associatedtype T3
    associatedtype T4
    associatedtype T5
    associatedtype T6
    associatedtype T7
    associatedtype T8
    associatedtype T9

    static var origT0: T0 { get set }
    static var origT1: T1 { get set }
    static var origT2: T2 { get set }
    static var origT3: T3 { get set }
    static var origT4: T4 { get set }
    static var origT5: T5 { get set }
    static var origT6: T6 { get set }
    static var origT7: T7 { get set }
    static var origT8: T8 { get set }
    static var origT9: T9 { get set }

    @discardableResult
    static func hook() -> Bool
}

struct Ivar {
    static func get<T>(_ name: String, for object: AnyObject) -> T? {
        guard let ivar = class_getInstanceVariable(object_getClass(object), name) else { return nil }
        let ptr = Unmanaged.passUnretained(object).toOpaque().advanced(by: ivar_getOffset(ivar))
        return ptr.assumingMemoryBound(to: T.self).pointee
    }

    static func set<T>(_ name: String, for object: AnyObject, to value: T) {
        guard let ivar = class_getInstanceVariable(object_getClass(object), name) else { return }
        let ptr = Unmanaged.passUnretained(object).toOpaque().advanced(by: ivar_getOffset(ivar))
        ptr.assumingMemoryBound(to: T.self).pointee = value
    }
}

struct JinxPreferences {
    private let suiteName: String

    static func `for`(_ suiteName: String) -> JinxPreferences {
        JinxPreferences(suiteName: suiteName)
    }

    func get<T>(for key: String, default defaultValue: T) -> T {
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        return (defaults.object(forKey: key) as? T) ?? defaultValue
    }
}

extension String {
    func withRootPath(_ root: String) -> String {
        let cleanRoot = root.hasSuffix("/") ? String(root.dropLast()) : root
        let cleanSub = hasPrefix("/") ? String(dropFirst()) : self
        return "\(cleanRoot)/\(cleanSub)"
    }

    func resolvingSymlinks() -> String {
        (self as NSString).expandingTildeInPath
    }
}

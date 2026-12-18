import UIKit
import WebKit
import CoreLocation

// Plain UIKit shell for maximum sideload/LiveContainer compatibility.
// No SwiftUI, no iOS 26-only APIs. Deployment target iOS 16.

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = ViewController()
        window.overrideUserInterfaceStyle = .dark
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, CLLocationManagerDelegate {
    private var webView: WKWebView!
    private var loadingView: UIView!
    private var progressView: UIProgressView!
    private var reloadButton: UIButton!
    private var progressObservation: NSKeyValueObservation?
    private var didHideLoading = false

    private let locationManager = CLLocationManager()
    private var didReloadForLocationGrant = false

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.027, green: 0.078, blue: 0.149, alpha: 1)
        setupWebView()
        setupLoadingView()
        setupReloadButton()
        loadBundledGame()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        locationManager.delegate = self
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
    }

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // Persistent store so the on-phone save survives relaunches.
        config.websiteDataStore = .default()

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false
        view.addSubview(webView)

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            DispatchQueue.main.async {
                self?.progressView?.progress = Float(max(0.08, min(1, webView.estimatedProgress)))
            }
        }
    }

    private func setupLoadingView() {
        loadingView = UIView(frame: view.bounds)
        loadingView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        loadingView.backgroundColor = view.backgroundColor

        let logo = UIImageView(image: UIImage(named: "Logo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = "Local on the 8s"
        title.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        let subtitle = UILabel()
        subtitle.text = "Checking your local sky…"
        subtitle.font = UIFont.systemFont(ofSize: 15)
        subtitle.textColor = UIColor.white.withAlphaComponent(0.65)
        subtitle.textAlignment = .center
        subtitle.translatesAutoresizingMaskIntoConstraints = false

        progressView = UIProgressView(progressViewStyle: .default)
        progressView.progressTintColor = UIColor(red: 1.0, green: 0.72, blue: 0.11, alpha: 1)
        progressView.trackTintColor = UIColor.white.withAlphaComponent(0.15)
        progressView.progress = 0.08
        progressView.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [logo, title, subtitle, progressView])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        loadingView.addSubview(stack)
        view.addSubview(loadingView)

        NSLayoutConstraint.activate([
            logo.widthAnchor.constraint(equalToConstant: 200),
            logo.heightAnchor.constraint(equalToConstant: 200),
            progressView.widthAnchor.constraint(equalToConstant: 200),
            stack.centerXAnchor.constraint(equalTo: loadingView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: loadingView.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: loadingView.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: loadingView.trailingAnchor, constant: -28)
        ])
    }

    private func setupReloadButton() {
        reloadButton = UIButton(type: .system)
        reloadButton.setImage(UIImage(systemName: "arrow.clockwise"), for: .normal)
        reloadButton.tintColor = .white
        reloadButton.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        reloadButton.layer.cornerRadius = 23
        reloadButton.accessibilityLabel = "Reload"
        reloadButton.alpha = 0
        reloadButton.translatesAutoresizingMaskIntoConstraints = false
        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)
        view.addSubview(reloadButton)
        NSLayoutConstraint.activate([
            reloadButton.widthAnchor.constraint(equalToConstant: 46),
            reloadButton.heightAnchor.constraint(equalToConstant: 46),
            reloadButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            reloadButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10)
        ])
    }

    @objc private func reloadTapped() {
        didHideLoading = false
        loadingView.alpha = 1
        loadingView.isHidden = false
        reloadButton.alpha = 0
        webView.reload()
    }

    private func loadBundledGame() {
        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Resources")
            ?? Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            webView.loadHTMLString(
                "<body style='background:#0a0a0c;color:#fff;font-family:-apple-system;text-align:center;padding-top:40vh'>Local on the 8s</body>",
                baseURL: nil
            )
        }
    }

    private func hideLoading() {
        guard !didHideLoading else { return }
        didHideLoading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self = self else { return }
            UIView.animate(withDuration: 0.35, animations: {
                self.loadingView.alpha = 0
                self.reloadButton.alpha = 1
            }, completion: { _ in
                self.loadingView.isHidden = true
            })
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        progressView.progress = 1
        hideLoading()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        hideLoading()
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        hideLoading()
    }

    // External http(s) links open in Safari; bundled file pages stay in-app.
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if url.isFileURL || url.scheme == "about" || url.scheme == "data" {
            decisionHandler(.allow)
        } else if url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url,
           url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url)
        }
        return nil
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // If permission is granted after first load, reload once so
        // navigator.geolocation in the bundle can use it. Denied is fine:
        // the bundle falls back to Orange City / search.
        let status = manager.authorizationStatus
        if (status == .authorizedWhenInUse || status == .authorizedAlways),
           !didReloadForLocationGrant, didHideLoading {
            didReloadForLocationGrant = true
            webView.reload()
        }
    }

}

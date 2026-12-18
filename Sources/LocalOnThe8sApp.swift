import SwiftUI
import WebKit
import CoreLocation

@main
struct LocalOnThe8sApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Liquid Glass helpers (iOS 26+ glass, material fallback below)

private struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat = 28
    var interactive: Bool = false

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                content.glassEffect(.regular.interactive(),
                                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                content.glassEffect(.regular,
                                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            content
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
                )
        }
    }
}

private extension View {
    func glassSurface(cornerRadius: CGFloat = 28, interactive: Bool = false) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, interactive: interactive))
    }
}

// MARK: - Web view state + location authorization
//
// WKWebView has no public WKUIDelegate hook for geolocation: WebKit serves
// navigator.geolocation from the app's own CoreLocation authorization, gated
// by NSLocationWhenInUseUsageDescription in Info.plist. So the app requests
// when-in-use authorization itself on first launch (only while the status is
// still not determined). If the user grants it after the page already tried
// and failed, reload once so the page can pick up the real location.

final class WebViewModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var isLoading = true
    @Published var progress: Double = 0
    weak var webView: WKWebView?

    private let locationManager = CLLocationManager()
    private var didRequestAuthorization = false
    private var didReloadAfterAuthorization = false

    override init() {
        super.init()
        locationManager.delegate = self
    }

    func reload() {
        isLoading = true
        webView?.reload()
    }

    /// Ask for location permission once, only if iOS hasn't decided yet.
    func requestLocationAuthorizationIfNeeded() {
        guard locationManager.authorizationStatus == .notDetermined else { return }
        didRequestAuthorization = true
        locationManager.requestWhenInUseAuthorization()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        guard didRequestAuthorization,
              !didReloadAfterAuthorization,
              status == .authorizedWhenInUse || status == .authorizedAlways
        else { return }
        didReloadAfterAuthorization = true
        // Only reload if the first load already finished without a location;
        // if the page is still loading it will see the grant on its own.
        if !isLoading {
            reload()
        }
    }
}

// MARK: - Root view

struct ContentView: View {
    @StateObject private var model = WebViewModel()

    var body: some View {
        ZStack {
            // Deep-navy backdrop behind everything, matching the launch screen.
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.16, blue: 0.32),
                         Color(red: 0.03, green: 0.08, blue: 0.16),
                         Color(red: 0.01, green: 0.04, blue: 0.09)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            WeatherWebView(model: model)
                .ignoresSafeArea()

            // Floating glass chrome: reload button, safe-area correct.
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    reloadButton
                }
            }
            .padding(.trailing, 16)
            .padding(.bottom, 10)
            .opacity(model.isLoading ? 0 : 1)
            .animation(.easeInOut(duration: 0.35), value: model.isLoading)

            if model.isLoading {
                LoadingView(progress: model.progress)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: model.isLoading)
        .statusBarHidden(false)
        .onAppear {
            model.requestLocationAuthorizationIfNeeded()
        }
    }

    @ViewBuilder
    private var reloadButton: some View {
        let button = Button {
            model.reload()
        } label: {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
        }
        .accessibilityLabel("Reload")

        if #available(iOS 26.0, *) {
            GlassEffectContainer {
                button.glassEffect(.regular.interactive(), in: Circle())
            }
        } else {
            button.glassSurface(cornerRadius: 23, interactive: true)
        }
    }
}

// MARK: - Glass loading screen

struct LoadingView: View {
    var progress: Double

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.20, blue: 0.40),
                         Color(red: 0.03, green: 0.08, blue: 0.16),
                         Color(red: 0.01, green: 0.04, blue: 0.09)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Soft sky-blue glow behind the glass card.
            Circle()
                .fill(Color(red: 0.05, green: 0.55, blue: 1.0).opacity(0.32))
                .frame(width: 340, height: 340)
                .blur(radius: 90)

            VStack(spacing: 22) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 210, height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)

                VStack(spacing: 6) {
                    Text("Local on the 8s")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Checking your local sky…")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                }

                // Glass progress capsule.
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.14))
                        Capsule()
                            .fill(LinearGradient(colors: [.orange, .cyan],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(14, geo.size.width * min(max(progress, 0.08), 1)))
                            .animation(.easeInOut(duration: 0.25), value: progress)
                    }
                }
                .frame(width: 200, height: 7)
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 38)
            .glassSurface(cornerRadius: 36)
            .padding(.horizontal, 28)
        }
    }
}

// MARK: - WKWebView wrapper

struct WeatherWebView: UIViewRepresentable {
    @ObservedObject var model: WebViewModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // Persistent website data store so saved places/settings survive relaunches.
        config.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false
        model.webView = webView

        context.coordinator.observe(webView)

        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Resources")
            ?? Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            webView.loadHTMLString(
                "<body style='background:#071426;color:#fff;font-family:-apple-system;text-align:center;padding-top:40vh'>Local on the 8s</body>",
                baseURL: nil
            )
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let model: WebViewModel
        private var progressObservation: NSKeyValueObservation?

        init(model: WebViewModel) { self.model = model }

        func observe(_ webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, change in
                guard let value = change.newValue else { return }
                DispatchQueue.main.async { self?.model.progress = value }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.model.progress = 1
                // Brief beat so the glass loading card fades smoothly, not abruptly.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    self.model.isLoading = false
                }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.model.isLoading = false }
        }

        func webView(_ webView: WKWebView,
                     didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            DispatchQueue.main.async { self.model.isLoading = false }
        }

        // External http(s) links open in Safari; bundled file pages stay in-app.
        // (Weather data itself is fetched by the page over https, not navigated to.)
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

        // target="_blank" links also go to Safari.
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
    }
}

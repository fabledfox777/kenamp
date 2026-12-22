import UIKit
import WebKit

/// The whole app: one full-screen web view showing the KenAMP page, with a
/// plain retry screen when the page cannot load (PC off, phone off the home
/// network or Tailscale).
final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {

    private var webView: WKWebView!
    private var errorView: UIView!
    private var errorLabel: UILabel!
    private var spinner: UIActivityIndicatorView!
    private var didRouteOnAppear = false
    private var loadingObservation: NSKeyValueObservation?
    private var terminationTimes: [Date] = []
    private let nowPlayingBridge = NowPlayingBridge()

    private var baseURL: URL? {
        guard let text = UserDefaults.standard.string(forKey: SetupViewController.defaultsKey) else {
            return nil
        }
        return URL(string: text)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        buildWebView()
        nowPlayingBridge.installRemoteCommands()
        buildErrorView()
        buildSpinner()
        installEscapeGesture()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Route on first appearance only. Presenting the setup screen from
        // viewDidLoad silently fails because the view is not yet in the
        // window hierarchy, which left a blank white web view on first run.
        guard !didRouteOnAppear else { return }
        didRouteOnAppear = true
        if baseURL == nil {
            showSetup()
        } else {
            loadKenAMP()
        }
    }

    // MARK: - Web view

    private func buildWebView() {
        let config = WKWebViewConfiguration()
        // Let the page play audio and video inline, and start playback
        // without an extra tap inside the web view.
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // The page posts now-playing state to this handler; the bridge
        // writes it into the system Now Playing center natively.
        nowPlayingBridge.attach(to: config)

        webView = WKWebView(frame: .zero, configuration: config)
        nowPlayingBridge.webView = webView
        webView.navigationDelegate = self
        webView.uiDelegate = self
        // Paint black while loading so a slow load does not look like the
        // blank white page a broken build would show.
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.scrollView.backgroundColor = .black
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        loadingObservation = webView.observe(\.isLoading, options: [.new]) { [weak self] _, change in
            let loading = change.newValue ?? false
            DispatchQueue.main.async {
                if loading {
                    self?.spinner.startAnimating()
                } else {
                    self?.spinner.stopAnimating()
                }
            }
        }
    }

    private func buildSpinner() {
        spinner = UIActivityIndicatorView(style: .large)
        spinner.color = .white
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    /// Escape hatch: a triple-tap anywhere opens the address screen, so a
    /// wrong-but-working address (another service on the PC answering on a
    /// mistyped port) can never strand the user with no way back.
    private func installEscapeGesture() {
        let tripleTap = UITapGestureRecognizer(target: self, action: #selector(escapeTapped))
        tripleTap.numberOfTapsRequired = 3
        tripleTap.cancelsTouchesInView = false
        // The web view's own tap recognizers must not starve this one.
        tripleTap.delegate = self
        view.addGestureRecognizer(tripleTap)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }

    @objc private func escapeTapped() {
        hideError()
        showSetup()
    }

    private func loadKenAMP() {
        guard let baseURL else {
            showSetup()
            return
        }
        hideError()
        AppDelegate.configureAudioSession()
        webView.load(URLRequest(url: baseURL))
    }

    // MARK: - Setup and error screens

    private func showSetup() {
        let setup = SetupViewController()
        setup.onSave = { [weak self, weak setup] in
            setup?.dismiss(animated: true) {
                self?.loadKenAMP()
            }
        }
        setup.modalPresentationStyle = .fullScreen
        present(setup, animated: false)
    }

    private func buildErrorView() {
        errorView = UIView()
        errorView.backgroundColor = .systemBackground
        errorView.translatesAutoresizingMaskIntoConstraints = false
        errorView.isHidden = true

        errorLabel = UILabel()
        errorLabel.font = .preferredFont(forTextStyle: .body)
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center

        let retryButton = UIButton(type: .system)
        retryButton.setTitle("Try Again", for: .normal)
        retryButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        let changeButton = UIButton(type: .system)
        changeButton.setTitle("Change Address", for: .normal)
        changeButton.addTarget(self, action: #selector(changeAddressTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [errorLabel, retryButton, changeButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        errorView.addSubview(stack)
        view.addSubview(errorView)
        NSLayoutConstraint.activate([
            errorView.topAnchor.constraint(equalTo: view.topAnchor),
            errorView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            errorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            errorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.leadingAnchor.constraint(equalTo: errorView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: errorView.trailingAnchor, constant: -24),
            stack.centerYAnchor.constraint(equalTo: errorView.centerYAnchor)
        ])
    }

    private func showError(_ message: String) {
        errorLabel.text = message
        errorView.isHidden = false
        view.bringSubviewToFront(errorView)
    }

    private func hideError() {
        errorView.isHidden = true
    }

    @objc private func retryTapped() {
        loadKenAMP()
    }

    @objc private func changeAddressTapped() {
        hideError()
        showSetup()
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        hideError()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // A cancelled load is just a newer load replacing this one; it is
        // not a failure and must not flash the error screen.
        if (error as NSError).code == NSURLErrorCancelled { return }
        showError("KenAMP did not load. The PC may be off, or the phone may not be on your home network or Tailscale right now. If it keeps failing, check Settings, Privacy & Security, Local Network, and make sure KenAMP is allowed.")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        showError("KenAMP stopped loading partway. The PC may be off, or the phone may not be on your home network or Tailscale right now. If it keeps failing, check Settings, Privacy & Security, Local Network, and make sure KenAMP is allowed.")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS killed the page renderer (common for long-lived player pages).
        // Reload rather than leaving a dead white screen, but stop after
        // repeated terminations in a short window so a page that reliably
        // kills its renderer shows an error instead of looping forever.
        let now = Date()
        terminationTimes = terminationTimes.filter { now.timeIntervalSince($0) < 30 }
        if terminationTimes.count >= 2 {
            terminationTimes.removeAll()
            showError("KenAMP kept closing. Tap Try Again.")
            return
        }
        terminationTimes.append(now)
        loadKenAMP()
    }

    /// An HTTP error status on the main page means something answered at
    /// that address but it was not KenAMP (a mistyped port can reach the PC
    /// dashboard or Navidrome itself). Treat it as a failed load so the
    /// error screen, and its Change Address button, appear.
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.isForMainFrame,
           let http = navigationResponse.response as? HTTPURLResponse,
           http.statusCode >= 400 {
            decisionHandler(.cancel)
            showError("That address answered, but not with the KenAMP page (HTTP \(http.statusCode)). Check the address: it should end in :8081.")
            return
        }
        decisionHandler(.allow)
    }

    /// Navigation rule, kept deliberately simple:
    /// - Anything on the KenAMP server itself stays in the web view.
    /// - A tapped link to any other site opens in Safari instead.
    /// - Everything else (redirects, subframes, page assets) is allowed.
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if let baseURL, Self.sameOrigin(url, baseURL) {
            decisionHandler(.allow)
            return
        }
        if navigationAction.navigationType == .linkActivated {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // MARK: - WKUIDelegate

    /// Links that ask for a new window (target="_blank" or window.open)
    /// arrive here, not in the navigation policy. Without a UI delegate
    /// WebKit drops them silently and the tap looks dead. Follow the same
    /// rule as ordinary links: KenAMP's own pages load in this web view,
    /// anything else opens in Safari.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if let baseURL, Self.sameOrigin(url, baseURL) {
            webView.load(navigationAction.request)
        } else {
            UIApplication.shared.open(url)
        }
        return nil
    }

    private static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        return a.scheme?.lowercased() == b.scheme?.lowercased()
            && a.host?.lowercased() == b.host?.lowercased()
            && effectivePort(a) == effectivePort(b)
    }

    private static func effectivePort(_ url: URL) -> Int? {
        if let port = url.port { return port }
        switch url.scheme?.lowercased() {
        case "http": return 80
        case "https": return 443
        default: return nil
        }
    }
}

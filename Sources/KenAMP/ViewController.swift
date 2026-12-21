import UIKit
import WebKit

/// The whole app: one full-screen web view showing the KenAMP page, with a
/// plain retry screen when the page cannot load (PC off, phone off the home
/// network or Tailscale).
final class ViewController: UIViewController, WKNavigationDelegate {

    private var webView: WKWebView!
    private var errorView: UIView!
    private var errorLabel: UILabel!
    private var didRouteOnAppear = false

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
        buildErrorView()
    }

    override func viewDidAppear(_ animated: Bool ) {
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

        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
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
        showError("KenAMP did not load. The PC may be off, or the phone may not be on your home network or Tailscale right now.")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError("KenAMP stopped loading partway. The PC may be off, or the phone may not be on your home network or Tailscale right now.")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS killed the page renderer (common for long-lived player pages).
        // Reload rather than leaving a dead white screen.
        loadKenAMP()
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

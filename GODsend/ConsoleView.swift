import SwiftUI
import UIKit
import WebKit

/// The GODsend web console, full screen.
struct ConsoleView: UIViewControllerRepresentable {
    let url: URL
    let onChangeServer: () -> Void

    func makeUIViewController(context: Context) -> ConsoleViewController {
        ConsoleViewController(url: url, onChangeServer: onChangeServer)
    }

    func updateUIViewController(_ controller: ConsoleViewController, context: Context) {}
}

final class ConsoleViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private let startURL: URL
    private let onChangeServer: () -> Void
    private var webView: WKWebView!
    private let refresh = UIRefreshControl()
    private let errorView = UIStackView()
    private let errorLabel = UILabel()
    private var downloadPaths: [ObjectIdentifier: URL] = [:]

    static let background = UIColor(red: 0x11 / 255, green: 0x18 / 255, blue: 0x1c / 255, alpha: 1)

    init(url: URL, onChangeServer: @escaping () -> Void) {
        self.startURL = url
        self.onChangeServer = onChangeServer
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Self.background

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        // The web console can tell it runs inside the app (it skips its own pull-to-reload).
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1"
        config.applicationNameForUserAgent = "GODsendiOS/\(version)"

        // No zooming. Without this, iOS zooms in on every text field with small
        // text and stays there. WKWebView honors these limits; Safari ignores them.
        config.ignoresViewportScaleLimits = false
        config.userContentController.addUserScript(WKUserScript(source: """
            (function () {
              var meta = document.querySelector('meta[name="viewport"]');
              if (!meta) {
                meta = document.createElement('meta');
                meta.name = 'viewport';
                document.head.appendChild(meta);
              }
              meta.content = 'width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1, user-scalable=no';
            })();
            """, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = Self.background
        webView.scrollView.backgroundColor = Self.background
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        // Pull down to reload, on every page.
        refresh.tintColor = UIColor(named: "AccentColor")
        refresh.addTarget(self, action: #selector(reload), for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        // Two-finger long press: app menu (reload, change server).
        let press = UILongPressGestureRecognizer(target: self, action: #selector(showMenu(_:)))
        press.numberOfTouchesRequired = 2
        webView.addGestureRecognizer(press)

        buildErrorView()
        webView.load(URLRequest(url: startURL))
    }

    @objc private func reload() {
        errorView.isHidden = true
        if webView.url == nil { webView.load(URLRequest(url: startURL)) } else { webView.reload() }
    }

    @objc private func showMenu(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        let sheet = UIAlertController(title: "GODsend", message: startURL.host, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Reload", style: .default) { [weak self] _ in self?.reload() })
        sheet.addAction(UIAlertAction(title: "Go to the start page", style: .default) { [weak self] _ in
            guard let self else { return }
            self.errorView.isHidden = true
            self.webView.load(URLRequest(url: self.startURL))
        })
        sheet.addAction(UIAlertAction(title: "Change server", style: .destructive) { [weak self] _ in self?.onChangeServer() })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = webView
        sheet.popoverPresentationController?.sourceRect = CGRect(origin: gesture.location(in: webView), size: .zero)
        present(sheet, animated: true)
    }

    // MARK: Error screen

    private func buildErrorView() {
        errorView.axis = .vertical
        errorView.spacing = 14
        errorView.alignment = .fill
        errorView.isHidden = true
        errorView.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = "Can't reach GODsend"
        title.font = .boldSystemFont(ofSize: 24)
        title.textColor = .white
        errorLabel.numberOfLines = 0
        errorLabel.textColor = .lightGray
        errorLabel.font = .preferredFont(forTextStyle: .body)

        var retryConfig = UIButton.Configuration.filled()
        retryConfig.title = "Try again"
        retryConfig.baseBackgroundColor = UIColor(named: "AccentColor")
        retryConfig.baseForegroundColor = .black
        let retry = UIButton(configuration: retryConfig, primaryAction: UIAction { [weak self] _ in self?.reload() })

        var changeConfig = UIButton.Configuration.bordered()
        changeConfig.title = "Change server"
        let change = UIButton(configuration: changeConfig, primaryAction: UIAction { [weak self] _ in self?.onChangeServer() })

        [title, errorLabel, retry, change].forEach(errorView.addArrangedSubview)
        view.addSubview(errorView)
        NSLayoutConstraint.activate([
            errorView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            errorView.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor, constant: 12),
            errorView.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor, constant: -12),
        ])
    }

    private func showError(_ error: Error) {
        let code = (error as NSError).code
        if code == NSURLErrorCancelled || code == 102 /* frame load interrupted by a download */ { return }
        errorLabel.text = "\(startURL.host ?? "The server") did not answer: \(error.localizedDescription)\n\nAway from home, connect to your home network's VPN first."
        errorView.isHidden = false
        view.bringSubviewToFront(errorView)
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refresh.endRefreshing()
        errorView.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refresh.endRefreshing()
        showError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        refresh.endRefreshing()
        showError(error)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.shouldPerformDownload { decisionHandler(.download); return }
        // Links to other sites open in Safari; the console stays here.
        if let url = action.request.url, action.navigationType == .linkActivated, let host = url.host, host != startURL.host,
           url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        decisionHandler(response.canShowMIMEType && !disposition.lowercased().hasPrefix("attachment") ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    // MARK: Downloads (saves, logs, exports) end in the share sheet

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = suggestedFilename.isEmpty ? "download" : suggestedFilename
        let destination = folder.appendingPathComponent(name)
        downloadPaths[ObjectIdentifier(download)] = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = downloadPaths.removeValue(forKey: ObjectIdentifier(download)) else { return }
        let share = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = view
        share.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        topController().present(share, animated: true)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadPaths.removeValue(forKey: ObjectIdentifier(download))
        let alert = UIAlertController(title: "Download failed", message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        topController().present(alert, animated: true)
    }

    // MARK: WKUIDelegate: the console uses alert, confirm and prompt

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if url.host == startURL.host { webView.load(action.request) } else { UIApplication.shared.open(url) }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presentPanel(alert) { completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        presentPanel(alert) { completionHandler(false) }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
        presentPanel(alert) { completionHandler(nil) }
    }

    /// Present a JavaScript panel, or answer it at once if nothing can be shown,
    /// because WebKit waits for every completion handler.
    private func presentPanel(_ alert: UIAlertController, fallback: () -> Void) {
        let top = topController()
        guard top.view.window != nil, !(top is UIAlertController) else { fallback(); return }
        top.present(alert, animated: true)
    }

    private func topController() -> UIViewController {
        var top: UIViewController = self
        while let next = top.presentedViewController { top = next }
        return top
    }
}

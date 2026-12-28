import UIKit
import WebKit

final class BrowserViewController: UIViewController, UITextFieldDelegate, WKNavigationDelegate, WKUIDelegate {
    private let web = WKWebView()
    private let address = UITextField()
    private let progress = UIProgressView(progressViewStyle: .bar)
    private var observers: [NSKeyValueObservation] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        address.borderStyle = .roundedRect
        address.placeholder = "Search or enter address"
        address.keyboardType = .webSearch
        address.autocapitalizationType = .none
        address.autocorrectionType = .no
        address.clearButtonMode = .whileEditing
        address.delegate = self
        address.frame = CGRect(x: 0, y: 0, width: 1000, height: 34)
        navigationItem.titleView = address

        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        for v in [web, progress] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            progress.topAnchor.constraint(equalTo: safe.topAnchor),
            progress.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: safe.topAnchor),
            web.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        let space = { UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil) }
        let button = { (icon: String, action: Selector) in
            UIBarButtonItem(image: UIImage(systemName: icon), style: .plain, target: self, action: action)
        }
        toolbarItems = [button("chevron.left", #selector(back)), space(),
                        button("chevron.right", #selector(forward)), space(),
                        button("arrow.clockwise", #selector(reload)), space(),
                        button("square.and.arrow.up", #selector(share)), space(),
                        button("key", #selector(changeCode)), space(),
                        button("lock", #selector(lockNow))]
        navigationController?.isToolbarHidden = false

        observers = [
            web.observe(\.estimatedProgress) { [weak self] w, _ in
                self?.progress.progress = Float(w.estimatedProgress)
                self?.progress.isHidden = w.estimatedProgress >= 1
            },
            web.observe(\.url) { [weak self] w, _ in
                guard let self = self, !self.address.isEditing else { return }
                self.address.text = w.url?.absoluteString
            }
        ]
        load("https://duckduckgo.com")
    }

    private func load(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        var url: URL?
        if text.hasPrefix("http://") || text.hasPrefix("https://") {
            url = URL(string: text)
        } else if text.contains(".") && !text.contains(" ") {
            url = URL(string: "https://" + text)
        }
        if url == nil {
            var search = URLComponents(string: "https://duckduckgo.com/")!
            search.queryItems = [URLQueryItem(name: "q", value: text)]
            url = search.url
        }
        if let url = url { web.load(URLRequest(url: url)) }
    }

    func textFieldShouldReturn(_ field: UITextField) -> Bool {
        field.resignFirstResponder()
        load(field.text ?? "")
        return true
    }

    @objc private func back() { web.goBack() }
    @objc private func forward() { web.goForward() }
    @objc private func reload() { web.reload() }
    @objc private func lockNow() { (UIApplication.shared.delegate as? AppDelegate)?.lock() }

    @objc private func changeCode() { (UIApplication.shared.delegate as? AppDelegate)?.changeCode() }

    @objc private func share(_ sender: UIBarButtonItem) {
        guard let url = web.url else { return }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.popoverPresentationController?.barButtonItem = sender
        present(sheet, animated: true)
    }

    // Links that ask for a new window open in the same view
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil { webView.load(action.request) }
        return nil
    }
}

import UIKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UINavigationController(rootViewController: SetupViewController())
        window?.makeKeyAndVisible(); return true
    }
}

final class SetupViewController: UIViewController {
    private let endpoint = UITextField()
    private let token = UITextField()
    private let message = UILabel()
    private let demo = UITextView()
    override func viewDidLoad() {
        super.viewDidLoad(); title = "Masri مصري"; view.backgroundColor = .systemBackground
        let scroll = UIScrollView(); scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)])
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false; scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)])
        func label(_ text: String) { let l = UILabel(); l.text = text; l.numberOfLines = 0; stack.addArrangedSubview(l) }
        label("English thoughts. Egyptian words.")
        label("Translation runs on Cloudflare Workers AI over HTTPS. Your PC can be off. Masri keeps drafts only in memory and never sends messages. Free daily limits apply.")
        endpoint.placeholder = "https://masri-translator.your-name.workers.dev"; endpoint.keyboardType = .URL
        token.placeholder = "Backend token"; token.isSecureTextEntry = true
        for field in [endpoint, token] {
            field.borderStyle = .roundedRect; field.autocorrectionType = .no
            field.autocapitalizationType = .none; stack.addArrangedSubview(field)
        }
        if let saved = Connection.load() { endpoint.text = saved.endpoint; token.text = saved.token }
        let copy = UIButton(type: .system); copy.setTitle("Save & copy keyboard setup", for: .normal)
        copy.addTarget(self, action: #selector(copySetup), for: .touchUpInside); stack.addArrangedSubview(copy)
        let test = UIButton(type: .system); test.setTitle("Test translation", for: .normal)
        test.addTarget(self, action: #selector(testConnection), for: .touchUpInside); stack.addArrangedSubview(test)
        message.numberOfLines = 0; message.font = .preferredFont(forTextStyle: .footnote)
        stack.addArrangedSubview(message)
        label("1. Settings → General → Keyboard → Keyboards → Add New Keyboard → Masri.\n2. Tap Masri → Allow Full Access.\n3. Switch to Masri with 🌐. Tap ⚙ → Paste setup.\n\nNo App Group entitlement is needed; the keyboard saves its own setup. iOS may ask for paste permission. Only paste setup on your own device.")
        label("In Masri mode, type English. After a short pause, the message field changes to Egyptian Arabic. The EN strip keeps your original; ◀ ▶ move its edit cursor. Keep ends the current draft without sending. Switching to English restores your English draft.\n\nRead copy translates a message you copied into a panel above the keys. It never inserts the result into your reply.")
        label("Try your keyboard here")
        demo.backgroundColor = .secondarySystemBackground; demo.layer.cornerRadius = 10
        demo.font = .preferredFont(forTextStyle: .body); demo.heightAnchor.constraint(equalToConstant: 120).isActive = true
        stack.addArrangedSubview(demo)
        label("Privacy: no analytics, text history or translation cache. English typing uses no network. Translation sends only the active draft or the text you explicitly copy to Cloudflare for processing. Drafts and the read panel clear when the keyboard closes. The conversation app and system clipboard have their own storage. Masri disables message logging and caching. Cloudflare states standard inference has zero content retention, subject to security and legal exceptions; operational metadata may remain. At the Free limit, translation stops until quota resets. No paid fallback is used.")
    }
    private var connection: Connection { Connection(endpoint: (endpoint.text ?? "").trimmingCharacters(in: .whitespaces), token: token.text ?? "") }
    @objc private func copySetup() {
        let c = connection
        guard c.valid, (try? c.save()) != nil, let data = try? JSONEncoder().encode(c),
              let text = String(data: data, encoding: .utf8) else {
            message.text = "Enter your HTTPS translation endpoint and a token of at least 24 characters."; return
        }
        UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: text]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
        message.text = "Setup copied for 2 minutes. Switch to Masri → ⚙ → Paste setup."
    }
    @objc private func testConnection() {
        let c = connection
        guard c.valid else { message.text = "Complete the connection settings first."; return }
        message.text = "Testing…"
        Task { [weak self] in
            do {
                let translated = try await TranslationClient().translate("How are you?", direction: "en-arz", connection: c)
                self?.message.text = "Connected: \(translated)"
            } catch { self?.message.text = "Could not translate. Check the HTTPS endpoint, token, internet connection and free quota." }
        }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated); demo.text = ""
    }
}

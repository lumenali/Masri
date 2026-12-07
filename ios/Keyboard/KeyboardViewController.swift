import UIKit

class KeyboardViewController: UIInputViewController {
    private var draft = DraftSession()
    private var recovered = ""
    private var masri = false
    private var shifted = true
    private var caps = false
    private var symbols = false
    private var emojis = false
    private var mutation = false
    private var generation = 0
    private var task: Task<Void, Never>?
    private var pasteTask: Task<Void, Never>?
    private var repeatTimer: Timer?
    var client: Translating = TranslationClient()
    var fullAccessAvailable: Bool { hasFullAccess }
    var configuredConnection: Connection? { Connection.load() }
    var copiedText: String? { UIPasteboard.general.string }
    private let root = UIStackView()
    private let rows = UIStackView()
    private let preview = UILabel()
    private let status = UILabel()
    private let mode = UISegmentedControl(items: ["English", "Masri مصري"])
    private let result = UITextView()
    private let setupPanel = UIStackView()
    private var height: NSLayoutConstraint!
    private var baseHeight: CGFloat { view.bounds.width > 600 ? 270 : 330 }

    private var context: FieldContext {
        FieldContext(id: textDocumentProxy.documentIdentifier,
            before: textDocumentProxy.documentContextBeforeInput ?? (textDocumentProxy.hasText ? nil : ""),
            after: textDocumentProxy.documentContextAfterInput,
            selected: textDocumentProxy.selectedText)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground
        root.axis = .vertical; root.spacing = 5
        root.semanticContentAttribute = .forceLeftToRight
        root.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            root.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -4)
        ])
        height = view.heightAnchor.constraint(equalToConstant: 330); height.priority = .defaultHigh
        height.isActive = true
        mode.selectedSegmentIndex = 0
        mode.addTarget(self, action: #selector(toggleMode), for: .valueChanged)
        let toolbar = UIStackView(arrangedSubviews: [mode, key("⚙", action: #selector(setup)),
            key("Read copy", action: #selector(readCopy))])
        toolbar.spacing = 5; toolbar.heightAnchor.constraint(equalToConstant: 33).isActive = true
        root.addArrangedSubview(toolbar)
        preview.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        preview.textColor = .label; preview.lineBreakMode = .byTruncatingHead
        preview.accessibilityLabel = "Original English draft"
        preview.textAlignment = .left
        preview.heightAnchor.constraint(equalToConstant: 20).isActive = true
        root.addArrangedSubview(preview)
        status.font = .systemFont(ofSize: 11); status.textColor = .secondaryLabel
        status.heightAnchor.constraint(equalToConstant: 16).isActive = true
        status.text = "English • no network requests"; root.addArrangedSubview(status)
        result.isEditable = false; result.isSelectable = true; result.isHidden = true
        result.font = .systemFont(ofSize: 16); result.backgroundColor = .tertiarySystemBackground
        result.layer.cornerRadius = 8; result.heightAnchor.constraint(equalToConstant: 70).isActive = true
        root.addArrangedSubview(result)
        let close = key("Close translation", action: #selector(closeRead)); close.tag = 88
        close.isHidden = true; root.addArrangedSubview(close)
        setupPanel.axis = .vertical; setupPanel.spacing = 5; setupPanel.isHidden = true
        let instructions = UILabel(); instructions.text = "Copy setup in Masri, then tap Paste setup."
        instructions.font = .systemFont(ofSize: 13); instructions.numberOfLines = 0
        setupPanel.addArrangedSubview(instructions)
        let setupActions = UIStackView(arrangedSubviews: [
            key("Paste setup", action: #selector(pasteSetup)),
            key("Recover EN", action: #selector(recoverEnglish)),
            key("Close", action: #selector(closeSetup))])
        setupActions.distribution = .fillEqually; setupActions.spacing = 5
        setupActions.heightAnchor.constraint(equalToConstant: 38).isActive = true
        setupPanel.addArrangedSubview(setupActions); root.addArrangedSubview(setupPanel)
        rows.axis = .vertical; rows.spacing = 7; rows.distribution = .fillEqually
        root.addArrangedSubview(rows); buildKeys(); refreshPreview()
    }

    private func key(_ title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal); b.titleLabel?.font = .systemFont(ofSize: 17)
        b.backgroundColor = .tertiarySystemBackground; b.tintColor = .label
        b.layer.cornerRadius = 6
        b.layer.shadowColor = UIColor.black.cgColor; b.layer.shadowOpacity = 0.12
        b.layer.shadowRadius = 0; b.layer.shadowOffset = CGSize(width: 0, height: 1)
        b.addTarget(self, action: action, for: .touchUpInside)
        b.accessibilityLabel = title
        return b
    }

    private func buildKeys() {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let letters = symbols ? [Array("1234567890"), Array("-/:;()$&@\""), Array(".,?!'#+=")] :
            emojis ? [Array("😀😂🥰😍😘"), Array("😅😭😎🤔🙄"), Array("❤️👍🏽🙏🏽🔥🎉".map { $0 })] :
            [Array("qwertyuiop"), Array("asdfghjkl"), Array("zxcvbnm")]
        for (i, characters) in letters.enumerated() {
            let row = UIStackView(); row.spacing = 5; row.distribution = .fillEqually
            if i == 1 && !symbols && !emojis {
                row.isLayoutMarginsRelativeArrangement = true
                row.layoutMargins = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
            }
            if i == 2 { row.addArrangedSubview(key(shifted ? "⇧" : "↑", action: #selector(shift))) }
            for character in characters {
                let value = String(character)
                let b = key(shifted && !symbols && !emojis ? value.uppercased() : value,
                            action: #selector(typed(_:)))
                row.addArrangedSubview(b)
            }
            if i == 2 {
                let back = key("⌫", action: #selector(backspace))
                back.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(repeatDelete(_:))))
                row.addArrangedSubview(back)
            }
            rows.addArrangedSubview(row)
        }
        let bottom = UIStackView(); bottom.spacing = 5; bottom.distribution = .fillProportionally
        bottom.addArrangedSubview(key(symbols ? "ABC" : "123", action: #selector(numberMode)))
        let globe = key("🌐", action: #selector(handleInputModeList(from:with:)))
        globe.removeTarget(self, action: #selector(handleInputModeList(from:with:)), for: .touchUpInside)
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        bottom.addArrangedSubview(globe)
        bottom.addArrangedSubview(key("☺", action: #selector(emojiMode)))
        bottom.addArrangedSubview(key("◀", action: #selector(left)))
        let space = key("space", action: #selector(spacePressed)); bottom.addArrangedSubview(space)
        space.widthAnchor.constraint(greaterThanOrEqualTo: bottom.widthAnchor, multiplier: 0.24).isActive = true
        bottom.addArrangedSubview(key("▶", action: #selector(right)))
        bottom.addArrangedSubview(key("Keep", action: #selector(keep)))
        rows.addArrangedSubview(bottom)
    }

    @objc private func typed(_ sender: UIButton) {
        input(sender.title(for: .normal) ?? "")
        if !caps { shifted = false; buildKeys() }
    }
    @objc private func spacePressed() { input(" ") }
    @objc private func shift() { shifted.toggle(); buildKeys() }
    @objc private func numberMode() { symbols.toggle(); emojis = false; buildKeys() }
    @objc private func emojiMode() { emojis.toggle(); symbols = false; buildKeys() }
    @objc private func nextKeyboard() { advanceToNextInputMode() }
    @objc private func left() { if masri { draft.move(-1); refreshPreview() } }
    @objc private func right() { if masri { draft.move(1); refreshPreview() } }

    private func input(_ text: String) {
        guard masri else { textDocumentProxy.insertText(text); return }
        guard prepareDraft() else { return }
        guard draft.insert(text) else { status.text = "160 character limit • tap Keep to start a new draft"; return }
        guard replaceOwned(with: draft.english) else { return }
        refreshPreview(); schedule()
    }
    @objc private func backspace() {
        guard masri else { textDocumentProxy.deleteBackward(); return }
        guard prepareDraft() else { return }
        draft.backspace()
        guard replaceOwned(with: draft.english) else { return }
        refreshPreview(); schedule()
    }
    @objc private func repeatDelete(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                self?.backspace()
            }
        } else if gesture.state != .changed { repeatTimer?.invalidate(); repeatTimer = nil }
    }
    private func prepareDraft() -> Bool {
        if draft.active && !draft.owns(context) { detach() }
        if !draft.active && !draft.begin(context) {
            status.text = "Move to an unselected message field to start"; return false
        }
        return true
    }

    /// Only delete the exact owned suffix from an unchanged document snapshot.
    @discardableResult private func replaceOwned(with replacement: String) -> Bool {
        // Some hosts interpret newline input as Submit. Model output must never
        // introduce a return/control character into an automatically edited field.
        guard replacement.count <= 240,
              replacement.unicodeScalars.allSatisfy({ $0.value >= 0x20 && !((0x7F...0x9F).contains($0.value)) &&
                  $0.value != 0x2028 && $0.value != 0x2029 }) else {
            status.text = "Translation could not be safely inserted • English kept"
            return false
        }
        guard draft.owns(context), let before = context.before else {
            detach(); return false
        }
        let prefix = String(before.dropLast(draft.rendered.count))
        let after = context.after
        mutation = true
        var remaining = draft.rendered
        while !remaining.isEmpty {
            guard context.id == draft.expected?.id, context.after == after,
                  context.selected?.isEmpty != false,
                  context.before?.hasSuffix(remaining) == true else {
                mutation = false; detach(); return false
            }
            textDocumentProxy.deleteBackward()
            remaining.removeLast()
        }
        // Some hosts reveal a larger prefix after deletion. It is safe if it ends in our known prefix.
        guard context.before?.hasSuffix(prefix) == true,
              textDocumentProxy.documentContextAfterInput == after else {
            mutation = false; detach(); return false
        }
        textDocumentProxy.insertText(replacement)
        mutation = false
        guard context.before?.hasSuffix(replacement) == true else { detach(); return false }
        draft.applied(replacement, context: context); return true
    }

    private func schedule() {
        generation += 1; task?.cancel()
        let request = generation, revision = draft.revision, source = draft.english
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard fullAccessAvailable else { status.text = "Enable Allow Full Access for translation"; return }
        guard let connection = configuredConnection, connection.valid else {
            status.text = "Tap ⚙ to paste keyboard setup"; return
        }
        status.text = "Waiting for typing pause…"
        task = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 650_000_000)
                guard let self, !Task.isCancelled else { return }
                self.status.text = "Translating…"
                let translated = try await self.client.translate(source, direction: "en-arz", connection: connection)
                guard !Task.isCancelled, self.generation == request, self.draft.revision == revision,
                      self.masri else { return }
                guard self.replaceOwned(with: translated) else { return }
                self.status.text = "Egyptian Arabic • review before sending • Keep ends draft"
            } catch {
                guard let self, !Task.isCancelled, self.generation == request else { return }
                self.status.text = ((error as? TranslationServiceError)?.keyboardMessage ?? "Service unavailable • English kept") + " • tap ↻ to retry"
                self.preview.text = "↻ " + self.draft.preview
                self.preview.isUserInteractionEnabled = true
                if self.preview.gestureRecognizers?.isEmpty != false {
                    self.preview.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.retry)))
                }
            }
        }
    }
    @objc private func retry() { if masri && draft.active { schedule() } }
    @objc private func toggleMode() {
        generation += 1; task?.cancel()
        if mode.selectedSegmentIndex == 0, draft.active {
            _ = replaceOwned(with: draft.english); draft.clear()
        }
        masri = mode.selectedSegmentIndex == 1
        status.text = masri ? "Type English • translation after 0.65 seconds" : "English • no network requests"
        refreshPreview()
    }
    @objc private func keep() {
        generation += 1; task?.cancel(); draft.clear(); recovered = ""; refreshPreview()
        status.text = "Text kept in message • send using the conversation’s own button"
    }
    private func detach() {
        generation += 1; task?.cancel()
        if !draft.english.isEmpty { recovered = draft.english }
        draft.clear(); refreshPreview()
        status.text = "Field changed • old draft available via ⚙ • no replacement"
    }
    private func refreshPreview() {
        preview.text = masri ? "EN: " + draft.preview : "Masri • private translation keyboard"
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if !mutation && draft.active && !draft.owns(context) { detach() }
        if textDocumentProxy.keyboardAppearance == .dark { overrideUserInterfaceStyle = .dark }
        else { overrideUserInterfaceStyle = .unspecified }
    }
    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        if !mutation && draft.active && !draft.owns(context) { detach() }
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let extra: CGFloat = !result.isHidden ? 95 : !setupPanel.isHidden ? 80 : 0
        if height != nil && height.constant != baseHeight + extra { height.constant = baseHeight + extra }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        generation += 1; task?.cancel(); pasteTask?.cancel(); repeatTimer?.invalidate()
        draft.clear(); recovered = ""; result.text = ""; result.isHidden = true
        task = nil; pasteTask = nil; repeatTimer = nil; refreshPreview()
        setupPanel.isHidden = true
        root.arrangedSubviews.first(where: { $0.tag == 88 })?.isHidden = true; height.constant = baseHeight
    }
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning(); keep(); closeRead()
    }

    @objc private func readCopy() {
        guard fullAccessAvailable else { status.text = "Allow Full Access to read copied text"; return }
        guard let connection = configuredConnection, connection.valid else { setup(); return }
        guard let copied = copiedText, !copied.isEmpty, copied.count <= 600 else {
            status.text = "Copy an Egyptian Arabic message first (600 characters maximum)"; return
        }
        setupPanel.isHidden = true
        pasteTask?.cancel(); result.isHidden = false; result.text = "Translating copied message…"
        root.arrangedSubviews.first(where: { $0.tag == 88 })?.isHidden = false; height.constant = baseHeight + 95
        pasteTask = Task { [weak self] in
            do {
                let output = try await self?.client.translate(copied, direction: "arz-en", connection: connection)
                guard !Task.isCancelled else { return }; self?.result.text = output
            } catch { if !Task.isCancelled { self?.result.text = (error as? TranslationServiceError)?.keyboardMessage ?? "Translation unavailable. Check internet and endpoint." } }
        }
    }
    @objc private func closeRead() {
        pasteTask?.cancel(); result.text = ""; result.isHidden = true
        root.arrangedSubviews.first(where: { $0.tag == 88 })?.isHidden = true; height.constant = baseHeight
    }
    @objc private func setup() {
        guard hasFullAccess else { status.text = "Settings → Keyboards → Masri → Allow Full Access"; return }
        closeRead(); setupPanel.isHidden = false; height.constant = baseHeight + 80
    }
    @objc private func closeSetup() { setupPanel.isHidden = true; height.constant = baseHeight }
    @objc private func pasteSetup() {
        guard hasFullAccess, let data = UIPasteboard.general.string?.data(using: .utf8),
              let connection = try? JSONDecoder().decode(Connection.self, from: data),
              connection.valid, (try? connection.save()) != nil else {
            status.text = "Invalid setup. Copy it from the Masri app."; return
        }
        status.text = "Connection saved • type in Masri mode"; closeSetup()
    }
    @objc private func recoverEnglish() {
        guard !recovered.isEmpty else { status.text = "No detached English draft"; return }
        let text = recovered; recovered = ""; draft.clear(); closeSetup(); input(text)
    }
}

import UIKit
import XCTest

final class Proxy: NSObject, UITextDocumentProxy {
    var before = "prefix "
    var after = ""
    var documentIdentifier = UUID()
    var selectedText: String? = nil
    var documentContextBeforeInput: String? { nilWhenEmpty && before.isEmpty ? nil : before }
    var documentContextAfterInput: String? { nilWhenEmpty && after.isEmpty ? nil : after }
    var documentInputMode: UITextInputMode? { nil }
    var hasText: Bool { !before.isEmpty || !after.isEmpty }
    var insertions: [String] = []
    var nilWhenEmpty = false
    func insertText(_ text: String) { before += text; insertions.append(text) }
    func deleteBackward() { if !before.isEmpty { before.removeLast() } }
    func adjustTextPosition(byCharacterOffset offset: Int) {}
    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
    func unmarkText() {}
}
final class TestKeyboard: KeyboardViewController {
    let proxy = Proxy()
    var allow = true
    var clipboard: String? = nil
    override var copiedText: String? { clipboard }
    override var textDocumentProxy: UITextDocumentProxy { proxy }
    override var fullAccessAvailable: Bool { allow }
    override var configuredConnection: Connection? {
        Connection(endpoint: "http://192.168.1.2:8765", token: String(repeating: "x", count: 32))
    }
}
final class TranslatorStub: Translating {
    var calls: [String] = []
    var delay: UInt64 = 20_000_000
    var response: String? = nil
    func translate(_ text: String, direction: String, connection: Connection) async throws -> String {
        calls.append(text); try? await Task.sleep(nanoseconds: delay)
        return response ?? "مصري " + text
    }
}

@MainActor final class KeyboardTests: XCTestCase {
    func descendants(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(descendants) }
    func tap(_ title: String, _ keyboard: TestKeyboard, file: StaticString = #filePath, line: UInt = #line) {
        let b = descendants(keyboard.view).compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
        XCTAssertNotNil(b, "Missing key \(title)", file: file, line: line)
        b?.sendActions(for: .touchUpInside)
    }
    func keyboard(masri: Bool = true) -> (TestKeyboard, TranslatorStub) {
        let k = TestKeyboard(); let t = TranslatorStub(); k.client = t
        k.loadViewIfNeeded(); k.view.frame = CGRect(x: 0, y: 0, width: 393, height: 330)
        if masri {
            let mode = descendants(k.view).compactMap { $0 as? UISegmentedControl }.first!
            mode.selectedSegmentIndex = 1; mode.sendActions(for: .valueChanged)
        }
        return (k, t)
    }
    func testRealControllerTranslatesAndEditsOriginal() async throws {
        let (k, t) = keyboard()
        tap("H", k); tap("i", k)
        XCTAssertEqual(k.proxy.before, "prefix Hi")
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(k.proxy.before, "prefix مصري Hi")
        tap("123", k); tap("!", k)
        XCTAssertEqual(k.proxy.before, "prefix Hi!")
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(k.proxy.before, "prefix مصري Hi!")
        XCTAssertEqual(t.calls, ["Hi", "Hi!"])
    }
    func testPreservesDraftAfterTranslationAndNeverSends() async throws {
        let (k, _) = keyboard(); tap("H", k); tap("i", k)
        try await Task.sleep(nanoseconds: 900_000_000)
        tap("space", k); tap("a", k)
        XCTAssertEqual(k.proxy.before, "prefix Hi a")
        tap("Keep", k)
        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(k.proxy.before, "prefix Hi a")
        XCTAssertFalse(k.proxy.insertions.contains { $0.contains("\n") })
    }
    func testChangedFieldRejectsInflightTranslation() async throws {
        let (k, t) = keyboard(); t.delay = 400_000_000
        tap("H", k)
        try await Task.sleep(nanoseconds: 750_000_000)
        k.proxy.before = "different conversation"; k.proxy.documentIdentifier = UUID()
        k.textDidChange(nil)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(k.proxy.before, "different conversation")
    }
    func testNoFullAccessStillTypesAndDoesNotCallModel() async throws {
        let (k, t) = keyboard(); k.allow = false
        tap("H", k); tap("i", k)
        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(k.proxy.before, "prefix Hi"); XCTAssertTrue(t.calls.isEmpty)
    }
    func testEnglishKeyboardHasNoNetworkAndSupportsDarkMode() async throws {
        let (k, t) = keyboard(masri: false); k.overrideUserInterfaceStyle = .dark
        tap("H", k); tap("i", k); tap("⌫", k)
        XCTAssertEqual(k.proxy.before, "prefix H"); XCTAssertTrue(t.calls.isEmpty)
    }
    func testEmptyFieldWithNilContextCanStartDraft() async throws {
        let (k, _) = keyboard(); k.proxy.before = ""; k.proxy.nilWhenEmpty = true
        tap("H", k); tap("i", k)
        XCTAssertEqual(k.proxy.before, "Hi")
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(k.proxy.before, "مصري Hi")
        tap("⌫", k); XCTAssertEqual(k.proxy.before, "H")
    }
    func testToggleRestoresEnglishAndCancelsRequests() async throws {
        let (k, _) = keyboard(); tap("H", k); tap("i", k)
        try await Task.sleep(nanoseconds: 900_000_000)
        let mode = descendants(k.view).compactMap { $0 as? UISegmentedControl }.first!
        mode.selectedSegmentIndex = 0; mode.sendActions(for: .valueChanged)
        XCTAssertEqual(k.proxy.before, "prefix Hi")
        tap("a", k); XCTAssertEqual(k.proxy.before, "prefix Hia")
    }
    func testReadCopyDoesNotChangeMessageAndClearsWhenHidden() async throws {
        let (k, t) = keyboard(); k.clipboard = "ازيك 😂"
        tap("Read copy", k)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(k.proxy.before, "prefix ")
        let panel = descendants(k.view).compactMap { $0 as? UITextView }.first!
        XCTAssertEqual(panel.text, "مصري ازيك 😂")
        XCTAssertEqual(t.calls, ["ازيك 😂"])
        k.viewWillDisappear(false); XCTAssertEqual(panel.text, "")
        XCTAssertTrue(panel.isHidden)
    }
    func testNewKeystrokeRejectsOlderNetworkResult() async throws {
        let (k, t) = keyboard(); t.delay = 400_000_000
        tap("H", k)
        try await Task.sleep(nanoseconds: 750_000_000)
        tap("i", k)
        try await Task.sleep(nanoseconds: 450_000_000)
        XCTAssertEqual(k.proxy.before, "prefix Hi")
        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(k.proxy.before, "prefix مصري Hi")
    }
    func testModelCannotInsertReturnIntoMessageField() async throws {
        let (k, t) = keyboard(); t.response = "ازيك\n"
        tap("H", k); tap("i", k)
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(k.proxy.before, "prefix Hi")
        XCTAssertFalse(k.proxy.insertions.contains { $0.contains("\n") })
    }
    func testModelCanPreserveEmojiJoinersAndSkinTone() async throws {
        let (k, t) = keyboard(); t.response = "اهلا 👨‍👩‍👧‍👦 👍🏽"
        tap("H", k)
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(k.proxy.before, "prefix اهلا 👨‍👩‍👧‍👦 👍🏽")
    }
    func testKeyboardFitsPortraitLandscapeAndBothAppearances() {
        let (k, _) = keyboard()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 330))
        let host = UIViewController()
        window.rootViewController = host; window.isHidden = false
        host.addChild(k); host.view.addSubview(k.view); k.didMove(toParent: host)
        defer { window.isHidden = true; k.willMove(toParent: nil); k.view.removeFromSuperview(); k.removeFromParent() }
        for (name, width, height) in [("portrait", 393.0, 330.0), ("landscape", 852.0, 240.0)] {
            for style in [UIUserInterfaceStyle.light, .dark] {
                window.frame = CGRect(x: 0, y: 0, width: width, height: height)
                window.overrideUserInterfaceStyle = style
                k.overrideUserInterfaceStyle = style
                k.view.overrideUserInterfaceStyle = style
                k.view.frame = CGRect(x: 0, y: 0, width: width, height: height)
                k.view.setNeedsLayout(); k.view.layoutIfNeeded()
                XCTAssertEqual(k.view.traitCollection.userInterfaceStyle, style)
                XCTAssertGreaterThan(k.view.bounds.width, 390)
                let buttons = descendants(k.view).compactMap { $0 as? UIButton }.filter { !$0.isHidden && $0.bounds.width > 0 }
                XCTAssertGreaterThan(buttons.count, 30)
                for b in buttons {
                    let rect = b.convert(b.bounds, to: k.view)
                    XCTAssertGreaterThanOrEqual(rect.minX, -1)
                    XCTAssertLessThanOrEqual(rect.maxX, width + 1)
                }
                let letter = buttons.first { $0.title(for: .normal) == "Q" }!
                XCTAssertGreaterThanOrEqual(letter.bounds.height, name == "portrait" ? 44 : 28)
                let shot = UIGraphicsImageRenderer(bounds: k.view.bounds).image { ctx in
                    k.view.layer.render(in: ctx.cgContext)
                }
                let attachment = XCTAttachment(image: shot)
                attachment.name = "Masri-\(name)-\(style == .dark ? "dark" : "light")"
                attachment.lifetime = .keepAlways; add(attachment)
            }
        }
    }
}

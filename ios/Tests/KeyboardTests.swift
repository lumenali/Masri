import UIKit
import XCTest

final class Proxy: NSObject, UITextDocumentProxy {
    var before = "prefix "
    var after = ""
    var documentIdentifier = UUID()
    var selectedText: String? = nil
    var documentContextBeforeInput: String? { before }
    var documentContextAfterInput: String? { after }
    var documentInputMode: UITextInputMode? { nil }
    var hasText: Bool { !before.isEmpty || !after.isEmpty }
    var insertions: [String] = []
    func insertText(_ text: String) { before += text; insertions.append(text) }
    func deleteBackward() { if !before.isEmpty { before.removeLast() } }
    func adjustTextPosition(byCharacterOffset offset: Int) {}
    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
    func unmarkText() {}
}
final class TestKeyboard: KeyboardViewController {
    let proxy = Proxy()
    var allow = true
    override var textDocumentProxy: UITextDocumentProxy { proxy }
    override var fullAccessAvailable: Bool { allow }
    override var configuredConnection: Connection? {
        Connection(endpoint: "http://192.168.1.2:8765", token: String(repeating: "x", count: 32))
    }
}
final class TranslatorStub: Translating {
    var calls: [String] = []
    var delay: UInt64 = 20_000_000
    func translate(_ text: String, direction: String, connection: Connection) async throws -> String {
        calls.append(text); try? await Task.sleep(nanoseconds: delay)
        return "مصري " + text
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
}

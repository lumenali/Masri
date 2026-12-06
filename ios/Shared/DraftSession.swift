import Foundation

/// All draft state is volatile. UIKit's proxy is never treated as a complete document.
struct FieldContext: Equatable {
    var id: UUID
    var before: String?
    var after: String?
    var selected: String?
}

struct DraftSession {
    private(set) var english = ""
    private(set) var rendered = ""
    private(set) var caret = 0
    private(set) var revision = 0
    private(set) var expected: FieldContext?
    var active: Bool { expected != nil }

    mutating func begin(_ context: FieldContext) -> Bool {
        guard context.before != nil, context.after != nil,
              context.selected?.isEmpty != false else { return false }
        clear(); expected = context; return true
    }

    func owns(_ context: FieldContext) -> Bool {
        guard let expected, expected == context,
              context.before?.hasSuffix(rendered) == true,
              context.selected?.isEmpty != false else { return false }
        return true
    }

    mutating func insert(_ text: String) -> Bool {
        guard english.count + text.count <= 160 else { return false }
        let i = english.index(english.startIndex, offsetBy: caret)
        english.insert(contentsOf: text, at: i); caret += text.count; revision += 1
        return true
    }

    mutating func backspace() {
        guard caret > 0 else { return }
        let i = english.index(english.startIndex, offsetBy: caret - 1)
        english.remove(at: i); caret -= 1; revision += 1
    }
    mutating func move(_ delta: Int) { caret = max(0, min(english.count, caret + delta)) }
    mutating func applied(_ text: String, context: FieldContext) {
        rendered = text; expected = context
    }
    mutating func clear() {
        english = ""; rendered = ""; caret = 0; expected = nil; revision += 1
    }
    var preview: String {
        var s = english
        s.insert("│", at: s.index(s.startIndex, offsetBy: caret)); return s
    }
}

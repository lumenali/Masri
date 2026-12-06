import Foundation

@main struct CoreTests {
    static func main() {
        let id = UUID()
        let initial = FieldContext(id: id, before: "prefix ", after: "", selected: nil)
        var s = DraftSession()
        precondition(s.begin(initial))
        precondition(s.insert("Hi 👨‍👩‍👧‍👦"))
        let english = FieldContext(id: id, before: "prefix " + s.english, after: "", selected: nil)
        s.applied(s.english, context: english)
        precondition(s.owns(english))
        let arabic = FieldContext(id: id, before: "prefix ازيك 👨‍👩‍👧‍👦", after: "", selected: nil)
        s.applied("ازيك 👨‍👩‍👧‍👦", context: arabic)
        precondition(s.english == "Hi 👨‍👩‍👧‍👦")
        s.backspace(); precondition(s.english == "Hi ")
        s.move(-3); precondition(s.insert("Yo ")); precondition(s.english == "Yo Hi ")
        precondition(!s.owns(FieldContext(id: id, before: "", after: "", selected: nil)))
        precondition(!s.owns(FieldContext(id: UUID(), before: arabic.before, after: "", selected: nil)))
        precondition(!s.owns(FieldContext(id: id, before: arabic.before, after: "x", selected: nil)))
        precondition(!s.begin(FieldContext(id: id, before: nil, after: nil, selected: nil)))
        s.clear(); precondition(s.english.isEmpty && !s.active)
        precondition(s.begin(initial)); precondition(!s.insert(String(repeating: "x", count: 161)))
        print("DraftSession: ownership, emoji editing, cursor, limits, invalidation passed")
    }
}

import Foundation

/// Which hook commands in an agent's settings are NotchMeow's own. Only a command that runs the `nm-hook` relay
/// from NotchMeow's folder is ours: a user's hook whose path merely mentions the app's name is never touched.
enum HookOwnership {
    /// The folder names `nm-hook` lives in: the GitHub build's Application Support folder and the App Store
    /// build's folder inside the chosen `.claude`.
    static let folders: Set<String> = ["NotchMeow", "notchmeow"]

    static func isOurs(_ command: String) -> Bool {
        var rest = Substring(command).drop { $0 == " " || $0 == "\t" }
        if rest.hasPrefix("/bin/sh ") { rest = rest.dropFirst("/bin/sh ".count).drop { $0 == " " } }
        guard let first = firstWord(rest) else { return false }
        let parts = first.word.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts.last == "nm-hook" else { return false }
        return folders.contains(String(parts[parts.count - 2])) && plainArguments(first.rest)
    }

    /// True when what follows the first word is empty, or starts with a space and then holds only plain characters:
    /// ASCII letters and digits, and `- _ . / = : , + @`, with spaces between them. A quote, a backslash, `; | & $`,
    /// a backtick, `< > ( )`, a tab or a newline makes the command not ours, and so does a letter glued to a closing
    /// quote (`"/x/NotchMeow/nm-hook"x`), so a user's hook cannot hide shell syntax behind the relay's path.
    private static func plainArguments(_ rest: Substring) -> Bool {
        guard rest.isEmpty || rest.first == " " else { return false }
        return rest.allSatisfy { $0 == " " || ($0.isASCII && ($0.isLetter || $0.isNumber || "-_./=:,+@".contains($0))) }
    }

    /// `groups` (one event's list in `settings["hooks"]`) without NotchMeow's hooks. A group that also holds a
    /// user's hooks stays, minus ours; a group that held only ours goes. Anything that is not a group is kept.
    static func strip(_ groups: [[String: Any]]) -> [[String: Any]] {
        groups.compactMap { group in
            guard let inner = group["hooks"] as? [[String: Any]] else { return group }
            let kept = inner.filter { !isOurs($0["command"] as? String ?? "") }
            if kept.count == inner.count { return group }
            if kept.isEmpty { return nil }
            var updated = group
            updated["hooks"] = kept
            return updated
        }
    }

    /// True when any hook of any group in `groups` is ours.
    static func anyOurs(_ groups: [[String: Any]]) -> Bool {
        groups.contains { ($0["hooks"] as? [[String: Any]] ?? []).contains { isOurs($0["command"] as? String ?? "") } }
    }

    /// Hooks in one event's list, counted inside each group, so a group that loses one of its hooks counts as a change.
    static func hookCount(_ value: Any?) -> Int {
        (value as? [[String: Any]] ?? []).reduce(0) { $0 + (($1["hooks"] as? [[String: Any]])?.count ?? 1) }
    }

    /// The first shell word and the text after it: a double-quoted string (with `\"` and `\\` unescaped) or the text
    /// up to the first space.
    private static func firstWord(_ s: Substring) -> (word: String, rest: Substring)? {
        if s.first == "\"" {
            var tail = s.dropFirst()
            var out = ""
            var escaped = false
            while let ch = tail.popFirst() {
                if escaped { out.append(ch); escaped = false }
                else if ch == "\\" { escaped = true }
                else if ch == "\"" { return (out, tail) }
                else { out.append(ch) }
            }
            return nil   // no closing quote
        }
        let word = s.prefix { $0 != " " && $0 != "\t" }
        return word.isEmpty ? nil : (String(word), s.dropFirst(word.count))
    }
}

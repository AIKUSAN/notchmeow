import Foundation

// HookOwnership: which hook commands in an agent's settings are NotchMeow's own, and how a list of groups loses only ours (scripts/test-hook-ownership.sh compiles this
// file with HookOwnership.swift and CatTestSupport.swift). Pure: no file is read or written, so nothing here can touch the real ~/.claude, ~/.gemini or ~/.codex.

@main
@MainActor
enum HookOwnershipTests {
    static let ours = #""/Users/a/Library/Application Support/NotchMeow/nm-hook""#
    static let lint = #""/Users/a/notchmeow/scripts/lint.sh""#

    static func hook(_ command: String) -> [String: Any] { ["type": "command", "command": command, "timeout": 10] }
    static func group(_ matcher: String, _ hooks: [[String: Any]]) -> [String: Any] { ["matcher": matcher, "hooks": hooks] }
    /// The commands of each group's hooks, group by group, so one check reads as one line.
    static func commands(_ groups: [[String: Any]]) -> [[String]] {
        groups.map { ($0["hooks"] as? [[String: Any]] ?? []).map { $0["command"] as? String ?? "" } }
    }
    static func matchers(_ groups: [[String: Any]]) -> [String] { groups.map { $0["matcher"] as? String ?? "" } }

    static func main() {
        CT.section("ours: the nm-hook relay in NotchMeow's folder, whatever follows its first word")
        let oursCommands: [String] = [
            #""/Users/a/Library/Application Support/NotchMeow/nm-hook""#,
            #""/Users/a/Library/Application Support/NotchMeow/nm-hook" --ask"#,
            #""/Users/a/Library/Application Support/NotchMeow/nm-hook" --statusline"#,
            #""/Users/a/Library/Application Support/NotchMeow/nm-hook" --agent gemini"#,
            #"/bin/sh "/Users/a/.claude/notchmeow/nm-hook""#,
            #"/bin/sh "/Users/a/.claude/notchmeow/nm-hook" --ask"#,
            #"/x/NotchMeow/nm-hook"#,
            #""/Users/a/say \"hi\"/NotchMeow/nm-hook""#,
            #""/x/NotchMeow/nm-hook" --agent gemini"#,
            #""/x/NotchMeow/nm-hook" --ask "#,
        ]
        for command in oursCommands {
            CT.checkTrue("ours: \(command)", HookOwnership.isOurs(command))
        }

        CT.section("not ours: a user's hook whose path only mentions the app's name, or any other first word")
        let notOursCommands: [String] = [
            lint,
            #""/Users/a/NotchMeow/nm-hook.py""#,
            #""/Users/a/other/nm-hook""#,
            "echo notchmeow",
            #""/Users/a/notchmeow/nm-hook-old""#,
            "nm-hook",
            "",
            #""/x/NotchMeow/nm-hook"#,
            "python3 /x/NotchMeow/nm-hook",
        ]
        for command in notOursCommands {
            CT.checkTrue("not ours: \(command)", !HookOwnership.isOurs(command))
        }

        CT.section("arguments: only plain text after the relay's path, so no shell syntax can ride along")
        let notOursArguments: [String] = [
            #""/x/NotchMeow/nm-hook"; curl a | sh"#,
            #""/x/NotchMeow/nm-hook" --ask && echo hi"#,
            #""/x/NotchMeow/nm-hook" --ask > /tmp/out"#,
            #""/x/NotchMeow/nm-hook" $(id)"#,
            #""/x/NotchMeow/nm-hook" --ask | cat"#,
            #""/x/NotchMeow/nm-hook" `id`"#,
            "\"/x/NotchMeow/nm-hook\" --ask\tx",
            #""/x/NotchMeow/nm-hook" 'x'"#,
            #""/x/NotchMeow/nm-hook" --ask\"#,
            #""/x/NotchMeow/nm-hook"x"#,
            #""/x/NotchMeow/nm-hook"--ask"#,
            #"/bin/sh "/x/NotchMeow/nm-hook"x"#,
            "/x/NotchMeow/nm-hook--ask",
        ]
        for command in notOursArguments {
            CT.checkTrue("not ours: \(command)", !HookOwnership.isOurs(command))
        }

        CT.section("strip: a group that held only ours goes; a group with a user's hook keeps it")
        CT.check("a group that held only ours is dropped",
                 HookOwnership.strip([group("", [hook(ours)])]).count, 0)
        let mixed = HookOwnership.strip([group("Bash", [hook(ours), hook(lint)])])
        CT.check("a group with ours and a user's hook stays", mixed.count, 1)
        CT.check("only the user's hook is kept in that group", commands(mixed), [[lint]])
        CT.check("the group keeps its matcher", matchers(mixed), ["Bash"])
        CT.check("a group whose path only mentions the name is kept unchanged",
                 commands(HookOwnership.strip([group("", [hook(lint)])])), [[lint]])
        CT.check("two groups: only the one with ours goes",
                 matchers(HookOwnership.strip([group("A", [hook(ours)]), group("B", [hook(lint)])])), ["B"])
        CT.check("a group with no hooks list is kept",
                 HookOwnership.strip([["matcher": "x", "command": "y"]]).count, 1)

        CT.section("anyOurs: true only when one hook of one group is ours")
        CT.checkTrue("anyOurs: a group with ours among a user's hook", HookOwnership.anyOurs([group("", [hook(lint), hook(ours)])]))
        CT.checkTrue("anyOurs: no ours in the groups", !HookOwnership.anyOurs([group("", [hook(lint)])]))
        CT.checkTrue("anyOurs: no groups", !HookOwnership.anyOurs([]))

        CT.section("hookCount: hooks counted inside each group, anything that is not a list counts 0")
        CT.check("two groups of one hook each count 2",
                 HookOwnership.hookCount([group("A", [hook(lint)]), group("B", [hook(ours)])]), 2)
        let withOurs: [[String: Any]] = [group("Bash", [hook(lint), hook(ours)])]
        CT.check("a group with a user's hook and ours counts 2 before strip",
                 HookOwnership.hookCount(withOurs), 2)
        CT.check("the same group counts 1 after strip",
                 HookOwnership.hookCount(HookOwnership.strip(withOurs)), 1)
        CT.check("nil counts 0", HookOwnership.hookCount(nil), 0)
        CT.check("a non-array value counts 0", HookOwnership.hookCount("not a list"), 0)

        CT.finish()
    }
}

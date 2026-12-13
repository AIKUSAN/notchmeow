import Foundation

// Source pins for the request queue on the Mac (B1 + F11): HookServer queues every permission request and question, and the readers of the card mirrors
// follow the queue. No test program can compile HookServer or the views (they need the whole app), so each check reads the source text. Run from the repository
// root through scripts/test-request-queue-wiring.sh.

@main
enum RequestQueueWiringTests {
    static func source(_ file: String) -> String { (try? String(contentsOfFile: "NotchBuddy/Sources/App/\(file)", encoding: .utf8)) ?? "" }
    static func count(_ needle: String, in text: String) -> Int { text.components(separatedBy: needle).count - 1 }
    /// The offset of the first `needle`, or -1.
    static func at(_ needle: String, in text: String) -> Int { text.range(of: needle)?.lowerBound.utf16Offset(in: text) ?? -1 }
    /// The offset of the first `needle` at or after `from`, or -1.
    static func at(_ needle: String, in text: String, from: Int) -> Int { from < 0 ? -1 : text.range(of: needle, range: String.Index(utf16Offset: from, in: text)..<text.endIndex)?.lowerBound.utf16Offset(in: text) ?? -1 }
    /// The text between two offsets, or "" when either is missing.
    static func slice(_ text: String, from: Int, to: Int) -> String {
        guard from >= 0, to > from else { return "" }
        return String(text[String.Index(utf16Offset: from, in: text)..<String.Index(utf16Offset: to, in: text)])
    }

    @MainActor static func main() {
        let hooks = source("HookServer.swift"), view = source("IslandViewContent.swift"), wc = source("IslandWindowController.swift")
        let sidekick = source("Sidekick.swift"), queue = source("RequestQueue.swift"), app = source("AppState.swift")
        let projects = source("ProjectsScreen.swift"), target = source("AgentTarget.swift")
        CT.section("the sources were read")
        CT.checkTrue("the files are there", hooks.contains("final class HookServer") && view.contains("struct ApprovalView: View {") && queue.contains("struct RequestQueue"))

        CT.section("HookServer keeps no single-card state")
        CT.checkTrue("no single-card fd, no question number, no displacement",
                     count("pendingApprovalFD", in: hooks) + count("pendingQuestionFD", in: hooks) + count("questionRequestNo", in: hooks) + count("Displace", in: hooks) == 0)
        CT.check("both requests enter the queue once each", count(".admit(", in: hooks), 2)
        let permission = at("private func processPermissionRequest(", in: hooks), question = at("private func processQuestionRequest(", in: hooks)
        for (name, start, admit) in [("a permission request", permission, at(".admit(", in: hooks, from: permission)),
                                     ("a question", question, at(".admit(", in: hooks, from: question))] {
            let stepped = at("if stepped != nil {", in: hooks, from: start)
            let tagged = at("if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {", in: hooks, from: start)
            CT.checkTrue("\(name): a stepped-back or tagged request returns before the queue", stepped > start && stepped < tagged && tagged < admit)
        }
        CT.check("the receipt order is taken on the client's thread, once per request", count("let seq = self.nextRequestSeq()", in: hooks), 2)
        let questionHop = at("Task { @MainActor in self.processQuestionRequest(", in: hooks)
        let permissionHop = at("Task { @MainActor in self.processPermissionRequest(", in: hooks)
        CT.checkTrue("the receipt order is taken before each hop to the main actor",
                     at("let seq = self.nextRequestSeq()", in: hooks) < questionHop && at("let seq = self.nextRequestSeq()", in: hooks, from: questionHop) < permissionHop)
        let publish = at("private func publishRequests()", in: hooks), applyStart = at("private func apply(_ effects", in: hooks)
        let inPublish = slice(hooks, from: publish, to: applyStart)
        CT.checkTrue("the card mirrors have one writer, publishRequests",
                     publish > 0 && applyStart > publish && count("state.pendingApproval = ", in: hooks) == 1 && count("state.pendingQuestion = ", in: hooks) == 2
                        && count("state.pendingApproval = ", in: inPublish) == 1 && count("state.pendingQuestion = ", in: inPublish) == 2)
        CT.check("both one-shots expire their own id", count("self?.expireRequest(id)", in: hooks), 2)
        CT.check("the 115 s approval one-shot is armed once", count("DispatchQueue.main.asyncAfter(deadline: .now() + 115) { [weak self] in self?.expireRequest(id) }", in: hooks), 1)
        CT.check("the 120 s question one-shot is armed once", count("DispatchQueue.main.asyncAfter(deadline: .now() + 120) { [weak self] in self?.expireRequest(id) }", in: hooks), 1)
        let note = slice(hooks, from: at("private func showRequestNote(", in: hooks), to: at("private func settleRequests(", in: hooks))
        CT.checkTrue("a note folds the island only when nothing waits",
                     at("requests.isEmpty", in: note) > 0 && at("requests.isEmpty", in: note) < at(".islandCollapse", in: note))
        CT.checkTrue("the shown request's project is put back on its pill at every show and badge (nameFrontPill)",
                     count("nameFrontPill()", in: hooks) == 3 && hooks.contains("state.tasks[idx].name = project.name"))
        CT.checkTrue("a request handed back past the cap is no Projects wait (the cap is read after the run-out requests leave)",
                     count("let handedBackPastCap = stepped == nil", in: hooks) == 2
                        && count("if !handedBackPastCap { ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn) }", in: hooks) == 2
                        && count("countsAsWait(", in: hooks) == 2
                        && count("pruneRequests()   // the cap is read after the run-out requests leave", in: hooks) == 2)

        CT.section("QuestionView no longer releases on disappear, and each card's guard restarts for every card that comes to the front")
        CT.check("no release on disappear", count("releaseQuestionFD", in: view), 0)
        CT.checkTrue("the question card follows the questionCardId", view.contains(".onChange(of: state.questionCardId)"))
        CT.checkTrue("the permission card is told when it is in front", view.contains("ApprovalView(state: state, front: state.view == .approval)"))
        CT.checkTrue("the question card is told when it is in front", view.contains("QuestionView(state: state, front: state.view == .question)"))
        CT.checkTrue("the permission guard is keyed on its request and the front", view.contains(".task(id: arm.key(approval?.token, onScreen: front && state.mode == .expanded)) {"))
        CT.checkTrue("the question guard is keyed on its request and the front", view.contains(".task(id: arm.key(cardRequest, onScreen: front && state.mode == .expanded)) {"))
        CT.check("a showing that ends shuts the guard on both cards", count(".onChange(of: onScreen) { _, shown in if !shown { arm.leave() } }", in: view), 2)
        CT.check("the guard's sleep is the same on both cards", count("do { try await Task.sleep(for: ApprovalClickGuard.duration) } catch { return }", in: view), 2)
        CT.checkTrue("the number keys are registered only while the question card is on screen", view.contains("onScreen && idx < 9 ? KeyboardShortcut("))
        CT.check("the number keys are three, one per answer path", count(".keyboardShortcut(digitKey(idx))", in: view), 3)
        CT.checkTrue("the guard is not keyed on the approval token alone", !view.contains(".task(id: approval?.token)"))
        CT.checkTrue("each question of a card waits out the guard again", view.contains("private var cardRequest: String? { question == nil ? nil : ApprovalClickGuard.question(card: state.questionCardId, index: questionIndex) }"))

        CT.section("the readers follow the queue (the front's kind and session)")
        CT.checkTrue("defaultView reads the queue's front", wc.contains("if let front = state.requests.front { return front.kind == .question ? .question : .approval }"))
        CT.checkTrue("goToAlert reads the queue's front", wc.contains("if let front = state.requests.front {\n                openWithKeyboard(front.kind == .question ? .question : .approval)"))
        CT.checkTrue("the waiting nudge waits for any request card on screen", sidekick.contains("RequestQueue.cardOnScreen("))
        CT.checkTrue("the chat's approval card names the front's pill", target.contains("let cardSession = appState.requests.front.flatMap { $0.pillId == pillId ? $0.sessionId : nil }"))
        CT.checkTrue("Projects opens the front request's card, or brings the app forward", projects.contains("if let front = state.requests.front, ProjectsRegistry.same(front.sessionId, session) {"))

        CT.section("the lines the decisions turn on are pinned whole (fix round 1)")
        CT.check("the handled-or-still-waiting note is mapped once, pinned whole",
                 count("showRequestNote(HookOrigin.note(host: asked.host, stillWaiting: effect == .noteStillWaiting(pill: shown.pillId)), session: asked.sessionId)", in: hooks), 1)
        let capPermission = "let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent)\n            && (payload[\"tool_name\"] as? String) != \"AskUserQuestion\" && !state.requests.countsAsWait(.approval)"
        let capQuestion = "let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) && !state.requests.countsAsWait(.question)"
        CT.check("the permission handler's past-cap rule is pinned whole, tail included", count(capPermission, in: hooks), 1)
        CT.check("the question handler's past-cap rule is pinned whole, tail included", count(capQuestion, in: hooks), 1)
        let settleAt = at("private func settleRequests(", in: hooks), leaveAt = at("private func leaveRequests(", in: hooks)
        let settleBody = slice(hooks, from: settleAt, to: leaveAt)
        CT.check("apply is called once, inside settleRequests, with the shown card and the cards that left",
                 count("apply(effects, shown: shown, left: left)", in: settleBody), 1)
        CT.check("and nowhere else in HookServer", count("apply(effects, shown: shown, left: left)", in: hooks), 1)

        CT.section("the approval header names its own pill, never another project's (owner's ruling, 2026-11-06)")
        let approvalCard = slice(view, from: at("struct ApprovalView: View {", in: view), to: at("struct QuestionView: View {", in: view))
        CT.checkTrue("AgentWho takes the pill whose id is the approval's pillId, with no fallback to the focused pill",
                     approvalCard.contains("AgentWho(task: approval.flatMap { a in state.tasks.first { $0.id == a.pillId } }, label: \"needs permission\")")
                        && !approvalCard.contains("state.focusTask"))

        CT.section("a queued request never clears a pill's held state (B1, the second request on a pill)")
        let showCard = slice(app, from: at("func showCardState(id: String, state: BotState) {", in: app), to: at("/// The pill's final line", in: app))
        CT.checkTrue("showCardState writes the card's state and never clears the pill's hold",
                     showCard.contains("tasks[idx].state = state") && !showCard.contains("heldPills[id] = nil"))
        CT.checkTrue("the doc comment says a hold stays while a request still waits, not that nothing is held",
                     !app.contains("nothing is held for it") && app.contains("showing a queued request never clears it"))

        CT.section("RequestQueue.swift is pure")
        CT.checkTrue("it imports only Foundation and starts nothing", queue.contains("import Foundation") && count("import ", in: queue) == 1
                     && !queue.contains("Timer") && !queue.contains("DispatchQueue") && !queue.contains("AppKit") && !queue.contains("SwiftUI"))

        CT.finish()
    }
}

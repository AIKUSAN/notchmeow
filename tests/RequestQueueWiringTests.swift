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
        let fires = at("DispatchQueue.main.asyncAfter(deadline: .now() + 3) {", in: note)
        let empty = at("\n            guard AppState.shared.requests.isEmpty else { return }", in: note)
        CT.checkTrue("a note folds the island only when nothing waits when its 3 s are over",
                     fires >= 0 && empty > fires && at(".islandCollapse", in: note) > empty)
        let showAt = at("case .show(let id):", in: hooks, from: applyStart), badgeAt = at("case .badge(let pill):", in: hooks, from: showAt)
        let releaseAt = at("case .releasePill(let pill):", in: hooks, from: badgeAt)
        CT.check("a show puts the shown request's project back on its pill (nameFrontPill)", count("\n                nameFrontPill()\n", in: slice(hooks, from: showAt, to: badgeAt)), 1)
        CT.check("and so does a badge", count("\n                nameFrontPill()\n", in: slice(hooks, from: badgeAt, to: releaseAt)), 1)
        CT.checkTrue("which names the pill after the front request's project", hooks.contains("state.tasks[idx].name = project.name"))
        CT.checkTrue("a request handed back past the cap is no Projects wait (the cap is read once, after the run-out requests leave)",
                     count("let handedBackPastCap = stepped == nil", in: hooks) == 2
                        && count("if !handedBackPastCap { ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn) }", in: hooks) == 2
                        && count("state.requests.admits(", in: hooks) == 2
                        && count("pruneRequests()   // the cap is read after the run-out requests leave", in: hooks) == 2)

        CT.section("QuestionView no longer releases on disappear, and each card's guard restarts for every card that comes to the front")
        // Folding the island unmounts the view, so an .onDisappear that answers would hand the question back: each sender is named once, by its click.
        CT.check("the question card answers or hands back from its clicks only", [count("sendQuestionAsk", in: view), count("sendQuestionAnswers", in: view)], [1, 1])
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
        CT.check("the waiting nudge waits for any request card on screen: the front's kind, the island open, on that card's view",
                 [count("\n        env.ownCardShown = { let app = AppState.shared; return RequestQueue.cardOnScreen(front: app.requests.front?.kind, expanded: app.mode == .expanded, view: app.view == .approval ? \"approval\" : app.view == .question ? \"question\" : \"\") }\n", in: sidekick),
                  count("env.ownCardShown = ", in: sidekick)], [1, 1])
        let cardInFront = "\n        env.cardInFront = {\n            let app = AppState.shared\n            #if !APPSTORE\n            if app.chatApproval != nil { return \"approval\" }\n            #endif\n            return app.requests.front?.kind.rawValue\n        }\n"
        CT.check("the Sidekick's waiting kind is the front request's, after a chat's approval",
                 [count(cardInFront, in: sidekick), count("env.cardInFront = ", in: sidekick)], [1, 1])
        CT.checkTrue("the chat's approval card names the front's pill", target.contains("let cardSession = appState.requests.front.flatMap { $0.pillId == pillId ? $0.sessionId : nil }"))
        CT.checkTrue("Projects opens the front request's card, or brings the app forward", projects.contains("if let front = state.requests.front, ProjectsRegistry.same(front.sessionId, session) {"))

        CT.section("the lines the decisions turn on are pinned whole (fix round 1)")
        CT.check("the handled-or-still-waiting note is mapped once, pinned whole",
                 count("showRequestNote(HookOrigin.note(host: asked.host, stillWaiting: effect == .noteStillWaiting(pill: shown.pillId)), session: asked.sessionId)", in: hooks), 1)
        let capPermission = "let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent)\n            && (payload[\"tool_name\"] as? String) != \"AskUserQuestion\" && pastCap\n"
        let capQuestion = "let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) && pastCap\n"
        CT.check("the permission handler's past-cap rule is pinned whole, tail included", count(capPermission, in: hooks), 1)
        CT.check("the question handler's past-cap rule is pinned whole, tail included", count(capQuestion, in: hooks), 1)
        for (kind, start, end) in [("approval", permission, question), ("question", question, hooks.utf16.count)] {
            let handler = slice(hooks, from: start, to: end)
            CT.check("\(kind): the cap is read once",
                     [count("\n        let pastCap = !state.requests.admits(.\(kind))\n", in: handler), count("let pastCap", in: handler)], [1, 1])
            let pruneAt = at("\n        pruneRequests()", in: handler)
            CT.checkTrue("\(kind): the run-out requests leave before anything reads the queue",
                         pruneAt >= 0 && at(".requests", in: handler) > pruneAt && at("let pastCap", in: handler) > pruneAt)
            let guardAt = at("\n        guard !pastCap else {", in: handler)
            let body = slice(handler, from: guardAt, to: at("\n        }\n", in: handler, from: guardAt))
            CT.check("\(kind): past the cap the guard sends ask, closes the connection and returns",
                     body.split(separator: "\n").dropFirst().map { $0.trimmingCharacters(in: .whitespaces) },
                     ["Task.detached { [weak self] in", ##"self?.sendLine(fd: fd, text: #"{"permissionDecision":"ask"}"#)"##, "close(fd)", "}", "return"])
            CT.checkTrue("\(kind): and it comes before the request is held", guardAt >= 0 && at("holdRequest(", in: handler) > guardAt)
        }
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
        // The hold rules run in RequestQueueTests and HookOriginTests (PillHolds); what no test can run is AppState's own showCardState.
        CT.check("showCardState writes the card's state and does nothing else",
                 count("\n    func showCardState(id: String, state: BotState) {\n        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }\n        tasks[idx].state = state\n    }\n", in: app), 1)
        CT.check("the holds are touched in their declaration, removeTask, updateTask, setFinalLine and releasePill only", count("heldPills", in: app), 5)
        // Bare names, so no spelling of a call slips by: the .releasePill case's label and its one call are the only two mentions in HookServer.
        let releaseCase = slice(hooks, from: releaseAt, to: at("case .ledgerAnswered:", in: hooks, from: releaseAt))
        CT.check("a hold is released in apply's .releasePill case and nowhere else", [count("releasePill", in: releaseCase), count("releasePill", in: hooks)], [2, 2])
        let applySide = slice(hooks, from: applyStart, to: at("private func settleRequests(", in: hooks))   // apply, nameFrontPill, showRequestNote
            + ["private func setPillBadge(", "private func clearPillBadge(", "private func expandIfNeeded("]
                .map { slice(hooks, from: at($0, in: hooks), to: at("\n    }\n", in: hooks, from: at($0, in: hooks))) }.joined()
        CT.checkTrue("apply and its helpers were read", ["case .badge(let pill):", "private func nameFrontPill()", "pillBadge = badge", "pillBadge = nil", "func expandIfNeeded("].allSatisfy { applySide.contains($0) })
        CT.check("and nothing apply runs drops or overwrites a hold another way",
                 ["updateTask", "setFinalLine", "removeTask", "heldPills"].filter { applySide.contains($0) }, [String]())

        // Whole blocks, read as code (SourceScan drops the comments).
        let code = SourceScan.code(hooks), viewCode = SourceScan.code(view)
        let approvalViewCode = slice(viewCode, from: at("struct ApprovalView: View {", in: viewCode), to: at("struct QuestionView: View {", in: viewCode))
        let questionViewCode = slice(viewCode, from: at("struct QuestionView: View {", in: viewCode), to: at("struct ErrorView: View {", in: viewCode))

        CT.section("a press held across a card change answers nothing: each card's buttons are new views for a new card")
        CT.check("the permission buttons are keyed on the approval's token", count("\n                .id(approval?.token)\n                .allowsHitTesting(takesClicks)\n", in: approvalViewCode), 1)
        CT.check("the question card's answers are keyed on the question card", count("\n                .id(state.questionCardId)\n                .allowsHitTesting(takesClicks)\n", in: questionViewCode), 1)

        // A held option must not answer the next step of its own card: each answer control is also keyed on the step, and only those. The swap is instant: old and new answers are never drawn together.
        for (name, block) in [
            ("the Other row", "\n                            .foregroundColor(Color(hex: \"#6B7079\"))\n                        }\n                        .id(cardRequest)\n                        .transition(.identity)\n                    } else if item.hasDescriptions {\n"),
            ("the described options", "\n                                if qi < showOther.count { showOther[qi] = true }\n                            }\n                        }\n                        .id(cardRequest)\n                        .transition(.identity)\n                    } else {\n"),
            ("the chips", "\n                                if qi < showOther.count { showOther[qi] = true }\n                            }\n                        }\n                        .id(cardRequest)\n                        .transition(.identity)\n                    }\n                    if isMulti && !curOther {\n"),
            ("Send and Next", "\n                        .opacity(canProceed ? 1 : 0.4)\n                        .id(cardRequest)\n                        .transition(.identity)\n")] {
            CT.check("\(name) is new for each step, with no fade", count(block, in: questionViewCode), 1)
        }
        CT.check("and nothing else is keyed on the step", count(".id(cardRequest)", in: questionViewCode), 4)

        // A held key repeats: a repeat answers nothing, in each of the four answer functions. `isARepeat` raises on a non-key event, so the type is read first.
        CT.check("a repeat is a repeating key-down, the type read first",
                 count("\n    private var isKeyRepeat: Bool {\n        guard let event = NSApp.currentEvent, event.type == .keyDown else { return false }\n        return event.isARepeat\n    }\n", in: questionViewCode), 1)
        for name in ["toggleSelection", "selectAndProceed", "proceedFromQuestion", "commitOtherAndProceed"] {
            let from = at("private func \(name)(", in: questionViewCode)
            let body = slice(questionViewCode, from: from, to: at("\n    }\n", in: questionViewCode, from: from))
            CT.check("\(name) ignores a repeat before it does anything", body.split(separator: "\n").dropFirst().first.map { $0.trimmingCharacters(in: .whitespaces) } ?? "", "guard !isKeyRepeat else { return }")
        }

        CT.section("the card on screen is the request a click answers")
        CT.check("requests that left are unpublished before the screen moves", count("\n        publishRequests()\n        apply(effects, shown: shown, left: left)\n", in: code), 1)
        CT.check("the approval mirror is the oldest approval", count("\n        if let entry = state.requests.first(.approval), case .approval(let info) = requestCards[entry.id] { approval = info }\n", in: code), 1)
        CT.check("an approval is told apart by its token", count("\n        if state.pendingApproval?.token != approval?.token { state.pendingApproval = approval }\n", in: code), 1)
        CT.check("the question mirror is the oldest question, told apart by its request id",
                 [count("\n        let entry = state.requests.first(.question)\n        let questionId = entry?.id ?? \"\"\n        guard state.questionCardId != questionId else { return }\n", in: code),
                  count(".onChange(of: state.questionCardId) { _, _ in resetQuestionState() }", in: viewCode)], [1, 1])
        CT.check("a permission click answers the oldest approval, and each question click the oldest question",
                 [count("\n        guard let entry = AppState.shared.requests.first(.approval) else { return }\n", in: code),
                  count("\n        guard let entry = AppState.shared.requests.first(.question) else { return }\n", in: code)], [1, 2])
        CT.check("the pill is named for the front request",
                 count("\n        guard let front = state.requests.front, let project = requestProjects[front.id],\n", in: code), 1)
        CT.check("each button sends its own decision", count(##"""

        let json: String
        switch decision {
        case "allow":  json = #"{"permissionDecision":"allow"}"#
        case "always": json = #"{"permissionDecision":"always"}"#
        case "ask":    json = #"{"permissionDecision":"ask"}"#
        default:       json = #"{"permissionDecision":"deny"}"#
        }

"""##, in: code), 1)

        CT.section("a request that leaves answers or closes its connection, and a hang-up removes it")
        CT.check("every id that left closes its line, with a line only for a question that timed out", count(##"""

        for id in ids {
            var line: String? = nil
            switch left[id] {
            case .approval(let info): resolveApprovalKitten(info)
            case .question: if reason == .timedOut { line = #"{"permissionDecision":"ask"}"# }
            case nil: break
            }
            closeRequestLine(id, sending: line)
        }

"""##, in: code), 1)
        CT.check("a hang-up hands its request off, and the cancel handler closes the fd", count("""

        source.setEventHandler { [weak self] in self?.leaveRequests([id], reason: .handedOff) }
        source.setCancelHandler { close(fd) }
        source.resume()

""", in: code), 1)
        CT.check("a closed line is cancelled, after the write when there is one", count("""

    private func closeRequestLine(_ id: String, sending text: String?) {
        guard let line = requestLines.removeValue(forKey: id) else { return }
        guard let text else { line.source.cancel(); return }
        Task.detached { [weak self] in
            self?.sendLine(fd: line.fd, text: text)
            DispatchQueue.main.async { line.source.cancel() }
        }
    }

""", in: code), 1)
        CT.check("a deadline removes its request as timed out", count("\n    private func expireRequest(_ id: String) {\n        leaveRequests([id], reason: .timedOut)\n    }\n", in: code), 1)
        CT.check("a removal keeps the reason of the ids it names", count("\n    private func leaveRequests(_ ids: [String], reason: RequestLeave) {\n        pruneRequests(except: ids)\n", in: code), 1)
        CT.check("arrivals and the expiry read the clock in milliseconds, the unit of the lifetimes",
                 [count("at: Date().timeIntervalSince1970 * 1000))", in: code), count("probe.prune(now: Date().timeIntervalSince1970 * 1000)", in: code)], [2, 1])

        CT.section("a queued request reaches the screen")
        CT.check("a show focuses, holds and opens the island", count("""

            case .show(let id):
                guard let entry = state.requests.entries.first(where: { $0.id == id }) else { continue }
                if focusBeforeRequests == nil { focusBeforeRequests = state.focusId }
                nameFrontPill()
                withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { state.focusId = entry.pillId }
                state.showCardState(id: entry.pillId, state: entry.kind == .question ? .question : .approval)
                state.isPinned = true
                expandIfNeeded(to: entry.kind == .question ? .question : .approval)

""", in: code), 1)
        CT.check("both arrivals store the queue, publish its cards and apply its effects",
                 count("\n        state.requests = queue\n        publishRequests()\n        apply(admitted.effects, shown: nil, left: [:])\n", in: code), 2)
        CT.check("what a hook event resolves is stored, then settled", count("""

        if !verdict.resolved.isEmpty {
            state.requests = queue
            settleRequests(verdict.resolved, shown: shown, effects: verdict.effects, reason: .handedOff)
        }

""", in: code), 1)
        CT.check("an emptied queue releases the pin", count("\n            case .overview, .noteHandled, .noteStillWaiting:\n                state.isPinned = false\n", in: code), 1)
        CT.check("with nothing queued the event gate does not run, nor serialize the input", count("""

        var approvalHeld = false
        if !state.requests.isEmpty {
            let gate = gateRequests(name: name, sessionId: sessionId, pillId: agentId, tool: payload["tool_name"] as? String ?? "",
                                    inputKey: Self.approvalInputKey(payload["tool_input"] as? [String: Any] ?? [:]))
            if gate.hold { return }
            approvalHeld = gate.pillHeld
        }

""", in: code), 1)

        CT.section("RequestQueue.swift is pure")
        CT.checkTrue("it imports only Foundation and starts nothing", queue.contains("import Foundation") && count("import ", in: queue) == 1
                     && !queue.contains("Timer") && !queue.contains("DispatchQueue") && !queue.contains("AppKit") && !queue.contains("SwiftUI"))

        CT.finish()
    }
}

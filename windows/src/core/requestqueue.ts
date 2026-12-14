// The request queue on Windows and Linux (B1 + F11, docs/REQUESTS-CONTRACT.md): a permission request that arrives while a card is already on screen waits in line
// instead of replacing it. A hand port of the Mac's NotchBuddy/Sources/App/RequestQueue.swift; the rule is tests/fixtures/requests/reference.py, replayed by
// windows/scripts/cat-tests/request-queue.test.mjs. Pure: the caller passes the clock (`prune`) and every event; no window, no State, no timer.
// Windows and Linux have no question card, so a question kind is accepted but never arrives there.

export type RequestKind = "approval" | "question";
export type RequestLeave = "answered" | "handedOff" | "timedOut";
export type PendingVerdict = "resolves" | "passes" | "holds";

export interface RequestEntry {
  id: string;
  seq: number;          // receipt number: the queue keeps this order, ties broken by id
  kind: RequestKind;
  sessionId: string;
  pillId: string;
  tool: string;         // "AskUserQuestion" for a question
  inputKey: string;     // "" for a question
  at: number;           // ms, wall clock at receipt
}

export type RequestEffect =
  | { do: "show" | "handBack"; id: string }
  | { do: "badge" | "releasePill"; pill: string }
  | { do: "ledgerAnswered"; session: string }
  | { do: "overview" }
  | { do: "noteHandled" | "noteStillWaiting"; pill: string };

export interface RequestConfig {
  maxPerKind: number;
  lifetimeMs: { approval: number; question: number };
  questionsFirst: boolean;
}

export interface RequestEventVerdict {
  resolved: string[];
  hold: boolean;
  pillHeld: boolean;
  effects: RequestEffect[];
}

export const TAURI_REQUEST_CONFIG: RequestConfig = {
  maxPerKind: 16,
  lifetimeMs: { approval: 110_000, question: 120_000 },
  questionsFirst: true,
};

// HookOrigin.pendingVerdict, transcribed (NotchBuddy/Sources/App/HookOrigin.swift).
export function pendingVerdict(eventName: string, sameSession: boolean, sameTool: boolean, sameInput: boolean): PendingVerdict {
  if (!sameSession) return "passes";
  switch (eventName) {
    case "PostToolUse":
    case "PostToolUseFailure":
      return sameTool && sameInput ? "resolves" : "holds";
    case "Stop":
    case "StopFailure":
    case "UserPromptSubmit":
    case "SessionEnd":
    case "Interrupt":
      return "resolves";
    default:
      return "holds";
  }
}

const byReceipt = (a: RequestEntry, b: RequestEntry): number => (a.seq - b.seq) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);

export class RequestQueue {
  private readonly config: RequestConfig;
  private items: RequestEntry[] = [];

  constructor(config: RequestConfig = TAURI_REQUEST_CONFIG) {
    this.config = config;
  }

  // MARK: queries

  /** The card that shows: the lowest-seq question when questions go first, else the lowest-seq entry. */
  get front(): RequestEntry | null {
    if (this.config.questionsFirst) {
      const question = this.items.find((e) => e.kind === "question");
      if (question) return question;
    }
    return this.items[0] ?? null;
  }

  get isEmpty(): boolean { return this.items.length === 0; }

  get entries(): readonly RequestEntry[] { return this.items; }

  first(kind: RequestKind): RequestEntry | null { return this.items.find((e) => e.kind === kind) ?? null; }

  contains(id: string): boolean { return this.items.some((e) => e.id === id); }

  admits(kind: RequestKind): boolean { return this.items.filter((e) => e.kind === kind).length < this.config.maxPerKind; }

  /** A request handed back past the cap is never fed to Projects as a wait, so this is the same rule as `admits`. */
  countsAsWait(kind: RequestKind): boolean { return this.admits(kind); }

  waiting(pillId: string, kind?: RequestKind): boolean {
    return this.items.some((e) => e.pillId === pillId && (kind === undefined || e.kind === kind));
  }

  /** A card is on screen when the island is open on the view that shows the front request. */
  static cardOnScreen(front: RequestKind | null, expanded: boolean, view: string): boolean {
    return expanded && front !== null && view === front;
  }

  // MARK: changes

  admit(entry: RequestEntry): { admitted: boolean; effects: RequestEffect[] } {
    if (!this.admits(entry.kind)) return { admitted: false, effects: [{ do: "handBack", id: entry.id }] };
    const before = this.front;
    this.items = [...this.items, entry].sort(byReceipt);
    const after = this.front;
    if (after && after.id !== before?.id) return { admitted: true, effects: [{ do: "show", id: after.id }] };
    return { admitted: true, effects: [{ do: "badge", pill: entry.pillId }] };
  }

  leave(ids: readonly string[], reason: RequestLeave): RequestEffect[] {
    return this.remove(ids, reason).effects;
  }

  /** A hook event on this pill and session: the entries it resolves leave as handed off. An approval that stays on hold is kept (questions never hold). */
  event(name: string, sessionId: string, pillId: string, tool: string, inputKey: string): RequestEventVerdict {
    const resolving = this.items
      .filter((e) => e.pillId === pillId && e.sessionId === sessionId
        && pendingVerdict(name, true, e.tool === tool, e.kind === "question" || e.inputKey === inputKey) === "resolves")
      .map((e) => e.id);
    const { removed, effects } = this.remove(resolving, "handedOff");
    const hold = removed.length === 0
      && this.items.some((e) => e.kind === "approval" && e.pillId === pillId && e.sessionId === sessionId);
    return { resolved: removed.map((e) => e.id), hold, pillHeld: this.waiting(pillId), effects };
  }

  /** Entries whose lifetime has run out leave as timed out. A request that is `lifetime` old exactly is expired. */
  prune(now: number): { removed: string[]; effects: RequestEffect[] } {
    const expired = this.items.filter((e) => now - e.at >= this.config.lifetimeMs[e.kind]).map((e) => e.id);
    const { removed, effects } = this.remove(expired, "timedOut");
    return { removed: removed.map((e) => e.id), effects };
  }

  /** Removes the entries with these ids and returns them with the effects, in the contract's order: releasePill, ledgerAnswered, then the front's effect. */
  private remove(ids: readonly string[], reason: RequestLeave): { removed: RequestEntry[]; effects: RequestEffect[] } {
    const old = this.front;
    const wanted = new Set(ids);
    const removed = this.items.filter((e) => wanted.has(e.id));
    if (removed.length === 0) return { removed, effects: [] };
    const gone = new Set(removed.map((e) => e.id));
    this.items = this.items.filter((e) => !gone.has(e.id));

    const effects: RequestEffect[] = [];
    const released = new Set<string>();
    for (const entry of removed) {
      if (!released.has(entry.pillId) && !this.waiting(entry.pillId)) {
        released.add(entry.pillId);
        effects.push({ do: "releasePill", pill: entry.pillId });
      }
    }
    const only = removed[0];
    if (reason === "answered" && removed.length === 1 && only.kind === "approval"
      && !this.items.some((e) => e.kind === "approval" && e.sessionId === only.sessionId)) {
      effects.push({ do: "ledgerAnswered", session: only.sessionId });
    }
    if (old && gone.has(old.id)) {
      const next = this.front;
      if (next) effects.push({ do: "show", id: next.id });
      else if (old.kind === "question" || reason === "answered") effects.push({ do: "overview" });
      else if (reason === "handedOff") effects.push({ do: "noteHandled", pill: old.pillId });
      else effects.push({ do: "noteStillWaiting", pill: old.pillId });
    }
    return { removed, effects };
  }
}

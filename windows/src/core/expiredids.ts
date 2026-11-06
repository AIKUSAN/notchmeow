// Approval request ids that Rust has already given up on (B8 fix round, item 2). takeHook waits for the foreground app before the card is built, so an
// `approval-expired` can arrive first; the page then remembers the id and never builds that card. Ids are `pid-counter` strings that never repeat, so a
// small cap is enough; the oldest id is forgotten first. No timers. Pure, so the plain-Node checks can load it.

/** How many expired request ids the page remembers. */
export const EXPIRED_IDS_CAP = 16;

export class ExpiredIds {
  /** Insertion order: the first key is the oldest. */
  private readonly ids = new Set<string>();

  /** Remembers an expired request id. A non-string or empty id is ignored; a repeat changes nothing. */
  remember(id: unknown): void {
    if (typeof id !== "string" || id === "") return;
    if (this.ids.has(id)) return;
    this.ids.add(id);
    if (this.ids.size > EXPIRED_IDS_CAP) {
      const oldest = this.ids.values().next().value;
      if (oldest !== undefined) this.ids.delete(oldest);
    }
  }

  /** Whether this id was remembered as expired (and not yet forgotten by the cap). Anything but a non-empty string is never found. */
  has(id: unknown): boolean {
    return typeof id === "string" && id !== "" && this.ids.has(id);
  }
}

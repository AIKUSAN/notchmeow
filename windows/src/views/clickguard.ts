// A fresh permission card ignores clicks for its first 600 ms: it opens under a pointer that was busy with the window underneath, and a click meant for that window
// must not land on Allow or Deny. The keyboard (Y and N) is not a click and is not guarded. Pure: the clock is passed in.

export const CLICK_GUARD_MS = 600;

export class ClickGuard {
  private shownFor: string | null = null;
  private shownAt = 0;

  /** Tells the guard which request's card is on screen now, null while none is (another view, the island folded), so that a card coming back waits again.
   * A request it was not showing starts the 600 ms; the same request again changes nothing. True when what is on screen changed. */
  shown(requestId: string | null, now: number): boolean {
    if (requestId === this.shownFor) return false;
    this.shownFor = requestId;
    this.shownAt = now;
    return true;
  }

  /** True while a click must be ignored: the request it would answer (the queue's front, which can move before the card is drawn again) has not been on screen for 600 ms. */
  blocks(requestId: string | null, now: number): boolean {
    return requestId === null || requestId !== this.shownFor || now - this.shownAt < CLICK_GUARD_MS;
  }
}

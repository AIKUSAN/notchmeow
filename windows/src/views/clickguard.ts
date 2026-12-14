// A fresh permission card ignores clicks for its first 600 ms: it opens under a pointer that was busy with the window underneath, and a click meant for that window
// must not land on Allow or Deny. Y and N on the buttons are labels only, no key is bound; a focused button's Enter or Space is a click and is guarded with the rest.
// A press that began on another card answers nothing. Pure: the clock is passed in.

export const CLICK_GUARD_MS = 600;

export class ClickGuard {
  private shownFor: string | null = null;
  private shownAt = 0;
  /** The request drawn when the pointer last went down on a button, until the next click; undefined with no press (Enter or Space). */
  private pressedOn: string | null | undefined;

  /** A press inside the 600 ms means no request, so its click is ignored however late the release comes. */
  press(now: number): void { this.pressedOn = now - this.shownAt < CLICK_GUARD_MS ? null : this.shownFor; }

  /** Tells the guard which request's card is on screen now, null while none is (another view, the island folded), so that a card coming back waits again.
   * A request it was not showing starts the 600 ms; the same request again changes nothing. True when what is on screen changed. */
  shown(requestId: string | null, now: number): boolean {
    if (requestId === this.shownFor) return false;
    this.shownFor = requestId;
    this.shownAt = now;
    return true;
  }

  /** True while a click must be ignored: the request it would answer (the queue's front, which can move before the card is drawn again) has not been on screen for 600 ms,
   * or the press that made it began on another card. Asked once per click: it spends the press. */
  blocks(requestId: string | null, now: number): boolean {
    const pressed = this.pressedOn;
    this.pressedOn = undefined;
    if (pressed !== undefined && pressed !== requestId) return true;
    return requestId === null || requestId !== this.shownFor || now - this.shownAt < CLICK_GUARD_MS;
  }
}

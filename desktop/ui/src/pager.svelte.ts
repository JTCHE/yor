// The sidebar's spaces side by side, under two fingers [SpacePagerView, MainWindowController+Library]: the strip follows a
// swipe and settles on Arc's spring; before the first space the Library comes in, and past the last one the "+".
//
// A page hears a wheel's movement but not when the fingers lift: the engine tells that (`told`), and without it (the stand-in,
// a computer whose touch pad has no phases) a swipe ends once nothing has come for a while.
import { moves } from "./motion";
import { type Sample, Wheel, landing, librarySpeed, libraryTarget, lines, newSpace, omega, plusSpring, revealed, settling, settlingSpeed, speed, strip, travelTo, travelPerReveal, turn } from "./swipe";

export interface Library {
  /** How far in it is, and where it is headed on its own; nothing when the space can't have it now. */
  reveal(): number;
  toward(): number | undefined;
  open(): boolean;
  /** It would come in from here: the sidebar shows, docked or over the page. */
  allowed(): boolean;
  width(): number;
  /** Opened from a hidden sidebar, which it goes back to. */
  fromHidden(): boolean;
  /** Under the fingers; nothing from the space. */
  drag(reveal: number): void;
  settle(to: 0 | 1, speed: number): void;
  press(): void;
}
interface Deps { spaces(): { id: string }[]; focused(): number; width(): number; off(): boolean; offersNew(): boolean; focus(id: string): void; library: Library; newSpace(): void; /** The Create a Space page is up: a swipe back takes it out [SpaceCreationSwipe]. */ creating(): boolean; cancel(): void }

const quiet = 100;

export class Pager {
  /** Where the strip shows, in spaces from the one that is open. */
  at = $state(0);
  /** The spaces drawn, from and to that one; the one whose ground shows through, and how far away it is whole. */
  from = $state(0);
  to = $state(0);
  ground = $state<{ id: string; span: number }>();
  /** Pulled past the last space, in points, and how far out its "+" is. */
  pull = $state(0);
  shown = $state(0);
  tracking = $state(false);
  /** How far out that page is, 0 in its place and 1 gone. */
  out = $state(0);
  leaves = $state(false);

  private axis: "undecided" | "vertical" | "horizontal" | "tail" = "vertical";
  private x = 0;
  private y = 0;
  private travel = 0;
  private samples: Sample[] = [];
  private library: number | undefined;
  private toward: number | undefined;
  private spent = false;
  private last = -Infinity;
  private touch: boolean | undefined;
  private phased = false;
  private lifts: ReturnType<typeof setTimeout> | undefined;
  private frame = 0;
  private pending: { id: string; step: number } | undefined;
  private fullSince: number | undefined;
  private wheel = new Wheel();
  constructor(private deps: Deps) {}

  get moving(): boolean { return this.at !== 0 || this.tracking; }

  /** The engine's word on the wheel: a touch pad's fingers came down, or left it. */
  told(what: { phase: string; touch: boolean }): void {
    this.touch = what.touch;
    if (!what.touch) return;
    this.phased = true;
    if (what.phase === "began") this.begins(); else this.lift();
  }

  private begins(): void {
    if (this.axis === "horizontal") this.lift();
    this.axis = "undecided";
    this.x = this.y = 0;
  }

  /** A wheel over the sidebar or the Library; `leaves`: what is under it has nothing left to scroll that way. True: it is the pager's. */
  wheeled(e: WheelEvent, leaves = true): boolean {
    const now = e.timeStamp / 1000, dx = -e.deltaX, dy = -e.deltaY, ticks = e as WheelEvent & { wheelDeltaX?: number; wheelDeltaY?: number };
    if (e.ctrlKey || this.deps.off()) return false;
    const notched = this.touch === undefined ? e.deltaMode !== 0 || ((ticks.wheelDeltaX ?? 1) % 120 === 0 && (ticks.wheelDeltaY ?? 1) % 120 === 0) : !this.touch;
    if (notched) {
      const by = lines((ticks.wheelDeltaX ?? dx) / 40, (ticks.wheelDeltaY ?? dy) / 40, e.shiftKey);
      if (by === undefined || !leaves) return false;
      this.step(this.wheel.step(by, now));
      return true;
    }
    if (!this.phased && now - this.last > quiet / 1000) this.begins();
    this.last = now;
    const mine = this.moved(dx, dy, now, leaves);
    if (this.axis === "horizontal") {
      clearTimeout(this.lifts);
      if (!this.phased) this.lifts = setTimeout(() => this.lift(), quiet);
    }
    return mine;
  }

  /** A finger on the screen: down, then as far as it went since, then up. True: it is the pager's. */
  finger(step: "down" | "up" | { dx: number; dy: number }, time = 0, leaves = true): boolean {
    if (step === "down") { if (!this.deps.off()) this.begins(); return false; }
    if (step === "up") {
      const mine = this.axis === "horizontal";
      this.lift();
      this.axis = "vertical";
      return mine;
    }
    return !this.deps.off() && this.moved(step.dx, step.dy, time / 1000, leaves);
  }

  private moved(dx: number, dy: number, now: number, leaves: boolean): boolean {
    if (this.axis === "tail") return true;
    if (this.axis === "vertical") return false;
    if (this.axis === "undecided") {
      this.x += dx;
      this.y += dy;
      if (Math.max(Math.abs(this.x), Math.abs(this.y)) <= 6) return false;
      if (Math.abs(this.x) <= Math.abs(this.y) * 1.2 || !leaves) { this.axis = "vertical"; return false; }
      this.axis = "horizontal";
      this.start();
      this.track(this.x, now);
    } else this.track(dx, now);
    return true;
  }

  /** The page `step` away, as a wheel or a mouse's side buttons turn it. */
  step(step: number): void {
    if (!step) return;
    const { deps } = this, toward = deps.library.toward(), to = turn(step, deps.focused(), deps.spaces().length, toward === undefined ? deps.library.open() : toward === 1, deps.library.allowed());
    if (typeof to === "number") deps.focus(deps.spaces()[to]!.id);
    else if (to) deps.library.press();
  }

  private start(): void {
    cancelAnimationFrame(this.frame);
    this.frame = 0;
    this.tracking = true;
    this.leaves = false;
    this.samples = [];
    this.spent = false;
    if (this.deps.creating()) { this.travel = this.out * this.deps.width(); return; }
    this.travel = travelTo(this.at, this.deps.width());
    const { library } = this.deps, reveal = library.reveal();
    this.toward = library.toward();
    this.library = reveal || library.open() ? reveal : this.deps.focused() === 0 && library.allowed() ? 0 : undefined;
    if (this.library !== undefined) this.travel = 0;
    [this.from, this.to] = [-1, 1];
  }

  private track(dx: number, time: number): void {
    const { deps } = this, width = deps.width();
    this.travel += dx;
    this.samples = [...this.samples, { time, dx }].filter((s) => time - s.time <= 0.08);
    if (deps.creating()) { this.out = Math.min(Math.max(this.travel / Math.max(1, width), 0), 1); return; }
    if (this.spent || this.tracksLibrary()) return this.pulled(0);
    const spaces = deps.spaces(), index = deps.focused(), { at, pull } = strip(this.travel, width, index, spaces.length, deps.offersNew());
    const beside = at ? spaces[index + Math.sign(at)] : undefined;
    this.ground = beside && { id: beside.id, span: 1 };
    this.at = at;
    this.pulled(pull);
  }

  private tracksLibrary(): boolean {
    if (this.library === undefined) return false;
    const { library } = this.deps, r = revealed(this.library, this.travel, library.width(), this.toward);
    if (r === undefined) {
      if (this.library !== 0) {
        // Back on the space and beyond: the swipe heads for the next one with what is left of it.
        this.travel += this.library * travelPerReveal;
        this.library = 0;
        this.toward = undefined;
        const hidden = library.fromHidden();
        library.settle(0, 0);
        if (hidden) { this.library = undefined; this.spent = true; return true; }
      } else if (library.reveal()) library.settle(0, 0);
      return false;
    }
    this.at = 0;
    if (r || library.reveal()) library.drag(r);
    return true;
  }

  private pulled(pull: number): void {
    const full = pull >= newSpace.fill;
    this.fullSince = full ? (this.fullSince ?? performance.now()) : undefined;
    this.pull = pull;
    this.shown = Math.min(1, pull / newSpace.show);
  }

  /** The fingers left the pad, or rest. */
  lift(): void {
    clearTimeout(this.lifts);
    if (this.axis !== "horizontal") { if (this.phased) this.axis = this.axis === "tail" ? "tail" : "vertical"; return; }
    this.axis = "tail";
    this.tracking = false;
    const { deps, samples } = this, width = deps.width();
    if (deps.creating()) {
      const over = samples.length ? samples.at(-1)!.time - samples[0]!.time : 0, v = over > 0.004 ? samples.reduce((s, x) => s + x.dx, 0) / over / Math.max(1, width) : 0;
      if (Math.abs(v) > 0.8 ? v > 0 && this.out > 0 : this.out > 0.5) deps.cancel(); else this.out = 0;
      return;
    }
    if (this.spent) { this.spent = false; this.library = undefined; return; }
    if (this.library !== undefined && deps.library.reveal()) {
      const v = librarySpeed(samples);
      this.library = undefined;
      deps.library.settle(libraryTarget(deps.library.reveal(), v) ? 1 : 0, v);
      return;
    }
    this.library = undefined;
    const spaces = deps.spaces(), index = deps.focused(), span = samples.length ? samples.at(-1)!.time - samples[0]!.time : 0;
    const v = speed(samples.reduce((s, x) => s + x.dx, 0), span, width), step = landing(this.at, v, -index, Math.max(-index, spaces.length - 1 - index)), left = step - this.at;
    const makes = this.fullSince !== undefined && performance.now() - this.fullSince > newSpace.hold * 1000;
    this.fullSince = undefined;
    if (makes) this.leaves = true;
    // The spring takes the speed as a share of what is left, within Arc's bounds.
    this.settle(step, Math.abs(left) > 0.001 ? Math.max(-4, Math.min(12, v / left)) * left : 0);
    if (step) { this.pending = { id: spaces[index + step]!.id, step }; deps.focus(this.pending.id); }
    if (makes) { this.pulled(0); deps.newSpace(); }
  }

  /** Another space is open: the strip is told from it now, and goes on to it. */
  went(was: { id: string; index: number }, id: string, index: number): void {
    const by = index - was.index, mine = this.pending?.id === id && this.pending.step === by;
    this.pending = undefined;
    if (was.index < 0 || !by || !moves()) return this.rest();
    if (mine) {
      this.at -= by;
      this.target -= by;
      this.ground = { id: was.id, span: 1 };
      [this.from, this.to] = [Math.min(0, -by), Math.max(0, -by)];
      if (!this.frame && this.at !== this.target) this.settle(this.target, 0);
      return;
    }
    // From where it shows, across every space in between.
    this.at = this.at - by;
    this.ground = { id: was.id, span: Math.abs(this.at) || 1 };
    [this.from, this.to] = [Math.min(0, Math.floor(this.at)), Math.max(0, Math.ceil(this.at))];
    this.settle(0, 0);
  }

  private target = 0;
  private x0 = 0;
  private rest(): void {
    cancelAnimationFrame(this.frame);
    this.frame = 0;
    [this.at, this.from, this.to, this.target, this.pull, this.shown] = [0, 0, 0, 0, 0, 0];
    this.ground = undefined;
  }

  private settle(target: number, v: number): void {
    cancelAnimationFrame(this.frame);
    this.target = target;
    this.x0 = this.at - target;
    if (!moves()) { this.at = target; if (!target) this.rest(); return; }
    let start: number | undefined, before = 0, out: [number, number] = [this.shown, 0];
    const pull = this.pull, x0 = this.x0;
    const step = (now: number) => {
      // The first frame shows a frame's worth of it.
      start ??= now - 1000 / 60;
      const t = (now - start) / 1000, x = settling(x0, v, t);
      out = plusSpring(out, 0, t - before);
      before = t;
      this.at = this.target + x;
      [this.pull, this.shown] = [pull * Math.exp(-omega * t) * (1 + omega * t), Math.max(0, out[0])];
      const still = Math.abs(x) * this.deps.width() < 0.25 && Math.abs(settlingSpeed(x0, v, t)) * this.deps.width() < 5;
      if (!still || (this.shown > 0.001 && t < 1)) { this.frame = requestAnimationFrame(step); return; }
      this.frame = 0;
      this.at = this.target;
      if (!this.target) this.rest();
      // The shell has not said that the space changed: it hasn't.
      else setTimeout(() => { if (this.target && !this.tracking) { this.pending = undefined; this.rest(); } }, 500);
    };
    this.frame = requestAnimationFrame(step);
  }
  stop(): void { cancelAnimationFrame(this.frame); clearTimeout(this.lifts); }
}

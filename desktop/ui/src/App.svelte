<script lang="ts">
  import { groundOf, overPage } from "./glass";
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import { fade } from "svelte/transition";
  import Agents from "./Agents.svelte";
  import { bannerHeight, bannerOf, mark as markAgents } from "./agentPages.svelte";
  import BoostEditor from "./BoostEditor.svelte";
  import { boost, look as boostLook, pickMenu } from "./boosts";
  import CommandBar from "./CommandBar.svelte";
  import Easel from "./Easel.svelte";
  import { shrunk, small } from "./easels";
  import { shutter } from "./shutter";
  import Elsewhere from "./Elsewhere.svelte";
  import type { PaneState, BoostPick, Command, Host, LibraryState, Row, ShellState, IconOf, WheelTold, WindowTold } from "./host";
  import { held, rightAlt, shellKey } from "./keys";
  import Library from "./Library.svelte";
  import Little from "./Little.svelte";
  import { libraryWidth, pageWidth } from "./library";
  import { variables } from "./look";
  import Lights from "./Lights.svelte";
  import LockedSpace from "./LockedSpace.svelte";
  import Home from "./Home.svelte";
  import IconPicker from "./IconPicker.svelte";
  import { icons } from "./icons.svelte";
  import Menu from "./Menu.svelte";
  import MoreMenu from "./MoreMenu.svelte";
  import MediaPreview from "./MediaPreview.svelte";
  import { createMenu, hexOf, rowMenu, shareMenu, type MenuItem } from "./menus";
  import { fingers, lifted } from "./touch";
  import { lingers, moves, sidebarEase, sidebarMs, spaceMs, turns } from "./motion";
  import { Pager } from "./pager.svelte";
  import { colours as coloursOf } from "./palette";
  import { pinDrag, pressPin } from "./pins";
  import Navigation from "./Navigation.svelte";
  import NewSpace from "./NewSpace.svelte";
  import Peek from "./Peek.svelte";
  import { allBut, around as cut, cardIn, look as peekLook, popAt, slideMs, standing, standingMs, stands } from "./peek";
  import { settling, settlingSpeed, underAlpha } from "./swipe";
  import Switcher from "./Switcher.svelte";
  import Capture from "./Capture.svelte";
  import PageOver from "./PageOver.svelte";
  import Portrait from "./Portrait.svelte";
  import { over as pageOver } from "./pages.svelte";
  import PanelWindow from "./PanelWindow.svelte";
  import Panes from "./Panes.svelte";
  import { drag, dropsNowhere, endDrag, follows, overNothing, pageHas, strays } from "./drag.svelte";
  import { dropped as letGo, isOutside } from "./drop";
  import Ghost from "./Ghost.svelte";
  import LinkEdges from "./LinkEdges.svelte";
  import Dialog from "./Dialog.svelte";
  import Permission from "./Permission.svelte";
  import Essentials from "./Essentials.svelte";
  import ShareCra from "./ShareCra.svelte";
  import LoadingBar from "./LoadingBar.svelte";
  import ProfileDialog from "./ProfileDialog.svelte";
  import DeveloperExtensions from "./DeveloperExtensions.svelte";
  import SiteControls from "./SiteControls.svelte";
  import { barHeight } from "./toolbar";
  import NotifyMe from "./NotifyMe.svelte";
  import Translate from "./Translate.svelte";
  import TranslateSelection from "./TranslateSelection.svelte";
  import Import from "./Import.svelte";
  import Settings from "./Settings.svelte";
  import SidePanel from "./SidePanel.svelte";
  import { panelWidth } from "./sidePanel";
  import { extensionLooks } from "./extensionIcons.svelte";
  import ExtensionIcon from "./ExtensionIcon.svelte";
  import FolderPreview from "./FolderPreview.svelte";
  import SitePreview from "./SitePreview.svelte";
  import TabCard from "./TabCard.svelte";
  import ThemeEditor from "./ThemeEditor.svelte";
  import Update from "./Update.svelte";
  import DownloadFlight from "./DownloadFlight.svelte";
  import DownloadLanding from "./DownloadLanding.svelte";
  import ColorPicker from "./ColorPicker.svelte";
  import CreateMenu from "./CreateMenu.svelte";
  import Toast from "./Toast.svelte";
  import Tips from "./Tips.svelte";
  import ZapShelf from "./ZapShelf.svelte";
  import Sidebar from "./Sidebar.svelte";
  import Hang from "./Hang.svelte";
  import WindowButtons from "./WindowButtons.svelte";
  import { captionsWidth, desktops } from "./captions.svelte";

  let { host }: { host: Host } = $props();
  let shell = $state.raw<ShellState>();
  /** The + menu, over its button. */
  let making = $state.raw<{ middle: number; top: number }>();
  const turn = { dialog: turns(), translate: turns(), selection: turns(), notify: turns(), controls: turns(), icon: turns(), colour: turns() };
  /** A narrow sidebar's ••• is open, under there. */
  let more = $state.raw<{ middle: number; bottom: number }>();
  let menu = $state.raw<{ items: MenuItem[]; x: number; y: number; up?: boolean; end?: boolean }>();
  /** The picture of Library ▸ Media that is open, and where its tile was. */
  let media = $state.raw<{ path: string; from: DOMRect }>();
  /** Change Space Icon… and a split's: the picker points at that icon. */
  let picking = $state.raw<{ id: string; x: number; y: number; up: boolean }>();
  function pickIcon({ id, at }: { id: string; at: string }) {
    const box = document.querySelector(`[data-icon="${at} ${id}"]`)?.getBoundingClientRect();
    if (box) picking = { id, x: box.x + box.width / 2, y: at === "dock" ? box.y : box.bottom, up: at === "dock" };
  }
  /** A colour of its own [showGroupColorPicker], and the menu it was asked from, which its Back opens again. */
  let colouring = $state.raw<{ id: string; act: string; value?: string; row: { x: number; y: number; w: number; h: number }; from: { x: number; y: number } }>();
  function pickColour({ id, act, value }: { id: string; act: string; value?: string }) {
    const from = { x: menu?.x ?? 0, y: menu?.y ?? 0 }, box = document.querySelector(["sidebar", "card"].map((at) => `[data-icon="${at} ${id}"]`).join())?.closest(".row, .favorites button")?.getBoundingClientRect();
    colouring = { id, act, value, from, row: box ? { x: box.x, y: box.y, w: box.width, h: box.height } : { ...from, w: 0, h: 0 } };
  }
  const coloured = $derived.by(() => {
    for (const s of (colouring && shell?.spaces) || []) for (const [list, pinned] of [[s.favorites, true], [s.pinned, true], [s.today, false]] as const) { const row = find(list, colouring!.id); if (row) return { row, pinned, space: s }; }
    return undefined;
  });
  function colourBack() {
    const { from } = colouring!, { row, pinned, space } = coloured!;
    colouring = undefined;
    menu = { items: rowMenu(row, pinned, space, shell!), ...from };
  }
  const picked = $derived.by((): { icon: IconOf; kind: "space" | "split" | "folder" | "tab"; group?: "logo" | "folder" | "picked"; replaces?: boolean } | undefined => {
    const space = picking && shell?.spaces.find((s) => s.id === picking!.id);
    if (space) return { icon: space, kind: "space" };
    if (picking && picking.id === shell?.newSpace?.id) return { icon: shell.newSpace, kind: "space" };
    const all = (rows: Row[]): Row[] => rows.flatMap((r) => [r, ...all(r.children)]);
    const row = picking && shell && all(shell.spaces.flatMap((s) => [...s.favorites, ...s.pinned, ...s.today])).find((r) => r.id === picking!.id), split = row?.split;
    if (row?.look?.picks) return { icon: { emoji: "" }, kind: "tab", group: row.look.picks };
    if (row?.folder) return { icon: row.look?.icon?.startsWith("emoji:") ? { emoji: row.look.icon.slice(6) } : { emoji: "", symbol: row.look?.icon }, kind: "folder", replaces: row.look?.replaces };
    if (row && !split) return { icon: { emoji: "" }, kind: "tab" };
    return split ? { icon: { emoji: split.emoji ?? "", symbol: split.symbol }, kind: "split" } : undefined;
  });
  const width = $derived(shell?.sidebarWidth ?? 328);
  /** The sidebar is on the right [SidebarSide]: the window is the left one's mirror, but for its buttons. */
  const right = $derived(!!shell?.look?.right);
  /** The sidebar over the page, or on its way to the page's side: it is in front until it is there. */
  let out = $state(false);
  let going: "docks" | "tucks" | undefined;
  let moved = $state(0);
  const beside = $derived(!!shell?.sidebar || !!shell?.floating);
  /** The page's frame while a download lands over it [DownloadLandingButton.target]: with the sidebar's own button out of sight, but not on a page in full screen. */
  let landing = $state.raw<DOMRect>(), flown = 0;
  $effect(() => {
    const n = shell?.downloads.flight?.n, hidden = !beside && !shell?.library && !full;
    untrack(() => { if (!hidden) landing = undefined; else if (n && n !== flown) landing ??= page?.getBoundingClientRect(); });
    if (n) flown = n;
  });
  $effect(() => { void around; void tall; untrack(() => { if (landing) landing = page?.getBoundingClientRect(); }); });
  // The Library [LibrarySwipe]: it slides in over the tabs, which stay put and recede; the sidebar goes to its width, and
  // the page follows its edge without being laid out again [LibraryWidth.page].
  let library = $state.raw<LibraryState>();
  let reveal = $state(0);
  let around = $state(1280);
  let tall = $state(800);
  const wanted = $derived(library ? libraryWidth(library.page, shell?.spaces.length ?? 1, around) : 0);
  let wide = $state(0);
  /** The tabs are under it, or beside the page. */
  const tabbed = $derived(shell?.library ? !shell.library.fromHidden : !!shell?.sidebar);
  const base = $derived(tabbed ? width : 0);
  /** contentInset and contentCornerRadius, or as far in and as round as Settings ▸ Page edges says. */
  const inset = $derived(shell?.look?.margin ?? 10), round = $derived(shell?.look?.corner ?? 6);
  /** Windows' buttons are there: not while the window has the screen. */
  const buttoned = $derived(!!shell?.caption && !shell.fullScreen && !shell.sideButtons);
  /** They are the sidebar's, or the Library's in its place, and the window's top is all the page's. */
  const sided = $derived(!!shell?.caption && !shell.fullScreen && !!shell.sideButtons);
  /** Windows' buttons are over the sidebar, or the Library, and the page has its whole height. */
  const capped = $derived(right && buttoned && (!!shell?.sidebar || !!shell?.library || reveal > 0));
  /** What the sidebar, or the Library, takes of the window's top at the right. */
  const lidded = $derived(capped || (sided && right && (!!shell?.sidebar || !!shell?.library || reveal > 0)));
  /** The sidebar's own row is under the buttons: beside them it has no room. */
  const lowers = $derived((buttoned || sided) && (right || sided) && !shell?.navigationInBar && width < captionsWidth() + 152);
  /** An extension's side panel, beside the page and as far from it as two panes are: its width, 0 without one or without the room. */
  const panelGap = $derived(shell?.look?.fills ? 6 : Math.max(6, inset));
  const panelRoom = $derived(around - (tabbed ? width + inset : 2 * inset));
  const panelled = $derived(shell?.sidePanel && !reveal ? panelWidth(shell.sidePanel.width, panelRoom, panelGap, shell.sidePanel.pages) : 0);
  let panelPage = $state<HTMLElement>();
  /** The bar in the window's top right corner: Windows' buttons are at its end. */
  const corner = $derived.by(() => {
    if (!shell || !buttoned || shell.little || capped || panelled) return undefined;
    const tops = shell.panes?.panes.filter((p) => p.frame.y < 1) ?? [];
    const last = tops.reduce<(typeof tops)[number] | undefined>((a, p) => (!a || p.frame.x > a.frame.x ? p : a), undefined);
    // Too narrow for its own buttons and these: they have their strip.
    return last?.bar && !last.floats && last.frame.width >= (tops.length > 1 ? 360 : 320) ? last : undefined;
  });
  /** The room a pane's bar takes above its page. */
  const barOf = (p: PaneState) => (p.floats ? 0 : barHeight(p.bar)) + banner(p.id);
  /** An agent changes the page's headers: the line that says so is above it, and the page as much lower. */
  const banner = (id?: string) => bannerOf(shell?.headers?.find((h) => h.page === id));
  $effect.pre(() => markAgents(shell?.agents));
  /** How far the page goes past the window beside the Library: its bar's end stays in sight. */
  const past = $derived(reveal ? Math.round(Math.max(0, wide + pageWidth(around, wide, tabbed ? width : undefined, inset) - around + inset) * Math.min(1, reveal)) : 0);
  /** The strip with Windows' buttons hides until it is needed, and the page has its room [DesktopFloatingBar.hidesTitle]. */
  const titleHides = $derived(!!shell?.hidesTitle && buttoned && !corner && !capped);
  /** What is above the page: contentInset, or the strip with Windows' buttons. */
  const pageTop = $derived(!titleHides && ((buttoned && !corner && !capped) || (shell?.loosePins && !shell.little)) ? 32 : inset);
  /** Where Windows' buttons end; without them, the window's top. */
  const buttonsEnd = $derived(corner ? inset + barHeight(corner.bar) : buttoned && !capped && !titleHides ? 32 : 0);
  let told = $state.raw<WindowTold>({ active: true, maximized: false, hovered: "", pressed: "" });
  /** What the sidebar's place takes of the window. */
  const column = $derived(reveal ? Math.round(reveal > 1 ? wide * reveal : base + (wide - base) * Math.max(0, reveal)) : width);
  /** Where the title bar begins: beside a sidebar at the left. */
  const titleFrom = $derived(shell?.sidebar && !right ? column : 0);
  let sliding = 0, widening = 0, passing = 0;
  /** While the sidebar comes or goes the page keeps the wider of its two sizes and moves past the window's edge: laid out
   *  again at each step it can't follow [SidebarSlidePages.frozen]. It is laid out once, as it leaves or once it is there. */
  let passes = $state(false);
  function pass() {
    cancelAnimationFrame(passing);
    passes = true;
    // One step more than the sidebar's, whose clock starts a frame later.
    run(sidebarMs + 34, (t) => t, () => moved++, (id) => (passing = id), () => { passes = false; moved++; });
  }
  function run(ms: number, ease: (t: number) => number, at: (t: number) => void, frame: (id: number) => void, done?: () => void) {
    const from = performance.now();
    const step = () => {
      const t = moves() ? Math.min(1, (performance.now() - from) / ms) : 1;
      at(ease(t));
      if (t < 1) frame(requestAnimationFrame(step)); else { frame(0); done?.(); }
    };
    step();
  }
  function follow(next: ShellState) {
    const was = library, opening = !shell?.library && !!next.library, closing = !!shell?.library && !next.library;
    if (next.library) library = next.library;
    if (next.library) {
      const to = libraryWidth(next.library.page, next.spaces.length, innerWidth), from = wide;
      if (!was || opening) wide = to;
      // showLibrary: another page of another width, over 0.1 s.
      else if (was.page !== next.library.page && to !== from) { cancelAnimationFrame(widening); run(100, sidebarEase, (t) => (wide = from + (to - from) * t), (id) => (widening = id)); }
    }
    if (!opening && !closing) return;
    asked = false;
    if (closing) { dropped = false; if (reveal && toward !== 0) slideTo(0); else if (!reveal) gone(); } else if (gripped !== undefined) reveal = gripped; else if (!dropped) slideTo(1);
  }
  // Two fingers on it [LibrarySwipe]: `gripped` is where they have it, and `toward` where it goes once let go. It opens as they
  // set off, so `asked` until the shell has, and `dropped` when they gave it up before.
  let gripped: number | undefined, toward: number | undefined, asked = false, dropped = false;
  let swiped = $state(false);
  const gone = () => { library = undefined; wide = 0; swiped = false; };
  function slideTo(to: 0 | 1, speed = 0) {
    cancelAnimationFrame(sliding);
    toward = to;
    const from = reveal - to;
    let start: number | undefined;
    const step = (now: number) => {
      start ??= now - 1000 / 60;
      const t = (now - start) / 1000, x = settling(from, speed, t);
      if (moves() && (Math.abs(x) * wide >= 0.25 || Math.abs(settlingSpeed(from, speed, t)) * wide >= 5)) { reveal = to + x; sliding = requestAnimationFrame(step); return; }
      reveal = to;
      toward = undefined;
      if (to) swiped = false; else gone();
    };
    if (moves()) sliding = requestAnimationFrame(step); else step(0);
  }
  const pager = new Pager({
    spaces: () => shell?.spaces ?? [], focused: () => shell?.spaces.findIndex((s) => s.id === shell?.focusedSpace) ?? 0, width: () => width,
    off: () => !shell || !!shell.swipeOff || !!shell.standalone || !!shell.little || (busy && !shell.newSpace) || !!shell.newSpace?.making || (!!shell.bar && !shell.home?.searching), offersNew: () => !shell?.incognito,
    focus: (id) => send({ do: "focusSpace", id }), newSpace: () => send({ do: "perform", title: "newSpace" }), creating: () => !!shell?.newSpace, cancel: () => send({ do: "cancelSpace" }),
    library: {
      reveal: () => reveal, toward: () => toward, open: () => !!shell?.library, allowed: () => beside, width: () => wide || wanted || 1, fromHidden: () => !!shell?.library?.fromHidden,
      drag(r) {
        cancelAnimationFrame(sliding);
        toward = undefined;
        gripped = r;
        swiped = true;
        dropped = false;
        if (!shell?.library && !asked) { asked = true; send({ do: "library", title: "open" }); }
        if (library && shell?.library) reveal = gripped;
      },
      settle(to, speed) {
        gripped = undefined;
        if (!to && (shell?.library || asked)) { dropped = !shell?.library; send({ do: "library", title: "leave" }); }
        if (library && reveal !== to) slideTo(to, speed);
      },
      press: () => send({ do: "library", title: "open" }),
    },
  });
  /** What is under a wheel over the Library has no more to scroll that way: the cards go first, and the rail takes no swipe. */
  function spent(event: WheelEvent): boolean {
    if (shell?.library?.page !== "spaces") return true;
    const cards = (event.target as Element).closest(".strip"), end = !!cards && cards.scrollLeft >= cards.scrollWidth - cards.clientWidth - 1, right = (event.deltaX || event.deltaY) > 0;
    return event.deltaX && !event.shiftKey ? (cards ? end && right : false) : !cards || (right ? end : cards.scrollLeft <= 1);
  }
  const wheel = (event: WheelEvent) => { if ((event.target as Element).closest("[data-pages]") && pager.wheeled(event, spent(event))) event.preventDefault(); };
  /** A finger across the sidebar goes from space to space, as two do on a touch pad. */
  let touch: { id: number; x: number; y: number } | undefined;
  function finger(event: PointerEvent) {
    if (event.pointerType !== "touch") return;
    const on = event.target as Element;
    if (event.type === "pointerdown") {
      if (touch || !event.isPrimary || !on.closest("[data-pages]") || on.closest("input, [role=slider], .strip")) return;
      touch = { id: event.pointerId, x: event.clientX, y: event.clientY };
      pager.finger("down");
    } else if (touch && event.pointerId === touch.id) {
      if (event.type === "pointermove" && !drag.id && !lifted()) {
        const mine = pager.finger({ dx: event.clientX - touch.x, dy: event.clientY - touch.y }, event.timeStamp);
        [touch.x, touch.y] = [event.clientX, event.clientY];
        // Kept past the sidebar's edge.
        if (mine && !frame?.hasPointerCapture(event.pointerId)) frame?.setPointerCapture(event.pointerId);
      } else if (event.type !== "pointermove") { touch = undefined; pager.finger("up"); }
    }
  }
  $effect(() => { if (!widening && reveal && library) wide = wanted; });
  $effect(() => () => { cancelAnimationFrame(sliding); cancelAnimationFrame(widening); cancelAnimationFrame(passing); });
  /** How far in from the window's edges what hangs from the sidebar is. */
  const off = $derived(shell?.floating && !shell.sidebar ? shell.floating.margin : 0);
  let frame = $state<HTMLElement>();
  let page = $state<HTMLElement>();
  let peekOver = $state<{ wheeled(what: WheelTold): void }>(), littleOver = $state<{ wheeled(what: WheelTold): void }>(), toastOver = $state<{ wheeled(what: WheelTold): void }>();
  let hole = $state<DOMRect>();

  // The host is given once, at the start.
  // svelte-ignore state_referenced_locally
  const send = host.send;
  // svelte-ignore state_referenced_locally
  host.window?.((state) => { told = state; });
  /** The engine can take the system's picture of a drag away, until it says otherwise. */
  let carries = $state(true);
  // svelte-ignore state_referenced_locally
  host.drag?.((what) => { if (what.stays) carries = false; else pageHas(what, (id) => find((shell?.spaces ?? []).flatMap((s) => [...s.favorites, ...s.pinned, ...s.today]), id)); });
  // svelte-ignore state_referenced_locally
  host.captions?.((look) => { desktops.told = look; });
  // svelte-ignore state_referenced_locally
  host.wheel?.((what) => { pager.told(what); peekOver?.wheeled(what); littleOver?.wheeled(what); toastOver?.wheeled(what); });
  $effect(() => () => pager.stop());
  // svelte-ignore state_referenced_locally
  host.listen((state) => {
    const at = (id?: string) => state.spaces.findIndex((s) => s.id === id);
    if (shell && shell.focusedSpace !== state.focusedSpace) {
      const was = shell.focusedSpace;
      pager.went({ id: was, index: at(was) }, state.focusedSpace, at(state.focusedSpace));
    }
    follow(state);
    // On its way back it stays in front of the page to its end (Sidebar's `gone`): the page would hide it at once.
    const goes = state.sidebar ? "docks" : "tucks";
    if (state.floating && !state.sidebar) { out = true; going = undefined; }
    else if (shell?.floating && !shell.sidebar && !state.library && moves()) going = goes;
    else if (going !== goes || state.library || !moves()) { out = false; going = undefined; }
    if (shell && !shell.sidebar !== !state.sidebar && !shell.floating && !state.floating && !shell.library && !state.library && !reveal && moves()) pass();
    if (state.newSpace && !shell?.newSpace) pager.out = 0;
    shell = state;
    icons.turns = state.icons ?? {};
    extensionLooks.all = state.extensionIcons ?? {};
    pageOver.popups = state.page?.popups ?? [];
  });
  pageOver.send = send;
  icons.send = send;
  extensionLooks.send = send;

  const space = $derived(shell?.spaces.find((s) => s.id === shell?.focusedSpace));
  const ground = $derived(JSON.stringify([space?.palette.ground, space?.palette.grain, space?.palette.glass]));
  const drawn = $derived(space && groundOf(space.palette, told));
  // The engine keeps the window clear, and the desktop blurred, only while something shows of it.
  let clear = "";
  $effect(() => { const s = drawn?.clear && !shell?.little && !shell?.panel ? `1${space!.palette.dark}` : ""; if (s !== clear) { clear = s; send({ do: "glass", on: !!s, dark: s === "1true" }); } });
  /** A space's ground fades in as it comes; one being edited follows the pad. */
  const groundMs = () => (moves() && !shell?.theme && !pager.moving ? spaceMs : 0);
  /** The ground of the space a swipe or a change of space is part of the way from, or to. */
  const passed = $derived(pager.ground && shell?.spaces.find((s) => s.id === pager.ground!.id)?.palette);
  const part = $derived(passed ? Math.min(1, Math.abs(pager.at) / pager.ground!.span) : 0);
  /** Where the last press was: the theme editor opens there. */
  let click = $state<number>();
  /** Beside the card its brush is on, where there is room [editSpaceThemeBeside]. */
  let cardEdge = $state<number>();
  const find = (rows: Row[], id?: string): Row | undefined => {
    for (const r of rows) { const hit = r.id === id ? r : find(r.children, id); if (hit) return hit; }
    return undefined;
  };
  const anyRow = (id: string) => { for (const s of shell?.spaces ?? []) { const hit = find([...s.pinned, ...s.today], id); if (hit) return hit; } return undefined; };
  const row = $derived(space && find([...space.favorites, ...space.pinned, ...space.today], space.selectedTab));
  const lone = $derived(shell?.panes || shell?.little ? 0 : banner(row?.id));
  /** Add Split View's pane has no page yet. */
  const tab = $derived(row?.url ? row : undefined);
  const panes = $derived(shell?.panes);
  const easel = $derived(row?.easel && !panes ? shell?.easels?.find((e) => e.page === row.id) : undefined);
  const peekEasel = $derived(shell?.easels?.find((e) => e.page === shell?.peek?.id));
  const away = (id: string) => shell?.elsewhere.includes(id) ?? false;
  const colours = $derived(space && coloursOf(space));
  const busy = $derived(!!menu || !!making || !!more || !!shell?.page?.history || !!picking || !!colouring || !!media || !!shell?.makingSpace || !!shell?.settings || !!shell?.importing || !!shell?.update || !!shell?.dialog || !!shell?.essentials || !!shell?.shareCra || !!shell?.profileDialog || !!shell?.switcher || !!shell?.theme || !!shell?.siteControls || !!shell?.translate?.popover || !!shell?.translate?.selection || !!shell?.developerExtensions || !!shell?.notifyMe || !!shell?.ring || !!shell?.little?.menu || !!shell?.little?.extensionsOpen || !!shell?.portrait);
  const over = $derived(!!shell?.bar || busy);
  /** The page has the whole screen: the interface comes over it for a toast, and shows nothing else. */
  const full = $derived(!!shell?.page?.full && !over);
  /** The pinned extensions, in a window with no page's bar for them. */
  const pinMoved = pinDrag((c) => send(c));
  const loose = $derived(shell && !shell.little && !full && !shell.importing ? (shell.loosePins ?? []) : []);
  /** What is over the page is a panel in its middle, away from the strip: that still moves the window. */
  const stripFree = $derived(!!shell?.caption && (!shell.bar || !!shell.home?.searching) && !menu && !picking && !colouring && !media && !shell.theme && !shell.ring && !shell.switcher && !shell.little);
  /** The sidebar's own buttons stay at the window's top while it is hidden and no page's bar has them. */
  const hiddenTops = $derived(!!shell?.caption && !sided && !shell.sidebar && !corner && !full && !reveal && !shell.little && !shell.importing);
  /** Everything but the page's place: the page shows through when the interface is in front, and never blinks as it comes or goes. */
  const holes = $derived.by(() => {
    if (!row || !hole) return undefined;
    const { x: left, y: top } = hole, mid = { x: left + hole.width / 2, y: top + hole.height / 2 };
    // A page under its bar is square at the top.
    const pages = panes ? panes.panes.filter((p) => !p.empty && !p.easel && !away(p.id)).map((p) => ({ x: left + p.frame.x, y: top + p.frame.y + barOf(p), w: p.frame.width, h: p.frame.height - barOf(p), t: barOf(p) ? 0 : round }))
      : tab && !away(tab.id) ? [{ x: left, y: top, w: hole.width, h: hole.height, t: round }] : [];
    if (!pages.length) return undefined;
    return allBut(pages.map(({ x, y, w, h, t }) => cut({ x: mid.x + (x - mid.x) * back.x, y: mid.y + (y - mid.y) * back.y, w: w * back.x, h: h * back.y }, t, round)));
  });

  /** The engine slides the pages to their new places (panes.cc): their holes go with them, or there is nothing to see where one isn't yet. */
  const slid = $derived(shell?.slide?.n ?? 0);
  let slides = $state.raw<number[]>();
  /** The panes told last: a page the engine had no place for is at its new one at once (from_ in panes.cc). */
  let had: string[] = [];
  $effect.pre(() => {
    const from = had;
    if (!slid || !moves() || !untrack(() => panes?.panes.some((p) => from.includes(p.id)))) return;
    slides = untrack(() => shell!.slide!.curve);
    const done = setTimeout(() => { slides = undefined; }, slideMs + 50);
    return () => clearTimeout(done);
  });
  $effect.pre(() => { had = panes?.panes.map((p) => p.id) ?? []; });

  // A Peek over the page [PeekInWindow]: the page stands back and fades into the ground, and its card's page shows through a
  // hole of its own.
  const peek = $derived(shell?.peek);
  const peekArea = $derived({ x: beside && shell?.sidebar && !right ? column : 0, y: Math.max(0, buttonsEnd - inset), w: around - (beside && shell?.sidebar ? column : 0), h: tall - Math.max(0, buttonsEnd - inset) });
  const peekCard = $derived(cardIn(peekArea));
  let peekLanded = $state(false);
  /** Where two fingers have its card. */
  let peekAt = $state.raw<{ x: number; y: number; w: number; h: number }>();
  /** How far back the page is: 0 its place, 1 behind the Peek. */
  let backness = $state(0);
  let pop = $state(1);
  const back = $derived.by(() => { const s = stands(backness, hole?.width ?? 0, hole?.height ?? 0); return { x: s.x * pop, y: s.y * pop }; });
  let stepping = 0, returning = false;
  function each(ms: number, at: (t: number) => void, done?: () => void) {
    cancelAnimationFrame(stepping);
    const from = performance.now(), step = () => { const t = performance.now() - from; if (t < ms) { at(t); stepping = requestAnimationFrame(step); } else { stepping = 0; done?.(); } };
    step();
  }
  function veil(on: boolean, moving: boolean) {
    cancelAnimationFrame(stepping);
    const from = backness, to = on ? 1 : 0;
    returning = !on && moving;
    pop = 1;
    if (!moving) { backness = to; return; }
    each(standingMs, (t) => (backness = from + (to - from) * standing(t, on)), () => { backness = to; returning = false; });
  }
  let peeked: string | undefined, popped: number | undefined;
  $effect.pre(() => {
    const id = peek?.id, pops = shell?.pops;
    untrack(() => {
      if (id !== peeked) { peeked = id; peekLanded = false; peekAt = undefined; if (!returning) veil(false, false); }
      if (pops !== popped && popped !== undefined && moves()) each(peekLook.pop[1]!, (t) => (pop = popAt(t)), () => (pop = 1));
      popped = pops;
    });
  });
  $effect(() => () => cancelAnimationFrame(stepping));
  let toldScale = "1 1";
  $effect(() => { const s = `${back.x} ${back.y}`; if (s !== toldScale) { toldScale = s; send({ do: "pageScale", x: back.x, y: back.y }); } });
  /** Where a page is in the window, as it stands. */
  const spot = (id: string) => {
    if (id === peek?.id) return peekHole && { ...peekHole, barred: !!peekBar };
    const pane = panes?.panes.find((p) => p.id === id), bar = pane ? barOf(pane) : 0;
    if (!hole || (panes && !pane)) return undefined;
    return pane ? { x: hole.x + pane.frame.x, y: hole.y + pane.frame.y + bar, w: pane.frame.width, h: pane.frame.height - bar, barred: bar > 0 } : { x: hole.x, y: hole.y, w: hole.width, h: hole.height };
  };
  /** Where the pages are, all of them. */
  const whole = $derived(hole && { x: hole.x, y: hole.y, w: hole.width, h: hole.height });
  const peekBar = $derived(peek?.bar && !peek.floats), corners = $derived(peekBar ? 0 : peekLook.corner), under = $derived(peekBar ? peekLook.bar : 0);
  const peekHole = $derived.by(() => {
    if (!peek || !peekLanded || peek.easel) return undefined;
    const at = peekAt ?? peekCard, top = under * (at.w / peekCard.w || 1);
    return { x: at.x, y: at.y + top, w: at.w, h: at.h - top };
  });
  const peekCut = $derived(peekHole && allBut([cut(peekHole, corners, peekLook.corner)]));
  /** The same hole in the page's card, which is drawn scaled about its middle. */
  const mainCut = $derived.by(() => {
    if (!peekHole || !hole) return undefined;
    const x = (v: number) => (v - hole!.x - hole!.width / 2) / back.x + hole!.width / 2, y = (v: number) => (v - hole!.y - hole!.height / 2) / back.y + hole!.height / 2;
    return allBut([cut({ x: x(peekHole.x), y: y(peekHole.y), w: peekHole.w / back.x, h: peekHole.h / back.y }, corners, peekLook.corner)]);
  });
  const veiled = $derived.by(() => {
    if (!hole) return undefined;
    const dx = (hole.width * (1 - back.x)) / 2, dy = (hole.height * (1 - back.y)) / 2;
    return `inset(${hole.y + dy}px ${around - hole.x - hole.width + dx}px ${tall - hole.y - hole.height + dy}px ${hole.x + dx}px round ${round}px)`;
  });
  /** The site controls of the focused pane's bar, which come before the sidebar's (siteControlsAnchor): x, y, width, height. */
  let barSites = $state.raw<number[]>();
  /** What the sidebar's address shows. */
  const addressed = $derived(tab && peek ? { ...tab, url: peek.url } : tab);

  $effect(() => {
    const dark = matchMedia("(prefers-color-scheme: dark)");
    const tell = () => send({ do: "systemDark", on: dark.matches });
    tell();
    dark.addEventListener("change", tell);
    return () => dark.removeEventListener("change", tell);
  });

  /** A mouse's back and forward buttons over the sidebar go to the page before and after [MouseButtonSpaceSwitch], as they are let go. */
  function side(event: MouseEvent) {
    if ((event.button !== 3 && event.button !== 4) || !(event.target as Element).closest("[data-pages]") || shell?.standalone) return;
    event.preventDefault();
    if (event.type === "mouseup") pager.step(event.button === 3 ? -1 : 1);
  }

  /** The last toast, for a screen reader; emptied first, so that the same words are said again. */
  let said = $state("");
  const news = $derived(shell?.toast ? `${shell.toast.n} ${shell.toast.text}` : "");
  $effect(() => {
    const text = news.slice(news.indexOf(" ") + 1);
    said = "";
    if (!text) return;
    const soon = setTimeout(() => (said = text), 50);
    return () => clearTimeout(soon);
  });
  /** [LaunchShimmer] The band that rises up the window as Cra starts, over the page too. */
  let rising = $state(false);
  $effect(() => { if (shell?.launches) { rising = moves(); send({ do: "launched" }); } });

  // The page is over the interface but while something of the interface's opens over it.
  // An easel in a Peek is the interface's own, over the page as well.
  const front = $derived(over || !!peek?.easel || rising);
  // Asked again as a panel opens while the band rises: the order is also what gives the interface the keys.
  $effect(() => { void over; if (front) { send({ do: "overlay", on: true }); return () => send({ do: "overlay", on: false }); } });
  // A crashed page has no process to take a key: every shortcut would be lost. After the overlay above, which gives it the keys as it goes.
  const dead = $derived(shell?.page?.crashes?.map((c) => c.page).join() ?? "");
  $effect(() => { if (dead && !front) send({ do: "takeKeys", on: true }); });

  // The engine lays the real page over this box, and drags the window by the title bar.
  let toldPlaces = "";
  /** Its place at rest: behind a Peek it is drawn smaller. */
  const unscaled = (node: HTMLElement) => {
    // As it is drawn, which the state may be ahead of.
    const r = node.getBoundingClientRect(), [x = 1, y = 1] = (node.style.transform.match(/[\d.]+/g) ?? []).map(Number), w = r.width / x, h = r.height / y, near = (v: number) => Math.round(v * 100) / 100;
    return x === 1 && y === 1 ? r : new DOMRect(near(r.x + (r.width - w) / 2), near(r.y + (r.height - h) / 2), near(w), near(h));
  };
  $effect(() => {
    const box = page, within = frame;
    if (!box || !within) return;
    void shell?.sidebar, void shell?.floating, void moved, void column, void library, void panes, void over, void stripFree, void corner, void loose, void busy, void shell?.home, void round, void panelled, void panelPage, void shell?.extensionLook, void shell?.floatBar?.out, void shell?.headers, void shell?.handoff, void lone, void desktops.told;
    const rects = (which: string) => [...within.querySelectorAll(which)].filter((e) => !e.closest("[inert]")).map((e) => { const r = e.getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; });
    const tell = () => {
      const r = unscaled(box), inBar = rects("[data-bar-sites]")[0];
      const named = [...within.querySelectorAll<HTMLElement>("[data-caption]")].filter((e) => !e.closest("[inert]")).map((e) => e.dataset.caption!);
      const places: Command[] = [
        { do: "paneArea", x: r.width, y: r.height },
        { do: "pageBounds", x: r.x, y: r.y, width: r.width, height: r.height, corner: round },
        // The button's place in the address field, drawn or not.
        { do: "sites", at: shell?.little ? rects("[data-sites]") : inBar ? [inBar] : beside && !reveal ? [[right ? around - off - 40 : off + width - 40, off + 50 + (lowers ? 32 : sided && !right ? -8 : 0), 28, 28]] : [] },
        // Held out over the page, the sidebar covers the bar that moves the window: its favorites take the clicks there.
        { do: "drag", at: rects(over && stripFree && !shell?.panel && (busy || !shell?.home?.searching) ? ".strip, main [data-drag]" : "[data-drag]"), but: rects("[data-control], aside.floating > .column"), over: stripFree || !!shell?.panel },
        { do: "windowButtons", at: rects("[data-caption]"), ...(named.length ? { names: named } : {}) },
        { do: "sidePanelPlace", at: panelled && panelPage ? [(({ x, y, width, height }) => [x, y, width, height])(panelPage.getBoundingClientRect())] : [], corners: shell?.extensionLook?.headerAbove ? [round, round, round, round] : [0, 0, round, round] },
      ];
      // Every state from the shell comes through here, most with nothing moved.
      if (toldPlaces === (toldPlaces = JSON.stringify(places))) return;
      hole = r;
      barSites = inBar;
      places.forEach(send);
    };
    const watch = new ResizeObserver(tell);
    tell(); // a window that is covered draws nothing, and observes nothing
    watch.observe(box);
    return () => watch.disconnect();
  });

  // A share link in the making: each picture drawn at the size asked, one at a time.
  let shrinking: number | undefined;
  let heard: number | undefined;
  $effect(() => { const n = shell?.shutter; if (n !== undefined && n !== heard) { heard = n; shutter(); } });
  $effect(() => {
    const asked = shell?.easelShrink;
    if (!asked || asked.n === shrinking) return;
    shrinking = asked.n;
    void (async () => {
      for (const { file, path, side } of asked.pictures) {
        const image = new Image();
        image.src = small(path, side);
        const text = await image.decode().then(() => shrunk(image, side, side <= 64), () => undefined);
        send({ do: "easel", easel: { act: "shrunk", n: asked.n, at: [side], text: `${file}|${text ?? ""}` } });
      }
    })();
  });

  const covers = new Map<symbol, number[]>();
  /** Something over the page that leaves it its keys, and its clicks around it: a toast, a permission request. What moves
      it goes in `moves`. */
  const cover = (..._moves: unknown[]) => (node: HTMLElement) => {
    const mine = Symbol(), { x, y, width: w, height: h } = node.getBoundingClientRect();
    covers.set(mine, [x, y, w, h]);
    send({ do: "notice", at: [...covers.values()] });
    // The next one's place is told with this one's going.
    return () => { covers.delete(mine); queueMicrotask(() => send({ do: "notice", at: [...covers.values()] })); };
  };
  // What closes over the page is seen to its end: the interface stays in front, with nowhere that takes a click, and the page has its keys at once.
  lingers.over = (ms) => {
    const mine = Symbol();
    covers.set(mine, [0, 0, 0, 0]);
    send({ do: "notice", at: [...covers.values()] });
    setTimeout(() => { covers.delete(mine); send({ do: "notice", at: [...covers.values()] }); }, ms + 50);
  };
  /** Settings ▸ Click beside the Library closes it: the press goes no further, nor a second one while it leaves. */
  const leaveBeside = (e: PointerEvent) => { if (e.button === 0 && shell?.library) send({ do: "library", title: "leave" }); };
  // A tab over the panes: a room opens where it would go.
  let last = "";
  function overPanes(event: DragEvent) {
    // [PageSplitDrop.opensNewTab] A link on a window with no page opens in a tab there.
    if (!drag.id && !row && isOutside(event.dataTransfer)) { event.preventDefault(); event.dataTransfer!.dropEffect = "copy"; return; }
    if (!drag.tab && !drag.link || !page) return;
    event.preventDefault();
    if (drag.link) event.dataTransfer!.dropEffect = "copy";
    drag.over = drag.combine = undefined;
    const box = page.getBoundingClientRect(), x = Math.round(event.clientX - box.x), y = Math.round(event.clientY - box.y);
    if (last !== (last = `${x} ${y}`)) send({ do: "paneDrag", ...carried(), x, y });
  }
  const carried = () => drag.link ? { url: drag.link.url } : { id: drag.tab!.id };
  function leavePanes(event: DragEvent) {
    if (!drag.tab && !drag.link || page?.contains(event.relatedTarget as Node)) return;
    last = "";
    send({ do: "paneDrag", ...carried() });
  }
  function dropOnPanes(event: DragEvent) {
    const id = drag.tab?.id;
    last = "";
    if (!drag.id && (drag.link || !row) && isOutside(event.dataTransfer)) {
      const got = letGo(event.dataTransfer!);
      event.preventDefault();
      endDrag();
      if (got) send(got === "files" ? { do: "dropFiles", id: space!.todayList, n: 0 } : { do: "paneDrop", ...got });
      return;
    }
    if (!id) return;
    event.preventDefault();
    // Where no room is open nothing takes it, unless the shell just opened one.
    if (roomy) endDrag(); else dropsNowhere(event);
    send({ do: "paneDrop", id });
  }
  // Esc ends a drag with no drop.
  let dragged: { id: string } | { url: string } | undefined;
  $effect(() => { if (drag.tab || drag.link) dragged = carried(); else if (dragged && last) { last = ""; send({ do: "paneDrag", ...dragged }); } });
  /** What is dragged over the panes would land in a room, or on a pane. */
  const roomy = $derived(!!shell?.panes?.region || !!shell?.panes?.replaces);
  const windows = navigator.userAgent.includes("Windows");
  let altRight = false;
  function released(event: KeyboardEvent) {
    altRight = rightAlt(event, altRight);
    if (["Control", "Shift", "Alt"].includes(event.key)) send({ do: "key", code: event.keyCode, modifiers: held(event), up: true });
  }
  // The Boost picker's menu, where the page was clicked; closed with nothing chosen, the page picks on.
  const pick = $derived(JSON.stringify(shell?.boost?.pick));
  $effect(() => {
    const at = pick && (JSON.parse(pick) as BoostPick), box = untrack(() => hole);
    if (!at || !box) return;
    const items = pickMenu(at);
    menu = { items, x: box.x + at.x, y: box.y + at.y };
    return () => { if (menu?.items === items) menu = undefined; };
  });
  // Share…'s list hangs from the page's top centre, as the Mac's.
  $effect(() => {
    if (!shell?.shares) return;
    const box = untrack(() => hole), items = shareMenu();
    menu = { items, x: box ? box.x + box.width / 2 : around / 2, y: box?.y ?? 0 };
    return () => { if (menu?.items === items) menu = undefined; };
  });
  const closeMenu = (chosen = false) => { menu = undefined; if (!chosen && shell?.boost?.pick) send(boost("picked")); if (!chosen && shell?.shares) send({ do: "share", title: "close" }); };
  $effect(() => { if (menu || making || more || picking || colouring) { send({ do: "sidebarHold", on: true }); return () => send({ do: "sidebarHold", on: false }); } });
  function key(event: KeyboardEvent) {
    altRight = rightAlt(event, altRight);
    if (event.defaultPrevented) return;
    // [LibraryEscape]; with the page holding the keys, the page keeps it. The filter's Done has it first.
    if (event.key === "Escape" && !held(event) && !event.repeat && shell?.library && !over) {
      event.preventDefault();
      return send(shell.library.filter ? { do: "library", title: "filter", on: false } : { do: "library", title: "leave" });
    }
    if (event.key === "Escape" && !held(event) && peek && !over) { event.preventDefault(); return send({ do: "key", code: 27, modifiers: event.repeat ? 8 : 0 }); }
    if (event.key === "Escape" && !held(event) && shell?.page?.readers && !over) { event.preventDefault(); return send({ do: "key", code: 27, modifiers: 0 }); }
    if (event.key === "Escape" && !held(event) && shell?.picks && !over) { event.preventDefault(); return send({ do: "key", code: 27, modifiers: 0 }); }
    if (shell?.ring && !held(event) && !["Control", "Shift", "Alt", "Meta"].includes(event.key)) { event.preventDefault(); return send({ do: "ring", title: event.key }); }
    const press = shellKey(event, event.target instanceof HTMLInputElement || event.target instanceof HTMLTextAreaElement, altRight || !windows, getSelection()?.isCollapsed === false);
    if (!press) return;
    event.preventDefault();
    send({ do: "key", ...press });
  }
  function resize(event: PointerEvent) {
    const handle = event.currentTarget as HTMLElement;
    handle.setPointerCapture(event.pointerId);
    const from = event.clientX;
    let x = from, at = event.timeStamp;
    send({ do: "sidebarResize", title: "begin" });
    handle.onpointermove = (e) => {
      const speed = Math.abs(e.clientX - x) / Math.max(1, e.timeStamp - at) * 1000;
      [x, at] = [e.clientX, e.timeStamp];
      send({ do: "sidebarResize", title: "drag", x: x - from, y: speed });
    };
    handle.onpointerup = handle.onpointercancel = () => { handle.onpointermove = handle.onpointerup = handle.onpointercancel = null; send({ do: "sidebarResize", title: "end" }); };
  }
</script>

<!-- What comes under a drag that rests (a room opening) takes it at once: a drop before the next move was refused. -->
<!-- What a screen reader says as it comes: its place is there before the words are. -->
<div class="said" role="status">{said}</div>
<!-- The wheel's button on a list that scrolls starts Windows' scrolling by the pointer, which took the click that closes a tab. A field keeps it: Linux pastes with it. -->
<svelte:window onmousedown={(e) => { if (e.button === 1 && !(e.target as Element).closest?.("input, textarea")) e.preventDefault(); }} bind:innerWidth={around} bind:innerHeight={tall} ondragenter={(e) => { if (drag.id) e.preventDefault(); }} ondragovercapture={follows} ondragover={overNothing} ondragleave={strays} ondrop={dropsNowhere} onpointerdowncapture={(e) => { if (shell?.ring) send({ do: "ringEnd" }); if (!shell?.theme) { click = e.clientY; const card = (e.target as Element).closest?.(".card")?.getBoundingClientRect(); cardEdge = card && (right ? Math.max(0, card.left - 382) : Math.min(card.right, around - 380)); } }} onkeydown={key} onkeyup={released} oncontextmenu={(e) => { if (!(e.target instanceof HTMLInputElement)) e.preventDefault(); }} />

{#snippet captures()}
  {#if shell?.capture}{const at = $derived(spot(shell.capture.page))}{#if at}{#key shell.capture.n}<Capture capture={shell.capture} {at} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />{/key}{/if}{/if}
  {#if shell?.portrait}{const at = $derived(spot(shell.portrait.page))}{#if at}{#key shell.portrait.n}<Portrait portrait={shell.portrait} {at} width={around} height={tall} {send} />{/key}{/if}{/if}
  {#key turn.translate(shell?.translate?.popover)}{#if shell?.translate?.popover}{const popover = $derived(shell.translate.popover)}{#key popover.page}<Translate {popover} field={popover.field && beside && !shell.addressInBar ? { x: right ? around - off - width : off, w: width } : undefined} spot={spot(popover.page)} menu={!!menu} {send} open={(items, x, y) => (menu = { items, x, y })} />{/key}{/if}{/key}
  {#key turn.selection(shell?.translate?.selection)}{#if shell?.translate?.selection}<TranslateSelection selection={shell.translate.selection} spot={spot(shell.translate.selection.page)} {send} />{/if}{/key}
{/snippet}
{#if shell?.little && space}
  <div class={["window", { caption: shell.caption, full }]} style={colours} style:--captionWidths="{captionsWidth()}px" style:color-scheme="light dark" bind:this={frame} {@attach fingers}>
    <Little bind:this={littleOver} little={shell.little} easel={shell.easels?.[0]} locked={space.locked ? space : undefined} caption={!!shell.caption} back={shell.back} bar={!!shell.bar} line={shell.handoff ? bannerHeight : banner(shell.little.id)} float={shell.floatBar} bind:page {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />
    <PageOver extras={shell.page} {spot} {cover} {send} />
    <Agents headers={shell.headers} handoff={shell.handoff} {spot} {whole} {cover} {send} />
    {@render captures()}
    {#if shell.bar}<CommandBar bar={shell.bar} dark={shell.little.card && !shell.bar.card} little={shell.little.card ? "card" : "window"} {send} />{/if}
    {#key turn.dialog(shell.dialog)}{#if shell.dialog}{#key shell.dialog.title}<Dialog dialog={shell.dialog} {send} />{/key}{/if}{/key}
    {#if menu}<Menu {...menu} blurs={!!told.blurs} {send} pick={pickIcon} colour={pickColour} close={closeMenu} />{/if}
    {#if shell.permission}<div class="under">{#key shell.permission.n}<Permission permission={shell.permission} sidebar={false} width={0} {cover} {send} />{/key}</div>{/if}
    {#if shell.caption && !shell.little.card && (!shell.little.floats || shell.floatBar?.out)}<WindowButtons dark={!shell.little.tones.light} {told} {send} />{/if}
    {#if shell.toast}<Toast bind:this={toastOver} toast={shell.toast} little menu={!!menu} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />{/if}
  </div>
{:else if shell?.panel && space}
  <div class={["window", { caption: shell.caption }]} style={colours} bind:this={frame}><div class="only" bind:this={page}>
    <PanelWindow {shell} {told} {send} />
    {#if shell.toast}<Toast toast={shell.toast} tones={space.palette.toast} {send} />{/if}
  </div></div>
{:else if shell && space}
  <!-- What closes at the right closes its panels there too. -->
  <div class={["window", { full, rightClose: shell.caption, right }]} style={[colours, variables(shell.look)].filter(Boolean).join("; ")} style:--topInk={space.palette.dark ? undefined : `rgb(0 0 0 / ${told.active ? 0.59 : 0.24})`} style:--topOff={space.palette.dark ? undefined : "rgb(0 0 0 / 0.24)"} style:--captionWidths="{captionsWidth()}px" style:--pageTop="{pageTop}px" style:--hangTop="{Math.max(inset, buttonsEnd) + 12}px" style:--off="{off}px" style:--sideRight={right && (shell.sidebar || reveal) ? `${column - inset}px` : undefined} style:color-scheme="light dark" bind:this={frame} {@attach fingers} onpointerdown={finger} onpointermove={finger} onpointerup={finger} onpointercancel={finger} onwheel={wheel} onmousedown={side} onmouseup={side} role="presentation">
    <div class="grounds" style:clip-path={peekCut}><div class="grounds" style:clip-path={holes} style:transition={slides && `clip-path ${slideMs}ms cubic-bezier(${slides})`}>
      {#key ground}<div class="ground" style:background={drawn!.css} style:opacity={passed && drawn!.clear ? 1 - part : undefined} in:fade={{ duration: groundMs() }} out:fade={drawn!.clear ? { duration: groundMs() } : { delay: groundMs(), duration: 0 }}>
        {#if space.palette.grain}<i style:background-image="url(./grain/{space.palette.grain.texture}.png)" style:opacity={space.palette.grain.opacity} style:mix-blend-mode={space.palette.grain.blend}></i>{/if}
      </div>{/key}
      {#if passed}<div class="ground" style:background={groundOf(passed, told).css} style:opacity={part}>
        {#if passed.grain}<i style:background-image="url(./grain/{passed.grain.texture}.png)" style:opacity={passed.grain.opacity} style:mix-blend-mode={passed.grain.blend}></i>{/if}
      </div>{/if}
    </div></div>
    <div class={["side", { receding: reveal }]} style:width={reveal ? `${column}px` : undefined} style:--shrink={1 - 0.1 * Math.min(1, reveal)} style:--fade={swiped ? underAlpha(reveal) : Math.max(0, 1 - 2 * reveal)}
      style:--about={right ? `calc(100% - ${wide}px) 50%` : `${wide}px 50%`} inert={reveal > 0.5}>
    {#if shell.library ? tabbed : beside}
      <Sidebar {shell} menuOpen={!!menu || !!making} making={!!making} create={(middle, top) => (making = { middle, top })} more={(middle, bottom) => (more = { middle, bottom })} moreOpen={!!more} glassy={overPage(space.palette, told)} away={!told.active} appMenuHere={!corner} {told} {lowers} captions={sided && !reveal} {space} tab={addressed} {width} {pager} {send} still={reveal > 0} open={(items, x, y, up) => (menu = { items, x, y, up })} pick={pickIcon}
        settled={(docked) => { if (docked) { out = false; going = undefined; } moved++; }} gone={() => { if (!shell?.floating) { out = false; going = undefined; } }} />
    {/if}
    </div>
    {#if reveal && library}
      <Library {library} {shell} dark={space.palette.dark} lines={space.palette.railLines} inside={space.palette.railInside} width={wide} x={(reveal - 1) * wide} {right} capped={capped || sided} landed={!swiped} {send} open={(items, x, y, up) => (menu = { items, x, y, up })} show={(path, from) => (media = { path, from })} />
      {#if !shell.caption}<div class="lights"><Lights {send} /></div>{:else if sided}<div class={["lights", { right }]}><WindowButtons dark={space.palette.dark} side={right ? "right" : "left"} {told} {send} /></div>{/if}
    {/if}
    {#if !full && !reveal}<LoadingBar since={shell.loadingSince} still={shell.loadingStill} tab={tab?.id} dark={space.palette.dark} left={shell.sidebar && !right ? column : inset} right={shell.sidebar && right ? column : inset} />{/if}
    {#if buttoned || sided}<div class="strip" data-drag style:height="{pageTop}px" style:left="{(shell.sidebar || reveal) && !right && !shell.importing?.onboarding ? column : 0}px" style:right="{lidded && !shell.importing?.onboarding ? column : 0}px"></div>{/if}
    {#snippet tops()}
    {#if hiddenTops}<Navigation toggle keys={shell!.tipKeys} back={shell!.back} forward={shell!.forward} loading={shell!.loading} {send} />{/if}
    {#if loose.length}<div class="loose" data-control data-pins style:right={lidded ? `${column + 6}px` : buttoned ? "calc(6px + var(--captionWidths))" : "6px"}>
      {#each loose as pin, i (pin.id)}<button data-pin={pin.id} {@attach pinMoved} data-bar-sites={i === loose.length - 1 || undefined} aria-label={pin.name} title={pin.name} onclick={(e) => pressPin(e.currentTarget, { do: "extensionAct", url: pin.id, title: "run" }, send)}>
        {#if pin.icon}<ExtensionIcon id={pin.id} icon={pin.icon} />{:else}<span>{pin.name.slice(0, 1)}</span>{/if}</button>{/each}
    </div>{/if}
    {/snippet}
    {#if !titleHides}{@render tops()}
    {:else if shell.floatBar?.title && page}
      <div class="titleBar" style:left="{titleFrom}px"><Hang bar={shell.floatBar} height={32} over={page} landed={() => moved++} {cover} {send}>
        <div class="titled" data-drag><div class="ground" style:left="{-titleFrom}px" style:background={groundOf(space.palette, { ...told, behind: undefined }).css}></div>
          {@render tops()}<WindowButtons dark={space.palette.dark} {told} {send} /></div>
      </Hang></div>
    {/if}
    {#if out}<div class="out" style:width="{width + 5}px" {@attach cover(width)}></div>{/if}
    {#if beside && !reveal}<div class={["handle", { floating: off }]} style:left={off && !right ? `${off + width - 6}px` : undefined} style:right={off && right ? `${off + width - 6}px` : undefined} role="separator" aria-orientation="vertical" onpointerdown={resize}
      ondblclick={() => send({ do: "sidebarResize", title: "reset" })}></div>{/if}
    <main style:background={shell.home?.look.card} style:flex={reveal || passes ? "none" : undefined} style:width={reveal ? `${pageWidth(around, wide, tabbed ? width : undefined, inset)}px` : passes ? `${pageWidth(around, 0, undefined, inset) - (panelled && panelled + panelGap)}px` : undefined}
      style:transform={back.x === 1 && back.y === 1 ? undefined : `scale(${back.x}, ${back.y})`} style:clip-path={mainCut}
      style:margin-top={lone ? `calc(var(--pageTop) + ${lone}px)` : undefined}
      style:margin-bottom={shell.boost?.shelf ? `calc(var(--contentInset) + ${boostLook.shelf}px)` : undefined}
      style:margin-left={reveal && !right ? `${tabbed ? 0 : Math.max(0, inset - column)}px` : undefined} style:margin-right={reveal && right ? `${tabbed ? 0 : Math.max(0, inset - column)}px` : undefined} class={{ alone: !shell.sidebar, blank: !row, fills: shell.look?.fills, bare: panes || !row || away(row.id) }} bind:this={page} role="presentation" ondragover={overPanes} ondragleave={leavePanes} ondrop={dropOnPanes}>
      {#if space.locked}<LockedSpace {space} page {send} />{/if}
      {#if shell.home}<Home page={shell.home} bar={shell.home.searching ? shell.bar : undefined} covered={busy} {send} open={(items, x, y, up, end) => (menu = { items, x, y, up, end })} />{/if}
      {#if panes}<Panes {panes} corner={corner?.id} {past} drags={buttoned && !shell.peek} besideLibrary={library?.besideLeaves ? leaveBeside : undefined} settled={reveal === 1 ? wide : 0} window={shell.window} {away} slide={shell.slide} {cover} {send} open={(items, x, y, end) => (menu = { items, x, y, end })} {shell} />
      {:else if row && away(row.id)}{#key row.id}<Elsewhere window={shell.window} id={row.id} {send} />{/key}
      {:else if easel}{#key easel.board.id}<Easel {easel} {send} open={(items, x, y) => (menu = { items, x, y })} />{/key}
        {#if library?.besideLeaves}<div class="over" data-beside role="presentation" onpointerdown={leaveBeside}></div>{/if}
      {:else if drag.id || drag.returns}<div class="over" {@attach cover()}></div>
      {:else if tab && !shell.home && library?.besideLeaves}<div class="over" data-beside {@attach cover(wide, reveal === 1, around)} role="presentation" onpointerdown={leaveBeside}></div>{/if}
      {#if drag.link && !away(row?.id ?? "")}<LinkEdges panes={panes?.panes.length ? panes.panes : undefined} {cover} />{/if}
      {#if shell.boost?.shelf}<ZapShelf shelf={shell.boost.shelf} zapped={shell.boost.editor.zapped} {send} />{/if}
    </main>
    {#if panelled}<SidePanel panel={shell.sidePanel!} above={!!shell.extensionLook?.headerAbove} width={panelled} gap={panelGap} most={panelRoom - panelGap - shell.sidePanel!.pages} {right} {send} bind:body={panelPage} />{/if}
    {#if backness}
      <div class="veil" style:clip-path={peekCut}><div class="veil" style:clip-path={veiled}><div class="ground" style:background={space.palette.ground} style:opacity={Math.min(1, Math.max(0, (1 - peekLook.pageAlpha) * backness))}>
        {#if space.palette.grain}<i style:background-image="url(./grain/{space.palette.grain.texture}.png)" style:opacity={space.palette.grain.opacity} style:mix-blend-mode={space.palette.grain.blend}></i>{/if}
      </div></div></div>
    {/if}
    {#if peek}
      <div class="dismiss" style:left="{Math.max(peekLook.dismissInset, peekArea.x)}px" style:inset-block="{peekArea.y + peekLook.dismissInset}px {peekLook.dismissInset}px" style:right="{Math.max(peekLook.dismissInset, right && beside && shell.sidebar ? column : 0)}px" role="presentation" onclick={() => send({ do: "peek", id: peek.id, title: "background" })}></div>
      {#key peek.id}<Peek bind:this={peekOver} {peek} keys={shell.tipKeys} easel={peekEasel} area={peekArea} card={peekCard} lands={(there) => (peekLanded = there)} moved={(at) => (peekAt = at)} {veil} float={shell.floatBar} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />{/key}
    {/if}
    {#if shell.boost}{#key shell.boost.editor.id}<BoostEditor above={shell.caption ? buttonsEnd + 6 : 0} editor={shell.boost.editor} width={around} height={tall} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />{/key}{/if}
    <PageOver extras={shell.page} {spot} {cover} {send} />
    <Agents agents={shell.agents} headers={shell.headers} {spot} {whole} {round} {cover} {send} />
    {@render captures()}
    {#if shell.bar && !shell.home?.searching}<CommandBar bar={shell.bar} dark={shell.incognito} {send} />{/if}
    {#if shell.makingSpace && !shell.newSpace}<NewSpace {send} />{/if}
    {#if shell.settings}<Settings settings={shell.settings} spaces={shell.spaces} {send} />{/if}
    {#if shell.importing}<Import state={shell.importing} {send} />{/if}
    {#if shell.theme}<ThemeEditor blurs={!!told.blurs} above={shell.caption ? buttonsEnd + 6 : 0} theme={shell.theme} palette={space.palette} left={cardEdge ?? (right ? around - (beside ? column + off : 0) - 382 : beside ? column + off : 0)} {click} {send} />{/if}
    {#if shell.switcher}<Switcher switcher={shell.switcher} {send} />{/if}
    {#if shell.permission}{#key shell.permission.n}<Permission permission={shell.permission} sidebar={shell.sidebar && !shell.addressInBar} width={right ? around : column} at={barSites} {cover} {send} />{/key}{/if}
    {#key turn.notify(shell.notifyMe)}{#if shell.notifyMe}<NotifyMe ask={shell.notifyMe} sidebar={beside && !shell.addressInBar} width={right ? around - off : column + off} at={barSites} menu={!!menu} {send} open={(items, x, y) => (menu = { items, x, y })} />{/if}{/key}
    {#if shell.developerExtensions}<DeveloperExtensions list={shell.developerExtensions} {send} open={(items, x, y) => (menu = { items, x, y })} />{/if}
    {#key turn.controls(shell.siteControls)}{#if shell.siteControls}<SiteControls controls={shell.siteControls} blurs={!!told.blurs} sidebar={beside && !shell.addressInBar} width={right ? around - off : column + off} at={barSites} {send} open={(items, x, y) => (menu = { items, x, y })} />{/if}{/key}
    {#if media}<MediaPreview library={shell.library} {...media} width={around} height={tall} still={!!menu} {send} open={(items, x, y) => (menu = { items, x, y })} close={() => (media = undefined)} />{/if}
    {#if more}<MoreMenu {...more} developer={!!shell.refreshMenu} page={!!tab} {right} tones={space.palette.menu} keys={shell.tipKeys} width={around} {send} close={() => (more = undefined)} />{/if}
    {#if making}<CreateMenu {...making} rows={createMenu(space, shell)} tones={space.palette.menu} keys={shell.tipKeys} width={around} {send} close={() => (making = undefined)} />{/if}
    {#if menu}<Menu {...menu} blurs={!!told.blurs} {send} pick={pickIcon} colour={pickColour} close={closeMenu} />{/if}
    {#key turn.icon(picking && picked)}{#if picking && picked}<IconPicker {...picking} {...picked} {send} close={() => (picking = undefined)} />{/if}{/key}
    {#key turn.colour(colouring && coloured)}{#if colouring && coloured}{const { row } = $derived(coloured)}{const group = $derived(colouring.act === "colour")}{const { id, act } = $derived(colouring)}
      <ColorPicker start={hexOf(group ? row.tint?.id : row.tile ?? "#FFFFFF", shell.groups?.swatches ?? [], space.palette.dark)} wide={group} own={group ? (row.tint?.own && row.tint.id.startsWith("#") ? row.tint.id : undefined) : undefined} recents={group ? shell.groups?.recents : []}
        row={colouring.row} picks={(hex, again) => send({ do: "act", id, title: again ? "noColour" : `${act}:${hex}` })} back={colourBack} close={() => (colouring = undefined)} />{/if}{/key}
    {#if shell.update}<Update update={shell.update} {send} />{/if}
    {#if shell.shareCra}<ShareCra share={shell.shareCra} {send} />{/if}
    {#if shell.essentials}<Essentials rows={shell.essentials} {send} />{/if}
    {#if shell.profileDialog}<ProfileDialog asked={shell.profileDialog} spaces={shell.spaces} profiles={shell.profiles ?? []} {send} />{/if}
    {#key turn.dialog(shell.dialog)}{#if shell.dialog}{#key shell.dialog.title}<Dialog dialog={shell.dialog} {send} />{/key}{/if}{/key}
    {#if shell.downloads.flight && beside && !reveal}{#key shell.downloads.flight.n}<DownloadFlight flight={shell.downloads.flight} {cover} />{/key}{/if}
    {#if landing && page}<DownloadLanding flight={shell.downloads.flight} page={landing} {right} {cover} {send} gone={() => (landing = undefined)} />{/if}
    <Ghost {space} card={roomy} carries={!!told.carries && carries} solid={!windows && told.behind === "opaque"} {send} />
    <Tips off={over || !!drag.id} keys={shell.tip} {send} cards={!!shell.tabCards} edge={reveal ? column : beside ? width + off : 0} {right} width={around} height={tall} {cover} />
    <!-- Its row's menu, and its own, are not in its way. -->
    <FolderPreview preview={shell.folderPreview} enabled={!!shell.folderPreviews} off={!!drag.id || !!reveal || (over && !menu)} rows={anyRow} x={right ? around - off - width : off + width} {right} height={tall} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />
    <SitePreview preview={shell.sitePreview} meeting={beside && !reveal ? shell.meeting : undefined} moved={shell} off={!!drag.id || !!reveal || !!shell.renaming || (over && !menu)} x={right ? around - off - width : off + width} {right} height={tall} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />
    {#if shell.tabCards && beside && !reveal}<TabCard off={over || !!drag.id} rows={anyRow} picks={shell.picks?.ids ?? []} renaming={shell.renaming} open={space.selectedTab} splits={!!row} blank={!!shell.standalone} x={right ? around - off - width : off + width} {right} height={tall} {cover} {send} />{/if}
    {#if shell.toast}<Toast bind:this={toastOver} toast={shell.toast} tones={space.palette.toast} menu={!!menu} {cover} {send} open={(items, x, y) => (menu = { items, x, y })} />{/if}
    {#if rising}<div class="shimmer" onanimationend={() => (rising = false)}></div>{/if}
    {#if buttoned && !titleHides}<WindowButtons dark={space.palette.dark} bar={right && beside ? undefined : corner?.bar} {told} {send} />{/if}
  </div>
{/if}

<style>
  .window { position: relative; isolation: isolate; display: flex; height: 100vh; overflow: hidden; color: var(--ink); }
  .window.right { flex-direction: row-reverse; }
  .only { position: absolute; inset: 0; --hangTop: 100px; }
  .side { display: flex; flex: none; }
  .receding > :global(aside) { scale: var(--shrink); opacity: var(--fade); transform-origin: var(--about); }
  .receding :global(.lights) { visibility: hidden; }
  .lights.right { left: auto; right: 0; }
  .lights { position: absolute; z-index: 2; left: 0; top: 0; height: 44px; padding-top: 4px; display: flex; align-items: center; }
  .grounds, .ground { position: absolute; inset: 0; }
  .ground { isolation: isolate; }
  .ground i { position: absolute; inset: 0; background-size: 96px; }
  .grounds { z-index: -1; }
  .grounds .grounds { z-index: auto; }
  .veil { position: absolute; inset: 0; pointer-events: none; }
  .dismiss { position: absolute; }
  .handle { width: 8px; margin: 0 -4px; z-index: 1; flex: none; cursor: col-resize; touch-action: none; }
  /* [FloatingSidebarController] 6 px inside the edge: the page has the rest. */
  .handle.floating { position: absolute; z-index: 3; top: 5px; bottom: 5px; width: 6px; margin: 0; }
  .out { position: absolute; left: 0; top: 0; bottom: 0; pointer-events: none; }
  .right .out { left: auto; right: 0; }
  /* The card is the page alone (Settings ▸ toolbar off, Arc's default), contentInset from the window's edges. */
  .loose { position: absolute; z-index: 1; top: 3px; display: flex; gap: 4px; }
  .loose button { display: grid; place-items: center; width: 32px; height: 26px; border-radius: 7px; color: var(--secondary); transition: background 0.15s; }
  .loose button:hover { background: var(--hover); }
  .loose button > :global(:not(span)) { margin: -1px 0; }
  main { position: relative; flex: 1; min-width: 0; margin: var(--pageTop) var(--contentInset) var(--contentInset) 0; border-radius: var(--contentCornerRadius); box-shadow: 0 0.8px 7.2px rgb(0 0 0 / 0.26); }
  main.alone { margin-left: var(--contentInset); }
  .right main { order: 1; margin-inline: var(--contentInset) 0; }
  .right > :global(.panel) { margin-right: 0; }
  .right main.alone { margin-right: var(--contentInset); }
  main.bare, main.fills { box-shadow: none; }
  main.blank { background: var(--emptyCard); }
  .over { position: absolute; inset: 0; }
  /* [LaunchShimmer]: as tall as the window, 42 % white in its middle, 0.4 s easing out. */
  .shimmer { position: absolute; z-index: 20; inset: 0; pointer-events: none; background: linear-gradient(rgb(255 255 255 / 0), rgb(255 255 255 / 0.42), rgb(255 255 255 / 0)); animation: rise 0.4s cubic-bezier(0.333, 0.667, 0.667, 1) both; }
  @keyframes rise { from { transform: translateY(100%); } to { transform: translateY(-100%); } }
  .said { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
  .strip { position: absolute; top: 0; right: 0; }
  .titleBar { position: absolute; z-index: 3; top: 0; right: 0; }
  .titled { position: relative; height: 32px; overflow: hidden; }
  /* The window's own ground, of which the title bar shows the top. */
  .titled .ground { inset: 0 0 auto; height: 100vh; }
  .under { position: absolute; inset: 46px 0 0; --contentInset: 0px; --pageTop: 0px; --hangTop: 12px; pointer-events: none; }
  .under > :global(*) { pointer-events: auto; }
  .window.full { background: none; }
  .window.full > :global(:not(output)) { opacity: 0; }
</style>

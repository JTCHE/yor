// A stand-in shell for working on the interface in a plain browser (npm run dev). Its rules are only rough copies:
// the real ones are the store's, in Swift.
import { addressFor } from "./address";
import type { KeepActiveState, PlayerCard, PlayerState, HomeState, BoostEditorState, BoostRow, BarItem, BlockListRow, BlockListsState, ImportState, LibraryPage, OnboardingState, LibraryState, MediaFile, MediaState, Download, Bar, BarRow, Command, Host, Palette, PanesState, PaneState, Row, SettingsState, ShellState, Space, ThemeEditorState } from "./host";

const palette = (stops: string[], dark = false): Palette => {
  const tone = (light: number, night: number) => (dark ? `rgb(255 255 255 / ${night})` : `rgb(0 0 0 / ${light})`);
  const ink = dark ? tone(0, 0.92) : "rgb(32 26 50)";
  return { dark, ground: `linear-gradient(135deg, ${stops[0]} 0%, ${stops[1]} 76%)`, grain: { texture: "grain", opacity: 0.02, blend: dark ? "hard-light" : "multiply" }, ink, secondaryInk: tone(0.5, 0.6), hover: tone(0.045, 0.07), selected: dark ? tone(0, 0.13) : "rgb(255 255 255 / 0.74)",
    separator: tone(0.09, 0.12), cardInk: dark ? "rgb(255 255 255 / 0.92)" : "rgb(83 79 118)", cardStar: dark ? "rgb(132 128 170)" : "rgb(214 211 246)", cardEdge: dark ? "rgb(132 128 170)" : "rgb(83 79 118)", tipFill: "rgb(9 6 30)", tipEdge: "rgb(34 31 53)", tipTitle: "rgb(221 219 236)", tipCap: "rgb(211 208 232)", tipGlyph: "rgb(32 26 98)", tipCapEdge: "rgb(121 117 165)", pill: tone(0.045, 0.095), pillHover: tone(0.09, 0.145), address: dark ? tone(0, 0.65) : ink, placeholder: tone(0.38, 0.3),
    sectionTitle: tone(0.46, 0.45), toast: dark ? { fill: "rgb(66 62 110 / 0.8)", top: "rgb(0 0 0 / 0.2)", bottom: "rgb(0 0 0 / 0.4)", ink: "rgb(255 255 255)" } : { fill: "rgb(222 214 250 / 0.8)", top: "rgb(255 255 255 / 0.4)", bottom: "rgb(255 255 255 / 0.2)", ink: "rgb(0 0 0)" }, clear: tone(0.38, 0.3), rowGlyph: tone(0.59, 0.55), rowClose: tone(0.59, 0.6), badge: dark ? "rgb(140 120 220 / 0.6)" : "rgb(203 206 255)", addFill: dark ? "rgb(0 0 0)" : "rgb(203 206 255)", addInk: dark ? tone(0, 0.94) : ink, railLines: dark ? "rgb(235 230 255)" : ink, railInside: dark ? "rgb(40 36 66)" : "rgb(220 222 255)", folderTint: dark ? "rgb(222 220 230)" : ink, folderFill: dark ? "rgb(66 62 82)" : "rgb(220 222 255)", folderBack: dark ? "rgb(66 62 82)" : "rgb(126 122 180)", emptyCard: `rgb(255 255 255 / ${dark ? 0.1 : 0.65})`, floatingDark: dark };
};
const theme = (): ThemeEditorState => ({
  light: true, knobs: [{ colour: "#F25E6B", x: 249, y: 172 }], hex: "#F25E6B", canAdd: true, canRemove: true, appearance: "auto", page: 0, controls: true, intensity: 0.5, wave: 7.125,
  thumb: [18.5, 46.85], noise: 0.25, lit: Array.from({ length: 20 }, (_, i) => i <= 5), grain: { texture: "sand", opacity: 0.3, size: 96 },
  pages: [["#F2EAE4", "#F29BBB", "#A6729D", "#F25E6B", "#FF8558", "#F8D558", "#34E895", "#6CBAD9", "#666789"].map((c) => [c]),
    ["#FFFFFF", "#E6E6E6", "#CCCCCC", "#B2B2B2", "#808080", "#666666", "#333333", "#1A1A1A", "#000000"].map((c) => [c])],
});
let made = 0;
const row = (title: string, url?: string, children?: Row[]): Row =>
  ({ id: `row-${++made}`, title, url, folder: children !== undefined, children: children ?? [], expanded: children !== undefined });
const menuRows = (card = false) => [["changeIcon", "rename", "editTheme", "setProfile", "searchEngine"], ["newFolder", "liveFolders"], ["export"], ...(card ? [] : [["manageSpaces"]]), ["delete"]];
const spaceMenu = () => ({ header: menuRows(), dock: menuRows(), library: menuRows(true), usual: "Default (Google)", engines: [{ keyword: "google.com", name: "Google" }, { keyword: "duckduckgo.com", name: "DuckDuckGo" }] });
const lists = (id: string) => ({ favoritesList: `${id}-favorites`, pinnedList: `${id}-pinned`, todayList: `${id}-today`, menu: spaceMenu() });

/** `look`: Windows' own buttons; the toolbar above the page. */
/** What plays, for the demonstration and the tests. */
export const demoPlayer = (...cards: (Partial<PlayerCard> & { id: string; title: string })[]): PlayerState => ({
  cards: cards.map((c) => ({ playing: true, previous: false, next: true, video: false, volume: 1, ...c })),
  look: { dark: false, fill: "#fcfdfe", ink: "rgb(0 0 0 / 0.5)", title: "rgb(0 0 0 / 0.85)", hover: "rgb(0 0 0 / 0.08)", placeholder: "rgb(0 0 0 / 0.15)", filled: "#3a5a7c", empty: "rgb(0 0 0 / 0.18)", knob: "#fff" },
});
export function demoHost(look: { caption?: boolean; toolbar?: boolean; darkPages?: boolean } = {}): Host {
  const first: Space = {
    id: "studio", ...lists("studio"), title: "Studio", emoji: "🎨", palette: palette(["rgb(214 214 250)", "rgb(249 232 236)"]),
    favorites: ["GitHub", "Figma", "Linear", "Notion"].map((t) => row(t, `https://${t.toLowerCase()}.com`)),
    pinned: [row("Launch", undefined, [row("Roadmap", "https://yorbrowser.com/roadmap"), row("Release checklist", "https://notion.so")]),
             row("Hacker News", "https://news.ycombinator.com")],
    today: [row("Yor — A calmer way to browse", "https://yorbrowser.com"), row("OKLCH Color Picker & Converter", "https://oklch.com")],
  };
  first.selectedTab = first.today[0]!.id;
  const second: Space = { id: "nuit", ...lists("nuit"), title: "Nuit", emoji: "🌙", palette: palette(["rgb(28 30 58)", "rgb(52 34 66)"], true),
                          favorites: [], pinned: [], today: [row("Arch Linux", "https://archlinux.org")] };
  const state: ShellState = { window: "W", incognito: false, standalone: false, elsewhere: [], focusedSpace: first.id, spaces: [first, second], sidebar: true, sidebarWidth: 328, reveals: 0, makingSpace: false, downloads: {}, pops: 0, back: false, forward: false, loading: false,
    tipKeys: { space1: "Ctrl+1", space2: "Ctrl+2", openLibrary: "Ctrl+Shift+L", closeTab: "Ctrl+W" }, profiles: [{ name: "Default" }] };
  // http://localhost:5173/#hover: a tab's card under the pointer.
  if (location.hash === "#hover") state.tabCards = true;
  // http://localhost:5173/#cards: folders as cards, with their colours.
  if (location.hash === "#cards") {
    const swatches = { neutral: "#8E8E93", green: "#34C759", blue: "#3B82F6", purple: "#A855F7", amber: "#F5B400", rose: "#F472B6", red: "#EF4444", orange: "#F97316" };
    Object.assign(state, { cards: true, groups: { swatches: Object.entries(swatches).map(([id, css]) => ({ id, css })), recents: [], tabs: true } });
    const folder = first.pinned[0]!;
    folder.tint = { id: "neutral", box: "rgb(0 0 0 / 0.07)" };
    folder.children.push({ ...row("Inner", undefined, [row("Leaf", "https://leaf.example")]), tint: { id: "green", own: true, box: "rgb(52 199 89 / 0.25)", title: "rgb(20 120 50)" } });
    first.pinned.push({ ...row("Shut", undefined, [row("Hidden", "https://hidden.example")]), expanded: false, count: 1, tint: { id: "rose", own: true, box: "rgb(244 114 182 / 0.25)", title: "rgb(150 30 90)" } });
    first.today[1]!.tint = { id: "blue", own: true, box: "rgb(59 130 246)" };
  }
  let area = { x: 900, y: 800 };
  const files = (): Download[] => [
    { id: "a", name: "Papers.zip", line: "6 minutes ago", picture: "file", path: "/d/Papers.zip", menu: [[{ action: "open", title: "Open Zip Archive" }], [{ action: "hide", title: "Hide from Yor" }]] },
    { id: "live-1", name: "Film.mp4", line: "4.7/24.0 MB · 12s", picture: "badge", progress: 0.2, menu: [[{ action: "pause", title: "Pause Download" }, { action: "cancel", title: "Cancel Download" }]] },
  ];
  let last: LibraryPage = "downloads";
  const archived = [{ id: "old-1", title: "Weather in Paris", detail: "meteo.example", url: "https://meteo.example/paris" }, { id: "old-2", title: "Arch Wiki", detail: "wiki.archlinux.org", url: "https://wiki.archlinux.org" }];
  const chips = new Set<string>();
  const pages: LibraryState["pages"] = [{ id: "media", title: "Media" }, { id: "downloads", title: "Downloads" }, { id: "spaces", title: "Spaces" }, { id: "boosts", title: "Boosts" }, { id: "archive", title: "Archived Tabs" }];
  const media: MediaState = {
    enabled: false, folders: ["Documents", "Desktop", "Screenshots", "Downloads"].map((title) => ({ id: title.toLowerCase(), title, on: true })), files: [],
    pictureMenu: [[{ action: "mediaCopy", title: "Copy Image" }], [{ action: "mediaShow", title: "Show in Folder" }], [{ action: "mediaHide", title: "Hide from Yor" }]],
    videoMenu: [[{ action: "mediaCopy", title: "Copy Video" }], [{ action: "mediaShow", title: "Show in Folder" }], [{ action: "mediaHide", title: "Hide from Yor" }]],
  };
  let pictures: MediaFile[] = [["Sunset.png", "2 minutes ago"], ["Holiday.mp4", "1 day ago"], ["Chart.webp", "3 days ago"]].map(([name, age], i) => ({ path: `/home/me/Pictures/${name}`, name: name!, video: name!.endsWith("mp4"), age: age!, stamp: 1000 - i }));
  function library(page: LibraryPage, query = "", filtering = false): LibraryState {
    last = page;
    const rows = page === "archive" ? archived : page === "downloads" ? files().map((f) => ({ id: f.id, title: f.name, detail: f.picture === "badge" ? f.line : "ZIP Archive · example.com", download: f })) : [];
    const shown = rows.filter((r) => r.title.toLowerCase().includes(query.toLowerCase()));
    const found = page === "media" && media.enabled ? pictures.filter((f) => f.name.toLowerCase().includes(query.toLowerCase())) : [];
    if (page === "boosts") {
      const kept = boosts.filter((b) => b.name.toLowerCase().includes(query.toLowerCase()));
      return { page, pages, fromHidden: !shownSidebar, prompt: "Search Boosts…", query, hasFilter: false, filterActive: false, more: false, canClear: archived.length > 0, days: [], boosts: kept, media, ...(kept.length ? {} : { empty: boosts.length ? { title: "No matches" } : { title: "Nothing Boosted Yet!", detail: "Type “New Boost” in the command bar on any site to make your own." } }) };
    }
    if (page === "media") return {
      page, pages, fromHidden: !shownSidebar, prompt: "Search Media…", query, hasFilter: false, filterActive: false, more: false, canClear: archived.length > 0, days: [],
      ...(media.enabled && !found.length ? { empty: { title: "No matches" } } : {}), media: { ...media, files: found },
    };
    return {
      page, pages, fromHidden: !shownSidebar, prompt: page === "archive" ? "Search Archive…" : "Search Downloads…", query,
      hasFilter: page !== "spaces", filterActive: chips.size > 0, more: false, canClear: archived.length > 0, media, days: shown.length ? [{ day: "Today", rows: shown }] : [],
      ...(shown.length || page === "spaces" ? {} : { empty: { title: rows.length ? "No matches" : "Nothing here yet!", ...(rows.length ? {} : { detail: "Tabs you close end up here." }) } }),
      ...(filtering ? { filter: { title: "Filter Archived Tabs", questions: [{ title: "How was the tab closed?", chips: [["auto", "Auto-Closed"], ["manual", "Manually Closed"]].map(([id, label]) => ({ id: id!, label: label!, on: chips.has(id!) })) }] } } : {}),
    };
  }
  let shownSidebar = true;
  const boosts: BoostRow[] = [{ id: "b-ink", name: "Ink", host: "example.com", on: true, builtIn: false, canShare: true }, { id: "b-calm", name: "Calm", host: "news.example", on: false, builtIn: false, canShare: false }, { id: "b-own", name: "Tidy", host: "video.example", on: true, builtIn: true, canShare: false }];
  const editor = (b: BoostRow): BoostEditorState => ({
    id: b.id, name: b.name, host: b.host, canUndo: false, canShare: b.canShare, invert: false, plain: true, contrast: 50, brightness: 50, saturation: 50, zapped: [], zapping: false, picking: false, devTools: false, code: false, js: false, text: "", written: "", spans: [],
    wheel: { big: [-24, 14], small: [20, 20], sweep: 4.97, tinted: false, tint: "rgb(197 224 170)", accent: "rgb(55 70 59)", tintRim: "rgb(238 244 232)", accentRim: "rgb(182 190 184)" },
  });
  const shelf = { bar: "rgb(28 30 58)", separator: "rgb(255 255 255 / 0.1)", cream: "rgb(255 252 236)", creamHover: "rgb(240 236 215)", ink: "rgb(28 30 58)", text: "rgb(255 255 255)" };
  function boost(c: Extract<Command, { do: "boost" }>) {
    if (c.id) {
      const at = boosts.findIndex((b) => b.id === c.id), b = boosts[at]!;
      if (c.title === "toggle") b.on = !b.on;
      else if (c.title === "rename") b.name = c.url!;
      else if (c.title === "delete") boosts.splice(at, 1);
      else if (c.title === "edit") { state.boost = { editor: editor(b) }; delete state.siteControls; }
    } else if (state.boost) {
      const e = state.boost.editor, was = JSON.stringify(e);
      if (c.title === "close") delete state.boost;
      else if (c.title === "zap") { e.zapping = !e.zapping; e.picking = false; if (e.zapping) state.boost.shelf = shelf; else delete state.boost.shelf; }
      else if (c.title === "pick") e.picking = !e.picking;
      else if (c.title === "clicked") state.boost.pick = { x: 120, y: 80, rows: [["copyThis", "Copy selector for this element"], ["copyRelated", "Copy selector for related elements"], ["zapRelated", "Zap all related elements"]].map(([action, title], i) => ({ action: action!, title: title!, off: i > 0 })) };
      else if (c.title === "picked") delete state.boost.pick;
      else if (c.title === "code") e.code = c.on!;
      else if (c.title === "script") { e.js = c.on!; e.text = ""; }
      else if (c.title === "css" || c.title === "js") { e.text = c.url!; e.written = c.title.toUpperCase(); }
      else if (c.title === "nextSize") e.size = { text: "110%", colour: "#FFA012" };
      else if (c.title === "nextCase") e.letters = { text: "AA", colour: "#FFA012" };
      else if (c.title === "invert") e.invert = !e.invert;
      else if (c.title === "font") e.font = e.font === c.n ? undefined : c.n;
      else if (c.title === "contrast" || c.title === "brightness" || c.title === "saturation") e[c.title] = c.x!;
      else if (c.title === "press" || c.title === "drag") { e.wheel.big = [c.x!, c.y!]; e.wheel.tinted = true; }
      else if (c.title === "zapped") e.zapped.push(c.url!);
      else if (c.title === "unzap") e.zapped.splice(c.n!, 1);
      e.plain = !e.invert && !e.wheel.tinted && e.contrast === 50 && e.brightness === 50 && e.saturation === 50;
      e.canUndo ||= was !== JSON.stringify(e) && !["zap", "pick", "code", "script", "css", "js"].includes(c.title);
    }
    state.boosted = boosts.some((b) => b.on && b.host === "example.com");
    if (state.library?.page === "boosts") state.library = library("boosts", state.library.query);
    if (state.siteControls) state.siteControls = controls();
  }
  let told: (state: ShellState) => void = () => {};
  const closed: Row[] = [];

  function take(id: string): Row | undefined {
    for (const space of state.spaces) for (const list of [space.favorites, space.pinned, space.today]) {
      const at = list.findIndex((r) => r.id === id);
      if (at >= 0) return list.splice(at, 1)[0];
      for (const folder of list) {
        const inside = folder.children.findIndex((r) => r.id === id);
        if (inside >= 0) return folder.children.splice(inside, 1)[0];
      }
    }
    return undefined;
  }

  // Rows picked with Ctrl and Shift, over Today and Pinned as they are listed.
  let anchor: string | undefined;
  const listed = () => { const s = here(), open = (rows: Row[]): Row[] => rows.flatMap((r) => [r, ...(r.expanded ? open(r.children) : [])]); return open([...s.pinned, ...s.today]).filter((r) => !r.split); };
  function pickRows(ids: string[]) {
    if (!ids.length) { delete state.picks; return; }
    const n = ids.length, menu = (today: boolean) => n < 2 ? [] : [[{ action: "copyLinks", title: "Copy Links" }, { action: "share", title: `Share ${n} Items…` }], [{ action: "changeIcon", title: "Change Icon…", off: true }, { action: "mute", title: "Mute", off: true }],
      [{ action: "openInSplitView", title: "Open in Split View", off: n > 4 }, { action: "duplicate", title: "Duplicate" }, { action: "moveTo", title: "Move to" }, { action: "newFolder", title: `New Folder with ${n} Items` }], [{ action: "archive", title: "Archive Tabs" }, ...(today ? [{ action: "archiveBelow", title: "Archive Tabs Below", off: true }] : [])]];
    state.picks = { ids, today: menu(true), pinned: menu(false) };
  }
  const here = () => state.spaces.find((s) => s.id === state.focusedSpace)!;
  const all = (rows: Row[]): Row[] => rows.flatMap((r) => [r, ...all(r.children)]);
  const tabs = () => { const s = here(); return all([...s.favorites, ...s.pinned, ...s.today]).filter((r) => !r.folder); };
  const listOf = (id: string): Row[] | undefined => {
    for (const s of state.spaces) {
      if (id === s.favoritesList) return s.favorites;
      if (id === s.pinnedList) return s.pinned;
      if (id === s.todayList) return s.today;
      const folder = all([...s.pinned, ...s.today]).find((r) => r.id === id);
      if (folder) return folder.children;
    }
    return undefined;
  };

  const values: Record<string, string> = { searchEngine: "google", newTabsAtTop: "off", blocksAdsAndTrackers: "on", adBlockingLevel: "standard" };
  let blockLists: BlockListsState | undefined;
  let keepActive: KeepActiveState | undefined;
  const onboarding = (): OnboardingState => ({
    intro: true, neighbours: ["firefox", "chrome"], isDefault: false, setDefault: true, atLogin: false, blocking: "standard",
    pins: ["Gmail", "Calendar", "Slack", "Notion"].map((name, i) => ({ host: `${name.toLowerCase()}.example`, name, on: i < 2 })), swatches: [["#dce6f0", "#c4d3e2"], ["#f29bbb", "#a6729d"]],
    layouts: [{ id: "sidebar", title: "Sidebar", detail: "At the top of the sidebar" }, { id: "toolbar", title: "Toolbar", detail: "In a toolbar above the page" }], layout: "sidebar", palette: state.spaces[0]!.palette,
  });
  const importing = (first = false): ImportState => ({
    ...(first ? { onboarding: onboarding() } : {}), step: first ? "cover" : "source", name: "", ready: first, busy: false, finished: false, succeeded: true, takes: "csv", profiles: [{ id: "Default", name: "Ada", on: true }],
    browsers: [{ id: "arc-file", name: "Arc Data Export", here: true }].concat(["Zen", "Chrome", "Firefox", "Brave", "Vivaldi", "Opera"].map((name, i) => ({ id: name.toLowerCase(), name, here: i < 3 })), { id: "bookmarks-file", name: "Bookmarks File", here: true }),
    spaces: [{ id: 0, title: "Personal", emoji: "🌱", tabs: 12, on: true }, { id: 1, title: "Work", emoji: "💼", tabs: 1, on: true }],
    extras: [{ id: "archive", title: "Archived tabs", detail: "34 tabs", on: true }, { id: "settings", title: "Settings", detail: "Search engine", on: true }],
    preview: { title: "Personal", emoji: "🌱", on: true, palette: state.spaces[0]!.palette, favorites: [{ title: "Mail" }, { title: "Music" }], pinned: [{ title: "Reading", folder: 3, at: "0.0", open: false }, { title: "Docs", at: "0.1" }], today: [{ title: "News", at: "1.0" }, { title: "Mail + Calendar", split: true, at: "1.1" }] },
    extensions: ["Dark Reader", "uBlock Origin Lite", "Vimium"].map((name, i) => ({ id: `extension${i}`, name, version: `${i + 1}.0`, on: i < 2 })),
    tiles: [["spaces", "Spaces", "2 spaces"], ["tabs", "Tabs & Folders", "13 tabs"], ["archive", "Archive", "34 tabs"], ["passwords", "Passwords", "8 passwords"], ["cookies", "Cookies", "120 cookies"]].map(([id, title, detail]) =>
      ({ id: id!, title: title!, detail: detail!, state: "waiting", skipped: id === "tabs" ? [{ title: "Old", url: "data:text/html,x", reason: "This kind of address can't be opened" }] : [], text: "Old" })),
  });
  const settings = (page: string): SettingsState => ({
    page, tab: page === "newTabs" ? "tabs" : page, tabs: [["sync", "Yor"], ["general", "General"], ["profiles", "Profiles"], ["tabs", "Tabs & Links"], ["shortcuts", "Shortcuts"], ["privacy", "Privacy"]]
      .map(([id, title]) => ({ id: id!, title: title!, first: id === "tabs" ? "newTabs" : id!, pages: id === "tabs" ? [{ id: "newTabs", title: "New tabs" }, { id: "views", title: "Views" }] : [] })),
    sections: page === "sync" ? [
      { title: "Sync", footnote: "Spaces, tabs, settings and shortcuts sync. Logins and history stay on each computer.", rows: [
        { id: "syncStop", title: "Sync folder", detail: "~/Sync", value: "", button: "Stop Syncing" }, { id: "syncStatus", title: "Synced 2 minutes ago", detail: "", value: "", note: "Also on Studio", failed: false },
        { id: "settingsFile", title: "Settings file", detail: "", value: "", buttons: [{ value: "syncExport", title: "Export…" }, { value: "syncImport", title: "Import…" }], busy: false }] }]
      : page === "profiles" ? [{ rows: [{ id: "searchEngine", title: "Search engine", detail: "", value: values["searchEngine"]!, options: [{ value: "google", title: "Google" }, { value: "duckduckgo", title: "DuckDuckGo" }] },
          { id: "searchSettings", title: "Manage search", detail: "", value: "", button: "Search Settings…" }] },
        { rows: [{ id: "downloadLocation", title: "Download location", detail: "", value: "folder", options: [{ value: "folder", title: "Downloads" }, { value: "other", title: "Other…" }, { value: "ask", title: "Ask Where to Save Each File", rule: true }] },
          { id: "languages", title: "Website languages", detail: "Danish, English", value: "", button: "Change…", busy: true }, { id: "spellCheck", title: "Check spelling while typing", detail: "", value: "on", busy: true }] }]
      : page === "general" ? [
          { title: "New tab opens", rows: [{ id: "newTabOpens", title: "New tab opens", detail: "", value: values["newTabOpens"] ?? "commandBar", pictures: true, options: [
            { value: "commandBar", title: "Command Bar", detail: "Over the page, as in Arc", label: "Command Bar: Ctrl+T opens the command bar over the page" }, { value: "homePage", title: "Home Page", detail: "A New Tab with search, as in Dia", label: "Home Page: Ctrl+T opens a New Tab with the home page" }, { value: "webPage", title: "Web Page", detail: "A page or an extension’s", label: "Web Page: Ctrl+T opens a new tab with your page" }] }] },
          { rows: [{ id: "newTabPageAddress", title: "Web page", detail: "Leave it empty for an extension’s new tab page.", value: "", placeholder: "chrome://newtab/" }] }]
      : page === "environment" ? [{ title: "Memory", footnote: "Tabs playing sound, recording or holding text you typed stay in memory.", rows: [
          { id: "keepActiveSites", title: "Always keep these sites active", detail: "These sites never go to sleep.", value: "", button: "Sites…" }] }]
      : page === "newTabs" ? [{ rows: [{ id: "newTabsAtTop", title: "New tabs at the top", detail: "A new tab goes above your other tabs instead of below them.", value: values["newTabsAtTop"]! }] }]
      : page === "privacy" ? [{ title: "Content blocking", rows: [
          { id: "blocksAdsAndTrackers", title: "Block ads and trackers", detail: "Blocks known ad and tracker domains. Turn it off per site.", value: values["blocksAdsAndTrackers"]! },
          { id: "adBlockingLevel", title: "Blocking", detail: "Well-known ad servers and YouTube ads. Rarely breaks a page.", value: values["adBlockingLevel"]!, options: [{ value: "standard", title: "Standard" }, { value: "strict", title: "Strict" }] },
          { id: "blockLists", title: "Block lists", detail: "Pick lists one by one, add a list by its address or write your own filters. In use: 48,210 rules from 2 lists.", value: "", button: "Advanced…" }] }] : [],
    ...(page === "privacy" && blockLists ? { blockLists } : {}),
    ...(page === "environment" && keepActive ? { keepActive } : {}),
    ...(page === "profiles" ? { profiles: { intro: "Profiles help keep your data separate across Spaces.", list: [{ name: "Default", count: "2 Spaces" }, { id: "P1", name: "Studio", count: "0 Spaces" }],
      chosen: "P1", canDelete: true, pages: [{ title: "Passwords", symbol: "key.fill", colour: "rgb(77 184 89)", url: "chrome://password-manager/passwords" }] },
      engines: { list: [{ id: "dict", name: "Dictionary", keyword: "dict", address: "https://dict.example/?q=%s" }], sites: [{ name: "Amazon", host: "amazon.com", address: "https://www.amazon.com/s?k=%s" }, { name: "YouTube", host: "youtube.com", address: "https://tube.example/?q=%s", changed: true }], hint: "Put %s where the search words go", taken: 0 } } : {}),
    ...(page === "shortcuts" ? {
      shortcuts: [["closeTab", "Close Tab", "Ctrl+W"], ["newTab", "New Tab…", "Ctrl+T"], ["pinTab", "Pin Tab", "Ctrl+D"], ["reopenClosedTab", "Reopen Closed Tab", "Ctrl+Shift+T"]]
        .map(([id, name, key]) => ({ id: id!, name: name!, detail: `${name}.`, keys: [key!], custom: false, priority: "preferCra" })),
      priorities: [{ id: "preferCra", title: "Prefer Yor", subtitle: "Yor always gets this shortcut." }, { id: "preferWebsites", title: "Prefer websites", subtitle: "Websites get this shortcut first." }],
    } : {}),
  });

  // Two panes or more side by side, evenly; a divider moves nothing here.
  const splitOf = (id?: string) => { const s = here(); return all([...s.pinned, ...s.today]).find((r) => r.split && r.children.some((c) => c.id === id)); };
  function panes(): PanesState | undefined {
    const shown = here().selectedTab, split = splitOf(shown), alone = look.toolbar && tabs().find((r) => r.id === shown), children = split?.children ?? (alone ? [alone] : []);
    if (!children.length) return undefined;
    const n = children.length, width = (area.x - 10 * (n - 1)) / n;
    const item = (kind: BarItem["kind"], onHover = false): BarItem => ({ kind, enabled: kind !== "forward", onHover });
    return {
      panes: children.map((c, i): PaneState => ({
        id: c.id, title: c.title, frame: { x: i * (width + 10), y: 0, width, height: area.y }, focused: c.id === shown, empty: !c.url,
        bar: { left: [...(state.sidebar ? [] : [item("toggleSidebar")]), item("back"), item("forward"), ...(c.url ? [item("reload", c.id !== shown)] : [])], right: [...(c.url ? [item("sites", c.id !== shown), item(split ? "options" : "addSplit", c.id !== shown)] : []), ...(split ? [item("close")] : [])],
          lead: "", host: c.url ? new URL(c.url).hostname : "", path: "", loading: false, ...(c.url && look.darkPages ? { fill: "#1E1E22", ink: "rgb(255 255 255 / 0.85)", dim: "rgb(255 255 255 / 0.55)", hover: "rgb(255 255 255 / 0.08)", rule: "rgb(255 255 255 / 0.06)" } : c.url ? { fill: "#FFFFFF", ink: "rgb(0 0 0 / 0.6)", dim: "rgb(0 0 0 / 0.55)", hover: "rgb(0 0 0 / 0.06)", rule: "rgb(0 0 0 / 0.05)" } : {}) },
        options: [[{ action: "separate", title: "Separate Tab from Split" }, { action: "flip", title: "Flip Split View Orientation" }], [{ action: "close", title: "Close this Split Pane" }]],
      })),
      pins: [], pill: 0.18, pillHover: 0.4, ...(split ? { ring: "#4A3AA0" } : {}), glow: here().palette.dark, ...(split && shown ? { ringed: shown } : {}),
      dividers: children.slice(1).map((_, i) => ({ frame: { x: (i + 1) * width + i * 10, y: 0, width: 10, height: area.y }, sideways: true })),
    };
  }
  function dress() {
    state.panes = state.home ? undefined : panes();
    state.caption = look.caption;
    state.appMenu = [[{ action: "newTab", title: "New Tab", keys: "Ctrl+T" }, { action: "newWindow", title: "New Window", keys: "Ctrl+N" }, { action: "newIncognitoWindow", title: "New Incognito Window", keys: "Ctrl+Shift+N" }],
      [{ action: "openLibrary", title: "Library", keys: "Ctrl+Shift+L" }, { action: "manageExtensions", title: "Extensions" }, { action: "settings", title: "Settings…", keys: "Ctrl+," }], [
        { title: "File", under: [[{ action: "newTab", title: "New Tab", keys: "Ctrl+T" }, { action: "newLittleWindow", title: "New Little Window", keys: "Ctrl+Alt+N" }], [{ action: "closeTab", title: "Close Tab", keys: "Ctrl+W" }]] },
        { title: "View", under: [[{ title: "Appearance", under: [[{ title: "Websites will use:" }, { action: "appearanceAuto", title: "Automatic", on: true }, { action: "appearanceDark", title: "Dark" }]] }], [{ action: "reload", title: "Refresh the Page", keys: "Ctrl+R" }, { action: "goForward", title: "Forward", off: true }]] },
        { title: "Help", under: [[{ action: "essentialShortcuts", title: "Essential Keyboard Shortcuts" }, { title: "Yor Help", url: "https://yorbrowser.com" }]] }], [{ action: "quit", title: "Quit Yor", keys: "Ctrl+Q" }]];
    state.reloadMenu = [[{ action: "reload", title: "Reload", keys: "Ctrl+R", on: true }, { action: "hardReload", title: "Refresh (Ignore Cache)", keys: "Ctrl+Shift+R" }], [{ action: "clearCookies", title: "Clear Cookies and Refresh" }], [{ action: "viewSource", title: "View Source" }, { action: "devTools", title: "Developer Tools", keys: "F12" }]];
    if (location.hash === "#loading") state.loadingSince = Date.now() - 4000;
    if (location.hash === "#waiting") state.loadingSince = Date.now() + 60000;
    if (location.hash === "#essentials") state.essentials = [{ title: "Open a New Tab", detail: "Open the Command Bar", keys: ["Ctrl", "T"] }, { title: "Switch Between Recent Tabs", detail: "Hold Ctrl and press Tab", keys: ["Ctrl", "Tab"] }, { title: "Copy the Current URL", detail: "Copy a link in one stroke", keys: ["Ctrl", "Shift", "C"] }];
    if (location.hash === "#updated") state.updateCard ??= { title: "Yor updated!", subtitle: "", rows: [{ id: "whatsNew", title: "What’s new" }, { id: "sponsor", title: "Sponsor Yor" }, { id: "star", title: "Star on GitHub" }] };
    if (location.hash === "#spaces" || location.hash === "#extensions") state.importing ??= { ...importing(), browser: "chrome", name: "Chrome", ready: true, step: location.hash === "#spaces" ? "spaces" : "extensions" };
    if (location.hash === "#routes" && state.settings) state.settings.routes = { routes: [{ id: "r1", match: "contains", text: "mail.example", to: { opens: "s1" } }, { id: "r2", match: "equals", text: "news.example/today", to: { opens: "recent" } }], usual: { opens: "little", little: "recent" } };
    if (location.hash === "#quick" && state.settings) state.settings.quickActions = { rows: [{ alias: "team", url: "https://team.example/board" }, { alias: "hop", script: "return 'https://a.example/' + input" }], template: "return null", taken: 0 };
    // With a picture of the page at capture/1.png.
    const mode = { page: here().selectedTab!, n: 1, shot: 1, size: [area.x * 2, area.y * 2] as [number, number] };
    if (location.hash === "#capture") state.capture = { ...mode, element: [240, 240, 640, 260], dark: true, rows: [[{ action: "copy", title: "Copy" }, { action: "save", title: "Save..." }], [{ action: "retake", title: "Retake" }]] };
    if (location.hash === "#portrait") state.portrait = { ...mode, look: { website: true, position: 0.3, mark: true, leading: "rgb(120 70 200)", trailing: "rgb(60 30 130)", site: "rgb(120 70 200)", light: false } };
    if (location.hash === "#place") state.editAddress = "https://site.example/a/long/address?with=more";
    state.addressInBar = look.toolbar;
    state.navigationInBar = look.toolbar || (state.panes?.panes.length ?? 0) > 1;
  }
  function join(id: string, onto: string, leading: boolean) {
    const rows = here().today, target = rows.find((r) => r.id === onto), dragged = target && take(id);
    if (!target || !dragged) return;
    if (target.split) target.children.push(dragged);
    else rows.splice(rows.indexOf(target), 1, { ...row("2 Tabs"), children: leading ? [dragged, target] : [target, dragged], split: { vertical: false, named: false, full: false } });
    for (const r of rows) if (r.split && !r.split.named) r.title = `${r.children.length} Tabs`;
    here().selectedTab = id;
  }
  function unsplit(id: string, keep: boolean) {
    const rows = here().today, split = splitOf(id), pane = split?.children.find((c) => c.id === id);
    if (!split || !pane) return;
    split.children = split.children.filter((c) => c.id !== id);
    if (split.children.length < 2) rows.splice(rows.indexOf(split), 1, ...split.children);
    if (keep) rows.push(pane);
    here().selectedTab = keep ? id : split.children[0]?.id;
  }

  let pushes = 0;
  function ask(query: string, on = true): Bar {
    const found = tabs().filter((r) => query && `${r.title} ${r.url}`.toLowerCase().includes(query.toLowerCase())).slice(0, 4);
    const site = on && query ? ["github.com", "example.com"].find((s) => s.startsWith(query.toLowerCase()) && s !== query) : undefined;
    const typed: BarRow = { id: "typed", kind: "search", title: query, detail: "", symbol: "magnifyingglass", arrow: false, deletable: false };
    const rows: BarRow[] = [...(query ? [typed] : []), ...(query ? found : tabs().slice(0, 5)).map((r): BarRow =>
      ({ id: `tab:${r.id}`, kind: "tab", title: r.title, detail: "", url: r.url, trailing: "Switch to Tab", arrow: true, deletable: false }))];
    return { placeholder: "Search or Enter URL…", query, push: state.bar?.push ?? { version: ++pushes, text: query, selected: true }, previewVersion: 0,
             completion: site, selected: 0, rows, places: Math.min(rows.length, 5), selection: "rgb(74 78 200 / 0.86)", fieldSelection: "#8a8fe0" };
  }
  function pick(n: number) {
    const bar = state.bar!, target = bar.rows[n], text = bar.completion ?? bar.query;
    delete state.bar;
    if (target?.kind === "tab") here().selectedTab = target.id.slice(4);
    else if (text) open(addressFor(text)!);
  }
  function open(url: string) { const r = row(url, url); here().today.unshift(r); here().selectedTab = r.id; }
  function close(id?: string) {
    const r = id && take(id);
    if (r) closed.push(r);
    if (here().selectedTab === id) here().selectedTab = here().today[0]?.id;
  }
  const list = (id: string, name: string, detail: string, more: Partial<BlockListRow> = {}): BlockListRow => ({ id, name, detail, on: false, fetching: false, removable: false, ...more });
  const listsSheet = (): BlockListsState => ({
    builtIn: [list("adaway", "AdAway", "Built in. Ad and tracker domains, in-app ads included.", { on: true, count: "6,540 rules" }), list("anudeep", "Anudeep’s Blacklist", "Built in. Known advertising and tracking servers.", { on: true, count: "41,670 rules" })],
    groups: [{ title: "Ad blocking", selected: 0, open: true, rows: [list("https://lists.example/easylist.txt", "EasyList", "The primary list for blocking ads.")] },
      { title: "Cookie notices", selected: 0, open: false, rows: [list("https://lists.example/cookies.txt", "EasyList Cookie", "Hides cookie notices.")] }],
    custom: [], canUpdate: false, taken: 0, personalOn: true, personal: "", personalCount: "",
  });
  let blocking = true;
  const controls = (): ShellState["siteControls"] => ({
    settings: [{ id: "blocking", title: "Ad Blocking", detail: blocking ? "On" : "Off · Reload page", on: blocking }],
    canBoost: true, boosts: boosts.filter((b) => b.host !== "news.example"),
    secure: true, accent: "rgb(45 74 252)", more: [[{ action: "clearCache", title: "Clear Cache" }], [{ action: "addExtension", title: "Add Extension…" }]],
    tiles: ["Buoy", "Anchor"].map((name, i) => ({ id: name.toLowerCase(), name, pinned: !i, ringed: false, menu: [[{ action: "", title: name }], [{ action: "remove", title: "Remove from Yor" }]] })),
  });
  let plays = 0, backdrop: string | undefined;
  const search = (query: string): Bar => { const bar = ask(query); return query ? bar : { ...bar, rows: [], places: 0 }; };
  /** The home page on a New Tab, in the card as it is. */
  function homePage(): HomeState | undefined {
    if (!tabs().find((r) => r.id === here().selectedTab)?.mark) return undefined;
    const bar = [Math.round(area.x / 2 - 325), Math.round(area.y * 0.35), 652, 117], sites = ["github.com", "figma.com", "notion.so"], picture = (kind: string, title: string) => ({ action: `background.${kind}`, title, on: (backdrop ?? "none") === kind });
    return { look: { light: true, card: "rgb(255 255 255 / 0.8)", mark: ["rgb(86 86 240)", "rgb(110 110 240)", "rgb(140 140 245)", "rgb(170 170 250)"], power: "rgb(86 86 240)", accent: "rgb(70 70 200)", ...(backdrop ? { veil: "rgb(255 255 255 / 0.1)" } : {}) },
      bar, sites: sites.map((host, i) => ({ host, url: `https://${host}/`, title: host.split(".")[0]!.replace(/^./, (c) => c.toUpperCase()), at: [bar[0]! + 192 + i * 92, bar[1]! + 151, 84, 86] })), plays,
      searching: !!state.bar, go: { title: state.bar?.query ? "Google" : "Go", on: !!state.bar?.query }, tabs: tabs().filter((r) => !r.mark).map((r) => ({ id: r.id, title: r.title, url: r.url! })), greeting: "Good morning", space: `${here().emoji} ${here().title}`,
      whatsNew: { text: "Yor updated to 0.1.70.", link: "See What’s New" }, tip: { keys: ["Ctrl", "Shift", "T"], text: "Reopen the last closed tab" }, ...(backdrop ? { background: { kind: backdrop, colors: ["#d6d6fa", "#f9e8ec"] } } : {}),
      menu: [{ action: "toggle.greeting", title: "Greeting", on: true }, { action: "toggle.sites", title: "Sites", on: true }, { action: "addWebsite", title: "Add Website…", indent: true }, { action: "ownSites", title: "Sites for This Space Only", indent: true }],
      corner: [{ action: "editTheme", title: "Edit Theme…" }, { title: "Background", under: [[picture("none", "None")], [picture("sand", "Sand"), picture("ribbons", "Ribbons"), picture("dusk", "Dusk"), picture("spaceColors", "Space Colors")], [{ action: "choosePicture", title: "Choose a Picture…" }]] }] };
  }
  function perform(id: string) {
    const url = tabs().find((r) => r.id === here().selectedTab)?.url;
    if (id === "newBoost") { const b = { id: `b-${++made}`, name: "My Boost", host: "example.com", on: true, builtIn: false, canShare: false }; boosts.unshift(b); state.boost = { editor: editor(b) }; delete state.siteControls; }
    else if (id === "newTab" && values["newTabOpens"] === "homePage") {
      if (!state.home) { const r = { ...row("New Tab", ""), mark: true }; here().today.push(r); here().selectedTab = r.id; }
      plays++;
      state.bar = search("");
    } else if (id === "newTab") { if (state.bar) delete state.bar; else state.bar = ask(""); }
    else if (id === "editURL") { delete state.bar; state.bar = { ...ask(url ?? "", false), rows: [], places: 0 }; }
    else if (id === "askPermission") state.permission = { n: 1, question: "Allow meet.example.com to access your camera, microphone?", message: "https://meet.example.com/ wants to use your camera and microphone", symbol: "camera.fill" };
    else if (id === "checkForUpdates") {
      state.updateCard = { title: "An update is ready!", subtitle: "Click to restart" };
      state.update = { version: "0.1.0-alpha.2", status: "You have v0.1.0-alpha.2. Would you like to install v0.1.0-alpha.3 now?", button: { title: "Install and Relaunch", action: "restart" }, plain: { title: "Remind me Later", action: "later" },
        notes: ["Updates come by themselves, checked with a signature.", "The window has Windows’ own buttons, at the top right."] };
    } else if (id === "quit") state.dialog = { title: "Quit Yor?", message: "", lines: [], icon: "application", requiresInput: false, held: false, spacing: [38.5, 16, 18, 45.5], width: 450, outset: 10.5, buttons: [
      { n: 2, title: "Quit, and don’t ask again", key: "", style: "secondary", leading: true }, { n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Quit", key: "↩", style: "accent", leading: false }] };
    else if (id === "install") state.dialog = { title: "Add the “Buoy” extension to Yor?", message: "", heading: "It can:", lines: [{ line: "Read and change your data on a number of websites", details: ["example.com"] }, { line: "Display notifications", details: [] }],
      icon: "extensionInstall", requiresInput: false, held: true, spacing: [38.5, 8.5, 18, 23.5], width: 450, outset: 10.5, buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Add Extension", key: "↩", style: "accent", leading: false }] };
    else if (id === "installReady") state.dialog!.held = false;
    else if (id === "renameFavorite") state.dialog = { title: "Rename Tab…", message: "", lines: [], icon: "none", input: "Mail", requiresInput: false, held: false, spacing: [54.5, 16, 24, 21.5], width: 450, outset: 10.5, buttons: [
      { n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Rename", key: "↩", style: "accent", leading: false }] };
    else if (id === "copyURL") state.toast = { n: (state.toast?.n ?? 0) + 1, text: "Copied Current URL" };
    else if (id === "toggleSidebar") state.sidebar = !state.sidebar;
    else if (id === "settings") { if (state.settings) delete state.settings; else state.settings = settings("general"); }
    else if (id === "addSplitView" && here().selectedTab) { const r = row("New Tab", ""); here().today.push(r); join(r.id, here().selectedTab!, false); state.bar = ask(""); }
    else if (id === "newSpace") state.makingSpace = true;
    else if (id === "closeTab") close(here().selectedTab);
    else if (id === "reopenClosedTab") { const r = closed.pop(); if (r) here().today.unshift(r); }
    else if (id.startsWith("space")) state.focusedSpace = state.spaces[Number(id.slice(5)) - 1]?.id ?? state.focusedSpace;
  }
  const keys: Record<string, string> = { "84-1": "newTab", "84-5": "reopenClosedTab", "87-1": "closeTab", "76-1": "editURL", "67-5": "copyURL", "188-1": "settings", "83-1": "toggleSidebar", "49-2": "space1", "50-2": "space2" };

  return {
    listen(listener) { told = listener; dress(); told(structuredClone(state)); },
    send(command: Command) {
      const space = here();
      switch (command.do) {
        case "openTab": open(command.url); break;
        case "selectTab": space.selectedTab = command.id; delete state.picks; anchor = command.id; break;
        case "closeTab": close(command.id); break;
        case "pinTab": { const r = take(command.id); if (r) space.pinned.push(r); break; }
        case "unpinTab": { const r = take(command.id); if (r) space.today.unshift(r); break; }
        case "favoriteTab": { const r = take(command.id); if (r) space.favorites.push(r); break; }
        case "toggleFolder": { const r = all(space.pinned).find((f) => f.id === command.id); if (r) r.expanded = !r.expanded; break; }
        case "spring": { const r = command.title === "open" && [space.pinned, space.today].flatMap(all).find((f) => f.id === command.id); if (r && r.folder) r.expanded = true; else if (r) space.selectedTab = r.id; break; }
        case "focusSpace": state.focusedSpace = command.id; break;
        case "picks": {
          const now = state.picks?.ids ?? [], rows = listed().map((r) => r.id);
          if (command.title === "clear") { pickRows([]); anchor = space.selectedTab; }
          else if (command.title === "pick" && command.on) { const [a, b] = [rows.indexOf(anchor ?? space.selectedTab ?? command.id!), rows.indexOf(command.id!)].sort((x, y) => x - y); pickRows(rows.slice(a, b! + 1)); }
          else if (command.title === "pick") { const from = now.length ? now : space.selectedTab && space.selectedTab !== command.id ? [space.selectedTab] : []; anchor = command.id; pickRows(from.includes(command.id!) ? from.filter((i) => i !== command.id) : [...from, command.id!]); }
          else if (command.title === "archive") { now.forEach(close); pickRows([]); }
          break;
        }
        case "moveItem": { const to = listOf(command.url), r = to && take(command.id); if (r) to.splice(command.n ?? to.length, 0, r); break; }
        case "act":
          if (command.title === "middleClick") close(command.id);
          else if (command.title === "rename" || command.title === "header.rename") state.renaming = command.id;
          else if (command.title.endsWith(".editTheme")) state.theme = theme();
          else if (command.title === "addSplitView" || command.title === "openInSplit") { if (command.title === "openInSplit") join(command.id, space.selectedTab!, false); else perform("addSplitView"); }
          else if (command.title === "separate") unsplit(command.id, true);
          else if (command.title === "separateAll") for (const c of all(space.today).find((r) => r.id === command.id)?.children.slice(1) ?? []) unsplit(c.id, true);
          else if (command.title === "archive") close(command.id);
          else if (command.title === "clearToday") space.today = space.today.filter((r) => r.id === space.selectedTab);
          else if (command.title === "tidy" && space.tidy) { space.tidy = "running"; setTimeout(() => { delete space.tidy; told(structuredClone(state)); }, 900); }
          break;
        case "renameItem": {
          delete state.renaming;
          const r = all(state.spaces.flatMap((s) => [...s.favorites, ...s.pinned, ...s.today])).find((i) => i.id === command.id) ?? state.spaces.find((s) => s.id === command.id);
          if (r && command.title) r.title = command.title;
          break;
        }
        case "spaceEngine": { const s = state.spaces.find((x) => x.id === command.id); if (s?.menu) { if (command.title) s.menu.engine = command.title; else delete s.menu.engine; } break; }
        case "switcherHover": if (state.switcher) state.switcher.selected = command.n; break;
        case "switcherPick": here().selectedTab = state.switcher?.cards[command.n]?.id ?? here().selectedTab; delete state.switcher; break;
        case "switcherCancel": delete state.switcher; break;
        case "paneArea": if (command.x) area = { x: command.x, y: command.y }; break;
        case "combine": join(command.id, command.url, command.on); break;
        case "paneAct": if (command.title === "close") unsplit(command.id, false); else if (command.title === "separate") unsplit(command.id, true); else space.selectedTab = command.id; break;
        case "key": {
          const switcher = state.switcher;
          if (command.code === 27 && state.picks) { pickRows([]); anchor = here().selectedTab; break; }
          if (command.up) {
            if (!switcher || command.modifiers & 1) return;
            here().selectedTab = switcher.cards[switcher.selected]!.id;
            delete state.switcher;
            break;
          }
          if (command.code === 9) {
            if (switcher) switcher.selected = (switcher.selected + 1) % switcher.cards.length;
            else state.switcher = { cards: tabs().slice(0, 5).map(({ id, title, url }) => ({ id, title, url })), selected: 1, dark: here().palette.dark, highlight: "rgb(203 206 255)" };
            break;
          }
 const id = keys[`${command.code}-${command.modifiers}`]; if (!id) return; perform(id); break; }
        case "perform": if (command.title === "importData" || command.title === "firstLaunch") state.importing = importing(command.title === "firstLaunch"); else perform(command.title); break;
        case "importing": {
          const now = state.importing;
          if (!now) return;
          const step = (to: ImportState["step"], ready = true) => { now.step = to; now.ready = ready; };
          const first = now.onboarding;
          if (first && command.title === "introOver") first.intro = false;
          else if (first && (["setDefault", "atLogin"] as const).some((t) => t === command.title)) Object.assign(first, { [command.title]: command.on });
          else if (first && (command.title === "standard" || command.title === "strict")) first.blocking = command.on ? command.title : undefined;
          else if (first && command.title === "pin") first.pins.find((p) => p.host === command.url)!.on = command.on!;
          else if (first && command.title === "swatch") first.swatch = command.n;
          else if (first && command.title === "layout") first.layout = command.url!;
          else if (first && command.title === "skip" && now.step === "source") step("pins");
          else if (first && command.title === "next" && !["source", "unlock", "file", "spaces", "extensions", "progress"].includes(now.step)) {
            const after = { cover: "defaultBrowser", defaultBrowser: "privacy", privacy: "source", result: "pins", pins: "personalize", personalize: "outro" } as Record<string, ImportState["step"]>;
            if (now.step === "outro") delete state.importing; else step(after[now.step]!, now.step !== "privacy");
          }
          else if (command.title === "close") delete state.importing;
          else if (command.title === "pick") { now.browser = command.url; now.name = now.browsers.find((b) => b.id === command.url)!.name; now.ready = true; }
          else if (command.title === "space") { now.spaces[command.n!]!.on = command.on!; now.ready = now.spaces.some((x) => x.on); }
          else if (command.title === "preview") now.preview!.title = now.spaces[command.n!]!.title;
          else if (command.title === "extension") now.extensions!.find((x) => x.id === command.url)!.on = command.on!;
          else if (command.title === "folder") {
            const list = now.preview!.pinned, at = list.findIndex((x) => x.at === command.url), it = list[at]!;
            it.open = !it.open;
            if (it.open) list.splice(at + 1, 0, ...["One", "Two", "Three"].map((title, i) => ({ title, at: `${it.at}.${i}`, depth: 1 }))); else list.splice(at + 1, 3);
          }
          else if (command.title === "archive" || command.title === "settings") now.extras.find((x) => x.id === command.title)!.on = command.on!;
          else if (command.title === "file") { now.file = command.name!.endsWith(`.${now.takes}`) ? command.name : undefined; now.problem = now.file ? undefined : now.takes === "md" ? "This isn't the file Arc exports. Please select Arc Data Export.md." : "The selected file is invalid. Please select a passwords .csv file."; now.ready = !!now.file; }
          else if (command.title === "forgetFile") { delete now.file; now.ready = false; }
          else if (command.title === "back") step(now.step === "spaces" ? "unlock" : now.step === "extensions" ? "spaces" : "source");
          else if (command.title === "skip" && now.step !== "extensions") step("spaces");
          else if (command.title === "next" || command.title === "skip") {
            if (now.step === "source") { if (now.browser === "arc-file") { now.takes = "md"; step("file", false); } else if (now.browser === "zen") step("file", false); else step("unlock"); }
            else if (now.step === "unlock" || now.step === "file") step("spaces");
            else if (now.step === "spaces") step("extensions");
            else if (now.step === "extensions") { step("progress", false); now.tiles.forEach((t, i) => { t.state = i ? "working" : "done"; }); }
            else if (now.step === "progress") step("result");
            else delete state.importing;
          }
          break;
        }
        case "barQuery": if (state.bar) state.bar = state.home ? search(command.title) : ask(command.title, command.on); break;
        case "home":
          if (command.title === "search") state.bar = search("");
          else if (command.title === "type") state.bar = search(command.name!);
          else if (command.title === "act" && command.url!.startsWith("background.")) backdrop = command.url === "background.none" ? undefined : command.url!.slice(11);
          else if (command.title === "act" && command.url === "addWebsite") state.dialog = { title: "Add a Website", message: "It shows in the row of sites under the search.", lines: [], icon: "none", input: "", requiresInput: false, held: false, spacing: [54.5, 16, 18, 30], width: 450, outset: 10.5,
            address: { value: "", hints: ["Optional", "example.com"], labels: ["Name", "URL"] }, buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Add", key: "↩", style: "accent", leading: false }] };
          else return;
          break;
        case "barMove": if (state.bar) state.bar.selected = (state.bar.selected + command.n + state.bar.rows.length) % state.bar.rows.length; break;
        case "barHover": if (state.bar) state.bar.selected = command.n; break;
        case "barReturn": if (state.bar) pick(state.bar.selected); break;
        case "barPick": pick(command.n); break;
        case "barEscape": case "barClose": delete state.bar; break;
        case "downloadsOpen": state.downloads = command.on ? { progress: 0.2, rows: files() } : { progress: 0.2 }; state.bin = { n: 1, name: "Film.mp4", running: true, row: command.on ? "live-1" : undefined }; break;
        case "siteControls": if (command.on) state.siteControls = controls(); else delete state.siteControls; break;
        case "extensionAct": { const t = state.siteControls?.tiles.find((x) => x.id === command.url); if (command.title === "pin" && t) t.pinned = !t.pinned; else delete state.siteControls; break; }
        case "library": {
          const now = state.library, open = (page: LibraryPage) => { if (!now) shownSidebar = state.sidebar; state.library = library(page); state.sidebar = true; };
          const leave = () => { delete state.library; state.sidebar = shownSidebar; };
          if (command.title === "open") { if (now) leave(); else open(last); }
          else if (command.title === "show") open(command.url as LibraryPage);
          else if (command.title === "leave") leave();
          else if (command.title === "moveSpace") { const at = state.spaces.findIndex((s) => s.id === command.id); state.spaces.splice(command.n!, 0, ...state.spaces.splice(at, 1)); }
          else if (now) {
            if (command.title === "mediaClosed") { media.closed = true; }
            if (command.title === "mediaOn") media.enabled = command.on!;
            if (command.title === "mediaFolder") { const f = media.folders.find((x) => x.id === command.url)!; f.on = !f.on; }
            if (command.title === "mediaHide") pictures = pictures.filter((f) => f.path !== command.url);
            if (command.title === "chip") { if (!chips.delete(command.url!)) chips.add(command.url!); }
            if (command.title === "restore" || command.title === "remove") {
              const [row] = archived.splice(archived.findIndex((r) => r.id === command.id), 1);
              if (command.title === "restore") { const back = { id: row!.id, title: row!.title, url: row!.url, folder: false, children: [] }; space.today.unshift(back); state.toast = { n: ++made, text: `Tab restored to ${space.title}. Click to view.`, tab: back.id }; }
            }
            if (command.title === "view") { delete state.toast; leave(); space.selectedTab = command.id; break; }
            state.library = library(now.page, command.title === "search" ? command.url : now.query, command.title === "filter" ? command.on : !!now.filter);
            if (now.page === "media" && media.closed && !media.enabled) state.library.empty = { title: "Nothing here yet!" };
          }
          break;
        }
        case "boost": boost(command); break;
        case "siteAct": if (command.title === "newBoost") { perform("newBoost"); break; }
          if (command.title === "blocking") { blocking = !blocking; state.siteControls = controls(); } else delete state.siteControls; break;
        case "keepActive": {
          const site = keepActive?.sites.find((x) => x.id === command.id);
          if (!keepActive || command.title === "close") keepActive = undefined;
          else if (command.title === "add") { keepActive.sites.push({ id: `K${keepActive.sites.length}`, host: command.url!, subdomains: true }); keepActive.open = keepActive.open.filter((x) => x !== command.url); }
          else if (command.title === "host") site!.host = command.url!;
          else if (command.title === "subdomains") site!.subdomains = command.on!;
          else if (command.title === "remove") keepActive.sites = keepActive.sites.filter((x) => x !== site);
          state.settings = settings("environment");
          break;
        }
        case "player": {
          const card = state.player?.cards.find((x) => x.id === command.id);
          if (!card) break;
          if (command.title === "toggle") card.playing = !card.playing;
          else if (command.title === "volume") card.volume = command.x!;
          else if (command.title === "dismiss") { state.player!.cards = state.player!.cards.filter((x) => x !== card); if (!state.player!.cards.length) delete state.player; }
          break;
        }
        case "blockLists": {
          const all = blockLists && [...blockLists.builtIn, ...blockLists.groups.flatMap((g) => g.rows), ...blockLists.custom];
          if (!blockLists || command.title === "close") blockLists = undefined;
          else if (command.title === "turn") { const r = all!.find((x) => x.id === command.url); if (r) r.on = command.on!; else blockLists.personalOn = command.on!; }
          else if (command.title === "add") {
            if (command.url!.startsWith("https://")) { blockLists.custom.push(list(command.url!, command.url!, "", { on: true, removable: true })); blockLists.taken++; delete blockLists.problem; }
            else blockLists.problem = "Enter the list’s web address, like https://example.com/list.txt.";
          }
          else if (command.title === "remove") blockLists.custom = blockLists.custom.filter((r) => r.id !== command.url);
          else if (command.title === "personal") { blockLists.personal = command.url!; blockLists.personalCount = "1 rule"; }
          state.settings = settings("privacy");
          break;
        }
        case "permission": delete state.permission; break;
        case "dialog": delete state.dialog; break;
        case "update": if (command.title === "dismiss") delete state.updateCard; else if (command.title === "banner") perform("checkForUpdates"); else delete state.update; break;
        case "openTheme": state.theme = theme(); break;
        case "closeTheme": delete state.theme; break;
        case "theme": {
          const t = state.theme;
          if (!t) return;
          if (command.title === "swatch") t.knobs = [{ ...t.knobs[0]!, colour: t.hex = t.pages[t.page]![command.n!]![0]! }];
          else if (command.title === "page") t.page = command.n!;
          else if (command.title === "remove") { t.knobs = []; t.hex = ""; t.controls = t.canAdd = t.canRemove = false; delete t.grain; t.lit = t.lit.map(() => false); }
          else if (command.title === "press" || command.title === "drag") Object.assign(t.knobs[0] ??= { colour: "#6CBAD9", x: 0, y: 0 }, { x: command.x, y: command.y });
          else if (command.title === "appearance") t.light = (t.appearance = command.url!) !== "dark";
          else if (command.title === "intensity") { t.intensity = command.x!; t.wave = 14.25 * t.intensity; t.thumb = [11.5 + 14 * t.intensity, 40.5 + 12.7 * t.intensity]; }
          break;
        }
        case "openSettings": state.settings = settings(command.title); break;
        case "closeSettings": delete state.settings; break;
        case "settingsSearch": {
          const now = state.settings;
          if (!now) return;
          const rows = ["general", "newTabs", "privacy"].flatMap((page) => settings(page).sections.flatMap((s) => s.rows.map((r) => ({ tab: page === "newTabs" ? "tabs" : page, title: r.title, trail: [page, s.title].filter(Boolean).join(" ▸ "), detail: r.detail, page, row: r.id }))));
          const found = command.title ? rows.filter((r) => r.title.toLowerCase().includes(command.title.toLowerCase())) : undefined;
          if (command.n === undefined) { if (found) now.found = found; else delete now.found; }
          else state.settings = { ...settings(found![command.n]!.page), lit: { row: found![command.n]!.row, n: ++made } };
          break;
        }
        case "setSetting": if (command.title === "blockLists") blockLists = listsSheet(); else if (command.title === "keepActiveSites") keepActive = { title: "Always keep these sites active", subtitle: "", empty: "Tabs on the sites you add here are never put to sleep or frozen, however long they stay hidden.", footnote: "", sites: [], open: ["mail.example", "chat.example"] }; else values[command.title] = command.url; state.settings = settings(state.settings!.page); break;
        case "setShortcut": { const s = state.settings!.shortcuts!.find((r) => r.id === command.title)!; s.custom = true; s.keys = command.n ? [`Ctrl+${String.fromCharCode(command.n)}`] : []; break; }
        case "cancelSpace": state.makingSpace = false; break;
        case "setIcon": case "tintIcon": {
          const folder = state.spaces.flatMap((s) => s.pinned).find((r) => r.id === command.id && r.folder);
          if (folder && command.do === "setIcon") { folder.look = { icon: command.title }; break; }
          const of = state.spaces.find((s) => s.id === command.id) ?? state.spaces.flatMap((s) => [...s.pinned, ...s.today]).find((r) => r.id === command.id)?.split;
          if (of && command.do === "setIcon") Object.assign(of, { emoji: command.emoji ?? "", symbol: command.title, image: command.path, tinted: command.path ? command.on : undefined });
          break;
        }
        case "createSpace": {
          const id = `space-${++made}`;
          state.makingSpace = false;
          state.spaces.push({ id, ...lists(id), title: command.title, emoji: command.emoji, palette: first.palette, favorites: [], pinned: [], today: [] });
          state.focusedSpace = id;
          break;
        }
        default: return;
      }
      state.home = homePage();
      if (!state.home) delete state.home;
      dress();
      told(structuredClone(state));
    },
  };
}

// The sidebar's menus, in the Mac's order and words (SidebarMenus.swift). What isn't here yet has no row.
import { t } from "./l10n";
import type { CreateMarkName } from "./CreateMark.svelte";
import { chooseIcon } from "./extensionIcons.svelte";
import type { IconName } from "./Icon.svelte";
import type { SplitPicture } from "./splitPicture";
import type { AppMenuRow, Command, Download, IconOf, LiveMenuRow, PaneMenuRow, PaneState, Row, ShellState, Space, Swatch, Tile, TileMenuRow } from "./host";

export type MenuItem = { title: string; /** Its shortcut. */ keys?: string; run?: Command; off?: boolean; on?: boolean; note?: true; /** Under the row before it. */ indent?: boolean; /** Folders deep. */ depth?: number; /** The interface's own. */ pick?: () => void; /** A page, its icon before the title. */ page?: string; /** One of Cra's. */ glyph?: IconName; /** A 12 px dot of that colour, hollow without one [TileColor.swatch]. */ dot?: string; /** A container's: 9 px, with no edge. */ disc?: true; /** Opens the picker of one's own colour: what is picked goes to `act`. */ colour?: { id: string; act: string; value?: string }; /** Opens the icon picker at what shows this one's icon: in the dock, a card or the sidebar. */ icon?: { id: string; at: "sidebar" | "dock" | "card" }; /** A space's own, before its name. */ space?: IconOf; /** All of a name cut short. */ tip?: string; /** In its place while Alt is held [NSMenuItem.isAlternate]. */ alt?: Exclude<MenuItem, "line">; /** A split's layout, before its name. */ layout?: SplitPicture; under?: MenuItem[]; /** A row of colours for the tab or group `id`: `drawn` is ringed, and a click on its `own` takes it off. */ colours?: { id: string; swatches: Swatch[]; drawn?: string; own?: boolean }; /** A live folder plugin, whose icon it has. */ mark?: string } | "line";

const act = (id: string, title: string, url?: string): Command => ({ do: "act", id, title, ...(url ? { url } : {}) });
/** SpaceMenuTitle: a space's name keeps 24 characters in a menu, whatever is around it. */
function named(name: string, whole = (n: string) => n): { title: string; tip?: string } {
  const all = [...name];
  return all.length > 24 ? { title: whole(`${all.slice(0, 24).join("")}…`), tip: whole(name) } : { title: whole(name) };
}
const spaceRow = (s: IconOf & { title: string }, run: Command, off = false): Exclude<MenuItem, "line"> => ({ ...named(s.title), space: { emoji: s.emoji, symbol: s.symbol, image: s.image, tinted: s.tinted }, off, run });
/** SidebarMenus.moveToItems: every space, ✓ on its own, then a new one with it. */
const moves = (id: string, spaces: Space[], here: string, off = false): MenuItem[] => off ? [] : [{ title: t("Move to"), under: [
  ...spaces.map((s) => ({ ...spaceRow(s, act(id, "moveToSpace", s.id)), ...(s.id === here ? { on: true, run: undefined, pick: () => {} } : {}) })), "line", { title: t("New Space…"), run: act(id, "newSpaceWith") }] }];
/** MenuItems.add(_:action:): a command's row has its shortcut at the right, by what it does here and the command it is. */
const keyed = (items: MenuItem[], keys: Record<string, string> | undefined, commands: Record<string, string>): MenuItem[] => items.map((item) => {
  const id = item !== "line" && item.run && "title" in item.run && !item.under ? commands[(item.run as { title?: string }).title?.replace(/^(header|list|dock|library)\./, "") ?? ""] : undefined;
  return id && keys?.[id] ? { ...(item as Exclude<MenuItem, "line">), keys: keys[id] } : item;
});
type Shown = Pick<ShellState, "spaces"> & Partial<ShellState>;
/** The list a row is in, and the group in it whose tab it is. */
function parentOf(id: string, space: Space): string | undefined {
  const look = (rows: Row[], list: string): string | undefined => { for (const r of rows) { if (r.id === id) return list; const in_ = look(r.children, r.id); if (in_) return in_; } return undefined; };
  return look(space.pinned, space.pinnedList) ?? look(space.today, space.todayList);
}
/** SidebarStore.hasTodayTabs above and below a row: there is something to archive there. */
function around(row: Row, space: Space): { above: boolean; below: boolean } {
  const ids = (rows: Row[]): string[] => rows.flatMap((r) => (r.folder ? ids(r.children) : [r.id])), all = ids(space.today), at = all.indexOf(row.id);
  return { above: at > 0, below: at >= 0 && at < all.length - 1 };
}
const colours = (row: Row, shell: Shown): MenuItem => ({ title: t("Color"), colours: { id: row.id, swatches: [...shell.groups!.swatches, ...shell.groups!.recents], drawn: row.tint?.id, own: row.tint?.own } });
/** Move to Folder ▸, or on cards New Group with Tab and Move to Group ▸. */
function places(row: Row, space: Space, shell: Shown): MenuItem[] {
  const own = parentOf(row.id, space), all = space.places ?? [];
  const rows = all.map((p): MenuItem => ({ title: p.title, on: p.id === own, ...(p.depth ? { depth: p.depth } : {}), ...(p.id === own ? { pick: () => {} } : { run: act(row.id, "moveToFolder", p.id) }) }));
  if (shell.cards) return [{ title: t("New Group with Tab"), off: shell.standalone, run: act(row.id, "newGroupWith") }, all.length ? { title: t("Move to Group"), under: rows } : { title: t("Move to Group"), off: true }];
  return [{ title: t("Move to Folder"), under: [...rows, ...(rows.length ? ["line" as const] : []), { title: t("New Folder"), run: act(row.id, "newFolderWith") }] }];
}

/** The sidebar address's (SidebarView.addressMenu). */
export function addressMenu(row: Row, keys?: Record<string, string>): MenuItem[] {
  const does = (title: string, action: string): MenuItem => ({ title, ...(keys?.[action] ? { keys: keys[action] } : {}), run: { do: "perform", title: action } });
  return [does(t("Copy URL"), "copyURL"), ...(/^https?:/.test(row.url ?? "") ? [does(t("Share…"), "share")] : []), does(t("Capture…"), "capturePage"), does(t("Capture Full Page"), "captureFullPage"), "line", does(t("Show as Toolbar"), "toggleToolbar")];
}
/** The bar's address (PaneToolbarView.addressMenu), told by the shell. */
export const barMenu = (pane: PaneState): MenuItem[] => paneMenu({ id: pane.id, options: pane.addressMenu ?? [] });
/** Share…'s, on Linux, which has no panel for it; `toast`: of the address just copied. */
export const shareMenu = (toast = false): MenuItem[] => [{ title: t("Copy Link"), run: { do: "share", title: toast ? "toast.copy" : "copy" } }, { title: t("Email Link…"), run: { do: "share", title: toast ? "toast.mail" : "mail" } }];
/** SidebarMenus.containerItems: none, the space's with their dots, ✓ on the tab's own, then a new one. */
function containers(row: Row, space: Space): MenuItem[] {
  const own = row.container?.id;
  if (!space.containers || (space.containers.off && !own)) return [];
  return [{ title: t("Move to Container"), under: [{ title: t("No Container"), on: !own, run: act(row.id, "moveToContainer") }, "line",
    ...space.containers.list.map((c): MenuItem => ({ title: c.name, dot: c.color, disc: true, on: c.id === own, run: act(row.id, "moveToContainer", c.id) })), ...(space.containers.list.length ? ["line" as const] : []),
    { title: t("New Container"), run: act(row.id, "newContainer") }] }];
}

/** A pane's Split View Options, told by the shell. */
export function paneMenu(pane: Pick<PaneState, "id" | "options">, to: "paneAct" | "translate" = "paneAct"): MenuItem[] {
  const item = (r: PaneMenuRow): MenuItem => (r.action || r.under ? { title: r.title, ...(r.layout ? { layout: r.layout } : {}), ...(r.keys ? { keys: r.keys } : {}), ...(r.on ? { on: true } : {}), ...(r.under ? { under: r.under.map(item) } : { run: { do: to, id: pane.id, title: r.action } }) } : { title: r.title, note: true });
  return pane.options.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map(item)]);
}

/** The "⋯" button's, told by the shell. */
const ofWindow = (action: string): action is "minimizeWindow" | "zoomWindow" | "fullScreenWindow" => ["minimizeWindow", "zoomWindow", "fullScreenWindow"].includes(action);
const ofMenu = ["about", "undo", "redo", "cut", "copy", "paste", "pasteAndMatchStyle", "delete", "selectAll"];
type Icons = Record<string, string | undefined>;
const iconsIn = (groups: AppMenuRow[][]): Icons => Object.fromEntries(groups.flat().flatMap((m) => [...(m.extension && m.icon ? [[m.extension, m.icon]] : []), ...(m.under ? Object.entries(iconsIn(m.under)) : [])]));
const appRows = (groups: AppMenuRow[][], icons: Icons = iconsIn(groups), symbols?: string[]): MenuItem[] => groups.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map((m) => appRow(m, icons, symbols))]);
/** A row of an extension's Icon ▸: a picture is chosen here, and a symbol shows beside its name. */
const iconRow = (id: string, m: { action: string; title: string; on?: boolean }): MenuItem => ({ title: m.title, ...(m.on ? { on: true } : {}),
  ...(m.action.startsWith("icon:symbol:") ? { space: { emoji: "", symbol: m.action.slice(12) } } : {}), ...(m.action === "icon:choose" ? { pick: () => void chooseIcon(id) } : { run: { do: "extensionAct", title: m.action, url: id } }) });
function appRow(m: AppMenuRow, icons: Icons, symbols?: string[]): MenuItem {
  const image = m.extension && icons[m.extension], face = image ? { space: { emoji: "", image } } : { glyph: "puzzle" as const };
  if (m.symbol !== undefined) return { title: m.title, ...(m.on ? { on: true } : {}), under: (symbols ?? []).map((s) => iconRow(m.extension!, { action: `icon:symbol:${s}`, title: s, on: s === m.symbol })) };
  if (m.under) return { title: m.title, ...(m.extension ? face : {}), under: appRows(m.under, icons, m.symbols ?? symbols) };
  if (m.extension && m.action?.startsWith("icon:")) return iconRow(m.extension, { ...m, action: m.action });
  if (m.extension) return { title: m.title, ...face, ...(m.on ? { on: true } : {}), run: { do: "extensionAct", title: m.action!, url: m.extension } };
  if (m.url) return { title: m.title, run: { do: "openTab", url: m.url } };
  if (!m.action) return { title: m.title, note: true };
  return { ...(/^space\d/.test(m.action) ? named(m.title) : { title: m.title }), ...(m.keys ? { keys: m.keys } : {}), ...(m.on ? { on: true } : {}), ...(m.off ? { off: true } : {}),
    run: m.action === "quit" ? { do: "quit" } : ofWindow(m.action) ? { do: m.action } : ofMenu.includes(m.action) ? { do: "menuAct", title: m.action } : { do: "perform", title: m.action } };
}
/** An extension's own menu or the site controls' "…", told by the shell. */
export const tileMenu = (groups: TileMenuRow[][], run: (action: string) => Command): MenuItem[] => groups.flatMap((group, i) => [...(i ? ["line" as const] : []),
  ...group.map((m): MenuItem => ({ title: m.title, ...(m.on ? { on: true } : {}), ...(m.under ? { under: tileMenu(m.under, run) } : { off: !m.action, run: run(m.action) }) }))]);
export const extensionMenu = (tile: Tile): MenuItem[] => {
  const shown = (groups: TileMenuRow[][]): MenuItem[] => groups.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.flatMap((m): MenuItem[] =>
    m.action.startsWith("icon:") ? [iconRow(tile.id, m)] : m.under?.some((g) => g.some((r) => r.action.startsWith("icon:"))) ? [{ title: m.title, ...(m.on ? { on: true } : {}), under: shown(m.under) }] : tileMenu([[m]], (title) => ({ do: "extensionAct", title, url: tile.id })))]);
  const [first, ...rest] = shown(tile.menu);
  // [ExtensionsMenu] Its icon beside its name.
  return first && first !== "line" && tile.icon ? [{ ...first, space: { emoji: "", image: tile.icon } }, ...rest] : shown(tile.menu);
};
/** Refresh's own menu, told by the shell. */
export const reloadMenu = (shell: ShellState): MenuItem[] => appRows(shell.reloadMenu ?? []);
/** The same after the sidebar's refresh on a Developer Mode site, which keeps to the way picked. */
export const refreshMenu = (shell: ShellState): MenuItem[] => reloadMenu(shell).map((m) => m !== "line" && m.run?.do === "perform" && (m.run.title === "reload" || m.run.title === "hardReload") ? { ...m, run: { do: "siteAct", title: `refresh:${m.run.title}` } } : m);
export const appMenu = (shell: ShellState): MenuItem[] => appRows(shell.appMenu ?? []);

/** A download's row (DownloadRowMenu), told by the shell. */
export const downloadMenu = (row: Download): MenuItem[] => row.menu.flatMap((group, i) => [...(i ? ["line" as const] : []),
  ...group.map((m): MenuItem => ({ title: m.title, run: { do: "downloadAct", title: m.action, url: row.id } }))]);

/** SidebarMenus.split. */
export function splitMenu(row: Row, pinned: boolean, space: Space, shell: Shown): MenuItem[] {
  const open = row.children.some((c) => c.id === space.selectedTab), near = around(row, space);
  return keyed([
    { title: t("Share Split View…"), run: act(row.id, "share") }, "line",
    { title: t("Separate All Tabs"), run: act(row.id, "separateAll") },
    { title: t("Add Tab…"), off: !open || row.split!.full, run: act(row.id, "addSplitView") },
    { title: row.split!.vertical ? t("Convert to Horizontal Split View") : t("Convert to Vertical Split View"), run: act(row.id, "flip") }, "line",
    { title: t("Tab Options"), note: true },
    ...row.children.map((c): MenuItem => ({ title: c.title, under: [
      { title: t("Separate from Split View"), run: act(c.id, "separate") }, "line",
      ...(/^https?:/.test(c.url ?? "") ? [share(c.id, shell)] : []), { title: c.muted ? t("Unmute") : t("Mute"), off: !c.muted && !c.audible, run: act(c.id, "mute") }, { title: t("Copy Link"), run: act(c.id, "copyLink") },
      { title: t("Copy link as Markdown"), run: act(c.id, "copyMarkdown") }, "line",
      { title: t("Archive Item"), run: act(c.id, "archive") },
    ] })), "line",
    ...(row.split!.named ? [{ title: t("Reset Name and Icon"), run: act(row.id, "resetName") }] : []),
    { title: t("Change Icon…"), icon: { id: row.id, at: "sidebar" } }, { title: t("Rename…"), run: act(row.id, "rename") }, "line",
    { title: t("Duplicate"), run: act(row.id, "duplicate") }, ...moves(row.id, shell.spaces, space.id, shell.standalone), "line",
    ...(pinned ? [{ title: t("Archive Item"), run: act(row.id, "archive") }, ...(open ? [{ title: t("Close"), run: act(row.id, "close") }] : [])] : archives({ title: t("Archive Item"), run: act(row.id, "archive") }, row.id, near)),
  ], shell.tipKeys, { addSplitView: "addSplitView", flip: "flipSplitOrientation" });
}
/** SidebarMenus.alternate: the row of its own archives the others while Alt is held, and Below's those above. */
const archives = (own: Exclude<MenuItem, "line">, id: string, near: { above: boolean; below: boolean }): MenuItem[] => [
  { ...own, alt: { title: t("Archive Other Tabs"), off: !near.above && !near.below, run: act(id, "archiveOthers") } },
  { title: t("Archive Tabs Below"), off: !near.below, run: act(id, "archiveBelow"), alt: { title: t("Archive Tabs Above"), off: !near.above, run: act(id, "archiveAbove") } },
];
/** [SharePicker.addMenu] Windows has a panel of its own for it. */
const share = (id: string, shell: Shown): MenuItem => shell.sharePanel ? { title: t("Share…"), run: act(id, "shareLink") }
  : { title: t("Share"), under: [{ title: t("Copy Link"), run: act(id, "copyLink") }, { title: t("Email Link…"), run: act(id, "mailLink") }] };

/** [TileColor.presets] */
const tileColours = (): [name: string, hex: string][] => [
  [t("White"), "#FFFFFF"], [t("Light Gray"), "#D9D9DE"], [t("Graphite"), "#48484A"], [t("Black"), "#000000"], [t("Red"), "#FF453A"], [t("Orange"), "#FF9F0A"],
  [t("Yellow"), "#FFD60A"], [t("Green"), "#30D158"], [t("Teal"), "#40C8E0"], [t("Blue"), "#0A84FF"], [t("Purple"), "#BF5AF2"], [t("Pink"), "#FF375F"],
];

/** SidebarMenus.tab and .favorite. */
export function tabMenu(row: Row, pinned: boolean, space: Space, shell: Shown): MenuItem[] {
  const favorite = space.favorites.some((f) => f.id === row.id), open = row.id === space.selectedTab, web = /^https?:/.test(row.url ?? "");
  const painted = tileColours(), own = row.tile && !painted.some(([, hex]) => hex === row.tile);
  const tile: MenuItem = { title: t("Tile Color"), under: [
    { title: t("Default"), dot: "", on: !row.tile, run: act(row.id, "tile:") }, ...painted.map(([title, hex]): MenuItem => ({ title, dot: hex, on: row.tile === hex, run: act(row.id, `tile:${hex}`) })),
    ...(own ? [{ title: t("Custom"), dot: row.tile, on: true, run: act(row.id, `tile:${row.tile}`) }] : []), { title: t("Other Color…"), colour: { id: row.id, act: "tile", value: row.tile } }, "line",
    { title: t("Use This Color for All Favorites"), run: act(row.id, "tileForAll") }] };
  return keyed([
    ...(favorite && row.calendar ? [{ title: t("Live Calendar"), under: !row.calendar.on ? [{ title: t("Enable Live Calendar"), run: act(row.id, "calendar:on") }] : [
      { title: row.calendar.status, off: true }, { title: t("Refresh"), run: act(row.id, "calendar:refresh") }, "line",
      { title: t("Show Hover Preview"), on: row.calendar.hover, run: act(row.id, "calendar:hover") }, { title: t("Show Time to Next Meeting"), on: row.calendar.countdown, run: act(row.id, "calendar:countdown") },
      { title: t("Show Next Meeting Link"), under: row.calendar.link.map((l) => ({ title: l.title, on: !!l.on, run: act(row.id, `calendar:${l.id}`) })) }] }, "line"] as MenuItem[] : []),
    ...(favorite && row.badges !== undefined ? [{ title: t("Show Unread Badge"), on: row.badges, run: act(row.id, "unreadBadge") }, "line"] as MenuItem[] : []),
    { title: t("Copy Link"), run: act(row.id, "copyLink") }, ...(web ? [share(row.id, shell)] : []), ...(row.easel ? [{ title: t("Share Easel…"), run: act(row.id, "shareEasel") }] : []), "line",
    { title: t("Change Icon…"), icon: { id: row.id, at: "sidebar" } }, ...(row.icon ? [{ title: t("Use Site Icon"), run: { do: "setIcon", id: row.id } as Command }] : []),
    ...(shell.groups?.tabs && !favorite ? [{ title: t("Tab Color"), under: [colours(row, shell), { title: t("Remove Color"), off: !row.tint, run: act(row.id, "noColour") }] }] : []),
    ...(favorite ? [tile] : []),
    { title: t("Rename…"), run: act(row.id, "rename") }, ...(row.renamed && !favorite ? [{ title: t("Use Page Title"), run: act(row.id, "usePageTitle") }] : []),
    ...(pinned && !row.liveIcon ? [{ title: t("Edit Pinned URL…"), run: act(row.id, "editPinned") }, { title: t("Replace Pinned URL with Current"), off: !row.away, run: act(row.id, "replacePin") }] : []),
    { title: row.muted ? t("Unmute") : t("Mute"), off: !row.muted && !row.audible, run: act(row.id, "mute") },
    ...(web && !favorite ? [{ title: t("Cast…"), run: act(row.id, "cast") }, ...(shell.watches ? [{ title: t("Notify Me When This Page Changes…"), run: act(row.id, "notifyMe") }] : [])] : []),
    ...(open && web ? [{ title: t("Customize Page…"), run: { do: "perform", title: "newBoost" } as Command }] : []), "line",
    ...(open ? [{ title: t("Add Split View"), run: act(row.id, "addSplitView") }]
      : space.selectedTab ? [{ title: t("Open in Split View"), run: act(row.id, "openInSplit") }] : []),
    { title: t("Duplicate"), run: act(row.id, "duplicate") },
    // The Mac has it in its menu bar.
    ...(favorite ? [] : [{ title: t("Add to Favorites"), run: { do: "favoriteTab", id: row.id } as Command }, ...(shell.cards ? places(row, space, shell) : []),
      ...moves(row.id, shell.spaces, space.id, shell.standalone), ...containers(row, space), ...(shell.cards ? [] : places(row, space, shell)),
      ...(shell.newHeader && space.today.some((r) => r.id === row.id) ? [{ title: shell.newHeader, run: act(row.id, "newHeader") }] : [])]), "line",
    { title: t("Unload Tab"), off: !row.awake, run: act(row.id, "unload") },
    ...(favorite ? [...(open || row.awake ? [{ title: t("Close Tab"), run: act(row.id, "close") }] : []), { title: t("Remove Favorite"), run: act(row.id, "removeFavorite") }]
      : pinned ? [{ title: t("Remove Pin"), run: act(row.id, "archive") }] : archives({ title: t("Archive Tab"), run: act(row.id, "archive") }, row.id, around(row, space))),
  ], shell.tipKeys, { copyLink: "copyURL", rename: "renameTab", cast: "cast", notifyMe: "notifyMe", addSplitView: "addSplitView", duplicate: "duplicateTab", unload: "unloadTab", mute: "muteTab", newGroupWith: "newGroupWithTab", ...(pinned || favorite ? {} : { archive: "closeTab" }), ...(favorite ? { close: "closeTab" } : {}) });
}

/** SidebarMenus.picked, told by the shell; the spaces of its Move to ▸ are the interface's. */
export function pickedMenu(row: Row, pinned: boolean, space: Space, shell: Shown): MenuItem[] {
  const run = (title: string, url?: string): Command => ({ do: "picks", id: row.id, title, ...(url ? { url } : {}) });
  return (shell.picks!.tucked?.[row.id] ?? (pinned ? shell.picks!.pinned : shell.picks!.today)).flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map((r): MenuItem => r.action === "moveTo"
    ? { title: r.title, under: [...shell.spaces.map((s) => ({ ...spaceRow(s, run("moveTo", s.id)), ...(s.id === space.id ? { on: true, run: undefined, pick: () => {} } : {}) })), "line", { title: t("New Space…"), run: run("moveTo") }] }
    : { title: r.title, off: !!r.off, run: run(r.action) })]);
}

/** Rows the shell tells, about the folder or space `id`. */
function told(id: string, groups: LiveMenuRow[][]): MenuItem[] {
  const item = (r: LiveMenuRow): MenuItem => ({ title: r.title, ...(r.on ? { on: true } : {}), ...(r.off ? { off: true } : {}), ...(r.note ? { note: true } : r.under ? { under: told(id, r.under) }
    : { run: { do: "liveFolder", id: r.id ?? id, title: r.action!, ...(r.name === undefined ? {} : { name: r.name }), ...(r.value === undefined ? {} : { url: r.value }) } }) });
  return groups.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map(item)]);
}
const liveFolders = (space: Space): MenuItem[] => space.liveFolders ? [{ title: t("Live Folders"), under: told(space.id, [space.liveFolders]) }] : [];
const iconColor = (row: Row): MenuItem => ({ title: t("Icon Color"), under: ([["Auto", t("Auto")], ["White", t("White"), "white"], ["Black", t("Black"), "black"]] as const).map(([name, title, style]) => ({ title, on: row.look?.style === style, run: act(row.id, `folder${name}`) })) });

/** SidebarMenus.liveFolder. */
export function liveFolderMenu(row: Row, space: Space, shell: Shown): MenuItem[] {
  const live = row.live!, does = (title: string): Command => ({ do: "liveFolder", id: row.id, title });
  return [
    ...(shell.cards && shell.groups ? [colours(row, shell), "line" as const] : []),
    { title: live.menuTitle, mark: live.icon, under: told(row.id, live.menu) }, "line",
    { title: t("Move to"), under: shell.spaces.map((s) => ({ ...spaceRow(s, act(row.id, "moveToSpace", s.id === space.id ? undefined : s.id)), ...(s.id === space.id ? { on: true } : {}) })) }, "line",
    iconColor(row), { title: t("Rename…"), run: act(row.id, "rename") },
    { title: t("Copy All Links as Markdown"), off: !row.children.length, run: does("copyLinks") }, "line",
    { title: t("Delete Live Folder"), run: does("delete") },
  ];
}

/** A row's menu, wherever its row is. */
export const rowMenu = (row: Row, pinned: boolean, space: Space, shell: Shown): MenuItem[] => (row.folder ? folderMenu : row.split ? splitMenu : tabMenu)(row, pinned, space, shell);
/** The colour a picker opens on: `drawn` is its hex, or a swatch's name whose colour is told for light and for dark. */
export function hexOf(drawn: string | undefined, swatches: Swatch[], dark: boolean): string {
  if (drawn?.startsWith("#")) return drawn.toUpperCase();
  const css = swatches.find((s) => s.id === (drawn ?? "neutral"))?.css ?? "", told = [...css.matchAll(/display-p3 ([\d.]+) ([\d.]+) ([\d.]+)/g)];
  const of = told[dark ? 1 : 0] ?? told[0];
  return of ? `#${of.slice(1, 4).map((v) => Math.round(Number(v) * 255).toString(16).padStart(2, "0")).join("").toUpperCase()}` : "#8E8E93";
}

/** SidebarMenus.folder and .group. */
export function folderMenu(row: Row, pinned: boolean, space: Space, shell: Shown): MenuItem[] {
  if (row.live) return liveFolderMenu(row, space, shell);
  const does = (title: string, name: string): MenuItem => ({ title, off: row.off?.includes(name) ?? false, run: act(row.id, name) });
  // SidebarMenus.openPinnedFolderItem.
  const all: MenuItem[] = pinned ? [does(t("Open All in New Tabs"), "openAll"), "line"] : [];
  if (!shell.cards) return row.kind === "tabs" ? [does(t("Remove header"), "removeHeader")] : [
    ...all,
    { title: t("Change Icon…"), icon: { id: row.id, at: "sidebar" } }, does(t("Rename…"), "rename"), does(t("New Folder Inside"), "newFolderInside"), iconColor(row), "line",
    does(t("Share Folder…"), "share"), does(t("Duplicate"), "duplicate"), ...moves(row.id, shell.spaces, space.id, shell.standalone), "line",
    does(t("Delete Folder (archives tabs)"), "removeGroup"),
  ];
  // TabGroupEdits.menu.
  const tidy = row.kind === "tabs";
  return keyed([
    ...all, ...(shell.groups ? [colours(row, shell), "line" as const] : []), ...(tidy ? [] : [does(t("Rename…"), "rename"), { title: t("Change Icon…"), icon: { id: row.id, at: "sidebar" as const } }, "line" as const]),
    does(pinned ? t("Unpin") : t("Pin"), "pinGroup"), "line", does(t("New Tab in Group"), "newTabInGroup"), ...(tidy ? [] : [does(t("New Group"), "newGroupInside")]), "line",
    does(t("Separate Tabs"), "separateTabs"), does(t("Duplicate"), "duplicate"), "line",
    does(t("Copy All Links"), "copyAllLinks"), does(t("Share Group…"), "share"), ...(tidy ? [] : moves(row.id, shell.spaces, space.id, shell.standalone)), "line",
    does(pinned ? t("Delete") : t("Close"), "removeGroup"),
  ], shell.tipKeys, { newTabInGroup: "newTabInGroup" });
}

/** SpaceMenu.add, the rows told by the shell (SpaceMenuLayout). `at`: "list" is the empty part under the tabs. In a Blank Window it is "Move to…"'s. */
export function spaceMenu(space: Space, shell: Pick<ShellState, "spaces" | "profiles" | "cards" | "standalone" | "moveTo" | "tipKeys">, at: "header" | "list" | "dock" | "library" = "header"): MenuItem[] {
  if (shell.moveTo) return shell.moveTo.map((s) => spaceRow(s, act(space.id, "moveTo", s.id)));
  const menu = space.menu, press = (item: string, url?: string) => act(space.id, `${at}.${item}`, url);
  if (!menu) return [];
  const rows: Record<string, () => MenuItem | MenuItem[]> = {
    changeIcon: () => ({ title: t("Change Space Icon…"), icon: { id: space.id, at: at === "dock" ? at : at === "library" ? "card" : "sidebar" } }),
    rename: () => ({ title: t("Rename Space…"), run: press("rename") }),
    editTheme: () => ({ title: t("Edit Theme Color…"), run: press("editTheme") }),
    setProfile: () => ({ title: t("Set Profile"), under: [...(shell.profiles ?? []).map((p): MenuItem => ({ title: p.name, on: p.id === space.profile, run: { do: "setProfile", id: space.id, ...(p.id ? { title: p.id } : {}) } })), "line",
      { title: t("New Profile…"), run: { do: "profileDialog", on: true, id: space.id } }] }),
    defaultContainer: () => ({ title: t("Default Container"), under: [{ title: t("No Container"), on: !space.containers?.usual, run: press("defaultContainer") }, "line",
      ...(space.containers?.list ?? []).map((c): MenuItem => ({ title: c.name, dot: c.color, disc: true, on: c.id === space.containers?.usual, run: press("defaultContainer", c.id) }))] }),
    searchEngine: () => ({ title: t("Search Engine"), under: [{ title: menu.usual, on: !menu.engine, run: { do: "spaceEngine", id: space.id } }, "line",
      ...menu.engines.map((e): MenuItem => ({ title: e.name, on: e.keyword === menu.engine, run: { do: "spaceEngine", id: space.id, title: e.keyword } }))] }),
    newFolder: () => ({ title: shell.cards ? t("New Group") : t("New Folder"), off: !!shell.cards && shell.standalone, run: press("newFolder") }),
    liveFolders: () => liveFolders(space),
    export: () => ({ ...named(space.title, (name) => shell.cards ? t("Export “%@” into Group", name) : t("Export “%@” into Folder", name)), under: shell.spaces.map((s) => spaceRow(s, press("export", s.id), s.id === space.id)) }),
    manageSpaces: () => ({ title: t("Manage Spaces…"), run: press("manageSpaces") }),
    hideSpaceHeader: () => ({ title: t("Hide Space Header"), run: press("hideSpaceHeader") }),
    showSpaceHeader: () => ({ title: t("Show Space Header"), run: press("showSpaceHeader") }),
    unlock: () => ({ title: t("Unlock Space…"), run: press("unlock") }),
    lockNow: () => ({ title: t("Lock Space Now"), run: press("lockNow") }),
    removeLock: () => ({ title: space.locked ? t("Remove Space Lock…") : t("Remove Space Lock"), run: press("removeLock") }),
    delete: () => ({ title: t("Delete Space"), off: shell.spaces.length < 2, run: press("delete") }),
  };
  return keyed((at === "dock" || at === "library" ? menu[at] : menu.header).flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.flatMap((r) => rows[r]?.() ?? [])]), shell.tipKeys, { newFolder: "newFolder", manageSpaces: "manageSpaces" });
}

/** The space's open tab, in whatever holds it. */
function openRow(space: Space, rows: Row[] = [...space.favorites, ...space.pinned, ...space.today]): Row | undefined {
  for (const r of rows) { const found = r.id === space.selectedTab ? r : openRow(space, r.children); if (found) return found; }
  return undefined;
}

/** A row of the + menu [SidebarView.toggleCreationMenu]; `id` is its command. */
export interface Making { id: string; title: string; mark: CreateMarkName; off?: boolean }
export const createMenu = (space: Space, shell: Pick<ShellState, "standalone" | "cards" | "splitFull">): Making[] => [
  { id: "newSpace", title: t("New Space"), mark: "space", off: shell.standalone },
  { id: "newFolder", title: shell.cards ? t("New Group") : t("New Folder"), mark: shell.cards ? "group" : "folder", off: space.locked || !!shell.cards && shell.standalone },
  { id: "newEasel", title: t("New Easel"), mark: "easel", off: space.locked },
  { id: "newBoost", title: t("New Boost"), mark: "boost", off: !/^https?:/.test(openRow(space)?.url ?? "") },
  { id: "addSplitView", title: t("New Split"), mark: "split", off: !space.selectedTab || shell.splitFull },
  { id: "newTab", title: t("New Tab"), mark: "tab" },
];

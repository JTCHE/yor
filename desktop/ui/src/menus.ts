// The sidebar's menus, in the Mac's order and words (SidebarMenus.swift). What isn't here yet has no row.
import type { IconName } from "./Icon.svelte";
import type { Command, Download, IconOf, LiveMenuRow, PaneMenuRow, PaneState, Row, ShellState, Space } from "./host";

export type MenuItem = { title: string; /** Its shortcut. */ keys?: string; run?: Command; off?: boolean; on?: boolean; note?: true; /** Under the row before it. */ indent?: boolean; /** The interface's own. */ pick?: () => void; /** A page, its icon before the title. */ page?: string; /** One of Cra's. */ glyph?: IconName; /** Opens the icon picker at what shows this one's icon: in the dock, a card or the sidebar. */ icon?: { id: string; at: "sidebar" | "dock" | "card" }; /** A space's own, before its name. */ space?: IconOf; /** All of a name cut short. */ tip?: string; under?: MenuItem[]; /** A live folder plugin, whose icon it has. */ mark?: string } | "line";

const act = (id: string, title: string, url?: string): Command => ({ do: "act", id, title, ...(url ? { url } : {}) });
/** SpaceMenuTitle: a space's name keeps 24 characters in a menu, whatever is around it. */
function named(name: string, before = "", after = ""): { title: string; tip?: string } {
  const all = [...name], title = before + (all.length > 24 ? `${all.slice(0, 24).join("")}…` : name) + after;
  return all.length > 24 ? { title, tip: before + name + after } : { title };
}
const spaceRow = (s: IconOf & { title: string }, run: Command, off = false): Exclude<MenuItem, "line"> => ({ ...named(s.title), space: { emoji: s.emoji, symbol: s.symbol, image: s.image, tinted: s.tinted }, off, run });
const moves = (id: string, spaces: Space[], here: string): MenuItem[] => spaces.length < 2 ? [] : [{
  title: "Move to", under: spaces.map((s) => spaceRow(s, act(id, "moveToSpace", s.id), s.id === here)) }];

/** A pane's Split View Options, told by the shell. */
export function paneMenu(pane: PaneState): MenuItem[] {
  const item = (r: PaneMenuRow): MenuItem => ({ title: r.title, ...(r.on ? { on: true } : {}), ...(r.under ? { under: r.under.map(item) } : { run: { do: "paneAct", id: pane.id, title: r.action } }) });
  return pane.options.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map(item)]);
}

/** The "⋯" button's, told by the shell. */
export const appMenu = (shell: ShellState): MenuItem[] => (shell.appMenu ?? []).flatMap((group, i) => [...(i ? ["line" as const] : []),
  ...group.map((m): MenuItem => ({ title: m.title, ...(m.keys ? { keys: m.keys } : {}), run: m.action === "quit" ? { do: "quit" } : { do: "perform", title: m.action } }))]);

/** A download's row (DownloadRowMenu), told by the shell. */
export const downloadMenu = (row: Download): MenuItem[] => row.menu.flatMap((group, i) => [...(i ? ["line" as const] : []),
  ...group.map((m): MenuItem => ({ title: m.title, run: { do: "downloadAct", title: m.action, url: row.id } }))]);

/** SidebarMenus.split. */
export function splitMenu(row: Row, pinned: boolean, space: Space, spaces: Space[]): MenuItem[] {
  const open = row.children.some((c) => c.id === space.selectedTab), at = space.today.findIndex((r) => r.id === row.id);
  return [
    { title: "Separate All Tabs", run: act(row.id, "separateAll") },
    ...(open && !row.split!.full ? [{ title: "Add Tab…", run: act(row.id, "addSplitView") }] : []),
    { title: `Convert to ${row.split!.vertical ? "Horizontal" : "Vertical"} Split View`, run: act(row.id, "flip") }, "line",
    { title: "Tab Options", note: true },
    ...row.children.map((c): MenuItem => ({ title: c.title, under: [
      { title: "Separate from Split View", run: act(c.id, "separate") }, "line",
      { title: c.muted ? "Unmute" : "Mute", run: act(c.id, "mute") }, { title: "Copy Link", run: act(c.id, "copyLink") },
      { title: "Copy link as Markdown", run: act(c.id, "copyMarkdown") }, "line",
      { title: "Archive Item", run: act(c.id, "archive") },
    ] })), "line",
    ...(row.split!.named ? [{ title: "Reset Name and Icon", run: act(row.id, "resetName") }] : []),
    { title: "Rename…", run: act(row.id, "rename") }, { title: "Change Icon…", icon: { id: row.id, at: "sidebar" } }, "line",
    { title: "Duplicate", run: act(row.id, "duplicate") }, ...moves(row.id, spaces, space.id), "line",
    { title: "Archive Item", run: act(row.id, "archive") },
    ...(pinned ? (open ? [{ title: "Close", run: act(row.id, "close") }] : []) : [
      { title: "Archive Other Tabs", off: space.today.length < 2, run: act(row.id, "archiveOthers") },
      { title: "Archive Tabs Below", off: at < 0 || at === space.today.length - 1, run: act(row.id, "archiveBelow") },
    ]),
  ];
}

export function tabMenu(row: Row, pinned: boolean, space: Space, spaces: Space[]): MenuItem[] {
  const favorite = space.favorites.some((f) => f.id === row.id);
  const at = space.today.findIndex((r) => r.id === row.id);
  return [
    { title: "Copy Link", run: act(row.id, "copyLink") }, "line",
    { title: "Change Icon…", icon: { id: row.id, at: "sidebar" } }, ...(row.icon ? [{ title: "Use Site Icon", run: { do: "setIcon", id: row.id } as Command }] : []),
    { title: "Rename…", run: act(row.id, "rename") }, ...(row.renamed ? [{ title: "Use Page Title", run: act(row.id, "usePageTitle") }] : []),
    ...(pinned && row.away ? [{ title: "Replace Pinned URL with Current", run: act(row.id, "replacePin") }, { title: "Go to Pinned URL", run: act(row.id, "reset") }] : []),
    { title: row.muted ? "Unmute" : "Mute", run: act(row.id, "mute") },
    ...(row.id === space.selectedTab && /^https?:/.test(row.url ?? "") ? [{ title: "Customize Page…", run: { do: "perform", title: "newBoost" } as Command }] : []), "line",
    ...(row.id === space.selectedTab ? [{ title: "Add Split View", run: act(row.id, "addSplitView") }]
      : space.selectedTab ? [{ title: "Open in Split View", run: act(row.id, "openInSplit") }] : []),
    { title: "Duplicate", run: act(row.id, "duplicate") },
    { title: favorite ? "Remove from Favorites" : "Add to Favorites", run: { do: "favoriteTab", id: row.id } },
    ...moves(row.id, spaces, space.id), "line",
    { title: "Unload Tab", run: act(row.id, "unload") },
    ...(pinned ? [{ title: "Remove Pin", run: act(row.id, "archive") }] : [
      { title: "Archive Tab", run: act(row.id, "archive") }, { title: "Archive Other Tabs", off: space.today.length < 2, run: act(row.id, "archiveOthers") },
      { title: "Archive Tabs Below", off: at < 0 || at === space.today.length - 1, run: act(row.id, "archiveBelow") },
    ]),
  ];
}

/** Rows the shell tells, about the folder or space `id`. */
function told(id: string, groups: LiveMenuRow[][]): MenuItem[] {
  const item = (r: LiveMenuRow): MenuItem => ({ title: r.title, ...(r.on ? { on: true } : {}), ...(r.off ? { off: true } : {}), ...(r.note ? { note: true } : r.under ? { under: told(id, r.under) }
    : { run: { do: "liveFolder", id: r.id ?? id, title: r.action!, ...(r.name === undefined ? {} : { name: r.name }), ...(r.value === undefined ? {} : { url: r.value }) } }) });
  return groups.flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.map(item)]);
}
const liveFolders = (space: Space): MenuItem[] => space.liveFolders ? [{ title: "Live Folders", under: told(space.id, [space.liveFolders]) }] : [];
const iconColor = (row: Row): MenuItem => ({ title: "Icon Color", under: ([["Auto"], ["White", "white"], ["Black", "black"]] as const).map(([title, style]) => ({ title, on: row.look?.style === style, run: act(row.id, `folder${title}`) })) });

/** SidebarMenus.liveFolder. */
export function liveFolderMenu(row: Row, space: Space, spaces: Space[]): MenuItem[] {
  const live = row.live!, does = (title: string): Command => ({ do: "liveFolder", id: row.id, title });
  return [
    { title: live.menuTitle, mark: live.icon, under: told(row.id, live.menu) }, "line",
    { title: "Move to", under: spaces.map((s) => ({ ...spaceRow(s, act(row.id, "moveToSpace", s.id === space.id ? undefined : s.id)), ...(s.id === space.id ? { on: true } : {}) })) }, "line",
    iconColor(row), { title: "Rename…", run: act(row.id, "rename") },
    { title: "Copy All Links as Markdown", off: !row.children.length, run: does("copyLinks") }, "line",
    { title: "Delete Live Folder", run: does("delete") },
  ];
}

export function folderMenu(row: Row, space: Space, spaces: Space[]): MenuItem[] {
  if (row.live) return liveFolderMenu(row, space, spaces);
  return [
    { title: "Change Icon…", icon: { id: row.id, at: "sidebar" } },
    { title: "Rename…", run: act(row.id, "rename") }, { title: "New Folder Inside", run: act(row.id, "newFolderInside") },
    iconColor(row), "line",
    { title: "Duplicate", run: act(row.id, "duplicate") }, ...moves(row.id, spaces, space.id), "line",
    { title: "Delete Folder", run: act(row.id, "deleteFolder") },
  ];
}

/** SpaceMenu.add, the rows told by the shell (SpaceMenuLayout). `at`: "list" is the empty part under the tabs. In a Blank Window it is "Move to…"'s. */
export function spaceMenu(space: Space, shell: Pick<ShellState, "spaces" | "profiles" | "cards" | "standalone" | "moveTo">, at: "header" | "list" | "dock" | "library" = "header"): MenuItem[] {
  if (shell.moveTo) return shell.moveTo.map((s) => spaceRow(s, act(space.id, "moveTo", s.id)));
  const menu = space.menu, press = (item: string, url?: string) => act(space.id, `${at}.${item}`, url);
  if (!menu) return [];
  const rows: Record<string, () => MenuItem | MenuItem[]> = {
    changeIcon: () => ({ title: "Change Space Icon…", icon: { id: space.id, at: at === "dock" ? at : at === "library" ? "card" : "sidebar" } }),
    rename: () => ({ title: "Rename Space…", run: press("rename") }),
    editTheme: () => ({ title: "Edit Theme Color…", run: press("editTheme") }),
    setProfile: () => ({ title: "Set Profile", under: [...(shell.profiles ?? []).map((p): MenuItem => ({ title: p.name, on: p.id === space.profile, run: { do: "setProfile", id: space.id, ...(p.id ? { title: p.id } : {}) } })), "line",
      { title: "New Profile…", run: { do: "profileDialog", on: true, id: space.id } }] }),
    searchEngine: () => ({ title: "Search Engine", under: [{ title: menu.usual, on: !menu.engine, run: { do: "spaceEngine", id: space.id } }, "line",
      ...menu.engines.map((e): MenuItem => ({ title: e.name, on: e.keyword === menu.engine, run: { do: "spaceEngine", id: space.id, title: e.keyword } }))] }),
    newFolder: () => ({ title: shell.cards ? "New Group" : "New Folder", off: !!shell.cards && shell.standalone, run: press("newFolder") }),
    liveFolders: () => liveFolders(space),
    export: () => ({ ...named(space.title, "Export “", `” into ${shell.cards ? "Group" : "Folder"}`), under: shell.spaces.map((s) => spaceRow(s, press("export", s.id), s.id === space.id)) }),
    manageSpaces: () => ({ title: "Manage Spaces…", run: press("manageSpaces") }),
    hideSpaceHeader: () => ({ title: "Hide Space Header", run: press("hideSpaceHeader") }),
    showSpaceHeader: () => ({ title: "Show Space Header", run: press("showSpaceHeader") }),
    delete: () => ({ title: "Delete Space", off: shell.spaces.length < 2, run: press("delete") }),
  };
  return (at === "dock" || at === "library" ? menu[at] : menu.header).flatMap((group, i) => [...(i ? ["line" as const] : []), ...group.flatMap((r) => rows[r]?.() ?? [])]);
}

/** The space's open tab, in whatever holds it. */
function openRow(space: Space, rows: Row[] = [...space.favorites, ...space.pinned, ...space.today]): Row | undefined {
  for (const r of rows) { const found = r.id === space.selectedTab ? r : openRow(space, r.children); if (found) return found; }
  return undefined;
}

export const createMenu = (space: Space, alone = false): MenuItem[] => [
  ...(alone ? [] : [{ title: "New Space…", run: { do: "perform", title: "newSpace" } } as MenuItem]), { title: "New Folder", run: act(space.id, "newFolder") },
  { title: "New Boost", off: !/^https?:/.test(openRow(space)?.url ?? ""), run: { do: "perform", title: "newBoost" } },
  { title: "New Tab…", run: { do: "perform", title: "newTab" } },
];

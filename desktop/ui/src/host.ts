// The shell behind the interface: desktop/shell/Shell.swift through the engine. `ShellState` and `Command` are its
// ShellState and ShellCommand.
import type { SplitPicture } from "./splitPicture";
/** A tab container, its colour "#RRGGBB"; and those a space lists, `usual` its default one, `off` while Settings has them off. */
export interface Container { id: string; name: string; color: string }
export interface Containers { list: Container[]; usual?: string; off?: boolean }
/** Settings ▸ Containers: each profile's. */
export interface ContainersPage { intro: string; cards: { profile?: string; title?: string; rows: Container[]; add: string }[]; colours: { id: string; title: string; color: string }[] }
export interface Row {
  /** The Chromium folder its page loads in; none: Default's. */
  profile?: string;
  /** The container its page is in. */
  container?: Container;
  id: string; title: string; url?: string; folder: boolean; children: Row[];
  expanded?: boolean; unread?: boolean; /** A call shares it, or can switch to it [TabSharing]. */ shared?: boolean; instead?: boolean; /** A favorite's dot, in light and in dark; and whether its site's is on. */ badge?: [string, string]; badges?: boolean; /** Its site has a card on hover. */ previews?: boolean; /** To a Calendar favorite's next meeting; and its Live Calendar menu. */ countdown?: string; calendar?: { on: boolean; status: string; hover: boolean; countdown: boolean; link: { id: string; title: string; on?: boolean }[] }; audible?: boolean; muted?: boolean; /** Its page uses the camera or microphone. */ recording?: boolean; /** A call shares it, or can instead of the one it shares. */ sharing?: "shared" | "instead"; away?: boolean; /** Where a pinned tab away from its page goes back to. */ home?: string; /** A plain click opens a copy of its saved page [PinnedTabOpening]. */ opensInToday?: boolean; renamed?: boolean;
  /** A live folder. `icon`: its plugin's, in pluginIcons; `status`: the line in it while it is open with no tabs. */
  live?: { icon?: string; busy?: boolean; warning?: { symbol: string; help: string }; help: string; status?: { text: string; url?: string }; menuTitle: string; menu: LiveMenuRow[][] };
  /** A live folder's tab: its plugin, whose icon it shows; and the line under a title. */
  liveIcon?: string; subtitle?: string;
  /** The page of the Peek it opened. */
  peek?: string;
  /** An easel, which the interface draws: it has no address. */
  easel?: boolean;
  /** Its own icon, a PNG in base64; `inked`: black, light in a dark space. */
  icon?: string; inked?: boolean;
  /** A New Tab: the Cra mark is its icon. */
  mark?: boolean;
  /** A split, its panes the children; `named`: it shows its own name or icon in their place. */
  split?: { vertical: boolean; named: boolean; name?: string; emoji?: string; symbol?: string; full: boolean; /** The pane that had the focus last. */ last?: string };
  /** Its colour as drawn, or its group's; `own` when it is on it. */
  tint?: { id: string; own?: boolean; box: string; title?: string };
  /** What its menu can't do; a Tidy Tabs group or one of links; a page is loaded for it; a closed folder's tabs. */
  off?: string[]; kind?: "tabs" | "links"; awake?: boolean; count?: number; /** Not loaded, and those are faded. */ faded?: boolean; /** A favorite's Tile Color. */ tile?: string;
  /** A folder's glyph: "folder:star" (Arc's own), an SF Symbol's name or "emoji:🌱". */
  look?: { icon?: string; alone?: boolean; style?: "white" | "black"; logo?: { id?: string; url?: string; icon?: string; inked?: boolean; profile?: string; empty?: boolean }; picks?: "logo" | "folder" | "picked"; /** More folder icons: its icon picker has emoji, and whether what it picks takes the folder's place. */ replaces?: boolean };
  /** What a closed folder keeps in sight, and where each one is. */
  peeked?: { row: Row; list: string; index: number }[];
}
/** A row of a live folder's menu, or of a space's Live Folders (CraCore's DesktopLiveFolder.Item). `note`: text alone. */
export interface LiveMenuRow { title: string; action?: string; name?: string; value?: string; id?: string; on?: boolean; off?: boolean; note?: boolean; under?: LiveMenuRow[][] }
export interface Palette {
  dark: boolean; ground: string; /** In a window that isn't in front, for a theme with no `glass`. */ resting?: string; grain?: { texture: string; opacity: number; blend: "multiply" | "screen" | "hard-light" }; /** Where the desktop shows through [DesktopGlass]. */ glass?: { blurred: string; sharp?: string; resting: string }; ink: string; secondaryInk: string; hover: string; selected: string; separator: string; pill: string;
  pillHover: string; address: string; placeholder: string; sectionTitle: string; /** [ArcMenuTones] the + menu's, light or dark as the window. */ menu?: { fill: string; hover: string; separator: string; shortcut: string; disabled: string; ink: string }; /** [BannerTones] the cards above its foot. */ banner?: { title: string; secondary: string; tertiary: string; accent: string; icon: string; hoverIcon: string; heart: string; tile: string }; /** [ToastTones] */ toast?: { fill: string; top: string; bottom: string; ink: string }; clear: string; rowGlyph: string; rowClose: string; badge: string; emptyCard: string; cardInk: string; cardStar: string; cardEdge: string; tipFill: string; tipEdge: string; tipTitle: string; tipCap: string; tipGlyph: string; tipCapEdge: string; addFill: string; addInk: string; railLines: string; railInside: string; folderTint: string; folderFill: string; folderBack: string; floatingDark: boolean;
}
/** SpaceIcon: `symbol` is an SF Symbol's name, `image` a PNG in base64, `tinted` when it was seen to be of one colour (picture.ts reads it itself). */
export interface IconOf { emoji: string; symbol?: string; image?: string; tinted?: boolean }
export interface Space extends IconOf {
  id: string; title: string; palette: Palette; selectedTab?: string;
  /** Its profile's id; none: Default. */
  profile?: string;
  /** The favorites are the space's a dragged-out tab came from; `lit`: the one the open tab came from. */ lent?: { lit?: string };
  favoritesList: string; pinnedList: string; todayList: string; favorites: Row[]; /** "Drag to add Favorites" stands where they go. */ favoritesCard?: boolean; pinned: Row[]; today: Row[];
  /** Tidy on the line above Today: it can sort the tabs, or is at it. */
  tidy?: "offered" | "running";
  liveFolders?: LiveMenuRow[];
  menu?: SpaceMenuState; containers?: Containers; headerHidden?: boolean; /** Its pinned tabs are folded under its name. */ folded?: boolean;
  /** None of its tabs are in here: LockedSpace stands for them. */
  locked?: boolean;
  /** Where Move to Folder ▸ goes. */
  places?: { id: string; title: string; depth: number }[];
}
/** The Create a Space page's draft (Shell+NewSpace.swift): `chosen` once a theme was picked, `making` once Create Space was pressed. */
export interface NewSpace extends IconOf { id: string; name: string; chosen?: boolean; ready: boolean; button: string; profile?: string; profileName: string; usual: string; engine?: string; engines: { keyword: string; name: string }[]; making?: boolean }
/** Settings ▸ Design where it isn't Arc's (CraCore's DesktopAppearance): `css` goes over look.css, in points. */
export interface Look {
  css?: Record<string, number>; margin: number; corner: number; /** The page fills the window. */ fills?: boolean; narrow?: boolean;
  glow?: Record<"light" | "dark", GlowLook>; /** The open favorite's rim has its logo's colours. */ logoOutline?: boolean; right?: boolean;
}
export interface GlowLook { top: string; bottom: string; glow: string; blur: number; drop: number }
export interface Swatch { id: string; css: string }
/** Rows picked with Ctrl and Shift, and their menu from a row of Today or of Pinned. */
export interface PicksState { ids: string[]; today: PickedRow[][]; pinned: PickedRow[][]; /** By id, that of a pick in sight under its closed folder. */ tucked?: Record<string, PickedRow[][]> }
export interface PickedRow { action: string; title: string; off?: boolean }
/** The rows of the space's menu wherever it opens (Shell+SpaceMenu.swift), and its Search Engine: `engine`, or `usual`. */
/** DesktopMemberCard.swift. */
export interface MemberCardState { name: string; nickname: string; since: string; theme: number; stamps: { over?: string; number: string; under?: string }[]; chosen: string; account: string }
/** Shell+AppIcon.swift. */
export interface AppIconChoice { id: string; name: string; label: string }
export interface AppIconState { current: string; name: string; marks: AppIconChoice[]; sizes: number[]; /** A PNG in base64. */ own?: string }
export interface SpaceMenuState { header: string[][]; dock: string[][]; library: string[][]; usual: string; engine?: string; engines: { keyword: string; name: string }[] }
export interface MoveTarget extends IconOf { id: string; title: string }
export interface Profile { id?: string; name: string }
/** Create a new Profile, or with `change` the space's. `note`: the line under the name, its middle bold. */
export interface ProfileDialogState { change: boolean; space?: string; note: string[] }
export interface BarRow {
  id: string; kind: "command" | "search" | "page" | "tab" | "space"; title: string; detail: string; url?: string; symbol?: string;
  trailing?: string; pill?: string; /** What a language says after the pill. */ tail?: string; /** The space it is in or goes to. */ space?: IconOf; /** An extension's, a PNG in base64. */ icon?: string; arrow: boolean; deletable: boolean;
}
export interface Bar {
  placeholder: string; query: string; push: { version: number; text: string; selected: boolean; /** Where the caret goes, when not at its end. */ caret?: number };
  preview?: string; previewVersion: number; completion?: string; selected: number; rows: BarRow[]; places: number;
  /** It hangs from an address: the sidebar's (SidebarAddressPanel) or the toolbar's (ToolbarAddressPanel). */
  over?: "sidebar" | "toolbar"; /** The pane of a split whose address it is, whose middle it opens over. */ pane?: string; scope?: string; /** [DesktopScopeLook] */ scopeLook?: { pill: string; highlight?: string; fill?: string }; hint?: string; /** The keys that take it, as their caps say. */ hintTab?: string; hintSpace?: string; /** The glyph before the text; none: the row's (CommandBarGlyph). */ lead?: string; /** Or this page's icon. */ leadURL?: string; selection: string; fieldSelection: string;
  /** The (i) at the field's end, or what it opened, whose buttons are `fill` in `outline`. */ notice?: { badge?: string; fill?: string; outline?: string };
  /** The card's colours, opened in Light [DesktopLittle.CardTones]. */ card?: { bar: string; border: string; close: string; secondary: string; glyph: string; selected: string };
}
export interface SettingRow { id: string; title: string; detail: string; value: string; options?: { value: string; title: string; rule?: boolean; detail?: string; label?: string }[]; button?: string; /** A key before its control; `on`: filled. */ key?: { value: string; title: string; on: boolean };
  /** Its options are pictures; or it is a field, with what it shows empty. */
  pictures?: boolean; placeholder?: string;
  /** A slider's ends, its step and what follows its number; several under each other. */
  range?: number[]; step?: number; unit?: string; lines?: SettingRow[];
  /** Its options are ticked, several at once: `value` has them with commas between, or the first one alone. */
  ticks?: boolean;
  buttons?: { value: string; title: string }[]; busy?: boolean;
  /** A row that only tells something, and in red. */
  note?: string; failed?: boolean;
  /** A white glyph on a colour before its name. */ tile?: { symbol: string; colour: "blue" | "purple" } }
/** "adaway", "anudeep" or a list's address. */
export interface BlockListRow { id: string; name: string; detail: string; on: boolean; count?: string; fetching: boolean; failure?: string; removable: boolean }
export interface BlockListsState {
  builtIn: BlockListRow[]; groups: { title: string; selected: number; open: boolean; rows: BlockListRow[] }[]; custom: BlockListRow[]; canUpdate: boolean;
  problem?: string;
  /** Goes up with each list added. */
  taken: number;
  failure?: string; personalOn: boolean; personal: string; /** New each time Edit Ad Block Filters… asks for them. */ edits?: number; personalCount?: string;
}
/** A pinned tab or favorite that can have keys of its own; `gone`: it is no longer pinned. */
export interface PinShortcut { id: string; name: string; detail: string; keys: string[]; gone: boolean }
export interface ShortcutRow { id: string; name: string; /** What it does. */ detail: string; keys: string[]; custom: boolean; priority: string; /** Whose its keys are too, in words. */ conflict?: string }
export type LibraryPage = "media" | "downloads" | "easels" | "spaces" | "boosts" | "archive";
export type LibraryAct = "open" | "show" | "leave" | "search" | "more" | "filter" | "chip" | "restore" | "preview" | "view" | "remove" | "copyLink" | "openFolder" | "moveSpace"
  | "easelOpen" | "easelShare" | "easelDelete" | "mediaOn" | "mediaClosed" | "mediaFolder" | "mediaOpen" | "mediaCopy" | "mediaShow" | "mediaHide" | "mediaDrag";
export interface LibraryRow { id: string; title: string; detail: string; url?: string; download?: Download; tip?: string }
/** Library ▸ Media (Shell+Media.swift): its folders on every page, its files on its own. */
export interface MediaFile { path: string; name: string; video: boolean; age: string; stamp: number; cloud?: boolean }
export interface MediaMenuRow { action: LibraryAct; title: string }
export interface MediaState { enabled: boolean; /** Its introduction was closed. */ closed?: boolean; folders: { id: string; title: string; on: boolean }[]; files: MediaFile[]; pictureMenu: MediaMenuRow[][]; videoMenu: MediaMenuRow[][] }
/** A Boost in the Library and in the Site Control Center (CraCore's DesktopBoosts.Row). */
export interface BoostRow { id: string; name: string; host: string; on: boolean; builtIn: boolean; canShare: boolean }
/** CraCore's DesktopBoostEditor.State; the wheel's places are from its middle. */
export interface BoostEditorState {
  id: string; name: string; host: string; canUndo: boolean; canShare: boolean; invert: boolean; plain: boolean; contrast: number; brightness: number; saturation: number; font?: number;
  wheel: { big: number[]; small: number[]; sweep: number; tinted: boolean; tint: string; accent: string; tintRim: string; accentRim: string };
  zapped: string[]; zapping: boolean; picking: boolean; devTools: boolean; code: boolean; js: boolean; text: string;
  /** What Size and Case say of a change, in its colour, and what Code has in it. */ size?: { text: string; colour: string }; letters?: { text: string; colour: string }; written: string;
  /** The code's coloured parts: a kind (code.ts), its start and its end, in turn; and what can follow the caret. */ spans: number[]; choices?: { at: number; prefix: string; rows: string[] };
}
/** The picker's menu, at the click in the panes' area. */
export interface BoostPick { x: number; y: number; rows: { action: string; title: string; off: boolean }[] }
export interface BoostState { editor: BoostEditorState; shelf?: Record<"bar" | "separator" | "cream" | "creamHover" | "ink" | "text", string>; pick?: BoostPick }
/** What an easel has on it, as drawn (CraCore's DesktopEaselEditor.Drawn). */
export interface EaselItem {
  id: string; kind: "text" | "ellipse" | "rectangle" | "arrow" | "freehand" | "image" | "link" | "capture"; frame: Place; colour: string; text?: string; size?: number; style?: "standard" | "serif" | "wide" | "mono"; fixed?: boolean; /** A circle or rectangle without its fill. */ outlined?: boolean;
  /** x and y in turn: an arrow with its two flares, or a stroke. */
  points?: number[]; file?: string; icon?: string; alt?: string; url?: string; title?: string; video?: boolean; live?: boolean;
  buttons?: { name: "open" | "showLive" | "showScreenshot"; title: string; at: Place }[];
}
export interface EaselMenuRow { action: string; title: string; on?: boolean; off?: boolean; key?: string; under?: EaselMenuRow[] }
/** An easel on screen (Shell+Easels.swift), in the tab, the Peek or the Little Window `page`; its pictures are in `folder`, a live page's at `shots`. */
export interface EaselState {
  page: string; folder: string; shots?: Record<string, number>;
  board: {
    id: string; title: string; titleStyle?: EaselItem["style"]; titleSize: number; items: EaselItem[]; tool: string; picked: string[]; resizes: boolean; titlePicked: boolean; typing?: string;
    band?: Place; preview?: EaselItem; guides: { vertical: boolean; at: number; from: number; to: number }[]; space?: { y: number; line: boolean; moves: string[] };
    picker?: { box: Place; rows: { shade: string; colour: string; name: string; on?: boolean }[][]; /** Filled and Outline show too; none for some of each. */ fills?: boolean; outlined?: boolean };
    look: Record<"canvas" | "peek" | "ink" | "bar" | "glyph" | "picked" | "hover" | "line" | "pill" | "pillText" | "pillStep", string>;
    menu?: { n: number; x: number; y: number; groups: EaselMenuRow[][] }; zoom?: { n: number; to: "zoomIn" | "zoomOut" | "resetZoom" };
  };
}
/** What a hand does on an easel (DesktopEaselEditor.Event). */
export interface EaselEvent {
  act: string; x?: number; y?: number; clicks?: number; extend?: boolean; free?: boolean; keep?: boolean; edge?: number; scale?: number; view?: Place; item?: string; text?: string; longest?: number; height?: number;
  points?: number[]; n?: number; width?: number; at?: number[];
}
/** Library ▸ Easels: each one's pictures are in `folder`, under its id. */
export interface EaselTiles { folder: string; tiles: { id: string; title: string; items: EaselItem[]; box?: Place; picture?: string }[] }
/** The Library in the sidebar's place (Shell+Library.swift). */
export interface LibraryState {
  page: LibraryPage; pages: { id: LibraryPage; title: string }[]; fromHidden: boolean; prompt: string; query: string; hasFilter: boolean; filterActive: boolean;
  filter?: { title: string; questions: { title: string; chips: { id: string; label: string; on: boolean }[] }[] };
  days: { day: string; rows: LibraryRow[] }[]; more: boolean; empty?: { title: string; detail?: string }; canClear: boolean; media?: MediaState; boosts?: BoostRow[]; easels?: EaselTiles;
  /** The downloaded pictures a click previews. */
  pictures?: MediaFile[];
  /** A left press on the page beside leaves it. */
  besideLeaves?: boolean;
}
export interface EnginesState {
  list: { id: string; name: string; keyword: string; address: string }[];
  /** What Tab searches by itself; `changed`: at another address than Cra's. */
  sites: { name: string; host: string; address: string; changed?: boolean }[];
  /** The site `problem` is about. */
  problemHost?: string;
  problem?: string;
  /** For an address with no %s. */
  hint: string;
  /** Goes up with each one added or changed. */
  taken: number;
  /** The extension that sets the engine, and what was picked. */
  blocked?: { name: string; engine: string };
}
/** `folder`: how many are in it; `at`: its place in the preview's lists; `open`: only of a folder that opens; `depth`: how many it is in. */
export interface ImportItem { title: string; icon?: string; folder?: number; split?: boolean; at?: string; open?: boolean; depth?: number }
/** The first launch's steps around the import (Shell+Onboarding.swift). */
export interface OnboardingState {
  intro: boolean; neighbours: string[]; isDefault: boolean; setDefault: boolean; atLogin: boolean; /** None: no ad blocking. */ blocking?: "standard" | "strict";
  pins: { host: string; name: string; icon?: string; on: boolean }[]; swatches: [string, string][]; swatch?: number;
  layouts: { id: string; title: string; detail: string }[]; layout: string; palette: Palette;
}
/** The import window (Shell+Import.swift). */
export interface ImportState {
  step: "cover" | "defaultBrowser" | "privacy" | "source" | "unlock" | "file" | "spaces" | "extensions" | "progress" | "result" | "pins" | "personalize" | "outro"; browsers: { id: string; name: string; here: boolean }[]; browser?: string; name: string;
  spaces: { id: number; title: string; emoji: string; tabs: number; on: boolean }[]; extras: { id: string; title: string; detail: string; on: boolean }[]; profiles: { id: string; name: string; on: boolean }[];
  preview?: { title: string; emoji: string; on: boolean; palette: Palette; favorites: ImportItem[]; pinned: ImportItem[]; today: ImportItem[] }; colours?: string[]; accent?: string;
  tiles: { id: string; title: string; detail: string; state: "waiting" | "working" | "done" | "failed"; skipped: { title: string; url: string; reason: string }[]; text: string }[];
  onboarding?: OnboardingState; /** What it has from the Chrome Web Store, on their own step. */ extensions?: { id: string; name: string; version: string; icon?: string; on: boolean }[];
  ready: boolean; busy: boolean; finished: boolean; succeeded: boolean; problem?: string; takes: string; file?: string;
  /** What the browser keeps to itself, in a sentence. */
  kept?: string;
}
/** Settings ▸ Profiles: `chosen` is the one whose cards the sections are; none: Default. */
export interface ProfilesState { intro: string; list: { id?: string; name: string; count: string }[]; chosen?: string; canDelete: boolean; pages: { title: string; symbol: string; colour: string; url: string }[] }
/** Environment ▸ Sites…: `open` are the sites of open tabs that can be added. */
export interface KeepActiveState { title: string; subtitle: string; empty: string; footnote: string; sites: { id: string; host: string; subdomains: boolean }[]; open: string[] }
/** What plays in a tab that isn't on screen; `call`: its microphone and camera, in place of the rest (no `help`: nothing to press). */
export interface PlayerCard {
  id: string; title: string; url?: string; profile?: string; icon?: string; inked?: boolean;
  playing: boolean; previous: boolean; next: boolean; video: boolean; volume: number;
  call?: { action: string; symbol: string; help?: string }[];
  /** The player with artwork's: its words, its side buttons (no `help`: nothing to press), and where it is, read at `at` seconds since 1970 (no `duration`: live). */
  /** Its cover, for its colours ("Artwork gradient"), in a card that shows none. */ cover?: string;
  island?: { name: string; artist?: string; artwork?: string; leading: PlayerSide; trailing: PlayerSide; clock?: PlayerClock };
}
export interface PlayerSide { action: string; symbol: string; help?: string }
export interface PlayerClock { position: number; duration?: number; rate: number; playing: boolean; at: number }
/** The oldest first; `look` in CSS colours. */
export interface PlayerState { cards: PlayerCard[]; /** Player with artwork. */ island?: boolean; /** Open, a card takes its cover's colours. */ gradient?: boolean; look: { dark: boolean; fill: string; ink: string; title: string; hover: string; placeholder: string; filled: string; empty: string; knob: string } }
export interface FoundSetting { tab: string; title: string; trail: string; detail: string; page: string; row?: string }
/** The sites each profile lets open links; `name` when there are several. */
export interface AppsState { rows: { name: string; host: string }[] }
/** Settings ▸ Extensions (Shell+Extensions.swift, DesktopExtensionList). */
export interface ExtensionProfile { folder: string; title: string; on: boolean; off?: boolean }
export interface ExtensionRow { id: string; name: string; version: string; description?: string; logo?: string; lines: string[]; /** Whose own it is; none: it is shared. */ profile?: string; on?: boolean; shares?: boolean; menu?: ExtensionProfile[]; stop?: string; canStop?: boolean }
export interface ExtensionsState { sections: { title: string; rows: ExtensionRow[] }[]; sheet?: { id: string; home: string; title: string; message: string; profiles: ExtensionProfile[] }; problem?: string }
/** Shell+Plugins.swift. */
export interface PluginsState { rows: { id: string; name: string; version: string; own: boolean; on: boolean }[]; adds: boolean; busy?: boolean; problems: string[] }
/** Shell+Watch.swift. */
/** Page translation (Shell+Translate.swift): the shown page's button and line, its popover, and a selection's. */
export interface TranslateState { page?: string; translated?: boolean; line?: string; narrow?: string; popover?: TranslatePopover; selection?: TranslatedSelection }
export interface TranslatePopover { page: string; /** Under the sidebar's address. */ field?: boolean; prompt: string; detail?: string; button: string; options: PaneMenuRow[][]; /** Before a download, or while it goes on. */ asks?: boolean; progress?: number }
export interface TranslatedSelection { page: string; x: number; y: number; side: "below" | "above" | "right" | "left"; text?: string; note?: string; asks?: string; progress?: number }
export interface TranslationRow { id: string; title: string; detail?: string }
export interface TranslationSettings { installed: TranslationRow[]; always: TranslationRow[]; never: TranslationRow[]; sites: TranslationRow[]; languages: TranslationRow[]; note: string }
export interface NotifyMeState { page: string; lookFor: string; interval: string; often: { id: string; title: string }[]; watched: boolean; problem?: string }
export interface WatchesState { rows: { id: string; name: string; lookFor: string; interval: string; what: string; status: string; checking?: boolean }[]; often: { id: string; title: string }[] }
export interface LinkHandlersState { groups: { id: string; name?: string; rows: { n: number; host: string; detail: string; scheme: string; tip: string }[] }[] }
export interface SettingsState { agents?: AgentSettings;
  /** What the search finds, once something is typed; and the row a pick went to, lit for a moment. */
  found?: FoundSetting[]; lit?: { row: string; n: number };
  /** Block lists ▸ Advanced…, while it is open. */
  blockLists?: BlockListsState;
  keepActive?: KeepActiveState;
  /** Websites that open links ▸ Websites…, while it is open. */
  linkHandlers?: LinkHandlersState;
  /** The sites installed as apps. */
  apps?: AppsState;
  extensions?: ExtensionsState;
  plugins?: PluginsState;
  containers?: ContainersPage;
  watches?: WatchesState;
  translation?: TranslationSettings;
  routes?: RoutesState;
  quickActions?: QuickActionsState;
  appIcon?: AppIconState;
  card?: MemberCardState;
  asksDefault?: boolean;
  engines?: EnginesState; profiles?: ProfilesState;
  page: string; tab: string; tabs: { id: string; title: string; first: string; pages: { id: string; title: string }[] }[];
  sections: { title?: string; rows: SettingRow[]; footnote?: string; buttons?: { value: string; title: string }[]; /** What it is about, in place of its title. */ intro?: string; /** Boxes to tick, without lines. */ checks?: boolean }[];
  shortcuts?: ShortcutRow[]; /** `current`: the tab in front, when it is one of them. */ pinShortcuts?: { groups: { title: string; rows: PinShortcut[] }[]; current?: string };
  /** Why the keys recorded for `id` weren't taken. */ shortcutNote?: { id: string; text: string }; priorities?: { id: string; title: string; subtitle: string }[];
}
export interface ThemeEditorState {
  light: boolean; knobs: { colour: string; x: number; y: number }[]; hex: string; canAdd: boolean; canRemove: boolean; appearance: string; page: number; pages: string[][][];
  controls: boolean; intensity: number; wave: number; thumb: number[]; noise: number; lit: boolean[]; grain?: { texture: string; opacity: number; size: number };
}
export interface SwitcherState { cards: { id: string; title: string; url?: string; icon?: string; inked?: boolean; space?: IconOf & { title: string }; /** A split's: where their pictures are in the card's frame. */ panes?: { id: string; url?: string; icon?: string; inked?: boolean; x: number; width: number }[] }[]; selected: number; /** The cards after one that closed come from so many places to the right. */ slide?: { n: number; places: number[]; ms: number; curve: number[] }; dark: boolean; highlight: string }
/** The updater's window (CraCore's DesktopUpdate.Window); `progress`: -1 while how much there is isn't known. */
export interface UpdateState {
  version: string; status: string; button?: { title: string; action: string }; plain?: { title: string; action: string };
  progress?: number; label?: string; notes?: string[];
}
export interface ShellState {
  agents?: AgentsState; headers?: HeaderBanner[]; handoff?: HandoffBanner;
  /** The language Cra is in, none for English; and once, when asked (`texts`), its translations (l10n.ts). */
  language?: string; texts?: Record<string, string>;
  window: string; incognito: boolean;
  /** Its one space is its own: an incognito or Blank Window. */
  standalone: boolean;
  /** This window is only that (Shell+Panel.swift). */
  panel?: "settings" | "importing";
  /** Tabs on screen here whose page another window has. */
  elsewhere: string[];
  focusedSpace: string; spaces: Space[]; sidebar: boolean; sidebarWidth: number;
  /** The hidden sidebar, out over the page: at once when `placed`, else on `spring` (stiffness, damping, velocity). */
  floating?: { placed: boolean; edge: number; spring: number[]; margin: number; corner: number };
  /** The row the keyboard is on, or "newTab". */
  ring?: string;
  /** A closed folder's tabs, beside its row [DesktopFolderPreview]; and whether Settings has them. */
  folderPreview?: { id: string; title: string; tabs: { id: string; age: string; /** One row for all its panes [FolderPreviewEntry]. */ split?: { panes: string[]; titles: string[]; name?: string; tip: string; opens: string } }[]; adds: boolean; height: number };
  folderPreviews?: boolean;
  /** The card beside a favorite or a pinned tab [DesktopSitePreview]. */
  sitePreview?: { id: string; kind: "mails" | "pages" | "day" | "empty" | "signIn" | "pull"; beside: boolean; height?: number; text?: string; leaf?: boolean; url?: string;
    rows?: { title: string; subject?: string; text?: string; age?: string; url?: string }[]; hours?: string[];
    events?: { title: string; time: string; top: number; height: number; column: number; columns: number; past: boolean; compact: boolean; url?: string; join?: string }[];
    now?: number; scroll?: number; plus?: { title: string; url: string }; gear?: { fetched: string; off: string };
    pull?: { url: string; line: string; draft: boolean; states: boolean; waits: boolean; checks?: "passed" | "failed" | "pending"; done?: string; comments?: number; tasks?: string; failing: string[]; more?: string;
      labels: { name: string; color?: string; ink?: string }[]; extra?: number } };
  /** The meeting to join now, beside its favorite. */
  meeting?: { id: string; title: string; time: string };
  /** The tab the switcher brought from another space [TabSwitcherRing]. */
  switcherRing?: string;
  /** Goes up as the open tab's row is to be brought into sight. */
  reveals: number;
  /** With no tab, the pinned extensions: for the window's top, no page's bar being there. */
  loosePins?: Tile[];
  bin?: DownloadStanding;
  /** With the address in the sidebar: in its field, or in a `grid` over the favorites [PinnedExtensionGrid]. */
  sidePins?: { tiles: Tile[]; grid?: { columns: number; gap: number; icon: number } };
  /** The extension's side panel on screen (Shell+SidePanel.swift); and how the engine draws what is an extension's. */
  sidePanel?: SidePanelState;
  extensionLook?: { popover?: boolean; headerAbove?: boolean; x?: number; y?: number };
  home?: HomeState;
  bar?: Bar; toast?: { n: number; text: string; tab?: string; updates?: boolean; /** Its Save button is for this picture. */ saves?: number; /** The key in its text, drawn as a cap. */ keys?: string; /** A button shows the tab. */ show?: boolean; /** A button shares the address: with our menu, or Windows' panel. */ share?: "menu" | "panel" }; capture?: CaptureState; /** A new number: a capture was taken, and is heard. */ shutter?: number; portrait?: PortraitState; /** Share… lists what to do with a link. */ shares?: string; renaming?: string; makingSpace: boolean; newSpace?: NewSpace; settings?: SettingsState; importing?: ImportState; dialog?: DialogState; switcher?: SwitcherState; theme?: ThemeEditorState; permission?: PermissionState; downloads: { progress?: number; rows?: Download[]; flight?: DownloadFlight; renamed?: DownloadRenamed }; player?: PlayerState;
  /** SVG, by live folder plugin. */
  pluginIcons?: Record<string, string>;
  profiles?: Profile[]; profileDialog?: ProfileDialogState;
  siteControls?: SiteControlsState;
  /** The developer bar's list of the profile's extensions. */
  developerExtensions?: { tiles: Tile[] };
  notifyMe?: NotifyMeState;
  translate?: TranslateState;
  /** The tabs' menus offer to watch a page. */
  watches?: boolean;
  /** The system has a panel of its own to share a page. */
  sharePanel?: boolean;
  /** The panes on screen, in the panes' area; none for a page alone with no bar. */
  panes?: PanesState;
  /** The panes just told go to their places over 0.2 s: `n` is new each time. */
  library?: LibraryState;
  /** The icons that came since the start: a number that is new each time, by tab, host and profile. */
  icons?: Record<string, number>;
  slide?: { n: number; curve: number[] };
  peek?: PeekState;
  update?: UpdateState; updateCard?: { title: string; subtitle: string; /** "Yor updated!" has them in the place of a subtitle. */ rows?: { id: "whatsNew" | "sponsor" | "star"; title: string }[] };
  page?: PageExtras;
  /** The Boost editor (Shell+Boosts.swift), and whether the page has one on. */
  boost?: BoostState; boosted?: boolean;
  /** This is a Little Window, and has no sidebar. */
  little?: LittleState;
  /** Goes up with each Expand: the page swells and settles. */
  pops: number;
  back: boolean; forward: boolean; loading: boolean;
  /** Hide Space Header, with one space: its icon goes too. */
  hidesDock?: boolean;
  /** Panes a split holds, when that isn't Arc's four. */
  splitMost?: number;
  /** A Today tab's "New Header with 1 Item". */ newHeader?: string;
  /** Folders are cards, and called groups. */
  cards?: boolean;
  /** Where a Blank Window's tabs can move. */
  moveTo?: MoveTarget[];
  /** The + New Tab row is under the tabs. */
  newTabBelow?: boolean;
  /** Ctrl is held over the New Tab row: what a click opens. */
  newTabPaste?: { title: string; text: string };
  look?: Look;
  /** Past Arc's four; and a short last row fills the width. */
  favoritesPerRow?: number; stretchesFavorites?: boolean;
  /** Settings ▸ Swipe between spaces is off. */
  swipeOff?: boolean;
  /** Settings ▸ Tab card on hover. */
  tabCards?: boolean;
  /** The keys help shows, by command: "space1", "openLibrary", "closeTab". */
  tipKeys?: Record<string, string>;
  /** The open tab's split takes no more. */
  splitFull?: boolean;
  /** The tooltip with keys that shows (CraCore's DesktopTip): the modifiers held, its shortcut typed, another key pressed. */
  tip?: { keys: string; held: number; fired?: boolean; gone?: boolean };
  picks?: PicksState;
  /** The colours a group can take, or a tab too with `tabs`. */
  groups?: { swatches: Swatch[]; recents: Swatch[]; tabs?: boolean };
  /** The window's buttons are Windows' own, at its top right, not the Mac's circles (CraCore's DesktopWindowButtons). */
  caption?: boolean;
  /** The bar that floats over its page: whether it is out, its slide in and out in ms, and whether it is the title bar. */
  floatBar?: { out: boolean; ms: number[]; title?: boolean };
  /** Settings ▸ "Window buttons" ▸ "Hidden until you need them": the page has the room of the strip with the window's buttons. */
  hidesTitle?: boolean;
  /** Settings ▸ "Window buttons" ▸ In the sidebar: they are at its top, out or not, and no strip is above the page. */
  sideButtons?: boolean;
  /** The window has the screen, and none of its buttons. */
  fullScreen?: boolean;
  /** The bar above the page has the address, or ← → ↻, in the sidebar's place. */
  addressInBar?: boolean; navigationInBar?: boolean; /** The ⌄ after ↻: a Developer Mode site's. */ refreshMenu?: boolean;
  /** The "⋯" button's (CraCore's DesktopAppMenu). */
  extensionIcons?: Record<string, ExtensionLook>;
  appMenu?: AppMenuRow[][];
  reloadMenu?: AppMenuRow[][];
  /** The open tab's whole address, when a click on it in the sidebar edits it in place. */
  editAddress?: string;
  /** Help ▸ Essential Keyboard Shortcuts is open: its rows, with the keys there are here. */
  /** When the open tab's load began, in milliseconds since 1970. */
  loadingSince?: number;
  /** To save power, the bar keeps still in a window behind the others. */
  loadingStill?: boolean;
  easels?: EaselState[];
  /** A share link in the making: each picture is drawn at its size and given back. */
  easelShrink?: { n: number; pictures: { file: string; path: string; side: number }[] };
  essentials?: { title: string; detail: string; keys: string[] }[];
  /** "Share Cra with a friend" is open. */
  shareCra?: { message: string; link: string };
  /** The window comes up as Cra starts: the shimmer rises, once. */
  launches?: boolean;
}
/** A row of the "⋯" menu; without an action a menu, a page to open or a line that only says something. */
export interface AppMenuRow { action?: string; title: string; url?: string; keys?: string; on?: boolean; off?: boolean; under?: AppMenuRow[][]; /** The extension it is for, whose icon comes once. */ extension?: string; icon?: string; /** An extension's Symbol ▸, and the one it has. */ symbol?: string; /** What is under those. */ symbols?: string[] }
/** A pinned extension's button as the person wants it (DesktopExtensionIcon). */
export interface ExtensionLook { mono?: boolean; symbol?: string; image?: string }
/** Where links open: "recent", "little" (in the space `little`, or "recent") or a space's id. */
export interface RouteTarget { opens: string; little?: string }
export interface RoutesState { routes: { id: string; match: "equals" | "contains" | "host"; text: string; /** Its other addresses, any of which will do. */ more?: string[]; to: RouteTarget }[]; usual: RouteTarget }
export interface QuickActionsState { rows: { alias: string; url?: string; script?: string }[]; template: string; problem?: string; /** Goes up with each one saved. */ taken: number }
/** The engine's word on the window, and which of its buttons the pointer is on and holds: "minimize", "maximize", "close" or "". */
export interface WheelTold { phase: "began" | "ended"; /** A touch pad, not a mouse's wheel. */ touch: boolean }
/** `behind`: what there is behind the window [DesktopBehind]; `blurs`: the page can be blurred under a panel. */
/** One of the desktop's own buttons: what it takes across, its picture's size, and its pictures, each once it is drawn. */
export interface CaptionLook {
  name: "minimize" | "maximize" | "close"; width: number; size: [number, number];
  active: { normal?: string; hovered?: string; pressed?: string }; away: { normal?: string; hovered?: string; pressed?: string };
}
/** The desktop's, in its order; `ink`: what its glyphs are made of, unless it paints them. */
export interface CaptionsTold { restored?: CaptionLook[]; maximized?: CaptionLook[]; ink?: "dark" | "light" }
export interface WindowTold { active: boolean; maximized: boolean; hovered: string; pressed: string; behind?: "opaque" | "sharp" | "blurred"; blurs?: boolean; /** It can take the system's picture of a drag away. */ carries?: boolean }
/** What of a drag a page has: a row of another window, a link; `gone`: no longer. And that the system's picture stays after all. */
export interface DragTold { row?: string; link?: { url: string; title: string }; gone?: boolean; stays?: boolean }
/** DesktopSidePanels.Shown: `pages` is what the pages need beside it. */
export interface SidePanelState { key: string; name: string; icon?: string; width: number; pages: number }
/** The home page (Shell+Home.swift): places are x, y, width, height in the card. */
export interface HomeRow { action?: string; title: string; symbol?: string; on?: boolean; off?: boolean; indent?: boolean; under?: HomeRow[][] }
export interface HomeSite { host: string; url: string; title: string; /** None: it doesn't fit. */ at?: number[] }
export interface HomeState {
  look: { light: boolean; card: string; veil?: string; mark: string[]; power: string; accent: string; /** The space's colours made vivid, for the light it comes in with. */ lights?: string[] };
  bar: number[]; sites: HomeSite[];
  /** How far in from the card's sides the page is, beside a sidebar over it. */
  beside?: number[];
  /** Goes up as the page plays in. */
  plays: number;
  /** The command bar is the page's own search. */
  searching: boolean;
  go: { title: string; on: boolean }; tabs: { id: string; title: string; url: string }[]; greeting?: string; space?: string; whatsNew?: { text: string; link: string };
  /** The Default Browser bar; `press` and `close`: what its button and its × ask for. */
  ask?: { text: string; button: string; press: string; close: string; /** The quieter one: a week's try, or going back. */ other: string; otherPress: string };
  tip?: { keys: string[]; text: string }; menu: HomeRow[]; corner: HomeRow[];
  /** `data`: a JPEG in base64, while asked for. */
  background?: { kind: string; colors: string[]; file?: string; data?: string };
  /** The search and nothing else: a window with no tab. */
  alone?: boolean;
}
export interface Place { x: number; y: number; width: number; height: number }
export interface BarItem { kind: "back" | "forward" | "reload" | "extension" | "toggleSidebar" | "sites" | "translate" | "reader" | "addSplit" | "options" | "close" | "none" | "copyURL" | "divider" | "capturePortrait" | "capturePage" | "jsConsole" | "networkPanel" | "inspectElement" | "extensions"; enabled: boolean; id?: string; onHover: boolean; /** Reader is open; the page is translated. */ on?: boolean }
export interface PaneBarState { left: BarItem[]; right: BarItem[]; lead: string; host: string; path: string; loading: boolean; fill?: string; ink?: string; dim?: string; hover?: string; /** Under the address. */ addressHover?: string; rule?: string; /** Arc's, over a Developer Mode site; `typed`: what it reads was typed there and left. */ developer?: { address: string; typed?: boolean; glyph: "lock" | "info" | "insecure"; divider: string; selection: string } }
export interface PaneMenuRow { action: string; title: string; /** Its picture. */ layout?: SplitPicture; keys?: string; on?: boolean; under?: PaneMenuRow[] }
export interface PaneState { id: string; title: string; /** Its whole address, for its tip. */ url?: string; frame: Place; focused: boolean; empty: boolean; easel?: boolean; /** Its whole address, when a click edits it in place. */ edit?: string; /** Its address's own menu. */ addressMenu?: PaneMenuRow[][]; bar?: PaneBarState; /** Its bar hides until it is needed (`floatBar`), and the page has its room. */ floats?: boolean; /** Dragged by its bar: its place is the room. */ lifted?: boolean; options: PaneMenuRow[][] }
export interface PanesState {
  panes: PaneState[]; pins: Tile[]; dividers: { frame: Place; sideways: boolean }[]; /** How far past its gap a divider is grabbed. */ grab?: number; pill: number; pillHover: number; ring?: string; ringed?: string; glow: boolean;
  /** `sideways`: it opens along the width. */
  region?: { frame: Place; label?: string; sideways?: boolean }; replaces?: string;
}
/** The Peek over the page (Shell+Peek.swift); `origin` and `target` (x, y, width, height) are where it grows from and goes to, the whole area when there is none. */
/** A Little Window (Shell+Little.swift): `card` is only its command bar. */
export interface LittleState {
  id?: string; url: string; card: boolean; host?: string; insecure: boolean; space: string; keys?: string; chevron: boolean; tones: { light: boolean } & Record<string, string | boolean>;
  menu?: (IconOf & { id: string; title: string; fill: string; ink: string })[]; extensions: { id: string; name: string; icon?: string }[]; extensionsOpen: boolean;
  download?: Download; backKeys?: string; copyKeys?: string; floats?: boolean; /** The page's profile, once there are several, and its menu. */ profile?: string; profiles?: { id?: string; name: string; on: boolean }[];
}
/** What an agent shows over the pages and in the sidebar (AgentsPills.swift). */
export interface AgentPill { /** None: the window's one, over all of them. */ page?: string; text: string; /** Only the face. */ face: boolean; title: string; keys: string[] }
/** `x` and `y` in the page's CSS pixels, `zoom` of the window's to one, `ms` to get there. */
export interface AgentCursor { page: string; x: number; y: number; zoom: number; ms: number; look: number[]; scrolls: number; presses: number; turn: number }
export interface AgentCard { tab: string; text: string; click: "open" | "handoff" | "takeOver" }
export interface AgentsState { pills: AgentPill[]; cursors: AgentCursor[]; glow?: { page: string; steps: number }; faces: string[]; mark?: string; spaces: { id: string; tip: string }[]; cards: AgentCard[] }
/** `texts`: at each width, the longest first; `small`: only its thin line is left. */
export interface HeaderBanner { page: string; texts: string[]; tip: string; paused: boolean; conflict: boolean; small: boolean }
export interface HandoffBanner { origin: string; warning: string; reason?: string; tip: string; button?: string; buttonTip?: string; prominent: boolean }
export interface AgentTile { id: string; name: string; state: "current" | "outdated" | "unreadable" | "absent"; installed: boolean; word: string; tip: string; popular: boolean }
export interface AgentSettings {
  on: boolean; failure?: string; line: string; names: string[]; more: number; allProfiles: boolean; profiles: { id?: string; name: string; on: boolean; colours: string[] }[]; profilesLine: string; profilesNote?: string;
  tiles: AgentTile[]; message?: string; failed: boolean; command: { name: string; word: string; current: boolean; message?: string; failed: boolean };
  answered: { id: string; title: string; detail: string; tip?: string; path: boolean }[]; answeredNote?: string;
}
export interface PeekState {
  id: string; url: string; title: string; phase: "finding" | "opening" | "shown" | "asking" | "leaving"; origin?: number[]; target?: number[];
  hold?: { call: boolean; help: string }; press?: { control: string; n: number }; bar?: PaneBarState; floats?: boolean; easel?: boolean; /** From the Library: no split. */ library?: boolean; fill: string; ink: string;
}
/** `icon` is a PNG in base64, 28 px with its badge; `menu` rows without an action only say something. */
export interface TileMenuRow { action: string; title: string; on?: boolean; under?: TileMenuRow[][] }
export interface Tile { id: string; name: string; icon?: string; pinned: boolean; ringed: boolean; menu: TileMenuRow[][] }
export interface SiteControlsState { tiles: Tile[]; more: { action: string; title: string }[][]; settings: { id: string; title: string; detail: string; on: boolean }[]; canBoost: boolean; boosts: BoostRow[]; secure: boolean; certificate?: boolean; accent?: string; captureKeys?: string }
/** Shell+Capture.swift. Places are [x, y, width, height] in the picture's pixels. */
export interface CaptureState { page: string; n: number; shot: number; size: [number, number]; element?: number[]; lift?: number[]; rows: { action: string; title: string }[][]; dark: boolean; /** Save to Library has it: what is drawn on it goes there too. */ kept?: boolean; /** Edit is open: what is drawn over the capture. */ editor?: EaselState }
export interface PortraitState { page: string; n: number; shot: number; size: [number, number]; look: { website: boolean; position: number; mark: boolean; leading: string; trailing: string; site: string; light: boolean } }
/** Thrown from (`x`, `y`) at the Library button. */
export interface DownloadFlight { n: number; x: number; y: number }
/** On the Library button: the file, or the badge in its place while it runs; `row`: its own in the open list. */
export interface DownloadStanding { n: number; name: string; running: boolean; row?: string }
export interface DownloadRenamed { n: number; old: string; new: string }
/** `stamp`: its picture is its file's. */
export interface Download { id: string; name: string; line: string; picture: "file" | "badge" | "none"; progress?: number; path?: string; cloud?: boolean; stamp?: number; menu: { action: string; title: string }[][] }
/** A sheet over the window (CraCore's DesktopDialog.Look); `spacing`: over the content, the message or box, the field, the buttons; `outset`: how far the buttons reach past the text. */
export interface DialogState {
  title: string; message: string; heading?: string; lines: { line: string; details: string[] }[]; icon: "mark" | "application" | "extensionInstall" | "envelope" | "passwordKey" | "archive" | "site" | "none"; picture?: string;
  input?: string; placeholder?: string; requiresInput: boolean; /** What is typed isn't shown. */ secret?: boolean;
  /** A second field, for an address; the words shown in both while empty, and beside them. */
  address?: { value: string; hints: string[]; labels: string[] };
  held: boolean; spacing: [number, number, number, number]; width: number; outset: number; inset?: number; suppression?: string;
  /** A name in the title and the message, in bold. */
  strong?: string;
  buttons: { n: number; title: string; key: string; style: "accent" | "destructive" | "secondary"; leading: boolean }[];
}
/** A page's request: `question` in the popover, `message` in the card; `symbol` is PermissionPrompt.symbol's. */
export interface PermissionState { n: number; question: string; message: string; symbol: string }

/** Over the pages (Shell+Page.swift). `page`: the tab's or the Peek's id. */
export interface PageExtras {
  link?: { page: string; address: string; lead: string; emphasis: string; trail: string; fill: string };
  /** `matches`: "2/7"; `none`: nothing found. `focus` goes up as the field takes the keys. */
  find?: { page: string; query: string; matches?: string; none?: boolean; focus: number };
  popups?: { page: string; title: string; heading: string; rows: { n: number; title: string; url: string }[]; all?: string; allow?: string; allowed?: boolean }[];
  history?: { n: number; page: string; forward: boolean; rows: { n: number; title: string; url: string }[]; fill: string; hover: string; ink: string };
  /** A page's own dialog, over it. */
  asks?: { page: string; n: number; dialog: DialogState }[];
  /** The pages whose process ended by itself. */
  crashes?: { page: string; before: string; link: string; after: string; code: string }[];
  /** The address shown is http, off this computer. */
  insecure?: boolean;
  /** The page has the whole screen: only a toast shows over it. */
  full?: boolean;
  /** The buttons over each page Reader is on, and its Aa menu; the address field's button, true while it is open. */
  readers?: { page: string; close: string; look: ReaderLook }[]; reader?: boolean;
}
export interface ReaderChoice { id: string; title: string; on: boolean; dot?: string[] }
export interface ReaderLook { ink: string; dark: boolean; menu?: { fonts: ReaderChoice[]; widths: ReaderChoice[]; themes: ReaderChoice[]; size: string; shrinks: boolean; grows: boolean } }
export type Command =
  | { do: "texts" }
  /** The pointer keeps a toast that does something. */
  | { do: "toastHeld"; on: boolean }
  | { do: "toastSwiped"; title: "begin" | "move" | "end"; /** To the right, and up. */ x?: number; y?: number }
  /** A Peek's card is `at`, pulled `x` to the side and `y` times its size. */
  | { do: "peekTug"; x: number; y: number; at: number[][] }
  /** The interface draws see-through over a dark glass or a pale one; its parts that are glass over the page (glass.cc). */
  | { do: "glass"; on: boolean; dark: boolean } | { do: "glassPanels"; at: number[][]; corners: number[] }
  /** `title` done over the page `id`, or the one shown. */
  | { do: "page"; title: string; id?: string; n?: number; on?: boolean; text?: string }
  /** Pressed on an agent's pill, card or line, of the page `id`; or in Settings ▸ AI ▸ Agents, for the agent `name` or the profile `id`. */
  | { do: "agents"; title: string; id?: string; name?: string; on?: boolean }
  /** "close", "menu", "menuClosed" or a pick of the Aa menu's, on the Reader over the page `id`. */
  | { do: "reader"; id: string; title: string }
  | { do: "openTab"; url: string }
  | { do: "update"; title: string }
  /** Settings ▸ Profiles: choose, rename, delete or page, of the profile `id` (none: Default). */
  | { do: "profile"; title: string; id?: string; url?: string }
  | { do: "selectTab"; id: string; title?: "row" | "press" }
  | { do: "selectTab" | "closeTab" | "pinTab" | "unpinTab" | "favoriteTab" | "focusSpace" | "toggleFolder"; id: string }
  | { do: "createSpace"; title: string; emoji: string }
  /** One of `emoji`, `title` (a symbol) and `path` (a picture, tinted when `on`), or none of them. */
  | { do: "setIcon"; id: string; emoji?: string; title?: string; path?: string; on?: boolean } | { do: "tintIcon"; id: string; on: boolean }
  | { do: "cancelSpace" }
  /** `title`: open, close, update, turn, add, remove or personal; `url`: the list, the address or the filters. */
  /** `title`: close, add, or for the route `id` (none: Default) remove, match, text, opens or little, to `url`. */
  | { do: "routes"; title: string; id?: string; url?: string; n?: number }
  /** `title`: close, remove the alias `name`, or save it, in place of `path`'s, for the address `url` or the script `text`. */
  /** `title`: the icon, `paths`: its PNGs in base64, at `sizes`; "remove": the person's own. */
  | { do: "appIcon"; title: string; paths?: string[] }
  | { do: "memberCard"; title: "name" | "save" | "default"; text?: string }
  | { do: "shareCra"; title?: "open" } | { do: "launched" }
  /** A tooltip with the keys `text` shows, the modifiers `n` held, or went; and a key the interface has meanwhile. */
  | { do: "tip"; text?: string; n?: number } | { do: "tipKey"; n: number; x: number; on: boolean }
  | { do: "quickActions"; title: string; name?: string; path?: string; url?: string; text?: string }
  | { do: "iconWanted"; url: string; id?: string }
  | { do: "address"; id?: string; title?: string } | { do: "essentials"; title?: "all" }
  | { do: "linkHandlers"; title: string; url?: string; n?: number }
  /** "close", or "open" and "remove" the row `n`. */
  | { do: "apps"; title: string; n?: number }
  | { do: "containers"; title: string; id?: string; text?: string }
  /** `title` ("add", "reload", "turn", "remove") done to the live folder plugin `url`. */
  | { do: "plugins"; title: string; url?: string; on?: boolean }
  | { do: "extensionList"; title: string; url?: string; text?: string; on?: boolean }
  | { do: "notifyMe"; title: string; id?: string; text?: string; url?: string }
  | { do: "translate"; title: string; id?: string; text?: string; on?: boolean }
  | { do: "blockLists"; title: string; url?: string; on?: boolean }
  /** `title` done to the site `id` kept active: add (`url`), host (`url`), subdomains (`on`), remove; or close. */
  | { do: "keepActive"; title: string; id?: string; url?: string; on?: boolean }
  /** `title` pressed on the card of the tab `id`; "volume": to `x`, 0 to 1. */
  | { do: "player"; title: string; id: string; x?: number }
  /** The cards in sight in the open player, whose covers are read. */
  | { do: "player"; title: "covers"; ids: string[]; id?: undefined }
  | { do: "importing"; title: string; url?: string; name?: string; n?: number; on?: boolean }
  /** A command of the Mac's KeyBindingRegistry, by its id. */
  | { do: "perform"; title: string }
  /** Reload pressed with the middle button (`n`: 1), Ctrl (`on`) or Shift (`back`): the tab twice. */
  | { do: "reloadClick"; id?: string; n: number; on?: boolean; back?: boolean }
  /** A row's menu (Shell+Menu.swift); `url` is the space it goes to. */
  | { do: "act"; id: string; title: string; url?: string }
  /** Done on the easel in the page `id`; "shrunk": a picture of `easelShrink`, for no page. */
  | { do: "easel"; id?: string; easel: EaselEvent }
  | { do: "renameItem"; id: string; title?: string; on?: boolean }
  /** `on`: only if the page in front has crashed. */
  | { do: "takeKeys"; on?: boolean }
  /** `url` is the list's or the folder's id. */
  | { do: "moveItem"; id: string; url: string; n?: number; /** With Alt held: a copy. */ on?: boolean }
  /** A link, text or file let go in the list `id`. */
  /** To the engine, which knows where the files let go are: each it opens is a `dropLink`. */
  | { do: "dropFiles"; id: string; n: number }
  /** A tab let go at a point of the screen that took nothing: a window of its own, but over a window of Cra. */
  | { do: "shareInstead"; id: string }
  | { do: "tearOff"; id: string; x: number; y: number }
  | { do: "dropLink"; id: string; n?: number; url?: string; name?: string; text?: string; path?: string }
  /** The row `id` let go on the space `url`'s icon. */
  | { do: "dropOnSpace"; id: string; url: string }
  /** `title` done to the picked rows from the row `id`; "pick" picks it, or the range up to it when `on`. */
  | { do: "picks"; title: string; id?: string; url?: string; on?: boolean }
  | { do: "barQuery"; title: string; on: boolean }
  | { do: "barMove" | "barPick" | "barDelete"; n: number }
  | { do: "barHover"; n: number; x: number; y: number }
  | { do: "barReturn"; on: boolean; title?: "split" }
  | { do: "newTabPaste"; on?: boolean }
  | { do: "newSpace"; title: "name" | "profile" | "engine" | "theme" | "create" | "made"; text?: string; id?: string; keyword?: string }
  | { do: "barNotice"; title: "show" | "dismiss" | "settings" | "learnMore" }
  | { do: "barTab" | "barLeaveScope" | "barEscape" | "barClose" | "barScrolled" }
  | { do: "systemDark"; on: boolean }
  | { do: "permission"; n: number; on: boolean }
  /** The sheet's button `n`, with its field's text. */
  | { do: "dialog"; n: number; title?: string; /** Its second field's. */ url?: string; /** Its "Never show me this again.". */ on?: boolean }
  /** A live folder's menu or buttons (Shell+LiveFolders.swift): `title` is a LiveMenuRow's action, "warning" or "status". */
  | { do: "liveFolder"; id: string; title: string; name?: string; url?: string }
  /** `title` done on the home page (Shell+Home.swift). */
  | { do: "home"; title: string; id?: string; url?: string; name?: string; path?: string; on?: boolean; n?: number; x?: number; y?: number; width?: number }
  /** Space `id` takes the profile `title`; none: Default. */
  | { do: "setProfile"; id: string; title?: string }
  /** Space `id` searches with the engine whose keyword is `title`; none: the usual one. */
  | { do: "spaceEngine"; id: string; title?: string }
  | { do: "newProfile"; title: string; ids: string[] }
  | { do: "profileDialog"; on: boolean; id?: string }
  | { do: "downloadsOpen" | "siteControls"; on: boolean }
  /** `title` done to the extension `url`, or to the shown page (Shell+SiteControls.swift). */
  | { do: "extensionAct"; title: string; url: string; path?: string; /** moveOnto: the pin whose place it takes. */ text?: string }
  | { do: "siteAct"; title: string }
  /** `title` done in the capture mode `n`: point (at `x`, `y`; `on`: Alt), out, wheel (by `width`, `height`), retake, close; taken; edit, and edited once it is done; newEasel or easel:<id>, with
      the capture in base64 and where it was in the picture; keep: the picture `n` in a file. */
  | { do: "capture"; title: string; n: number; text?: string; x?: number; y?: number; on?: boolean; width?: number; height?: number }
  | { do: "portrait"; title: "website" | "color" | "watermark" | "close"; n: number; x?: number }
  /** The engine's: a picture drawn here, a PNG in base64, to copy, save, or copy as Portrait's. */
  | { do: "captureDrawn"; title: "copy" | "save" | "portrait"; n: number; text: string }
  | { do: "share"; title: "copy" | "mail" | "close" | "toast.copy" | "toast.mail" | "toast.panel" }
  /** To the engine: where the site controls button is, which an extension's popup hangs from; nothing while there is none. */
  | { do: "sites"; at: number[][] }
  /** To the engine: the pinned extension's own button that was just pressed, for the popup it opens. */
  | { do: "popupAt"; at: number[][] }
  /** The side panel's card: closed (`url`: its key), or its edge dragged to the width `x`. */
  | { do: "sidePanel"; title: "shut" | "width"; url?: string; x?: number }
  /** To the engine: where the side panel's page is, and the round of its corners; nothing while there is none. */
  | { do: "sidePanelPlace"; at: number[][]; corners: number[] }
  | { do: "downloadAct"; title: string; url: string }
  /** The card of a file just renamed: "undo", "open" or "close". */
  | { do: "downloadRenamed"; title: "undo" | "open" | "close"; n: number }
  | { do: "switcherHover" | "switcherPick"; n: number }
  | { do: "switcherCancel" | "closeTheme" }
  | { do: "openTheme"; id: string }
  /** Does `title` to the open theme editor (Shell+Theme.swift). */
  | { do: "theme"; title: string; n?: number; x?: number; y?: number; url?: string }
  | { do: "openSettings" | "resetShortcut"; title: string }
  | { do: "closeSettings" | "resetShortcuts" }
  /** `title` is typed in Settings' search; `n`: that row of what it finds is picked. */
  | { do: "settingsSearch"; title: string; n?: number }
  | { do: "setSetting" | "setShortcutPriority"; title: string; url: string }
  /** `n`: the key's code, `x`: its modifiers; neither leaves the command without keys. */
  | { do: "setShortcut"; title: string; n?: number; x?: number }
  /** The room there is for the panes (Shell+Split.swift). */
  | { do: "paneArea"; x: number; y: number }
  | { do: "barArea"; x: number; y: number; width: number; height: number; n: number }
  /** The divider `n`, `x` from where it was pressed. */
  | { do: "divider"; title: "drag" | "even" | "end"; n?: number; x?: number }
  /** Does `title` to a pane: its bar's buttons and its menu. */
  | { do: "paneAct"; id: string; title: string }
  /** The tab `id` over the panes at (`x`, `y`), or no more; then let go there. */
  | { do: "paneDrag"; id?: string; /** A link. */ url?: string; x?: number; y?: number }
  /** To the engine: the picture for the file dragged next is this part of the window. */
  | { do: "dragFrom"; at: number[][]; corner: number }
  /** To the engine: what is dragged is drawn here, over this window. */
  | { do: "carry"; on: boolean }
  | { do: "paneDrop"; id?: string; url?: string; name?: string; text?: string }
  /** What happens to the Peek `id`, and its bar's buttons (`on`: Expand with Ctrl held). */
  | { do: "peek"; id: string; title: string; on?: boolean; x?: number; y?: number }
  /** `title` done to this Little Window; `url` is the space it opens in. */
  | { do: "little"; title: string; url?: string; x?: number; y?: number }
  /** To the engine: where the Peek's page goes, and whether it is seen; how the other pages stand. */
  | { do: "peekPlace"; id: string; at: number[][]; on: boolean }
  | { do: "pageScale"; x: number; y: number }
  /** The pane `id` let go at (`x`, `y`) by its bar. */
  | { do: "paneMove"; id: string; title: "lift" | "drag"; x: number; y: number }
  | { do: "paneMove"; id: string; title: "drop" | "cancel" }
  /** The tab `id` on the middle of the row `url`, on its left half when `on`. */
  | { do: "combine"; id: string; url: string; on: boolean }
  /** To the engine: a key pressed in the interface, or a modifier let go, as cra_shell_key takes it. */
  | { do: "key"; code: number; modifiers: number; up?: true }
  /** To the engine: where the page goes in the window, in CSS pixels. */
  | { do: "pageBounds"; x: number; y: number; width: number; height: number; /** The round of its corners. */ corner: number }
  /** To the engine: the interface comes in front of the page (the command bar, a menu), or goes back behind it. */
  | { do: "overlay"; on: boolean }
  /** To the engine: the interface is in front, but the page keeps the keyboard, and the pointer but over `at`. */
  | { do: "notice"; at: number[][] }
  /** To the engine: where the window can be dragged, but for the controls there. */
  | { do: "drag"; at: number[][]; but: number[][]; /** Under what is over the page as well. */ over: boolean }
  /** To the engine: where minimise, maximise and close are; nothing without Windows' own. */
  | { do: "windowButtons"; at: number[][]; /** Which each is. */ names?: string[] }
  | { do: "quit" }
  /** The "⋯" menu's own: About, and the Edit menu's. */
  | { do: "menuAct"; title: string }
  /** This window is the one in use: it gets its pages back. */
  | { do: "activateWindow" }
  /** A menu hangs from the sidebar. */
  | { do: "sidebarHold"; on: boolean }
  /** [SidebarSpring] A drag rested on the row `id`: `title` "open"; and its "end", let go in `id` or in none. */
  | { do: "spring"; title: "open" | "end"; id?: string }
  /** Its edge: "begin", "drag" `x` from there at `y` px/s, "end", or "reset" to its default. */
  | { do: "sidebarResize"; title: string; x?: number; y?: number }
  /** A key with the ring on a row, and what ends it. */
  | { do: "engine"; title: "add" | "edit" | "remove" | "clear" | "turnOff" | "cancel" | "site" | "siteReset"; id?: string; url?: string; name?: string; keyword?: string }
  | { do: "library"; title: LibraryAct; id?: string; url?: string; on?: boolean; n?: number }
  /** `title` done to the Boost `id`, or to the open editor. */
  | { do: "boost"; title: string; id?: string; url?: string; n?: number; x?: number; y?: number; on?: boolean }
  | { do: "ring"; title: string } | { do: "ringEnd" }
  /** `on`: the page had the keys on opening; false on closing: something else takes them. */
  /** `hover`: the pointer is on the row `id`; `open`: `url` in it; `join`: beside it; `refresh` and `off`: the gear's. */
  | { do: "sitePreview"; title: "hover" | "open" | "join" | "refresh" | "off" | "close"; id?: string; url?: string }
  | { do: "meeting"; title: "join" | "dismiss" }
  | { do: "folderPreview"; title: "open" | "duplicate" | "copyLinks" | "close"; id?: string; on?: boolean }
  | { do: "closeWindow" | "minimizeWindow" | "zoomWindow" | "fullScreenWindow" };

export interface Host {
  send(command: Command): void;
  listen(told: (state: ShellState) => void): void;
  /** Heard before `listen`. */
  window?(told: (state: WindowTold) => void): void;
  /** The desktop's own window buttons, and again when its theme changes. */
  captions?(told: (look: CaptionsTold) => void): void;
  /** A touch pad's fingers come down or leave it, or a mouse's wheel turns. */
  wheel?(told: (what: WheelTold) => void): void;
  /** A drag over a page. */
  drag?(told: (what: DragTold) => void): void;
}

declare global {
  interface Window {
    /** The engine (engine/chromium/cra_desktop), at chrome://yor; it calls onState. */
    craEngine?: { send(json: string): void; onState?: (json: string) => void; onWindow?: (json: string) => void; onButtons?: (json: string) => void; onWheel?: (json: string) => void; onDrag?: (json: string) => void };
    chrome?: { send?: (message: string, args: string[]) => void };
  }
}

/** The engine's host, or nothing in a plain browser. */
export function engineHost(): Host | undefined {
  if (location.protocol === "chrome:" && !window.craEngine) {
    window.craEngine = { send: (json) => window.chrome?.send?.("cra", [json]) };
  }
  const engine = window.craEngine;
  if (!engine) return undefined;
  return {
    send: (command) => engine.send(JSON.stringify(command)),
    listen: (told) => { engine.onState = (json) => told(JSON.parse(json) as ShellState); engine.send('{"do":"ready"}'); },
    window: (told) => { engine.onWindow = (json) => told(JSON.parse(json) as WindowTold); },
    captions: (told) => { engine.onButtons = (json) => told(JSON.parse(json) as CaptionsTold); },
    wheel: (told) => { engine.onWheel = (json) => told(JSON.parse(json) as WheelTold); },
    drag: (told) => { engine.onDrag = (json) => told(JSON.parse(json) as DragTold); },
  };
}

<script lang="ts">
  import { lookup, t } from "./l10n";
  // SpaceIconPicker.swift: Arc's 272 × 272 popover, its Emoji, Icon and Image tabs, eight 31 pt cells a row.
  import type { More } from "../icons";
  import type { Command, IconOf } from "./host";
  import Icon from "./Icon.svelte";
  import { colours, drawn, normalized, tints } from "./picture";
  import { fold, unfold } from "./motion";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { folderSuggestions, found, more, search, suggestions, titleOf, type Scope } from "./symbols";
  import { all as everyEmoji, catalog as emoji, isShown, search as searchEmoji, tones } from "./emoji";

  let { id, icon, kind, group, replaces, x, y, up, send, close }: { id: string; icon: IconOf; kind: "space" | "split" | "folder" | "tab"; /** A group's on cards, and what it shows [GroupLookPicker]. */ group?: "logo" | "folder" | "picked"; /** A folder's with More folder icons, and whether its icon takes its place [FolderIconPlacePicker]. */ replaces?: boolean; /** Where its arrow points. */ x: number; y: number; up: boolean; send: (c: Command) => void; close: () => void } = $props();
  const first = (() => icon)();
  const plain = $derived(kind === "folder" && replaces === undefined);
  let tab = $state((() => plain)() ? 1 : first.image ? 2 : first.symbol ? 1 : 0);
  const offered = (() => kind)() === "folder" ? folderSuggestions : suggestions;
  const pictures = $derived(kind !== "split" && kind !== "folder");
  let query = $state(""), symbolQuery = $state("");
  let all = $state.raw<More>();
  let scope = $state<Scope>("suggested");
  let failed = $state(false), over = $state(false);
  more().then((m) => {
    all = m;
    if (first.symbol && !offered.includes(first.symbol) && m.rows.some(([n]) => n === first.symbol)) scope = "all";
  });
  const emojis = $derived(query.trim() ? searchEmoji(query) : everyEmoji);
  /** The skin tones open under an emoji, `x` and `y` its cell's middle and foot in the window. */
  let strip = $state.raw<{ of: string; tones: string[]; x: number; y: number }>();
  $effect(() => { void tab; void query; strip = undefined; });
  /** An emoji that comes in skin tones opens them, any other is picked. */
  function pickEmoji(event: MouseEvent, entry: (typeof everyEmoji)[number]) {
    const offered = tones(entry), at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (offered.length) strip = { of: entry[0], tones: offered, x: at.x + at.width / 2, y: at.bottom }; else pick({ emoji: entry[0] });
  }
  const symbols = $derived(all ? search(all, symbolQuery, scope, offered) : offered);
  const scopeIcon = $derived(scope === "suggested" ? "star" : all?.categories.find(([c]) => c === scope)?.[2] ?? "square.grid.2x2");
  const LEFT = $derived(Math.max(8, Math.min(x - 136, innerWidth - 280)));

  /** A tab's is kept as a picture, whatever was picked (TabIconPicker). */
  async function pickForTab(icon: Partial<IconOf>) {
    const path = icon.image ?? (icon.symbol ? drawn({ glyph: found(await more(), icon.symbol) }) : icon.emoji ? drawn({ emoji: icon.emoji }) : undefined);
    send({ do: "setIcon", id, ...(path ? { path: await path, title: icon.image ? "image" : icon.symbol ? "symbol" : "emoji" } : {}) });
    close();
  }
  /** A space takes a clicked emoji or symbol at once and the picker stays, to try others (#2320). */
  function pick(icon: Partial<IconOf>, done = kind !== "space") {
    strip = undefined;
    if (kind === "tab") { pickForTab(icon); return; }
    if (kind === "folder" && icon.emoji) icon = { symbol: `emoji:${icon.emoji}` };
    send({ do: "setIcon", id, ...(icon.emoji ? { emoji: icon.emoji } : {}), ...(icon.symbol ? { title: icon.symbol } : {}), ...(icon.image ? { path: icon.image, on: icon.tinted } : {}) });
    if (done) close();
  }
  async function take(file?: File) {
    if (!file) return;
    const made = await normalized(file);
    failed = !made;
    if (made) pick({ image: made.png, tinted: colours(made.rgba) }, true);
  }
  function choose() {
    const field = Object.assign(document.createElement("input"), { type: "file", accept: "image/png,image/svg+xml,image/*", onchange: () => take(field.files?.[0]) });
    field.click();
  }
  /** The chosen one's row first, then what a category's button asks for. */
  let grid = $state<HTMLElement>();
  const show = (cell: Element | null | undefined, middle = false) => {
    if (cell && grid) grid.scrollTop = (cell as HTMLElement).offsetTop - grid.offsetTop - (middle ? (grid.clientHeight - 31) / 2 : 0);
  };
  $effect(() => { void tab; if (grid) show(grid.querySelector(".current"), tab === 1); });
  $effect(() => { void symbolQuery; void scope; if (grid && (symbolQuery || scope !== "all")) grid.scrollTop = 0; });
  const focus = (node: HTMLElement): void => { node.focus(); };
  let gone = false;
  function key(e: KeyboardEvent) {
    if (gone || e.key !== "Escape" || e.isComposing || e.repeat) return;
    e.preventDefault();
    e.stopPropagation();
    if (strip) strip = undefined; else if (tab === 0 && query) query = ""; else if (tab === 1 && symbolQuery) symbolQuery = ""; else close();
  }
</script>

<svelte:window onkeydowncapture={key} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class={["popover", { up, group: group || replaces !== undefined }]} role="dialog" aria-label={t("Space icon")} style:left="{LEFT}px" style:top={up ? undefined : `${y + 11}px`} style:bottom={up ? `${innerHeight - y + 11}px` : undefined} style:--arrow="{x - LEFT}px" style:transform-origin="{x - LEFT}px {up ? "calc(100% + 11px)" : "-11px"}" in:unfold|global out:fold|global={() => (gone = true)}>
    <div class="top">
      {#if plain}<b>{t("Icon")}</b>{:else}<div class="tabs" role="radiogroup" aria-label={t("Kind")} style:width={pictures ? "160px" : "108px"}>
        {#each pictures ? [t("Emoji"), t("Icon"), t("Image")] : [t("Emoji"), t("Icon")] as name, i (name)}<button role="radio" aria-checked={tab === i} onclick={() => (tab = i)}>{name}</button>{/each}
      </div>{/if}
      {#if kind !== "folder" || icon.symbol || icon.emoji}<button class="bin" title={t("Remove Icon")} aria-label={t("Remove Icon")} onclick={() => pick({}, true)}><Icon name="trash" size={16} /></button>{/if}
    </div>
    {#if tab === 0}
      <label class="search"><Icon name="search" size={13} /><input {@attach focus} bind:value={query} spellcheck="false" placeholder={t("Search")} aria-label={t("Search emoji")} /></label>
      <div class="grid emoji" bind:this={grid} onscroll={() => (strip = undefined)}>
        {#each emojis as entry (entry[0])}{const [e, name] = $derived(entry)}<button class={{ current: isShown(entry, icon.emoji) }} title={name} aria-label={name} data-emoji={e} onclick={(event) => pickEmoji(event, entry)}><span>{e}</span></button>{/each}
      </div>
      <div class="bar">
        {#each emoji as c (c.id)}<button aria-label={c.id} onclick={() => { query = ""; queueMicrotask(() => show(grid?.querySelector(`[data-emoji="${c.entries[0]![0]}"]`))); }}><svg width="15" height="15" viewBox={c.glyph[0]} fill="currentColor" aria-hidden="true">{@html c.glyph[1]}</svg></button>{/each}
      </div>
    {:else if tab === 1}
      <div class="find">
        <label class="search"><Icon name="search" size={13} /><input {@attach focus} bind:value={symbolQuery} spellcheck="false" placeholder={t("Search")} aria-label={t("Search icons")}
          onkeydown={(e) => { if (e.key === "Enter" && !e.isComposing && symbolQuery.trim() && symbols[0]) pick({ symbol: symbols[0] }, true); }} /></label>
        <span class="scope"><SpaceIcon icon={{ emoji: "", symbol: scopeIcon }} size={13} /><select title={t("Symbol Category")} aria-label={t("Symbol Category")} bind:value={scope}>
          <option value="suggested">{t("Suggested")}</option><option value="all">{t("All Symbols")}</option><hr />
          {#each all?.categories ?? [] as [c, title] (c)}<option value={c}>{lookup(title)}</option>{/each}
        </select></span>
      </div>
      <div class="grid symbols" bind:this={grid}>
        {#each symbols as name (name)}<button class={{ current: name === icon.symbol }} title={titleOf(name)} aria-label={titleOf(name)} onclick={() => pick({ symbol: name })}><span><SpaceIcon icon={{ emoji: "", symbol: name }} size={13} /></span></button>
        {:else}<p>{t("No Symbols")}</p>{/each}
      </div>
    {:else}
      <div class="image">
        <div class={["drop", { over, empty: !icon.image }]} role="presentation" ondragover={(e) => { e.preventDefault(); over = true; }} ondragleave={() => (over = false)} ondrop={(e) => { e.preventDefault(); over = false; take(e.dataTransfer?.files[0]); }}>
          {#if icon.image}<SpaceIcon {icon} size={51.2} />{:else}<!-- [photo.badge.plus] -->
            <svg class="photo" width="30" height="26" viewBox="0 0 30 26" fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M16.500 20.500H5A3 3 0 0 1 2 17.500V6A3 3 0 0 1 5 3h17a3 3 0 0 1 3 3v7.500M2.200 17.300l5.600-5.500 5 4.900 3.500-3.400 2 1.900" /><circle cx="18.700" cy="8" r="1.700" /><circle cx="23.500" cy="19.500" r="5" /><path d="M23.500 17.200v4.600M21.200 19.500h4.600" /></svg><small>{t("Drop a PNG or SVG here")}</small>{/if}
        </div>
        <button class="choose" onclick={choose}>{icon.image ? t("Choose Another…") : t("Choose Image…")}</button>
        <p class={{ failed }}>{failed ? t("That file isn't a picture Cra can read.") : (icon.image ? tints.get(icon.image)?.one : undefined) ?? icon.tinted ? t("Drawn in the theme's colour, as the symbols are.") : t("Shown in full colour when the space is open, in the theme's colour when it isn't.")}</p>
      </div>
    {/if}
    {#if group}<div class="look"><div class="tabs" role="radiogroup" aria-label={t("Icon")}>
      {#each [["logo", t("Tab's Logo")], ["folder", t("Folder")]] as [look, name] (look)}<button role="radio" aria-checked={group === look} onclick={() => { send({ do: "setIcon", id, title: look }); close(); }}>{name}</button>{/each}
    </div></div>
    {:else if replaces !== undefined}<div class="look"><div class="tabs" role="radiogroup" aria-label={t("Icon")}>
      {#each [[false, t("Inside Folder")], [true, t("Replace Folder")]] as const as [on, name] (name)}<button role="radio" aria-checked={replaces === on} onclick={() => send({ do: "tintIcon", id, on })}>{name}</button>{/each}
    </div></div>{/if}
  </div>
  {#if strip}<div class="tones" role="group" aria-label={everyEmoji.find(([e]) => e === strip!.of)?.[1]} style:left="{Math.max(8, Math.min(strip.x - 99, innerWidth - 206))}px" style:top="{strip.y + 8}px" style:--arrow="{strip.x - Math.max(8, Math.min(strip.x - 99, innerWidth - 206))}px" style:transform-origin="var(--arrow) -8px" in:unfold|global out:fold|global>
    {#each strip.tones as tone (tone)}<button class={{ current: tone === icon.emoji }} aria-label={tone} onclick={() => pick({ emoji: tone })}><span>{tone}</span></button>{/each}
  </div>{/if}
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .popover { --body: light-dark(#f3f3f3, #2c2c2e); --edge: light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.2)); --soft: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); --fill: light-dark(#000, #fff);
    position: absolute; display: flex; flex-direction: column; width: 272px; height: 272px; border-radius: 12px; font-size: 13px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: var(--body);
    filter: drop-shadow(0 0 0.5px var(--edge)) drop-shadow(0 6px 14px rgb(0 0 0 / 0.25)); }
  .popover.group { height: 312px; }
  .look { display: grid; place-items: center; box-sizing: border-box; flex: none; height: 40px; border-top: 1px solid color-mix(in srgb, var(--fill) 10%, transparent); }
  .look .tabs { width: 220px; }
  .popover::before { content: ""; position: absolute; left: calc(var(--arrow) - 11px); bottom: 100%; width: 22px; height: 11px; background: var(--body); clip-path: polygon(50% 0, 100% 100%, 0 100%); }
  .popover.up::before { bottom: auto; top: 100%; rotate: 180deg; }
  .top { display: flex; justify-content: center; align-items: center; gap: 14px; flex: none; padding-top: 13.5px; }
  .tabs { display: flex; padding: 1px; border-radius: 6px; background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .tabs button { flex: 1; height: 20px; border-radius: 5px; text-align: center; }
  .tabs [aria-checked=true] { background: light-dark(#fff, rgb(255 255 255 / 0.25)); box-shadow: 0 1px 1px rgb(0 0 0 / 0.12); }
  .bin { display: grid; place-items: center; width: 18px; height: 22px; }
  .search { display: flex; align-items: center; gap: 5px; flex: 1; min-width: 0; box-sizing: border-box; height: 27px; padding: 0 8px; border-radius: 8px; color: var(--soft); background: color-mix(in srgb, var(--fill) 7%, transparent); }
  .popover > .search { flex: none; margin: 9.5px 8px 0; }
  .search:focus-within { box-shadow: inset 0 0 0 3px light-dark(rgb(0 122 255 / 0.75), rgb(10 132 255 / 0.75)); }
  input:not([type]) { flex: 1; min-width: 0; border: 0; outline: 0; background: none; color: var(--fill); font: 13px var(--font); user-select: text; }
  .find { display: flex; align-items: center; gap: 4px; margin: 9.5px 8px 0; }
  .scope { position: relative; display: grid; place-items: center; flex: none; width: 27px; height: 27px; border-radius: 6px; color: var(--soft); }
  .scope:hover, .scope:focus-within { background: color-mix(in srgb, var(--fill) 8%, transparent); }
  select { position: absolute; inset: 0; width: 100%; opacity: 0; font: 13px var(--font); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  .grid { display: grid; grid-template-columns: repeat(8, 31px); align-content: start; flex: 1; min-height: 0; overflow-y: auto; padding: 0 11px; margin-top: 8.5px; scrollbar-width: none; }
  .symbols { margin-top: 0; padding-block: 8px; }
  .grid button { display: grid; place-items: center; width: 31px; height: 31px; content-visibility: auto; }
  .emoji button { height: 31.5px; }
  .grid span { display: grid; place-items: center; width: 29px; height: 29px; border-radius: 5px; }
  .emoji span { width: 27.5px; height: 27.5px; font-size: 21px; line-height: 1; }
  .grid button:hover span { background: color-mix(in srgb, var(--fill) 10%, transparent); }
  .emoji button:hover span { background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .grid .current span, .grid .current:hover span { background: color-mix(in srgb, var(--fill) 16%, transparent); }
  .grid p { grid-column: 1 / -1; margin: 60px 0; text-align: center; color: var(--soft); }
  /* [EmojiToneStrip] 198 × 37, six cells 32 wide, in a popover under the emoji. */
  .tones { --body: light-dark(#f3f3f3, #2c2c2e); --edge: light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.2)); --fill: light-dark(#000, #fff); position: absolute; display: flex; box-sizing: border-box; width: 198px; height: 37px; padding: 0 3px; border-radius: 10px; background: var(--body);
    filter: drop-shadow(0 0 0.5px var(--edge)) drop-shadow(0 4px 10px rgb(0 0 0 / 0.25)); }
  .tones::before { content: ""; position: absolute; left: calc(var(--arrow) - 8px); bottom: 100%; width: 16px; height: 8px; background: var(--body); clip-path: polygon(50% 0, 100% 100%, 0 100%); }
  .tones button { display: grid; place-items: center; width: 32px; height: 37px; }
  .tones span { display: grid; place-items: center; width: 27.5px; height: 27.5px; border-radius: 5px; font-size: 21px; line-height: 1; }
  .tones button:hover span { background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .tones .current span, .tones .current:hover span { background: color-mix(in srgb, var(--fill) 16%, transparent); }
  .bar { display: flex; flex: none; margin: 0 11px; padding-bottom: 4px; border-top: 1px solid color-mix(in srgb, var(--fill) 10%, transparent); }
  .bar button { display: grid; place-items: center; width: 31px; height: 30px; color: var(--soft); }
  .image { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 12px; flex: 1; padding-top: 6px; }
  .drop { display: grid; place-items: center; align-content: center; gap: 6px; box-sizing: border-box; width: 120px; height: 120px; border: 1px solid color-mix(in srgb, var(--fill) 25%, transparent); border-radius: 12px; color: var(--soft); background: color-mix(in srgb, var(--fill) 5%, transparent); }
  .drop.empty { border-style: dashed; }
  .drop.over { border: 2px solid light-dark(#007aff, #0a84ff); }
  small { padding: 0 8px; font-size: 12px; text-align: center; }
  .choose { height: 22px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--edge), 0 1px 1px rgb(0 0 0 / 0.08); }
  .image p { margin: 0; padding: 0 16px; font-size: 11px; text-align: center; color: var(--soft); }
  .image .failed { color: light-dark(#ff3b30, #ff453a); }
</style>

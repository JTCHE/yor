<!-- Arc's Create a Space page, in the sidebar's column [SpaceCreationView, SpaceCreationLayout, SpaceCreationAnimation]: a draft the shell
     keeps, which becomes a space once Create Space has played. -->
<script lang="ts">
  import { quadOut } from "svelte/easing";
  import { t } from "./l10n";
  import type { Command, NewSpace, Profile, Space } from "./host";
  import { tip } from "./hangs";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import { moves, spaceMs } from "./motion";
  import look from "./newSpace.json";
  import { colours } from "./palette";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { settling } from "./swipe";

  let { page, space, profiles, width, top, pull = 0, held = false, theming = false, send, open, pick }: { page: NewSpace; space: Space; profiles: Profile[]; width: number; /** Where the sidebar's own row ends. */ top: string;
    /** How far out two fingers have it. */ pull?: number; held?: boolean; /** The theme's editor is open beside it. */ theming?: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void; pick: (icon: { id: string; at: string }) => void } = $props();
  const does = (title: Extract<Command, { do: "newSpace" }>["title"], more: { text?: string } = {}) => send({ do: "newSpace", title, ...more });
  const cancel = () => send({ do: "cancelSpace" });
  const density = $derived(look.widths.findLast((d) => width <= d.upTo) ?? look.widths[0]!);
  const picks = $derived(!!page.emoji || !!page.symbol || !!page.image);
  const engine = $derived(page.engines.find((e) => e.keyword === page.engine)?.name ?? page.usual);

  // The search engine's pill goes under its label where it has no room beside it [pillFits].
  let label = $state(0), pill = $state(0);
  const row = $derived(width - 2 * look.inset), trailing = look.infoInset + look.infoSide + 8;
  const stacked = $derived(density.stacks || (label > 0 && density.label + label + look.pillGap + pill + 28 + trailing > row));

  // svelte-ignore state_referenced_locally
  let name = $state(page.name);
  let field = $state<HTMLInputElement>();
  /** The menu it came from gives the keys back to the page as it goes: the name asks for them. */
  $effect(() => {
    void [page.emoji, page.symbol, page.image];
    field?.focus();
    const asks = [0, 60, 200].map((ms) => setTimeout(() => { if (!document.hasFocus()) send({ do: "takeKeys" }); }, ms));
    return () => asks.forEach(clearTimeout);
  });
  function key(event: KeyboardEvent) {
    event.stopPropagation();
    if (event.isComposing) return;
    if (event.key === "Escape") cancel(); else if (event.key === "Enter" && event.target === field) does("create");
  }

  const menuAt = (event: MouseEvent, items: MenuItem[]) => {
    const at = (event.currentTarget as HTMLElement).closest(".row")!.querySelector(".pill")!.getBoundingClientRect();
    open(items, at.x, at.bottom + 4);
  };
  const pickProfile = (event: MouseEvent) => menuAt(event, [
    ...profiles.map((p): MenuItem => ({ title: p.name, on: p.id === page.profile, run: { do: "newSpace", title: "profile", ...(p.id ? { id: p.id } : {}) } })), "line",
    { title: t("New Profile…"), run: { do: "profileDialog", on: true } }]);
  const pickEngine = (event: MouseEvent) => menuAt(event, [
    { title: page.usual, on: !page.engine, run: { do: "newSpace", title: "engine" } }, "line",
    ...page.engines.map((e): MenuItem => ({ title: e.name, on: e.keyword === page.engine, run: { do: "newSpace", title: "engine", keyword: e.keyword } }))]);

  /** From the right, on the spring a space settles on; out the same way at once, from where the fingers left it. */
  const slid = (by: number) => `translate: ${by * 100}% 0; clip-path: inset(0 ${by * 100}% 0 0)`;
  const enter = (_: Element) => ({ duration: moves() ? spaceMs : 0, css: (_t: number, u: number) => slid(settling(1, 0, ((1 - u) * spaceMs) / 1000)) });
  const leave = (_: Element) => ({ duration: moves() && !played ? 120 : 0, easing: quadOut, css: (at: number, u: number) => `${slid(pull + (1 - pull) * u)}; opacity: ${at}` });

  let node = $state<HTMLElement>(), picture = $state<HTMLElement>(), card = $state<HTMLElement>();
  let played = false;
  $effect(() => {
    if (!page.making || played || !node) return;
    played = true;
    field?.blur();
    if (!moves()) { does("made"); return; }
    const ms = look.done * 1000, down = node.clientHeight / 2 + look.cardDown - (look.pictureTop + look.pictureHeight / 2);
    const face = (down: number, turn: number, x: number, y: number) => `translateY(${down}px) perspective(${look.perspective}px) rotateX(${turn}rad) scale(${x}, ${y})`;
    const plays = [...node.querySelectorAll<HTMLElement>("[data-leaves]")].flatMap((part) => {
      const from = part.dataset.leaves!, delay = 1000 * (look.leaves[from as keyof typeof look.leaves] ?? 0), eases = { delay, easing: "ease-in-out", fill: "both" as const };
      return [part.animate({ opacity: [1, 0] }, { ...eases, duration: look.fade * 1000 }), ...(from === "foot" ? [] : [part.animate({ translate: ["0 0", `0 ${look.slide}px`] }, { ...eases, duration: look.slideTime * 1000 })])];
    });
    plays.push(picture!.animate(look.frames.map(([p, turn, x, height, opacity]) => ({ transform: face(down * p!, turn!, x!, height! / look.pictureHeight), opacity })), { duration: ms, fill: "forwards" }));
    plays.push(card!.animate(look.frames.map(([p, turn, , , , x, height, opacity, glow]) => ({ transform: face(-down * (1 - p!), turn! - Math.PI, x!, height! / look.cardHeight), opacity,
      boxShadow: `0 0 ${2 * Math.max(0, glow!)}px rgb(255 255 255 / ${glow! < 0 ? 0 : 0.9})` })), { duration: ms, fill: "forwards" }));
    const ends = setTimeout(() => does("made"), ms);
    return () => { clearTimeout(ends); plays.forEach((p) => p.cancel()); };
  });
</script>

<svelte:window onkeydown={(e) => { if (page.making && e.key === "Escape") cancel(); }} />

{#snippet info(says: string, note: string)}<i class="info" role="img" aria-label={says} {@attach tip(() => ({ text: note, ms: 50 }))}><svg width={look.infoSide} height={look.infoSide} viewBox="0 0 12.5 12.500" fill="none" stroke="currentColor" stroke-width="1.300" stroke-linecap="round" aria-hidden="true"><circle cx="6.250" cy="6.250" r="5.500" /><path d="M5.300 5.700h1.100v3.200M5.100 9h2.500" stroke-width="1.100" /><path d="M6.200 3.600h.01" stroke-width="1.600" /></svg></i>{/snippet}
{#snippet end()}<Icon name="chevron" size={11} line={1.6} />{/snippet}

<div class={["page", { wide: density.glyphs, held, making: page.making }]} role="dialog" tabindex="-1" aria-label={t("Create a Space")} bind:this={node} in:enter out:leave onkeydown={key} style:top={top} style:color-scheme={space.palette.dark ? "dark" : "light"}
  style="{colours(space)}; --label: {density.label}px{pull ? `; ${slid(pull)}` : ""}" onpointerdown={(e) => { if (theming && !(e.target as Element).closest("button")) send({ do: "closeTheme" }); }}>
  <div class="picture" bind:this={picture} aria-hidden="true"><i>🌴</i><i>📚</i><i>💻</i></div>
  <h2 data-leaves="title">{t("Create a Space")}</h2>
  <p data-leaves="subtitle">{density.glyphs ? t("Separate your tabs for life,\nwork, projects, and more.") : t("Separate your tabs for life, work, projects, and more.")}</p>
  <div class="field" data-leaves="field">
    <button class={["icon", { none: !picks }]} data-icon="sidebar {page.id}" aria-label={t("Choose Icon")} onclick={() => pick({ id: page.id, at: "sidebar" })}>
      {#if picks}<SpaceIcon icon={page} size={14} picture={16} />{:else}<svg width={look.iconSide} height={look.iconSide} viewBox="0 0 18 18" fill="none" stroke="currentColor" aria-hidden="true"><rect x="0.500" y="0.500" width="17" height="17" rx={look.iconCorner} stroke-dasharray={look.iconDash} stroke-dashoffset={look.iconDash / 2} />
        <path d="M5.750 9h6.500M9 5.750v6.500" stroke-width="1.500" stroke-linecap="round" /></svg>{/if}</button>
    <input bind:this={field} bind:value={name} oninput={() => does("name", { text: name })} aria-label={t("Name of the space")} placeholder={t("Space name...")} spellcheck="false" autocomplete="off" />
  </div>
  <div class={["row", { stacked: density.stacks }]} data-leaves="profile">
    <button class="face" aria-label={t("Profile")} aria-haspopup="menu" onclick={pickProfile}></button>
    {#if density.glyphs}<svg class="glyph" width="16" height="16" viewBox="1.400 1.400 11.200 11.200" fill="none" stroke="currentColor" stroke-linecap="round" aria-hidden="true"><path d="M5.250 3.750v2.500M8.750 3.750v2.500" stroke-width="1.500" /><path d="M4.100 9.600q2.900 1.600 5.800 0" stroke-width="1.350" /></svg>{/if}
    <span>{t("Profile")}</span><b class="pill"><span>{page.profileName}</span>{@render end()}</b>{@render info(t("About Profiles"), t("Profiles make your Spaces truly separate with their own logins, cookies and site data. Spaces with the same Profile share them."))}
  </div>
  <div class="row" data-leaves="theme">
    <button class="face" aria-label={t("Choose a Theme")} aria-expanded={theming} onclick={() => does("theme")}></button>
    {#if density.glyphs}<svg class="glyph" width="16" height="16" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M13.900 1.900c.6.500.4 1.100 0 1.700L9.400 9.900 6.700 7.400l5.700-5.400c.5-.5 1-.6 1.500-.1ZM5.900 8.100l2.700 2.500c.3 2-1.300 3.500-3.600 3.500-1.300 0-2.400-.4-3-.9 1-.3 1.300-1 1.400-2.200.1-1.600 1.100-2.700 2.500-2.900Z" /></svg>{/if}
    <span>{t("Choose a Theme")}</span>
  </div>
  <div class={["row", { stacked }]} data-leaves="theme">
    <button class="face" aria-label={t("Search Engine")} aria-haspopup="menu" onclick={pickEngine}></button>
    {#if density.glyphs}<i class="glyph"><Icon name="search" size={15} line={2} /></i>{/if}
    <span bind:offsetWidth={label}>{t("Search Engine")}</span><b class="pill"><span bind:offsetWidth={pill}>{engine}</span>{@render end()}</b>{@render info(t("About the search engine"), t("Searches from the command bar in this space go here. Default follows Settings."))}
  </div>
  <footer data-leaves="foot">
    <button class="create" disabled={!page.ready} style:--fill={page.button} onclick={() => does("create")}>{t("Create Space")}</button>
    <button class="cancel" onclick={cancel}>{t("Cancel")}</button>
  </footer>
  <div class="card" bind:this={card} aria-hidden="true">{#if picks}<SpaceIcon icon={page} size={32} picture={40} />{/if}</div>
</div>

<style>
  /* [SpaceCreationLayout] from the sidebar's own row to its dock. */
  .page { outline: 0; position: absolute; z-index: 1; inset: 0 0 50px; display: flex; flex-direction: column; padding: 0 13.5px; overflow: hidden auto; scrollbar-width: none; color: var(--ink);
    transition: translate 0.275s, clip-path 0.275s; transition-timing-function: linear(0, 0.157, 0.41, 0.622, 0.771, 0.865, 0.923, 0.957, 0.976, 0.987, 0.993, 0.996, 1); }
  .held { transition: none; }
  .making { pointer-events: none; }
  .picture { position: relative; flex: none; align-self: center; width: 66px; height: 42px; margin-top: 37px; }
  .picture i { position: absolute; left: 3.5px; top: 4px; display: grid; place-items: center; width: 28px; height: 36px; border-radius: 3.25px; background: #fff; box-shadow: 0 1px 4px rgb(0 0 0 / 0.2); font-size: 19.5px; font-style: normal; rotate: -0.24rad; }
  .picture i:nth-child(2) { left: 34.5px; rotate: 0.24rad; }
  .picture i:nth-child(3) { left: 17px; top: 0.5px; width: 32px; height: 40px; rotate: none; }
  h2 { flex: none; height: 22px; margin: 17px 0 0; font-size: 17px; line-height: 22px; font-weight: 600; text-align: center; white-space: nowrap; }
  p { flex: none; margin: 9px 0 32px; font-size: 14px; line-height: 17px; text-align: center; opacity: 0.92; }
  .wide p { white-space: pre-line; }
  .field, .row { position: relative; display: flex; align-items: center; flex: none; border-radius: 6px; font-weight: 600; font-size: 13px; }
  .field { height: 36px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.06)); }
  .icon { position: absolute; left: 8px; display: grid; place-items: center; width: 18px; height: 18px; border-radius: 3px; font-size: 14px; }
  .icon.none { color: light-dark(rgb(0 0 0 / 0.4), rgb(255 255 255 / 0.55)); }
  .icon.none:hover { background: color-mix(in srgb, currentColor 18%, transparent); }
  input { width: 100%; height: 100%; padding: 0 8px 0 32.5px; border: 0; outline: 0; background: none; color: light-dark(rgb(0 0 0 / 0.85), var(--ink)); font: inherit; user-select: text; }
  input::placeholder { color: light-dark(rgb(0 0 0 / 0.4), rgb(255 255 255 / 0.55)); }
  .row { height: 37px; margin-top: 7px; padding: 0 9.5px 0 var(--label); background: light-dark(rgb(0 0 0 / 0.055), rgb(255 255 255 / 0.08)); }
  .field + .row { margin-top: 6px; }
  .row:hover { background: light-dark(rgb(0 0 0 / 0.09), rgb(255 255 255 / 0.12)); }
  .row:active { opacity: 0.7; background: light-dark(rgb(0 0 0 / 0.055), rgb(255 255 255 / 0.08)); }
  .face { position: absolute; inset: 0; border-radius: inherit; }
  .row > :not(.face, .info) { pointer-events: none; }
  .row > span { flex: none; max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .glyph { position: absolute; left: 9px; display: grid; place-items: center; width: 16px; height: 16px; opacity: 0.55; }
  .pill { display: flex; align-items: center; gap: 2px; min-width: 0; height: 22px; margin-left: 5.5px; padding: 0 9px 0 6px; border-radius: 11px; background: light-dark(rgb(0 0 0 / 0.09), rgb(255 255 255 / 0.14)); font-size: 11px; font-weight: 600; }
  .pill span { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .pill :global(svg) { flex: none; }
  .info { position: relative; flex: none; width: 12.5px; height: 12.5px; margin-left: auto; opacity: 0.85; }
  .info :global(svg) { display: block; }
  /* [SpaceCreationLayout.Density] the pill under its label, as wide as the row. */
  .stacked { height: 60px; align-items: start; padding-top: 7px; }
  .stacked > span { line-height: 18px; }
  .stacked .glyph { top: 8px; }
  .stacked .info { margin: 3px 0 0 7px; }
  .stacked .pill { position: absolute; left: 8px; right: 8px; top: 29px; height: 23px; margin: 0; }
  .stacked .pill span { flex: 1; }
  footer { flex: none; margin-top: auto; padding-top: 12px; text-align: center; }
  .create { width: 100%; text-align: center; height: 35.5px; border-radius: 8px; background: var(--fill); color: #fff; font-size: 12.5px; font-weight: 600; }
  .create:disabled { background: color-mix(in srgb, var(--fill) 42%, transparent); color: rgb(255 255 255 / 0.45); }
  .create:active:not(:disabled) { scale: 0.98; }
  .cancel { height: 20px; margin: 12.5px 0 14px; font-size: 12px; font-weight: 500; opacity: 0.6; }
  .card { position: absolute; left: calc(50% - 32px); top: calc(50% - 26.5px); display: grid; place-items: center; width: 64px; height: 80px; border-radius: 6px; background: #fff; color: #000; font-size: 40px; opacity: 0; outline: 0.5px solid rgb(0 0 0 / 0.14); outline-offset: -0.5px; pointer-events: none; }
</style>

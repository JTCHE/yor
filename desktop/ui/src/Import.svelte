<!-- The import window (UI/Onboarding/ImportFlowViews.swift, OnboardingSteps.swift), 928 × 544, over the browser window. -->
<script lang="ts">
  import { plural, t } from "./l10n";
  import { fly, scale } from "svelte/transition";
  import type { Command, ImportState } from "./host";
  import mark from "../../brand/yor-mark.svg?url";
  import ImportArt from "./ImportArt.svelte";
  import Intro from "./Intro.svelte";
  import { moves } from "./motion";
  import Glyph, { type GlyphName } from "./ImportGlyph.svelte";

  let { state: s, windowed = false, send }: { /** It has a window of its own, which it fills. */ windowed?: boolean; state: ImportState; send: (c: Command) => void } = $props();
  const act = (title: string, more: { url?: string; name?: string; n?: number; on?: boolean } = {}) => send({ do: "importing", title, ...more });
  const logos = import.meta.glob<string>("../../../resources/browsers/*.png", { eager: true, import: "default", query: "?url" });
  const logo = (id: string) => Object.entries(logos).find(([path]) => path.endsWith(`/${id}.png`))?.[1];
  const first = $derived(s.onboarding);
  /** The intro over the cover, and how far the cover's own parts have come in meanwhile. */
  const intro = $derived(!!first?.intro && moves());
  let cover = $state.raw({ mark: 0, title: 0, body: 0, button: 0 });
  $effect(() => { if (first?.intro && !moves()) act("introOver"); });
  const reveal = (v: number) => (intro ? `opacity: ${v}; transform: translateY(${8 * (1 - v)}px)` : "");
  const order = ["cover", "defaultBrowser", "privacy", "source", "unlock", "file", "spaces", "extensions", "progress", "result", "pins", "personalize", "outro"];
  let wide = $state(1240), high = $state(800);
  const fit = $derived(windowed ? Math.min(wide / 928, high / 544) : Math.min(1, (wide - 16) / 928, (high - 16) / 544));
  /** Where the steps slide: on to the left, back to the right. */
  let last = 0, way = $state(1);
  $effect.pre(() => { const now = order.indexOf(s.step); if (now !== last) way = now > last ? 1 : -1; last = now; });
  const closes = $derived(!first && (s.step !== "progress" || s.finished));
  const compact = $derived(s.tiles.length > 6);
  let skipped = $state<string>(), over = $state(false), chooser = $state<HTMLInputElement>();
  const read = async (file?: File) => { if (file) act("file", { name: file.name, url: await file.text() }); };
  const tileGlyph: Record<string, GlyphName> = { spaces: "spaces", tabs: "pin", favorites: "star", archive: "archive", passwords: "key", cookies: "person", extensions: "puzzle", settings: "gear" };
  const focus = (node: HTMLElement): void => { node.focus(); };
  const key = (e: KeyboardEvent) => {
    if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); if (skipped) skipped = undefined; else if (closes) act("close"); }
    else if (e.key === "Enter" && !(e.target as HTMLElement).closest?.("button, [role=checkbox], [role=radio]") && s.ready && !intro) { e.preventDefault(); e.stopPropagation(); act("next"); }
  };
  // Windows opens what is the person's without asking; a keyring asks.
  const windows = navigator.userAgent.includes("Windows");
  const title = $derived(s.step === "source" ? t("Import now to get connected") : s.step === "unlock" ? t("Unlock your data for import")
    : s.step === "file" ? (s.takes === "md" ? t("Import Arc's exported file") : s.takes === "html" ? t("Import a bookmarks file") : t("Import %@ passwords", s.name)) : s.step === "spaces" ? t("Select spaces to import") : s.step === "extensions" ? t("Import your extensions") : s.step === "pins" ? t("Keep your favorites handy") : s.step === "personalize" ? t("Make it yours")
    : s.finished ? t("Imported from %@", s.name) : t("Importing from %@", s.name));
  const subtitle = $derived(s.step === "source" ? t("Import once and stay in your flow. Your spaces, tabs, folders and passwords come with you.")
    : s.step === "unlock" ? (windows ? t("Some data is encrypted. Windows opens it for you, and it goes straight into Cra.") : s.profiles.length > 1 ? t("Some data is encrypted, so your keyring may ask for your password to open the selected profiles.")
      : t("Some data is encrypted, so your keyring may ask for your password to bring it securely into Cra."))
    : s.step === "file" ? (s.takes === "md" ? t("Drop what Arc's Settings ▸ Advanced ▸ Export Data saved. It doesn't set favorites apart, so all tabs come pinned.")
      : s.takes === "html" ? t("Export your bookmarks as an HTML file from any browser, then drop the file here. Only bookmarks come over.")
      : s.kept ? t("%@ To bring its passwords, in %@, open Settings ▸ Passwords ▸ ⋯ ▸ Export Passwords, then drop the file here.", s.kept, s.name)
      : t("In %@, open Settings ▸ Passwords ▸ ⋯ ▸ Export Passwords, then drop the file here.", s.name))
    : s.step === "extensions" ? t("Pick your essentials. Their pages in the Chrome Web Store come in a folder, for you to add each to Cra.")
    : s.step === "pins" ? t("Pin the apps you use most so they're always a click away in Cra.") : s.step === "personalize" ? t("Pick the theme color and layout that feel right for you.")
    : s.takes === "md" ? t("Each space comes as a new one, with its folders. A tab gets its title and icon once you open it.")
    : s.takes === "html" ? t("Your bookmarks come over as one space, with their folders.") : t("We'll import your %@ spaces, tabs, and folders to Cra.", s.name));
</script>

<svelte:window bind:innerWidth={wide} bind:innerHeight={high} onkeydowncapture={key} />

{#snippet box(on: boolean)}<i class={["box", { on }]}>{#if on}<Glyph name="check" size={10} />{/if}</i>{/snippet}
{#snippet next(label: string, wide = true)}<button class={["main", { wide }]} disabled={!s.ready} onclick={() => act("next")}>{label}<Glyph name="return" size={12} /></button>{/snippet}
{#snippet pair(label: string)}<div class="buttons"><button class="skip" onclick={() => act("skip")}>{t("Skip")}</button>{@render next(label, false)}</div>{/snippet}
{#snippet row(on: boolean, toggle: () => void, name: string, detail: string, glyph?: GlyphName, emoji?: string, point?: () => void)}
  <button class="row" role="checkbox" aria-checked={on} onclick={toggle} onpointerenter={point}>
    <span class="mark">{#if glyph}<Glyph name={glyph} size={16} />{:else if emoji}{emoji}{:else}<i class="plain"></i>{/if}</span><span class="fill"><b>{name}</b><small>{detail}</small></span>{@render box(on)}
  </button>
{/snippet}

{#snippet tick(on: boolean, name: string, label: string, detail: string, glyph?: GlyphName, disabled = false)}
  <button class="row" role="checkbox" aria-checked={on} {disabled} onclick={() => act(name, { on: !on })}>
    {#if glyph}<span class="mark"><Glyph name={glyph} size={16} /></span>{/if}<span class="fill"><b>{label}</b><small>{detail}</small></span>{@render box(on)}
  </button>
{/snippet}

<div class={["veil", { first, windowed }]} role="presentation" style:background={windowed ? undefined : first?.palette.ground}>
  <div class="window" role="dialog" aria-label={t("Import")} tabindex="-1" style:zoom={fit} {@attach focus}>
    {#if s.step !== "outro"}<ImportArt state={s} {send} />{/if}
    {#key s.step}
      <section class={{ outro: s.step === "outro" }} in:fly={{ x: 16 * way, duration: moves() ? 280 : 0 }} out:fly={{ x: -16 * way, duration: moves() ? 280 : 0 }}>
        {#if ["unlock", "file", "spaces", "extensions"].includes(s.step)}<button class="back" onclick={() => act("back")}><Glyph name="back" size={11} />{t("Back")}</button>{/if}
        {#if !["result", "cover", "defaultBrowser", "privacy", "outro"].includes(s.step)}<h1>{title}</h1>{/if}
        {#if !["progress", "result", "cover", "defaultBrowser", "privacy", "outro"].includes(s.step)}<p class="subtitle">{subtitle}</p>{/if}

        {#if s.step === "source"}
          <div class="list tall"><div class="cards" role="radiogroup" aria-label={t("Browser")}>
            {#each s.browsers as b (b.id)}
              {const picked = $derived(b.id === s.browser)}
              {const file = $derived(b.id === "bookmarks-file"), arc = $derived(b.id === "arc-file")}
              <button class={["card", { picked }]} role="radio" aria-checked={picked} aria-label={b.name} disabled={!b.here} onclick={() => act("pick", { url: b.id })} ondblclick={() => { if (s.ready) act("next"); }}>
                {#if file}<span class="logo sheet"><Glyph name="bookmark" size={26} /></span>{:else}<img class="logo" src={logo(arc ? "arc" : b.id)} alt="" />{/if}
                <span class="name"><b>{file ? t("Bookmarks") : arc ? t("Arc's file") : b.name}</b>
                  {#if file}<small>{t("An HTML file")}</small>{:else if arc}<small>{t("An .md file")}</small>{:else if !b.here}<small>{t("Not on this computer")}</small>
                  {:else if picked && s.spaces.length}<small class="count">{t("%@ of %@", s.spaces.filter((x) => x.on).length, plural("%lld spaces", "%lld space", s.spaces.length))}</small>{/if}</span>
                {#if b.here}<i class={["dot", { on: picked }]}></i>{/if}
              </button>
            {/each}
          </div></div>
          {#if s.problem}<p class="problem" role="alert">{s.problem}</p>{/if}
          {#if first}{@render pair(t("Continue"))}{:else}{@render next(t("Continue"))}{/if}
        {:else if s.step === "cover"}
          <div class="pitch">
            <img src={mark} alt="" width="56" height="56" style:opacity={intro ? cover.mark : 1} />
            <h1 style={reveal(cover.title)}>{t("A calmer way")}<br />{t("to browse")}</h1>
            <p style={reveal(cover.body)}>{t("Cra is a browser with a sidebar instead of a tab strip. Spaces, pinned tabs, a command bar that learns, and an archive that tidies up after you.")}</p>
          </div>
          <div class="start" style={reveal(cover.button)} inert={intro}>{@render next(t("Get Started"), false)}</div>
        {:else if s.step === "defaultBrowser" && first}
          <h1 class="two">{t("Fast, secure, and packed with all your browser essentials")}</h1>
          <div class="list still">
            {@render tick(first.isDefault || first.setDefault, "setDefault", t("Set Cra as default browser"), first.isDefault ? t("Cra already opens your links") : t("Open links and web pages in Cra by default"), undefined, first.isDefault)}
            {@render tick(first.atLogin, "atLogin", t("Open Cra at login"), t("Automatically open Cra when you sign in"))}
          </div>
          {@render pair(t("Continue"))}
        {:else if s.step === "privacy" && first}
          <h1 class="two high">{t("Privacy in Cra,")}<br />{t("you're in control")}</h1>
          <p class="subtitle low">{t("Cra works fully signed out. Your spaces, tabs and archive are plain files on this computer.")}</p>
          <div class="list still">
            {@render tick(first.blocking === "standard", "standard", t("Standard ad blocking"), t("Well-known ads and trackers. Rarely breaks a page."), "hand")}
            {@render tick(first.blocking === "strict", "strict", t("Strict ad blocking"), t("Catches more. A page may break now and then."), "handOpen")}
          </div>
          {@render next(t("Continue"))}
        {:else if s.step === "pins" && first}
          <div class="list pinning"><div class="pins">{#each first.pins as p (p.host)}
            <button class={["pin", { on: p.on }]} role="checkbox" aria-checked={p.on} aria-label={p.name} onclick={() => act("pin", { url: p.host, on: !p.on })}>
              <span>{#if p.icon}<img src={p.icon} alt="" width="26" height="26" />{:else}<Glyph name="globe" size={22} />{/if}</span><b>{p.name}</b>
              {#if p.on}<i><Glyph name="done" size={14} /></i>{/if}
            </button>
          {/each}</div></div>
          {const count = $derived(first.pins.filter((p) => p.on).length)}
          {@render next(count ? t("Pin %@", count) : t("Skip"))}
        {:else if s.step === "personalize" && first}
          <div class="swatches" role="radiogroup" aria-label={t("Theme color")}>{#each first.swatches as [one, two], n (n)}
            <button class={{ on: n === first.swatch }} role="radio" aria-checked={n === first.swatch} aria-label={t("Color %@", n + 1)} style:background="linear-gradient(135deg, {one}, {two})" onclick={() => act("swatch", { n })}>
              {#if n === first.swatch}<Glyph name="check" size={14} />{/if}</button>
          {/each}</div>
          <p class="where">{t("Choose where the address bar goes:")}</p>
          <div class="layouts" role="radiogroup" aria-label={t("Address bar")}>{#each first.layouts as l (l.id)}
            <button role="radio" aria-checked={l.id === first.layout} aria-label={t("%@: the address bar %@", l.title, l.detail.toLowerCase())} onclick={() => act("layout", { url: l.id })}>
              <svg width="214" height="167.500" viewBox="0 0 230 180" aria-hidden="true">
                {#if l.id === first.layout}<rect x="1.500" y="1.500" width="227" height="177" rx="13.500" fill="none" stroke="var(--pickRing)" stroke-width="3" />{/if}
                <rect x="5" y="5" width="220" height="170" rx="10" fill="var(--artWindow)" />
                {#each ["#ff5f57", "#febc2e", "#28c840"] as light, i (i)}<circle cx={15.5 + i * 8.5} cy="16.500" r="2.500" fill={light} />{/each}
                {#each [0, 1, 2] as i (i)}<rect x="10" y={27 + i * 19} width="54" height="14" rx="4.500" fill={i === 0 && l.id === "sidebar" ? "var(--artAccent)" : "var(--artRow)"} />{/each}
                <rect x="70" y="10" width="150" height="160" rx="6" fill="var(--artPane)" />
                {#if l.id === "toolbar"}<rect x="78" y="15.500" width="70" height="7" rx="3" fill="var(--artAccent)" /><rect x="70" y="28" width="150" height="1" fill="var(--rowLine)" />{/if}
              </svg>{l.title}
            </button>
          {/each}</div>
          {@render next(t("Continue"))}
        {:else if s.step === "outro"}
          <div class="end-of-it"><img src={mark} alt="" width="76" height="76" /><h1>{t("Welcome to your new")}<br />{t("home on the internet")}</h1><div>{@render next(t("Start browsing"), false)}</div></div>
        {:else if s.step === "unlock"}
          {#if s.profiles.length > 1}
            <div class="list">{#each s.profiles as p (p.id)}{@render row(p.on, () => act("profile", { url: p.id, on: !p.on }), p.name, t("Passwords and sign-ins"), "profile")}{/each}</div>
          {:else}<div class="row alone"><span class="mark"><Glyph name="key" size={16} /></span><span class="fill"><b>{t("Passwords and sign-ins")}</b><small>{t("So you don't have to enter all your passwords again")}</small></span></div>{/if}
          {#if s.problem}<p class="problem" role="alert">{s.problem}</p>{/if}
          {@render pair(s.busy ? (windows ? t("Reading…") : t("Waiting for password")) : t("Continue"))}
        {:else if s.step === "file"}
          <div class="drop">
            <input type="file" accept={s.takes === "md" ? ".md,.markdown,.txt" : `.${s.takes}`} hidden bind:this={chooser} onchange={(e) => { void read(e.currentTarget.files?.[0]); e.currentTarget.value = ""; }} />
            <div class={["well", { over, has: s.file }]} role="group" aria-label={t("File")} ondragover={(e) => { e.preventDefault(); over = true; }} ondragleave={() => (over = false)}
              ondrop={(e) => { e.preventDefault(); over = false; void read(e.dataTransfer?.files[0]); }}>
              {#if s.busy}<i class="spinner"></i><span class="dim">{t("Reading…")}</span>
              {:else if s.file}<Glyph name="done" size={18} /><b class="fill">{s.file}</b><button class="bare" aria-label={t("Remove the file")} onclick={() => act("forgetFile")}><Glyph name="clear" size={16} /></button>
              {:else}<button class="choose" onclick={() => chooser?.click()}><Glyph name="document" size={18} />{t("Choose .%@ file or drag it here", s.takes)}</button>{/if}
            </div>
            {#if s.problem}<small class="problem" role="alert">{s.problem}</small>{/if}
          </div>
          {@render pair(t("Continue"))}
        {:else if s.step === "spaces"}
          <div class="list">
            {#each s.spaces as x (x.id)}{@render row(x.on, () => act("space", { n: x.id, on: !x.on }), x.title, plural("%lld tabs", "%lld tab", x.tabs), undefined, x.emoji, () => act("preview", { n: x.id }))}{/each}
            {#if s.extras.length}<h2>{t("Also bring over")}</h2>{/if}
            {#each s.extras as x (x.id)}{@render row(x.on, () => act(x.id, { on: !x.on }), x.title, x.detail, x.id === "favorites" ? "star" : x.id === "archive" ? "archive" : "gear")}{/each}
          </div>
          {@render next(t("Continue"))}
        {:else if s.step === "extensions"}
          {const picked = $derived((s.extensions ?? []).filter((x) => x.on).length)}
          <div class="list">
            {#each s.extensions ?? [] as x (x.id)}
              <button class="row" role="checkbox" aria-checked={x.on} onclick={() => act("extension", { url: x.id, on: !x.on })}>
                <span class="mark">{#if x.icon}<img src={x.icon} alt="" width="24" height="24" />{:else}<Glyph name="puzzle" size={16} />{/if}</span><span class="fill"><b>{x.name}</b><small>{x.version}</small></span>{@render box(x.on)}
              </button>
            {/each}
          </div>
          {@render pair(picked ? plural("Import %lld Extensions", "Import %lld Extension", picked) : t("Continue"))}
        {:else if s.step === "progress"}
          <p class={["subtitle", "state", { dim: !s.finished }]}>{#if !s.finished}<i class="spinner"></i>{t("Hold on while we fetch your data")}{:else}{t("Everything is in place.")}{/if}</p>
          <div class={["tiles", { compact }]}>
            {#each s.tiles as tile (tile.id)}
              <button class="tile" disabled={!tile.skipped.length} aria-label="{tile.title}, {tile.detail}" onclick={() => (skipped = tile.id)}>
                <span class="glyph"><Glyph name={tileGlyph[tile.id] ?? "spaces"} size={16} /></span><span class="fill"><b>{tile.title}</b><small>{tile.detail}{tile.skipped.length ? " ›" : ""}</small></span>
                <span class="end">{#if tile.state === "waiting"}<i class="ring"></i>{:else if tile.state === "working"}<i class="spinner"></i>
                  {:else if tile.state === "done"}<span in:scale={{ duration: 200, start: 0.5 }}><Glyph name="done" size={18} /></span>{:else}<span class="failed"><Glyph name="warning" size={17} /></span>{/if}</span>
              </button>
            {/each}
          </div>
          {@render next(t("Continue"))}
        {:else}
          <div class="result">
            <span class={{ failed: !s.succeeded }}><Glyph name={s.succeeded ? "done" : "warning"} size={44} /></span>
            <h1>{s.succeeded ? t("You're all set") : t("Something went wrong")}</h1>
            <p>{s.succeeded && s.kept ? t("%@ You'll sign in to those sites again in Cra.", s.kept) : s.succeeded ? t("Your passwords and cookies are now available in Cra. Start browsing and you'll be signed in to your sites.")
              : t("Cra was unable to import your passwords and cookies. You can try again now or skip this step.")}</p>
          </div>
          {#if s.succeeded}{@render next(t("Continue"))}{:else}{@render pair(t("Try Again"))}{/if}
        {/if}
      </section>
    {/key}
    {#if skipped}
      {const tile = $derived(s.tiles.find((t) => t.id === skipped))}
      <div class="cover" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) skipped = undefined; }}>
        {#if tile}<div class="skips" role="dialog" aria-label={t("Not imported")}>
          <header><b>{t("%@ not imported", tile.skipped.length)}</b><button class="copy" onclick={() => void navigator.clipboard.writeText(tile.text)}>{t("Copy")}</button></header>
          <div>{#each tile.skipped as x, i (i)}<p><b>{x.title || x.url}</b>{#if x.url}<small>{x.url}</small>{/if}<small class="why">{x.reason}</small></p>{/each}</div>
        </div>{/if}
      </div>
    {/if}
    {#if intro}<Intro bind:cover over={() => act("introOver")} />{/if}
    {#if closes && !windowed}<button class="close" aria-label={t("Close")} onclick={() => act("close")}><svg width="13" height="13" viewBox="0 0 13 13" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><path d="m1.500 1.500 10 10M11.500 1.500l-10 10" /></svg></button>{/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; display: grid; place-items: center; }
  /* ImportColors, light then dark. */
  .window { --back: light-dark(#fff, #000); --title: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); --body: light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.55)); --ink: light-dark(#000, #fff);
    --caption: light-dark(rgb(0 0 0 / 0.3), rgb(255 255 255 / 0.4)); --ring: light-dark(rgb(0 0 0 / 0.22), rgb(255 255 255 / 0.31)); --row: light-dark(rgb(0 0 0 / 0.015), rgb(255 255 255 / 0.08));
    --rowHover: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.11)); --rowLine: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.16)); --hover: rgb(from var(--ink) r g b / 0.04); --serif: "New York", ui-serif, Georgia, "Noto Serif", "Source Serif 4", serif;
    position: relative; box-sizing: border-box; width: 928px; height: 544px; border-radius: 12px; overflow: hidden; outline: 0; color: var(--title); background: var(--back);
    box-shadow: 0 24px 80px rgb(0 0 0 / 0.45), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .windowed .window { border-radius: 0; box-shadow: none; }
  section { position: absolute; left: 32px; top: 0; width: 442px; height: 544px; }
  h1 { position: absolute; top: 56px; margin: 0; width: 440px; height: 36px; font: 400 29px/36px var(--serif); letter-spacing: -0.6px; white-space: nowrap; }
  .subtitle { position: absolute; top: 104px; margin: 0; width: 431px; font-size: 15px; line-height: 20.500px; color: var(--body); }
  .state { display: flex; align-items: center; gap: 8px; height: 22px; }
  .state.dim, .dim { color: var(--caption); }
  .first { background-size: cover; }
  .outro { left: 0; width: 928px; }
  .pitch { position: absolute; top: 150px; display: flex; flex-direction: column; gap: 18px; }
  .pitch h1 { position: static; height: auto; font-size: 40px; line-height: 50px; letter-spacing: -0.8px; }
  .pitch p { width: 400px; margin: 0; font-size: 15px; line-height: 21px; color: var(--body); }
  .start { position: absolute; left: -1px; top: 470px; }
  .start .main { width: 442px; }
  h1.two { height: auto; white-space: normal; }
  h1.high { top: 42px; }
  .subtitle.low { top: 114px; }
  .list.still { top: 174px; height: auto; padding: 0; overflow: visible; mask: none; }
  .pins { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
  .pin { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 7px; height: 76px; padding: 0 4px; border-radius: 14px; background: var(--row); box-shadow: inset 0 0 0 0.5px var(--rowLine); }
  .pin:hover { background: color-mix(in srgb, var(--rowHover) 60%, transparent); }
  .pin.on { background: var(--rowHover); box-shadow: inset 0 0 0 1.500px light-dark(rgb(0 0 0 / 0.42), rgb(255 255 255 / 0.62)); }
  .pin span { display: grid; place-items: center; height: 28px; color: var(--body); }
  .pin b { max-width: 100%; font-size: 11px; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .pin i { position: absolute; right: 5px; top: 5px; display: grid; color: rgb(from var(--ink) r g b / 0.9); }
  .swatches { position: absolute; top: 174px; display: flex; justify-content: space-between; width: 440px; }
  .swatches button { display: grid; place-items: center; width: 34px; height: 34px; padding: 0; border-radius: 50%; color: #fff; outline: 2px solid transparent; outline-offset: 1px; transition: outline-color 0.12s ease-out; }
  .swatches .on { outline-color: rgb(from var(--ink) r g b / 0.95); }
  .where { position: absolute; top: 228px; margin: 0; font-size: 13px; color: var(--body); }
  .layouts { --pickRing: light-dark(rgb(0 0 0 / 0.8), #ccc); --artWindow: light-dark(rgb(0 0 0 / 0.05), #333); --artRow: light-dark(rgb(0 0 0 / 0.19), #5c5c5c); --artPane: light-dark(#fff, #1f1f1f); --artAccent: light-dark(rgb(0 0 0 / 0.42), #9e9e9e);
    position: absolute; top: 252px; display: flex; gap: 12px; }
  .layouts button { display: flex; flex-direction: column; align-items: center; gap: 7px; padding: 0; background: none; font-size: 13px; color: light-dark(rgb(0 0 0 / 0.53), rgb(255 255 255 / 0.6)); }
  .end-of-it { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 22px; height: 544px; }
  .end-of-it h1 { position: static; width: auto; height: auto; font-size: 34px; line-height: 43px; text-align: center; animation: rise 0.6s 0.15s cubic-bezier(0.3, 1.4, 0.6, 1) backwards; }
  .end-of-it img { animation: grow 0.6s 0.15s cubic-bezier(0.3, 1.4, 0.6, 1) backwards; }
  .end-of-it div { padding-top: 8px; animation: rise 0.6s 0.15s ease-out backwards; }
  .end-of-it .main { width: 260px; }
  @keyframes rise { from { opacity: 0; transform: translateY(12px); } }
  @keyframes grow { from { opacity: 0; transform: scale(0.8); } }
  .list { position: absolute; top: 166px; display: flex; flex-direction: column; gap: 8px; box-sizing: border-box; width: 440px; height: 292px; padding: 8px 0 12px; overflow-y: auto; scrollbar-width: none; mask: linear-gradient(transparent, #000 8px, #000 calc(100% - 16px), transparent); }
  .tall { top: 148px; height: 306px; padding-bottom: 8px; }
  .cards { display: grid; grid-template-columns: 215px 215px; gap: 10px; }
  .card { position: relative; flex: none; width: 215px; height: 80px; padding: 0; border-radius: 22px; background: none; box-shadow: inset 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.37)); text-align: left; transition: box-shadow 0.18s; }
  .card:hover:enabled { background: var(--hover); }
  .card.picked { box-shadow: inset 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.42), rgb(255 255 255 / 0.62)); }
  .card:disabled { opacity: 1; }
  .logo { position: absolute; left: 19px; top: 14px; width: 52px; height: 52px; }
  .sheet { display: grid; place-items: center; box-sizing: border-box; border: 3px solid transparent; border-radius: 14px; color: var(--body); background: var(--rowHover) padding-box; }
  .card:disabled .logo { filter: saturate(0.2); opacity: 0.45; }
  .name { position: absolute; left: 82px; top: 0; display: flex; flex-direction: column; justify-content: center; gap: 2px; width: 80px; height: 80px; }
  .card:disabled .name { width: 124px; }
  .name b { font-size: 16px; line-height: 18px; font-weight: 500; }
  .card:disabled b { opacity: 0.45; }
  small { font-size: 12px; color: var(--caption); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .name small { font-size: 11px; }
  .name .count { color: var(--body); }
  .card:hover .count { text-decoration: underline; }
  .dot { position: absolute; left: 161.500px; top: 28px; box-sizing: border-box; width: 24px; height: 24px; border: 1.500px solid var(--ring); border-radius: 50%; }
  .dot::after { content: ""; position: absolute; inset: 1.750px; border-radius: 50%; background: var(--ink); opacity: 0; scale: 0; transition: 0.18s ease-out; }
  .dot.on { border-color: var(--ink); }
  .dot.on::after { opacity: 0.98; scale: 1; }
  .row { display: flex; flex: none; align-items: center; gap: 12px; box-sizing: border-box; width: 440px; height: 52px; padding: 0 16px; border-radius: 14px; background: var(--row); box-shadow: inset 0 0 0 0.5px var(--rowLine); text-align: left; }
  button.row:hover { background: var(--rowHover); }
  .alone { position: absolute; top: 174px; }
  .plain { width: 7px; height: 7px; border-radius: 50%; background: currentColor; }
  .mark { display: grid; place-items: center; flex: none; width: 24px; font-size: 18px; color: var(--body); }
  .fill { display: flex; flex: 1; flex-direction: column; gap: 1px; min-width: 0; }
  .fill b, b.fill { display: block; font-size: 14px; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .box { display: grid; place-items: center; flex: none; box-sizing: border-box; width: 18px; height: 18px; border: 1.500px solid rgb(from var(--ink) r g b / 0.3); border-radius: 5px; }
  .box.on { border: 0; color: var(--back); background: rgb(from var(--ink) r g b / 0.9); }
  h2 { flex: none; margin: 8px 0 0 2px; font-size: 12px; font-weight: 500; color: var(--caption); }
  button { color: inherit; font-family: var(--font); }
  .main, .skip { display: flex; align-items: center; justify-content: center; gap: 8px; height: 42px; border-radius: 16px; font-size: 13px; font-weight: 600; }
  .main { width: 290px; color: light-dark(#fff, #000); background: light-dark(rgb(0 0 0 / 0.85), #e0e0e0); }
  .main.wide { position: absolute; left: -1px; top: 470px; width: 442px; }
  .main:hover:enabled { background: light-dark(rgb(0 0 0 / 0.9), #ebebeb); }
  .main:disabled { opacity: 1; color: light-dark(rgb(255 255 255 / 0.5), #808080); }
  .main :global(svg) { opacity: 0.75; }
  .skip { width: 146px; color: var(--body); background: rgb(from var(--ink) r g b / 0.08); }
  .skip:hover { background: rgb(from var(--ink) r g b / 0.1); }
  .buttons { position: absolute; left: -1px; top: 470px; display: flex; gap: 6px; }
  .back { position: absolute; top: 22px; display: flex; align-items: center; gap: 4px; padding: 0; background: none; font-size: 13px; font-weight: 500; color: var(--body); }
  .back:hover { color: var(--title); }
  .problem { color: light-dark(rgb(255 59 48 / 0.85), rgb(255 69 58 / 0.85)); font-size: 12px; white-space: normal; }
  p.problem { position: absolute; top: 442px; margin: 0; }
  .drop { position: absolute; top: 174px; display: flex; flex-direction: column; gap: 10px; width: 440px; }
  .well { position: relative; display: flex; align-items: center; gap: 12px; box-sizing: border-box; height: 64px; padding: 0 16px; border: 1.500px dashed var(--rowLine); border-radius: 16px; background: var(--row); font-size: 14px; }
  .well.over { border-color: rgb(from var(--ink) r g b / 0.5); background: var(--rowHover); }
  .well.has { border-style: solid; }
  .choose { position: absolute; inset: 0; display: flex; align-items: center; gap: 12px; padding: 0 16px; background: none; font-size: 14px; color: var(--body); }
  .bare { padding: 0; background: none; color: var(--caption); }
  .tiles { position: absolute; top: 166px; display: grid; grid-template-columns: 215px 215px; gap: 10px; --tall: 64px; }
  .tiles.compact { row-gap: 8px; --tall: 52px; }
  .tile { display: flex; align-items: center; gap: 12px; box-sizing: border-box; width: 215px; height: var(--tall); padding: 0 14px; border-radius: 16px; background: none; box-shadow: inset 0 0 0 1px rgb(from var(--ink) r g b / 0.1); text-align: left; }
  .tile:disabled { opacity: 1; }
  .tile:hover:enabled { background: var(--hover); }
  .tile:hover:enabled small { text-decoration: underline; }
  .glyph, .end { display: grid; place-items: center; flex: none; width: 22px; height: 22px; color: var(--body); }
  .end { color: rgb(from var(--ink) r g b / 0.9); }
  .end span { display: grid; }
  .failed { color: light-dark(#ff9500, #ff9f0a); }
  .ring { box-sizing: border-box; width: 18px; height: 18px; border: 1.500px solid var(--ring); border-radius: 50%; }
  .spinner { box-sizing: border-box; width: 16px; height: 16px; border: 2px solid var(--ring); border-top-color: var(--body); border-radius: 50%; animation: turn 0.8s linear infinite; }
  @keyframes turn { to { rotate: 1turn; } }
  .result { position: absolute; top: 150px; display: flex; flex-direction: column; gap: 16px; }
  .result h1 { position: static; }
  .result p { width: 420px; margin: 0; font-size: 15px; line-height: 20.500px; color: var(--body); }
  .close { position: absolute; left: 887px; top: 16px; display: grid; place-items: center; width: 26px; height: 22px; padding: 0; background: none; color: rgb(from var(--ink) r g b / 0.5); }
  .close:hover { color: rgb(from var(--ink) r g b / 0.8); }
  .cover { position: absolute; inset: 0; display: grid; place-items: center; }
  .skips { box-sizing: border-box; width: 340px; padding: 16px; border-radius: 12px; background: light-dark(#f6f6f6, #242424); box-shadow: 0 10px 40px rgb(0 0 0 / 0.35), 0 0 0 0.5px var(--rowLine); }
  .skips header { display: flex; justify-content: space-between; margin-bottom: 12px; }
  .skips header b { font-size: 14px; font-weight: 500; }
  .skips div { max-height: 280px; overflow-y: auto; user-select: text; }
  .skips p { display: flex; flex-direction: column; gap: 1px; margin: 0 0 10px; }
  .skips p b { font-size: 13px; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .skips small { font-size: 11px; }
  .why { color: var(--body); }
  .copy { padding: 0; background: none; font-size: 13px; font-weight: 500; color: var(--body); }
</style>

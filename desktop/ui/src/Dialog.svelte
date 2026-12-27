<!-- Arc's confirmation sheet (AppDialog.swift, DialogComponents.swift): sizes are the Mac's, colours DialogPalette's (dialog.json). -->
<script lang="ts">
  import type { Attachment } from "svelte/attachments";
  import icon from "../../brand/icons/original.png?url";
  import mark from "../../brand/yor-mark.svg?url";
  import type { Command, DialogState } from "./host";
  import colours from "./dialog.json";
  import Icon from "./Icon.svelte";
  import { sheetAway } from "./motion";

  let { dialog, at, cover, send }: { dialog: DialogState; /** The page it is over, for its own; else the window. */ at?: { x: number; y: number; w: number; h: number }; cover?: Attachment<HTMLElement>; send: (c: Command) => void } = $props();
  let card = $state<HTMLElement>();
  // svelte-ignore state_referenced_locally
  let text = $state(dialog.input ?? "");
  // svelte-ignore state_referenced_locally
  let address = $state(dialog.address?.value ?? "");
  const named = $derived(dialog.input !== undefined);
  const enabled = (b: DialogState["buttons"][number]) => b.key !== "↩" || (!dialog.held && (!dialog.requiresInput || !!text.trim()));
  let suppressed = $state(false);
  const press = (n: number) => send(dialog.suppression ? { do: "dialog", n, on: suppressed } : dialog.address ? { do: "dialog", n, title: text, url: address } : named ? { do: "dialog", n, title: text } : { do: "dialog", n });
  const vars = Object.entries(colours).map(([name, value]) => `--${name}: ${value}`).join("; ");
  const focus = (node: HTMLElement): void => { node.focus(); if (node instanceof HTMLInputElement) node.select(); };
  let gone = false;
  function key(event: KeyboardEvent) {
    if (gone) return;
    // One over a page has only the keys pressed in it.
    if (at && !card?.contains(event.target as Node)) return;
    // An input method's Return commits its word, and its Esc cancels it.
    if (event.isComposing || event.ctrlKey || event.altKey || event.shiftKey || event.metaKey) return;
    const button = event.key === "Enter" ? dialog.buttons.find((b) => b.key === "↩") : event.key === "Escape" ? dialog.buttons.find((b) => b.key === "ESC") ?? (dialog.buttons.length === 1 ? dialog.buttons[0] : undefined) : undefined;
    if (event.key !== "Enter" && event.key !== "Escape") return;
    event.preventDefault();
    event.stopPropagation();
    if (button && enabled(button)) press(button.n);
  }
  /** The text round the first `strong` in it. */
  const parted = (text: string): [string, string, string] => {
    const at = dialog.strong ? text.indexOf(dialog.strong) : -1;
    return at < 0 ? [text, "", ""] : [text.slice(0, at), dialog.strong!, text.slice(at + dialog.strong!.length)];
  };
  const [top, message, input, buttons] = $derived(dialog.spacing);
</script>

{#snippet marked(text: string)}{#each parted(text) as part, i (i)}{#if i === 1 && part}<strong>{part}</strong>{:else}{part}{/if}{/each}{/snippet}
{#snippet row(leading: boolean)}{#each dialog.buttons.filter((b) => b.leading === leading) as b (b.n)}
  <button class={[b.style, { leading, off: !enabled(b) }]} disabled={!enabled(b)} aria-label={b.title} onclick={() => press(b.n)}>{b.title}{#if b.key}<kbd>
    {#if b.key === "↩"}<svg width="15" height="11" viewBox="0 0 15 11" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M13.500 1v3.500a2 2 0 0 1-2 2H2M4.700 3.700 1.800 6.500l2.900 2.800" /></svg>{:else}{b.key}{/if}</kbd>{/if}</button>
{/each}{/snippet}

<svelte:window onkeydowncapture={key} />
<div class={["veil", { within: at }]} role="presentation" style={vars} style:left={at && `${at.x}px`} style:top={at && `${at.y}px`} style:width={at && `${at.w}px`} style:height={at && `${at.h}px`} {@attach cover} out:sheetAway|global={() => (gone = true)}
  onpointerdown={(e) => { if (at && e.target === e.currentTarget) { e.preventDefault(); (card?.querySelector<HTMLElement>("input") ?? card)?.focus(); } }}>
  <div class="card" bind:this={card} out:sheetAway|global={true} role="alertdialog" aria-modal={!at} aria-label={dialog.title} tabindex="-1" style:width="{dialog.width}px" style:padding="{top}px {dialog.inset ?? 38.5}px 28px" {@attach named ? () => {} : focus}>
    <div class="details">
      {#if dialog.icon === "mark"}<img class="mark" src={mark} alt="" />
      {:else if dialog.icon === "application"}<img class="application" src={icon} alt="" />
      {:else if dialog.icon === "site"}<img class="application" src="data:image/png;base64,{dialog.picture}" alt="" />
      {:else if dialog.icon === "extensionInstall"}
        <div class="icons" aria-hidden="true"><img class="cra" src={icon} alt="" />
          <svg width="25.5" height="20.5" viewBox="0 0 25.5 20.5" fill="none" stroke="var(--arrow)" stroke-width="2.25" stroke-linecap="round" stroke-linejoin="round"><path d="M24.375 10.25H1.125M11.250 1.125 1.125 10.250l10.125 9.125" /></svg>
          {#if dialog.picture}<img class="extension" src="data:image/png;base64,{dialog.picture}" alt="" />{:else}<span class="extension none"><Icon name="puzzle" size={26} /></span>{/if}</div>
      {:else if dialog.icon === "envelope"}
        <svg class="envelope" width="62" height="49.5" viewBox="0 0 62 49.5" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="2" width="58" height="45.5" rx="3.5" fill="#302f5c" stroke="#6362a3" stroke-width="4" /><path d="M8.250 9.500 30.750 22l22.500-12.500" stroke="#6362a3" stroke-width="4" /><circle cx="47.500" cy="35.250" r="7.500" fill="#6d6c96" />{#each [0, 3.75] as dy (dy)}<path d="M24.750 {28.5 + dy}C34 {27.75 + dy} 37 {32 + dy} 43 {32.25 + dy}h7.750" stroke="#fff" stroke-opacity="0.3" stroke-width="1.250" />{/each}</svg>
      {/if}
      {#if dialog.icon === "passwordKey"}
        <!-- [PasswordKeyTile] -->
        <svg class="password" width="62" height="62" viewBox="0 0 62 62" aria-hidden="true"><rect width="62" height="62" rx="13" fill="#2a2e47" /><path fill="#fff" fill-rule="evenodd" d="M31 14.500a9.500 9.500 0 0 0-3.800 18.200v10.600l3.800 4.200 4.900-4.700-3-3 3-3-2.300-2.700 1.200-1.400A9.500 9.500 0 0 0 31 14.500Zm0 4.300a2.400 2.400 0 1 1 0 4.800 2.400 2.400 0 0 1 0-4.800Z" /></svg>
      {/if}
      {#if dialog.icon === "archive"}
        <!-- [DialogIconTile] its archive box, 28 × 26. -->
        <svg class="password" width="62" height="62" viewBox="0 0 62 62" fill="none" stroke="#fff" stroke-width="2.400" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect width="62" height="62" rx="13" fill="#2a2e47" stroke="none" /><path d="M18.200 19.200h25.600v6.400H18.200ZM20.200 25.600v14a3.200 3.200 0 0 0 3.200 3.200h15.200a3.200 3.200 0 0 0 3.200-3.200v-14M27.300 31.400h7.400" /></svg>
      {/if}
      <h2 class={dialog.icon}>{@render marked(dialog.title)}</h2>
      {#if dialog.message}<p style:margin-top="{message}px">{@render marked(dialog.message)}</p>{/if}
      {#if dialog.suppression}<label class="never"><input type="checkbox" bind:checked={suppressed} /><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{#if suppressed}<path d="M3.750 8.250 6.750 11.500 12 4.500" />{/if}</svg>{dialog.suppression}</label>{/if}
      {#if dialog.heading}
        <div class="box" style:margin-top="{message}px">{dialog.heading}
          <ul>{#each dialog.lines as l, i (i)}<li>{l.line}{#each l.details as d, n (n)}<small>{d}</small>{/each}</li>{/each}</ul>
        </div>
      {/if}
    </div>
    {#if dialog.address}
      <label style:margin-top="{input}px"><span>{dialog.address.labels[0]}</span><input bind:value={text} placeholder={dialog.address.hints[0]} spellcheck="false" autocomplete="off" {@attach dialog.address.value ? focus : () => {}} /></label>
      <label style:margin-top="8px"><span>{dialog.address.labels[1]}</span><input bind:value={address} placeholder={dialog.address.hints[1]} spellcheck="false" autocomplete="off" {@attach dialog.address.value ? () => {} : focus} /></label>
    {:else if named}<input type={dialog.secret ? "password" : null} bind:value={text} aria-label={dialog.title} placeholder={dialog.placeholder} style:margin-top="{input}px" spellcheck="false" autocomplete="off" {@attach focus} />{/if}
    <footer style:margin="{buttons}px {-dialog.outset}px 0">{@render row(true)}<i></i>{@render row(false)}</footer>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 12; display: grid; place-items: center; background: light-dark(rgb(0 0 0 / 0.2), rgb(0 0 0 / 0.4)); animation: veil 0.2s ease-out; }
  .veil.within { inset: auto; z-index: 4; overflow: hidden; container-type: size; }
  .within .card { max-width: calc(100% - 16px); }
  .card { box-sizing: border-box;  max-width: 100vw; border-radius: 16px; outline: 0; background: var(--card); box-shadow: 0 16px 60px rgb(0 0 0 / 0.4), inset 0 0 0 1px light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.2)), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), transparent); animation: drop 0.2s ease-out; }
  @keyframes veil { from { opacity: 0; } }
  @keyframes drop { from { opacity: 0; transform: translateY(-8px); } }
  .details { max-height: max(140px, 100vh - 250px); overflow: hidden auto; }
  .within .details { max-height: max(60px, 100cqh - 200px); }
  .details > img { display: block; }
  img.mark { width: 56px; height: 56px; margin: 2.5px; }
  img.application { width: 62px; height: 62px; margin: 0; }
  .icons { display: flex; align-items: center; height: 62px; }
  .icons .cra { width: 77px; height: 77px; margin: -7.500px; }
  .icons svg { flex: none; margin: 0 17.750px 0 18.500px; }
  .extension { width: 62px; height: 62px; }
  .none.extension { box-sizing: border-box; display: grid; place-items: center; border: 7.750px solid var(--card); border-radius: 17px; background: var(--listFill); color: var(--arrow); }
  h2 { margin: 17.500px 0 0; font-size: 17.500px; line-height: 21px; font-weight: 600; color: var(--title); overflow-wrap: anywhere; }
  h2.application { margin-top: 18px; }
  h2.extensionInstall { margin-top: 16.500px; }
  h2.none { margin-top: 0; }
  h2.envelope { margin-top: 23.500px; }
  .password { display: block; }
  p { margin: 0; white-space: pre-line; overflow-wrap: anywhere; font-size: 14px; line-height: 17.700px; color: var(--body); }
  h2 strong { font-weight: 700; }
  p strong { font-weight: 600; }
  .box { padding: 9px 10px 7px; border-radius: 8px; font-size: 13px; line-height: 16px; color: var(--body); background: var(--listFill); }
  ul { margin: 0; padding: 0; list-style: none; }
  li { position: relative; margin-top: 4px; padding-left: 17px; overflow-wrap: anywhere; }
  li::before { content: "•"; position: absolute; left: 7px; }
  small { display: block; margin-top: 2px; font-size: 12px; line-height: 15px; }
  input:not([type="checkbox"]) { box-sizing: border-box; width: 100%; height: 37px; padding: 0 12px; border: 1px solid var(--fieldEdge); border-radius: 6px; outline: 0; font: 14px var(--font); color: var(--fieldText); background: var(--fieldFill); user-select: text; }
  /* DialogInputContainer: its text at 0.45. */
  input::placeholder { color: color-mix(in srgb, var(--fieldText) 45%, transparent); opacity: 1; }
  label span { flex: none; width: 56px; text-align: right; }
  label { display: flex; align-items: center; gap: 8px; font-size: 13px; color: var(--body); white-space: nowrap; }
  .never { position: relative; gap: 13px; margin: 14px 0 0 1px; color: var(--checkboxLabel); }
  .never input { position: absolute; width: 16px; height: 16px; margin: 0; opacity: 0; }
  .never svg { flex: none; border-radius: 4px; background: var(--checkboxFill); }
  .never input:checked + svg { background: color(display-p3 0.224 0.486 0.969); }
  .never input:focus-visible + svg { outline: 2px solid var(--accentEdge); outline-offset: 1px; }
  footer { display: flex; gap: 7px; }
  footer i { flex: 1; margin-right: -7px; }
  button { --hover: transparent; flex: none; display: flex; align-items: center; gap: 9px; box-sizing: border-box; height: 37px; padding: 0 11px 0 11.500px; border: 1px solid var(--secondaryEdge); border-radius: 8px; font-size: 13px; letter-spacing: -0.1px; font-weight: 500; white-space: nowrap; color: var(--label);
    background: linear-gradient(var(--hover), var(--hover)) border-box var(--secondaryFill); box-shadow: 0 1.500px 0 var(--secondaryLip); transition: --hover 0.1s ease-out; }
  .secondary:hover { --hover: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.1)); }
  .leading { flex: 0 1 auto; display: block; overflow: hidden; text-overflow: ellipsis; }
  .accent { color: #fff; border-color: var(--accentEdge); background-color: var(--accentFill); box-shadow: 0 1.500px 0 var(--accentLip); }
  .destructive { color: #fff; border-color: var(--destructiveFill); background-color: var(--destructiveFill); box-shadow: 0 1.500px 0 var(--destructiveLip); }
  :is(.accent, .destructive):hover:not(.off) { --hover: rgb(0 0 0 / 0.1); }
  kbd { display: grid; place-items: center; box-sizing: border-box; min-width: 35px; height: 20px; border: 1px solid transparent; border-radius: 5px; font: 700 11px/1 var(--font); color: var(--secondaryKey); background: var(--secondaryBadge); }
  :is(.accent, .destructive) kbd { min-width: 28px; }
  .accent kbd { color: #ededff; border-color: #6b71fe; background: var(--accentBadge); }
  .destructive kbd { color: #fff; border-color: #fa624c; background: #f74c31; }
  /* Navy on the dark card; on the light one its own colours, faded. */
  .off:is(.accent, .destructive) { color: light-dark(#fff, #5b5c7f); border-color: light-dark(#5b61fd, transparent); background-color: light-dark(#3239fb, #1c1d4c); box-shadow: 0 1.500px 0 light-dark(#3438b2, #1d2259); }
  .off:is(.accent, .destructive) kbd { color: light-dark(#ededff, #5f6193); border-color: light-dark(#6b71fe, transparent); background: light-dark(#464dfb, #222469); }
  /* The red one keeps its own on the light card. */
  @media (prefers-color-scheme: light) {
    .off.destructive { color: #fff; border-color: var(--destructiveFill); background-color: var(--destructiveFill); box-shadow: 0 1.500px 0 var(--destructiveLip); }
    .off.destructive kbd { color: #fff; border-color: #fa624c; background: #f74c31; }
  }
  @media (prefers-color-scheme: light) { .off:not(.secondary) { opacity: 0.4; } }
  @media (prefers-reduced-motion: reduce) { .veil, .card { animation: none; } }
</style>

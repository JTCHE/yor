<!-- A page's permission request. With the sidebar, PermissionPromptView: a popover under the address field's site controls.
     Without it, PermissionCardView: a card 12 px into the page's corner. Sizes and colours are theirs. -->
<script lang="ts">
  import { halves, t } from "./l10n";
  import type { Attachment } from "svelte/attachments";
  import { fade } from "svelte/transition";
  import type { Command, PermissionState } from "./host";
  import PermissionGlyph from "./PermissionGlyph.svelte";

  let { permission, sidebar, width, at, cover, send }: {
    permission: PermissionState; sidebar: boolean; width: number; /** The pane bar's site controls. */ at?: number[]; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
  } = $props();
  const answer = (on: boolean) => send({ do: "permission", n: permission.n, on });
  let wide = $state(1280);
  // The site controls' middle, and the popover centred under it while the window has the room.
  const middle = $derived(at ? at[0]! + at[2]! / 2 : width - 26);
  const left = $derived(Math.max(8, Math.min(middle - 118, wide - 244)));
</script>

<svelte:window bind:innerWidth={wide} />

{#if at || sidebar}
  <div class="popover" role="dialog" aria-label={permission.question} style:left="{left}px" style:top={at && `${at[1]! + at[3]! + 9}px`} {@attach cover(left, at)} transition:fade={{ duration: 120 }}>
    <svg class="arrow" width="26" height="13" viewBox="0 0 26 13" style:left="{middle - left - 13}px" aria-hidden="true"><path d="M0 13C6 13 9.500 0 13 0s7 13 13 13Z" fill="currentColor" /></svg>
    <span class="badge"><PermissionGlyph name={permission.symbol} /></span>
    <p>{permission.question}</p>
    <div class="buttons"><button onclick={() => answer(false)}>{t("Not Now")}</button><button class="allow" onclick={() => answer(true)}>{t("Allow")}</button></div>
  </div>
{:else}
  <div class="card" role="dialog" aria-label={permission.message} {@attach cover()}>
    <span class="info" aria-hidden="true">i</span>
    <p>{permission.message}</p>
    <small>{halves("Click the %@ to change this any time")[0]}<svg width="8" height="10" viewBox="0 0 8 10" fill="currentColor" role="img" aria-label={t("lock")}><path d="M1 4V3a3 3 0 0 1 6 0v1a1 1 0 0 1 1 1v4a1 1 0 0 1-1 1H1a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1Zm1.200 0h3.600V3a1.800 1.800 0 0 0-3.600 0Z" /></svg>{halves("Click the %@ to change this any time")[1]}</small>
    <div class="buttons"><button onclick={() => answer(false)}>{t("Not Now")}</button><button class="allow" onclick={() => answer(true)}>{t("Allow")}</button></div>
  </div>
{/if}

<style>
  .popover { --surface: light-dark(rgb(246 246 246), rgb(40 40 42)); --label: light-dark(0 0 0, 255 255 255);
    position: absolute; z-index: 4; top: calc(46px + var(--addressHeight) - 4px + 13px); box-sizing: border-box; width: 236px; padding: 13px 13px 12px; border-radius: 12px; font-size: 13px; line-height: 16px;
    color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: var(--surface); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .arrow { position: absolute; top: -13px; color: var(--surface); }
  .badge { position: absolute; display: grid; place-items: center; width: 30px; height: 30px; border-radius: 50%; background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); color: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); }
  p { margin: 0; }
  .popover p { min-height: 31px; margin: -1px 0 0 40px; overflow-wrap: anywhere; }
  .popover .buttons { display: flex; gap: 8px; margin-top: 12px; }
  button { flex: none; text-align: center; }
  .popover button { width: 104px; height: 32px; border-radius: 8px; font-weight: 600; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .popover button:active { background: light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.15)); }
  .popover .allow { background: light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.14)); box-shadow: inset 0 0 0 1px light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.18)); }
  .popover .allow:active { background: light-dark(rgb(0 0 0 / 0.22), rgb(255 255 255 / 0.22)); }

  .card { position: absolute; z-index: 4; left: calc(var(--contentInset) + 12px); top: var(--hangTop); box-sizing: border-box; width: 232px; padding: 16px; border-radius: 10px; color: #fff; background: #050627; box-shadow: 0 3px 16px rgb(0 0 0 / 0.25); }
  .info { position: absolute; left: 16px; top: 20px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 4px; background: #090d4f; color: #ecedff; font: 700 11px/1 var(--font); }
  .card p { display: flex; align-items: center; min-height: 32px; margin-left: 32px; font-size: 13px; line-height: 16px; font-weight: 600; overflow-wrap: anywhere; }
  small { display: block; height: 22px; margin-top: 8px; font-size: 11px; line-height: 14px; font-weight: 500; white-space: nowrap; }
  .card .buttons { display: flex; gap: 8px; }
  .card button { width: 96px; height: 32px; border-radius: 5px; font-size: 13px; font-weight: 600; background: #050627; box-shadow: 0 1px 0 #2a2b47; }
  .card button:hover { background: color-mix(in srgb, #050627, #fff 10%); }
  .card button:active { background: color-mix(in srgb, #050627, #fff 15%); }
  .card .allow { background: #434bdf; box-shadow: 0 1px 0 #232441; }
  .card .allow:hover { background: color-mix(in srgb, #434bdf, #000 10%); }
  .card .allow:active { background: color-mix(in srgb, #434bdf, #000 15%); }
</style>

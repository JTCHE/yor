<!-- [LockedSpaceView] A lock, on the page the space's name too, and the button that has the system ask for the password: in place of a
     locked space's tabs in the sidebar and on its card, and of its page. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, Space } from "./host";

  let { space, page = false, send }: { space: Space; /** On the page, else in a list. */ page?: boolean; send: (c: Command) => void } = $props();
  /** On the page Enter and Space press it, unless something is being typed. */
  const takes = (button: HTMLElement) => { if (page && document.activeElement === document.body) button.focus({ preventScroll: true, focusVisible: false }); };
</script>

<div class={["locked", { page, dark: space.palette.dark }]} data-locked={space.id}>
  <svg width={page ? 28 : 18} height={page ? 28 : 18} viewBox="0 0 16 16" fill="currentColor" fill-rule="evenodd" aria-hidden="true"><path d="M8 1a3.500 3.500 0 0 0-3.500 3.500V7H4a1.500 1.500 0 0 0-1.500 1.500v5A1.500 1.500 0 0 0 4 15h8a1.500 1.500 0 0 0 1.500-1.500v-5A1.500 1.500 0 0 0 12 7h-.5V4.500A3.500 3.500 0 0 0 8 1ZM6 4.500a2 2 0 1 1 4 0V7H6Z" /></svg>
  {#if page}<h2>{t("“%@” is locked", space.title)}</h2>{/if}
  <button data-control aria-label={t("Unlock “%@”", space.title)} {@attach takes} onclick={() => send({ do: "act", id: space.id, title: "header.unlock" })}>{t("Unlock")}</button>
</div>

<style>
  .locked { --lockInk: 0 0 0; --first: 0.85; --second: 0.5; --rest: 0.08; --over: 0.13; position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; color: rgb(var(--lockInk) / var(--first)); }
  .dark { --lockInk: 255 255 255; --first: 0.92; --second: 0.6; --rest: 0.13; --over: 0.19; }
  /* A third down its list, and in the middle of the page. */
  .locked::before { content: ""; flex: 0.33; }
  .locked::after { content: ""; flex: 0.67; }
  .page::before, .page::after { flex: 0.5; }
  svg { box-sizing: content-box; flex: none; padding: 5px; margin-bottom: 8px; color: rgb(var(--lockInk) / var(--second)); }
  .page svg { padding: 6px; margin-bottom: 10px; }
  h2 { max-width: calc(100% - 32px); margin: 0 0 16px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 17.5px; font-weight: 600; }
  button { flex: none; height: 30px; min-width: 96px; max-width: calc(100% - 16px); padding: 0 16px; border-radius: 8px; background: rgb(var(--lockInk) / var(--rest)); font-size: 13px; font-weight: 500; text-align: center; color: inherit; transition: background-color 0.15s, scale 0.1s; }
  button:hover { background: rgb(var(--lockInk) / var(--over)); }
  button:active { scale: 0.97; }
</style>

<!-- Settings, the import or the first launch in a window of its own (Shell+Panel.swift): as big as it is, with the system's close button alone. -->
<script lang="ts">
  import type { Command, ShellState, WindowTold } from "./host";
  import Dialog from "./Dialog.svelte";
  import Import from "./Import.svelte";
  import Lights from "./Lights.svelte";
  import { turns } from "./motion";
  import ProfileDialog from "./ProfileDialog.svelte";
  import Settings from "./Settings.svelte";
  import ShareCra from "./ShareCra.svelte";
  import Tips from "./Tips.svelte";
  import WindowButtons from "./WindowButtons.svelte";
  let { shell, told, send }: { shell: ShellState; told: WindowTold; send: (c: Command) => void } = $props();
  const light = matchMedia("(prefers-color-scheme: light)");
  let wide = $state(innerWidth), tall = $state(innerHeight);
  const turn = turns();
  let bright = $state(light.matches);
  light.addEventListener("change", (e) => (bright = e.matches));
</script>

<svelte:window bind:innerWidth={wide} bind:innerHeight={tall} />
<div class={["panel", { rightClose: shell.caption }]}>
  {#if shell.settings}<Settings settings={shell.settings} spaces={shell.spaces} windowed {send} />{/if}
  {#if shell.importing}<Import state={shell.importing} windowed {send} />{/if}
  <div class="grip" data-drag></div>
  {#if shell.caption}<WindowButtons dark={!bright} only="close" {told} {send} />{:else}<div class="lights"><Lights only {send} /></div>{/if}
  <Tips off {send} cards={false} edge={0} width={wide} height={tall} cover={() => () => {}} />
  {#if shell.shareCra}<ShareCra share={shell.shareCra} {send} />{/if}
  {#if shell.profileDialog}<ProfileDialog asked={shell.profileDialog} spaces={shell.spaces} profiles={shell.profiles ?? []} {send} />{/if}
  {#key turn(shell.dialog)}{#if shell.dialog}{#key shell.dialog.title}<Dialog dialog={shell.dialog} {send} />{/key}{/if}{/key}
</div>

<style>
  .panel { color-scheme: light dark; position: absolute; inset: 0; overflow: hidden; }
  /* The title bar's height, under what is on it. */
  .grip { position: absolute; z-index: 4; inset: 0 0 auto; height: 28px; }
  .lights { position: absolute; z-index: 5; left: 0; top: 7px; }
</style>

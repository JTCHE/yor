<!-- A picture of a setting (settingsArt.ts): beside a choice of General's, or framed before a row [SettingsPictureFrame]. -->
<script lang="ts">
  import { draw } from "./settingsArt";
  let { name, framed = false, value }: { name: string; framed?: boolean; /** What the settings it follows are at. */ value?: (id: string, none: number) => number } = $props();
  const id = $props.id();
</script>

<!-- eslint-disable-next-line svelte/no-at-html-tags: drawn here, from nothing a page or a person wrote. -->
<i class={{ framed }} aria-hidden="true">{@html draw(name, id, value)}</i>

<style>
  i { display: block; }
  i :global(svg) { display: block; }
  i > :global(svg) { width: 149.6px; height: 95.2px; }
  /* The Mac's: 3 points of white round 88 × 56, in the dark too. */
  .framed { flex: none; padding: 3px; border-radius: 8px; background: #fff; }
  .framed > :global(svg) { width: 88px; height: 56px; border-radius: 5px; overflow: hidden; }
</style>

<!-- A filled circle, in the text's colour, with glyphs cut out of it: what is behind it shows through them [NSImage.circle(_:fill:cutting:)].
     Each is a `<g>` of the circle's own points. -->
<script lang="ts">
  import type { Snippet } from "svelte";
  let { size, children }: { size: number; children: Snippet } = $props();
  const id = $props.id();
</script>

<svg class="disc" width={size} height={size} viewBox="0 0 {size} {size}" aria-hidden="true">
  <mask {id} maskUnits="userSpaceOnUse" x="0" y="0" width={size} height={size}><rect width={size} height={size} fill="#fff" /><g style:color="#000">{@render children()}</g></mask>
  <circle cx={size / 2} cy={size / 2} r={size / 2} fill="currentColor" mask="url(#{id})" />
</svg>

<style>
  .disc { display: block; }
</style>

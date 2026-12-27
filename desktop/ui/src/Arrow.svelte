<!-- A popover's arrow (NSPopover's), 26 × 13, on the popover's `side`, its tip `at` px along it. It is of the popover's own surface. -->
<script lang="ts">
  let { at, side = "top" }: { at: number; side?: "top" | "bottom" | "left" | "right" } = $props();
  const along = $derived(side === "top" || side === "bottom");
</script>

<svg class={["arrow", side]} width="26" height="13" viewBox="0 0 26 13" style:left={along ? `${at - 13}px` : undefined} style:top={along ? undefined : `${at - 6.5}px`} aria-hidden="true"><path d="M0 13C6 13 9.500 0 13 0s7 13 13 13Z" fill="currentColor" /></svg>

<style>
  .arrow { position: absolute; color: var(--surface); }
  .top { top: -13px; }
  .bottom { bottom: -13px; rotate: 180deg; }
  /* Turned about its middle: it is 13 wide then. */
  .left { left: -19.5px; rotate: -90deg; }
  .right { right: -19.5px; rotate: 90deg; }
</style>

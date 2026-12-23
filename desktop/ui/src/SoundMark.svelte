<script lang="ts">
  // speaker.wave.3 and speaker.slash as a tab's row shows them, 17.5 pt wide [TabRowView.soundGlyphWidth].
  let { muted }: { muted?: boolean } = $props();
</script>

<svg width="17.500" height="12" viewBox="-1 0 17.500 12" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
  <g transform={muted ? "translate(4 0)" : undefined}><path d="M3 4.100H1.700A.9.900 0 0 0 .8 5v2a.9.900 0 0 0 .9.900H3l2.900 2.400a.5.500 0 0 0 .8-.4V2.100a.5.500 0 0 0-.8-.4Z" />
    {#if muted}<path d="M-1.200.7 9.200 11.300" />{:else}<path d="M8.800 4.200a2.900 2.900 0 0 1 0 3.600M10.900 2.550a5.600 5.600 0 0 1 0 6.900M13 .9a8.300 8.300 0 0 1 0 10.200" />{/if}</g></svg>

<script lang="ts">
  // [SidebarGlyphButton.setCloseMark] Arc's own strokes, not a symbol: 2 pt, round, 4.25 pt each way.
  let { minus = false }: { minus?: boolean } = $props();
</script>

<svg width="24" height="24" viewBox="-12 -12 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d={minus ? "M-4.25 0H4.25" : "M-4.25-4.25 4.25 4.25M4.25-4.25-4.25 4.25"} /></svg>

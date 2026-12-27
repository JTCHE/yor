<!-- "Open folders on cards" [SidebarDragGap]: the dragged rows leave the list, and a gap goes from place to place where they would land. -->
<script lang="ts">
  import { untrack } from "svelte";
  import { drag } from "./drag.svelte";
  import { lay } from "./gapList";
  import { hand } from "./hand.svelte";
  let { list }: { list?: HTMLElement } = $props();
  $effect(() => {
    const on = hand.cards && !!drag.id && !!drag.listed;
    void [drag.over, drag.combine, drag.lifted];
    if (!list) return;
    const nav = list;
    // Let go in it: it stays as it is until the shell has moved the rows (Slides), or takes them back.
    if (!drag.id && drag.settles) { const late = setTimeout(() => { drag.settles = undefined; }, 400); return () => clearTimeout(late); }
    untrack(() => {
      const laid = lay(nav, on, drag);
      if (laid?.level) { const { x } = nav.getBoundingClientRect(); drag.level = { x: x + laid.level.x, width: laid.level.width }; }
    });
  });
</script>

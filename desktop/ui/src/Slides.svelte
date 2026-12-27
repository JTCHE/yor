<!-- Before the list it is of: what it draws changes between the two. -->
<script lang="ts">
  import { untrack } from "svelte";
  import type { Row } from "./host";
  import { order, Slides } from "./slides";
  let { list, pinned, today, more = "" }: { list?: HTMLElement; pinned: Row[]; today: Row[]; /** What else makes room among the rows. */ more?: string } = $props();
  const key = $derived(`${order(pinned)},${more},${order(today)}`), slides = new Slides();
  $effect.pre(() => { const next = key; untrack(() => slides.before(list, next)); });
  $effect(() => { void key; untrack(() => slides.after(list)); });
</script>

<!-- What is dragged over a page [PageSplitDrop.card]: a dark card with its icon and its title. -->
<script lang="ts">
  import Favicon from "./Favicon.svelte";
  import type { Row } from "./host";
  let { title, url, row }: { title: string; url?: string; row?: Row } = $props();
</script>

<div class="dragCard"><span><Favicon {url} {row} /></span><b>{title}</b></div>

<style>
  .dragCard { position: relative; width: 216px; height: 238px; --blank: 0.25; --iconSide: 16px; border-radius: 22px; color: #fff; background: rgb(0 0 0 / 0.9); }
  /* 4 over the middle, and the title 6 under it. */
  span { position: absolute; left: 100px; top: 99px; width: 16px; height: 16px; }
  b { position: absolute; left: 16px; right: 16px; top: 125px; height: 16px; font-size: 12px; line-height: 16px; font-weight: 600; text-align: center; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
</style>

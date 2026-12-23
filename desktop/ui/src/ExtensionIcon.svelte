<!-- What a pinned extension's button shows: its own icon with its badge, or what Toolbar Icons ▸ gives it. -->
<script lang="ts">
  import { extensionLooks, monochrome } from "./extensionIcons.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  let { id, icon }: { id: string; /** Its own as Chromium draws it, 28 px with the badge. */ icon: string } = $props();
  const look = $derived(extensionLooks.all[id]), picture = $derived(look?.image ?? icon), side = $derived(look?.image ? 16 : 28);
  let inked = $state.raw<{ of: string; png?: string }>();
  $effect(() => { const of = picture; if (look?.mono && !look.symbol && inked?.of !== of) void monochrome(of).then((png) => { if (of === picture) inked = { of, png }; }); });
</script>

{#if look?.symbol}<span><SpaceIcon icon={{ emoji: "", symbol: look.symbol }} size={15} /></span>
{:else if look?.mono && inked?.png}<span><i style:width="{side}px" style:height="{side}px" style:--picture={`url("data:image/png;base64,${inked.png}")`}></i></span>
{:else if look?.image}<span><img src="data:image/png;base64,{look.image}" alt="" width="16" height="16" /></span>
{:else}<img src="data:image/png;base64,{icon}" alt="" width="28" height="28" />{/if}

<style>
  span { display: grid; place-items: center; width: 28px; height: 28px; }
  i { background: currentColor; mask: var(--picture) center / contain no-repeat; }
</style>

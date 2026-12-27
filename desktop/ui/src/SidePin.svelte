<!-- An extension pinned with the address in the sidebar: a button of its field, or a tile of the grid over the favorites. -->
<script lang="ts">
  import type { Command, Tile } from "./host";
  import { tip } from "./hangs";
  import ExtensionIcon from "./ExtensionIcon.svelte";
  import { extensionMenu, type MenuItem } from "./menus";
  import { pinDrag, pressPin } from "./pins";
  let { pin, side, send, open }: { pin: Tile; /** Its icon's, in the grid. */ side?: number; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const moved = pinDrag((c) => send(c));
</script>

<span class={["pin", { tiled: side }]} role="button" tabindex="-1" data-pin={pin.id} aria-label={pin.name} {@attach moved} onkeydown={() => {}} onclick={(e) => { e.stopPropagation(); pressPin(e.currentTarget, { do: "extensionAct", url: pin.id, title: "run" }, send); }}
  oncontextmenu={(e) => { e.preventDefault(); e.stopPropagation(); open(extensionMenu(pin), e.clientX, e.clientY); }} {@attach tip(() => ({ text: side ? pin.name : "" }))}>
  <i style:scale={side ? side / 16 : undefined}>{#if pin.icon}<ExtensionIcon id={pin.id} icon={pin.icon} />{:else}{pin.name.slice(0, 1)}{/if}</i></span>

<style>
  .pin { display: grid; place-items: center; flex: none; min-width: 0; height: 28px; border-radius: 8px; font-size: 13px; color: var(--secondary); }
  .pin:hover { background: var(--hover); }
  i { font-style: normal; }
  /* [SpaceColumnView.showExtensions] a favorite's fill, and its own under the pointer. */
  .tiled { border-radius: 10px; background: var(--pill); }
  .tiled:hover { background: light-dark(rgb(0 0 0 / 0.09), rgb(255 255 255 / 0.15)); }
</style>

<!-- What a row of the command bar shows without a website's icon: its command's own symbol, 14 pt [CommandBarRowView.show]. -->
<script lang="ts" module>
  /** Those drawn here; the rest are drawn as a space's symbol is. */
  export const symbols: Record<string, IconName> = { magnifyingglass: "search", globe: "globe", command: "command", plus: "plus", "arrow.clockwise": "reload", trash: "trash", clock: "clock", gift: "gift", "doc.plaintext": "reader", "arrow.down.circle": "downCircle",
    "paintbrush.pointed": "brush", "puzzlepiece.extension": "puzzle", "arrow.right.square": "arrow" };
</script>
<script lang="ts">
  import Icon, { type IconName } from "./Icon.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  let { symbol = "globe", size = 16 }: { symbol?: string; size?: number } = $props();
</script>

{#if symbols[symbol]}<Icon name={symbols[symbol]!} {size} />{:else}<SpaceIcon icon={{ emoji: "", symbol }} size={size * 0.85} />{/if}

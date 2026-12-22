<script lang="ts" module>
  /** The live folder plugins' icons, SVG by plugin, told by the shell. */
  export const marks = $state<{ all: Record<string, string> }>({ all: {} });
</script>
<script lang="ts">
  // A plugin's icon in the ink of what it is on (FaviconView.showPluginMark). As a mask: its file is never part of this page.
  let { plugin, size = 16, of }: { plugin: string; size?: number; /** The row it is the icon of. */ of?: string } = $props();
  const mask = $derived(`url("data:image/svg+xml,${encodeURIComponent(marks.all[plugin] ?? "<svg xmlns='http://www.w3.org/2000/svg'/>")}")`);
</script>

<i class="plugin" data-plugin={plugin} data-icon={of && `sidebar ${of}`} aria-hidden="true" style:width="{size}px" style:height="{size}px" style:mask-image={mask}></i>

<style>
  i { display: block; flex: none; background: currentColor; mask-position: center; mask-size: contain; mask-repeat: no-repeat; }
</style>

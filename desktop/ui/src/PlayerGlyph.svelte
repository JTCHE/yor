<!-- The player's symbols (NowPlayingTray.swift: 13.5 pt for the track's and a call's, 14 for the speaker and the cross, 12 for `pip`). -->
<script lang="ts" module>
  const wave = "M9.800 5.600a3.800 3.800 0 0 1 0 4.800", waves = `${wave}M11.900 4a6.300 6.300 0 0 1 0 8M14 2.400a8.800 8.800 0 0 1 0 11.200`;
  const cone = "M7.200 3.200v9.600a.6.6 0 0 1-1 .45L3.500 10.700H1.800a.8.8 0 0 1-.8-.8V6.100a.8.8 0 0 1 .8-.8h1.700l2.700-2.550a.6.6 0 0 1 1 .45Z";
  const camera = "M2 3.600h7.300a1.700 1.700 0 0 1 1.700 1.700v5.400a1.700 1.700 0 0 1-1.700 1.700H2A1.700 1.700 0 0 1 .3 10.700V5.300A1.700 1.700 0 0 1 2 3.600ZM11.800 6.900l3-2.400a.55.55 0 0 1 .9.430v6.140a.55.55 0 0 1-.9.430l-3-2.400Z";
  const mic = "M8 1.300a2 2 0 0 1 2 2v4a2 2 0 0 1-4 0v-4a2 2 0 0 1 2-2ZM3.700 6.600v.8a4.300 4.300 0 0 0 8.600 0v-.8M8 11.700v2.600M5.600 14.300h4.800";
  /** What is filled, what is drawn and how thick, and a stroke across it all. */
  const all: Record<string, { fill?: string; line?: string; w?: number; slash?: boolean }> = {
    "backward.end.fill": { fill: "M2.400 3.200a.8.8 0 0 1 1.600 0v9.600a.8.8 0 0 1-1.600 0ZM13.200 3.300v9.400a.75.75 0 0 1-1.150.63L4.900 8.630a.75.75 0 0 1 0-1.260l7.150-4.700a.75.75 0 0 1 1.150.63Z" },
    "forward.end.fill": { fill: "M13.600 3.200a.8.8 0 0 0-1.600 0v9.600a.8.8 0 0 0 1.600 0ZM2.800 3.300v9.400a.75.75 0 0 0 1.150.63l7.150-4.700a.75.75 0 0 0 0-1.260l-7.150-4.700a.75.75 0 0 0-1.150.63Z" },
    "play.fill": { fill: "M3.500 2.700v10.600a.9.9 0 0 0 1.360.77l8.700-5.300a.9.9 0 0 0 0-1.540l-8.700-5.300a.9.9 0 0 0-1.360.77Z" },
    "pause.fill": { fill: "M4.550 2.400h1.300a.8.8 0 0 1 .8.8v9.600a.8.8 0 0 1-.8.8h-1.300a.8.8 0 0 1-.8-.8V3.200a.8.8 0 0 1 .8-.8ZM10.150 2.400h1.300a.8.8 0 0 1 .8.8v9.600a.8.8 0 0 1-.8.8h-1.300a.8.8 0 0 1-.8-.8V3.200a.8.8 0 0 1 .8-.8Z" },
    "speaker.fill": { fill: cone }, "speaker.wave.1.fill": { fill: cone, line: wave, w: 1.35 }, "speaker.wave.3.fill": { fill: cone, line: waves, w: 1.35 },
    pip: { line: "M7 12.600H2.900A1.600 1.600 0 0 1 1.300 11V4.300a1.600 1.600 0 0 1 1.600-1.600h10.200a1.600 1.600 0 0 1 1.600 1.600v2.500", fill: "M9.400 8.400h4.800a1 1 0 0 1 1 1v3a1 1 0 0 1-1 1H9.400a1 1 0 0 1-1-1v-3a1 1 0 0 1 1-1Z", w: 1.3 },
    "gobackward.15": { line: "M4.600 3.600a6 6 0 1 1-2.450 3.200M7.100 1.200 4.500 3.650l2.600 2.300M5.700 7.700l1-.7v4.100M10.600 7H8.800l-.2 1.800c.9-.5 2.200-.2 2.200 1 0 1.300-1.500 1.700-2.400.9", w: 1.1 },
    "goforward.15": { line: "M11.400 3.600a6 6 0 1 0 2.450 3.200M8.900 1.200l2.600 2.450-2.600 2.300M5.700 7.700l1-.7v4.100M10.600 7H8.800l-.2 1.800c.9-.5 2.200-.2 2.200 1 0 1.300-1.500 1.700-2.400.9", w: 1.1 },
    xmark: { line: "m3.300 3.300 9.400 9.400M12.700 3.300l-9.400 9.400", w: 1.5 },
    mic: { line: mic, w: 1.2 }, "mic.slash": { line: mic, w: 1.2, slash: true }, "video.fill": { fill: camera }, "video.slash.fill": { fill: camera, slash: true },
  };
</script>
<script lang="ts">
  let { name, size = 13.5 }: { name: string; size?: number } = $props();
  const g = $derived(all[name] ?? {});
  const id = $props.id();
</script>

<svg width={size} height={size} viewBox="0 0 16 16" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" data-name={name}>
  {#if g.slash}<mask id="cut-{id}"><path fill="#fff" d="M-2-2h20v20H-2Z" /><path d="m3.300 1.200 11.400 13" stroke="#000" stroke-width="1.400" /></mask>{/if}
  <g mask={g.slash ? `url(#cut-${id})` : undefined}>{#if g.fill}<path d={g.fill} fill="currentColor" />{/if}{#if g.line}<path d={g.line} stroke="currentColor" stroke-width={g.w} />{/if}</g>
  {#if g.slash}<path d="m2.200 1.800 11.400 13" stroke="currentColor" stroke-width="1.200" />{/if}
</svg>

<style>
  svg { overflow: visible; }
</style>

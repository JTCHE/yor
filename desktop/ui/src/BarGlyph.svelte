<!-- The glyphs of a page's bar and the address field, drawn at the size the Mac app has them (Tests/Snapshots/toolbar.png and
     sidebar-address-button-hover-stays.png, measured), in a box of 16 px that a wide one goes past. -->
<script lang="ts" module>
  /** [SiteControlsGlyph]'s squircle in its 18 px box: |x|⁴ + |y|⁴ = 7.3⁴. */
  export const squircle = (half = 7.3, exponent = 4, middle = 8) => {
    const at = (v: number) => middle + half * Math.sign(v) * Math.abs(v) ** (2 / exponent);
    return `M${Array.from({ length: 72 }, (_, i) => { const a = (i / 72) * 2 * Math.PI; return `${at(Math.cos(a)).toFixed(2)} ${at(Math.sin(a)).toFixed(2)}`; }).join("L")}Z`;
  };
  export const glyphs = {
    back: [1.5, "M13.750 8H2.250M6.750 3.500 2.250 8l4.500 4.500"], forward: [1.5, "M2.250 8h11.500M9.250 3.500l4.500 4.500-4.500 4.500"],
    reload: [1.5, "M13.600 9.100A5.450 5.450 0 1 1 8.200 3.750L10.600 3.950M7.850 1.250 10.850 4.100 7.850 7"],
    close: [1.3, "M3.150 2.650 12.850 12.350M12.850 2.650 3.150 12.350"],
    link: [1.3, "M12.040 9.160 12.920 7.950A2.920 2.920 0 0 0 8.790 3.830L6.620 6.080A2.920 2.920 0 0 0 7.880 10.660M3.960 8.240 3.080 9.450A2.920 2.920 0 0 0 7.210 13.570L9.380 11.320A2.920 2.920 0 0 0 8.120 6.740"],
    split: [1.45, "M3.650 1.900h8.900a1.900 1.900 0 0 1 1.900 1.900v9a1.900 1.900 0 0 1-1.900 1.900h-8.900a1.900 1.900 0 0 1-1.900-1.900v-9a1.900 1.900 0 0 1 1.900-1.900ZM8.100 1.900v12.800"],
    sidebar: [1.45, "M2.800 1.900h11.400a2.600 2.600 0 0 1 2.600 2.600v7.600a2.600 2.600 0 0 1-2.600 2.600H2.800a2.600 2.600 0 0 1-2.600-2.600V4.500a2.600 2.600 0 0 1 2.600-2.600ZM6.250 1.900v12.800"],
    sites: [1.3, squircle()],
  } as const satisfies Record<string, readonly [number, string]>;
  export type BarGlyphName = keyof typeof glyphs;
</script>
<script lang="ts">
  /** `size`: of a glyph that is 14 in a bar, 15 in a Peek's and 15.5 in a pane with no page. */
  let { name, size = 14 }: { name: BarGlyphName; size?: number } = $props();
  const side = $derived((16 * size) / 14);
</script>

<svg width={side} height={side} viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width={glyphs[name][0]} stroke-linecap="round" stroke-linejoin="round" overflow="visible" aria-hidden="true"><path d={glyphs[name][1]} />
  {#if name === "sites"}<path d="M4.500 5.900h3.800M10.700 5.900h.8M4.500 10.100h.8M7.700 10.100h3.800" stroke-width="1.250" stroke-linecap="butt" /><path d="M4.500 5.900h.01M11.500 5.900h.01M4.500 10.100h.01M11.500 10.100h.01" stroke-width="1.250" /><circle cx="9.250" cy="5.900" r="1.220" stroke-width="1" /><circle cx="6.750" cy="10.100" r="1.220" stroke-width="1" />
  {:else if name === "sidebar"}<path d="M2.500 5.100h1.500M2.500 7.150h1.500M2.500 9.250h1.500" stroke-width="0.900" />{/if}</svg>

<!-- [SidebarCreationSymbol] the + menu's glyphs in their 24 px, some of two symbols. -->
<script lang="ts" module>
  const plus = (x: number, y: number, r: number) => `M${x - r} ${y}h${2 * r}M${x} ${y - r}v${2 * r}`, wide = "M4 3h16a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H4a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3Z";
  export const marks = {
    space: ["M11 5.200h8.200a2.600 2.600 0 0 1 2.600 2.600v12.600a2.600 2.600 0 0 1-2.600 2.600H11a2.600 2.600 0 0 1-2.600-2.600V7.800A2.600 2.600 0 0 1 11 5.200Z", "M6 19.600 2.400 6.900a2.600 2.600 0 0 1 1.800-3.200l7.300-2.100a2.600 2.600 0 0 1 2.600.7", plus(15.1, 14.1, 2.9)],
    folder: ["M3.900 3.600h4.200c.8 0 1.300.2 1.900.7l.9.7c.5.400 1 .6 1.700.6h7.500a3 3 0 0 1 3 3v8.800a3 3 0 0 1-3 3H3.900a3 3 0 0 1-3-3V6.600a3 3 0 0 1 3-3ZM1 9.700h22"],
    group: ["M4 9.200h16a2.700 2.700 0 0 1 2.700 2.700v7.200a2.700 2.700 0 0 1-2.700 2.700H4a2.700 2.700 0 0 1-2.700-2.700v-7.200A2.700 2.700 0 0 1 4 9.200ZM3.700 5.700h16.600M6 2.300h12"],
    easel: ["M2.200 10C5.300 4.700 9.800 2.500 9.800 6.300c0 4.300-6.300 8.900-3.800 10.800s7.700-9.500 10.800-8.200-4.300 7.700-1.900 9c2.100 1.100 4.500-1.200 6.500-3.900"],
    boost: ["M22.800 1.800c.9.700.7 1.800-.1 2.900l-7.900 10.400-3.800-3.100L19.700 2.200c.9-1 2.100-1.200 3.100-.4ZM10.600 13.200c-2.600-.2-4.300 1.200-4.700 3.700-.3 2-1.300 3-2.700 3.700 3.800 2 9.800 1.200 10.400-3.800.1-.7.1-1.300-.1-1.800"],
    split: ["M12.400 3H20a3 3 0 0 1 3 3v1.200M23 16.800V18a3 3 0 0 1-3 3H4a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3h8.400M12 3v18", plus(18.5, 12, 2.9)],
    tab: [wide, plus(12, 12, 4)],
  };
  /** A sparkle, filled. */
  const spark = "M7-.2C7.400 3.400 8.500 4.500 12 5 8.500 5.500 7.400 6.600 7 10.200 6.600 6.600 5.500 5.500 2 5 5.500 4.500 6.600 3.400 7-.2Z";
  export type CreateMarkName = keyof typeof marks;
</script>
<script lang="ts">
  let { name }: { name: CreateMarkName } = $props();
</script>

<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round" overflow="visible" aria-hidden="true">{#each marks[name] as d}<path {d} />{/each}{#if name === "boost"}<path d={spark} fill="currentColor" stroke="none" />{/if}</svg>

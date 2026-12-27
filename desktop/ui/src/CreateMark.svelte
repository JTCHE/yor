<!-- [SidebarCreationSymbol] the + menu's glyphs in their 24 px, our own drawings: the same things in the same places as the Mac's, in lines of one width. -->
<script lang="ts" module>
  /** The three pluses are one size [SidebarCreationSymbol.image], New Tab's: 8.4 px with their round ends. */
  export const arm = 3.3;
  /** Where the Mac's image has the badge of New Space's front card and of New Split's opening. */
  export const badges = { space: [14, 14.5], split: [18.5, 12], tab: [12, 12] } as const;
  const plus = ([x, y]: readonly [number, number]) => `M${x - arm} ${y}h${2 * arm}M${x} ${y - arm}v${2 * arm}`;
  export const marks = {
    space: ["M10.300 5.900h7.400a2.800 2.800 0 0 1 2.800 2.800v11.600a2.800 2.800 0 0 1-2.800 2.800h-7.400a2.800 2.800 0 0 1-2.800-2.800V8.700a2.800 2.800 0 0 1 2.800-2.800Z", "M4.700 18.200 1.900 7.500a2.800 2.800 0 0 1 2-3.400l6.900-1.900a2.800 2.800 0 0 1 2.900.9", plus(badges.space)],
    folder: ["M3.900 3.500h4c.8 0 1.400.2 2 .7l.8.700c.6.500 1.200.7 2 .7h7.400a3 3 0 0 1 3 3v8.900a3 3 0 0 1-3 3H3.900a3 3 0 0 1-3-3v-11a3 3 0 0 1 3-3ZM1 9.900h22"],
    group: ["M4 9.200h16a2.700 2.700 0 0 1 2.700 2.700v7.200a2.700 2.700 0 0 1-2.700 2.700H4a2.700 2.700 0 0 1-2.700-2.700v-7.200A2.700 2.700 0 0 1 4 9.200ZM3.700 5.700h16.600M6 2.300h12"],
    easel: ["M1.500 10.600C4.300 5.500 9.700 2.300 10 6.100c.3 4.300-6.200 9.500-3.700 11.300 2.700 1.900 6.900-9.300 10.300-8 3 1.200-3.500 7.500-1.400 9 1.900 1.300 5.100-1.400 7.300-4.700"],
    boost: ["M11.200 12.200 19.100 2.600a2.100 2.100 0 0 1 3.200 2.700l-7.800 9.600ZC8.100 11.900 6.300 13.700 5.900 16.400c-.3 2-1.200 3.100-2.900 3.900 4 2.300 10.800 1.500 11.500-5.400"],
    split: ["M12 3h8a3 3 0 0 1 3 3v1.200M23 16.800V18a3 3 0 0 1-3 3H4a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3h8v18", plus(badges.split)],
    tab: ["M4 3h16a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H4a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3Z", plus(badges.tab)],
  };
  /** A sparkle, filled. */
  const spark = "M7-.2C7.400 3.400 8.500 4.500 12 5 8.500 5.500 7.400 6.600 7 10.200 6.600 6.600 5.500 5.500 2 5 5.500 4.500 6.600 3.400 7-.2Z";
  export type CreateMarkName = keyof typeof marks;
</script>
<script lang="ts">
  let { name }: { name: CreateMarkName } = $props();
</script>

<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round" overflow="visible" aria-hidden="true">{#each marks[name] as d}<path {d} />{/each}{#if name === "boost"}<path d={spark} fill="currentColor" stroke="none" />{/if}</svg>

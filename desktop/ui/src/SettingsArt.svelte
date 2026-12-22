<!-- The Mac's pictures on Settings' choices (SettingsArt.swift, SettingsPictures.swift): 88 × 56 points on a pastel, the same in the dark. -->
<script lang="ts">
  let { name }: { name: string } = $props();
  const tints = {
    lavender: ["#dbd6f7", "#ada3eb", "#6654d1"], peach: ["#fce0cc", "#f2a880", "#d66129"], sky: ["#cfe3fa", "#80adf0", "#2666d6"], mint: ["#cfedde", "#7ac4a1", "#1f855c"],
  };
  // Each picture's tint, its rows and the one that is open.
  const all: Record<string, [keyof typeof tints, number, number]> = { sidebar: ["lavender", 4, 1], toolbar: ["peach", 3, 0], commandBar: ["sky", 4, 1], webPage: ["sky", 4, 0], homePage: ["mint", 4, 0] };
  const [tint, rows, open] = $derived(all[name] ?? all.sidebar!);
  const [bg, theme, ink] = $derived(tints[tint]);
  const lengths = [1, 0.75, 0.9, 0.55, 0.85];
  const id = $props.id();
</script>

{#snippet lines(count: number, width: number, x: number, y: number)}
  {#each lengths.slice(0, count) as l, i (i)}<rect {x} y={y + i * 4.5} width={width * l} height="2" rx="1" fill="#d6d6d6" />{/each}
{/snippet}
{#snippet field(x: number, y: number, width: number)}
  <rect {x} {y} {width} height="4.4" rx="1.2" fill={ink} fill-opacity="0.85" /><rect x={x + 1.8} y={y + 1.5} width={width * 0.55} height="1.4" rx="0.7" fill="#fff" fill-opacity="0.9" />
{/snippet}

<svg viewBox="0 0 88 56" aria-hidden="true">
  <defs><clipPath id="{id}w"><rect x="9" y="5" width="70" height="46" rx="4" /></clipPath><clipPath id="{id}p"><rect x="27" y="7" width="50" height="42" rx="2.5" /></clipPath></defs>
  <rect width="88" height="56" fill={bg} />
  <rect x="9" y="5" width="70" height="46" rx="4" fill={theme} style="filter: drop-shadow(0 0.6px 0.75px rgb(0 0 0 / 0.18))" />
  <g clip-path="url(#{id}w)">
    {#each ["#ff5f57", "#febc2e", "#28c840"] as light, i (i)}<circle cx={13.1 + i * 3.4} cy="9.6" r="1.1" fill={light} />{/each}
    {#each { length: rows } as _, i (i)}<rect x="11.5" y={15 + i * 5.2} width="13" height="3.2" rx="1" fill="#fff" fill-opacity={i === open ? 0.95 : 0.45} />{/each}
    <rect x="27" y="7" width="50" height="42" rx="2.5" fill="#fff" />
    <g clip-path="url(#{id}p)">
      {#if name === "sidebar"}{@render lines(4, 32, 31, 12)}
      {:else if name === "toolbar"}
        {@render field(29.5, 8.55, 30)}<rect x="27" y="14.5" width="50" height="0.6" fill="#000" fill-opacity="0.1" />{@render lines(4, 32, 31, 19.1)}
      {:else if name === "homePage"}
        <!-- 5 + 2.6 + 5.5 + 2.6 + 5.5 high, in the middle. -->
        <rect x="27" y="7" width="50" height="42" fill={theme} fill-opacity="0.12" /><circle cx="52" cy="19.9" r="2.5" fill={ink} fill-opacity="0.85" />
        <rect x="36" y="25" width="32" height="5.5" rx="1.5" fill="#fff" style="filter: drop-shadow(0 0.6px 0.6px rgb(0 0 0 / 0.18))" />
        <circle cx="39.3" cy="27.4" r="1" fill="none" stroke={ink} stroke-width="0.55" /><path d="M40.05 28.15l.9.9" stroke={ink} stroke-width="0.6" stroke-linecap="round" /><rect x="42.7" y="26.95" width="13" height="1.6" rx="0.8" fill="#d6d6d6" />
        {#each ["#f4b400", "#4285f4", "#db4437", "#0f9d58"] as c, i (i)}<rect x={38 + i * 7.5} y="33.1" width="5.5" height="5.5" rx="1.2" fill-opacity="0.05" /><circle cx={40.75 + i * 7.5} cy="35.85" r="1.3" fill={c} />{/each}
      {:else if name === "webPage"}
        <rect x="27" y="7" width="50" height="42" fill="#1f2a44" fill-opacity="0.9" />
        {#each ["#f4b400", "#4285f4", "#db4437", "#0f9d58", "#ab47bc", "#ff7043"] as c, i (i)}<rect x={35.5 + (i % 3) * 12} y={19.5 + Math.floor(i / 3) * 10} width="9" height="7" rx="1.6" fill={c} fill-opacity="0.85" />{/each}
      {:else}
        {@render lines(5, 40, 31, 12)}<rect x="27" y="7" width="50" height="42" fill="#000" fill-opacity="0.12" />
        <rect x="37" y="16" width="32" height="23.8" rx="1.8" fill="#fff" style="filter: drop-shadow(0 0.6px 0.6px rgb(0 0 0 / 0.18))" />
        <circle cx="40.4" cy="20" r="1" fill="none" stroke={ink} stroke-width="0.55" /><path d="M41.15 20.75l.9.9" stroke={ink} stroke-width="0.6" stroke-linecap="round" />
        <rect x="43.7" y="19.45" width="14" height="1.6" rx="0.8" fill="#d6d6d6" /><rect x="39" y="24.1" width="28" height="0.5" fill="#ebebeb" />
        {#each [0, 1, 2] as i (i)}<rect x="39" y={26.2 + i * 4.2} width="28" height="2.6" rx="0.8" fill={i ? "#ebebeb" : ink} fill-opacity={i ? 1 : 0.85} />{/each}
      {/if}
    </g>
    {#if name === "sidebar"}{@render field(11.5, 14.2, 13)}{/if}
  </g>
  {#if name === "webPage"}<path transform="translate(72 40) scale(0.032)" fill={ink} d="M165.78,224H208a16,16,0,0,0,16-16V170.35A8,8,0,0,0,212.94,163a23.37,23.37,0,0,1-8.94,1.77c-13.23,0-24-11.1-24-24.73s10.77-24.73,24-24.73a23.37,23.37,0,0,1,8.94,1.77A8,8,0,0,0,224,109.65V72a16,16,0,0,0-16-16H171.78a35.36,35.36,0,0,0,.22-4,36,36,0,0,0-72,0,35.36,35.36,0,0,0,.22,4H64A16,16,0,0,0,48,72v32.22a35.36,35.36,0,0,0-4-.22,36,36,0,0,0,0,72,35.36,35.36,0,0,0,4-.22V208a16,16,0,0,0,16,16h42.22" />{/if}
</svg>

<style>
  svg { display: block; width: 149.6px; height: 95.2px; }
</style>

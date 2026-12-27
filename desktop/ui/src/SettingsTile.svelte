<!-- A setting's coloured tile [SettingsTileRow]: 20 points with corners of 5, a white glyph of 10. -->
<script lang="ts">
  import art from "virtual:art";
  let { symbol, colour }: { symbol: string; colour: "blue" | "purple" } = $props();
  const glyph = $derived(art[symbol] ?? art.sparkles!);
</script>

<i style:background={colour === "blue" ? "#3380ff" : "#cc4de6"} aria-hidden="true"><svg width="12" height="12" viewBox={glyph[0]} fill="#fff">{@html glyph[1]}</svg></i>

<style>
  i { flex: none; display: grid; place-items: center; width: 20px; height: 20px; margin-right: -4px; border-radius: 5px; }
</style>

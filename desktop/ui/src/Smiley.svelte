<!-- The face on Settings ▸ Shortcuts' second big key [ShortcutsSmileyFace]: still, or alive once as it shows (smiley.json, by CraCore's DesktopSmiley). -->
<script lang="ts">
  import face from "./smiley.json";

  let { plays, size = 36 }: { plays: boolean; size?: number } = $props();
  let frame = $state(0);
  const pose = $derived(face.poses[frame]!);
  const eye = (x: number, open: number) => { const foot = face.eyeFoot - face.stroke / 2; return `M${x} ${foot}V${foot - Math.max((face.eyeHeight - face.stroke) * open, 0.01)}`; };
  $effect(() => {
    if (!plays) return;
    const from = performance.now();
    let next = requestAnimationFrame(function step(now) {
      frame = Math.min(Math.max(0, Math.round(((now - from) / 1000) * face.fps)), face.poses.length - 1);
      if (frame < face.poses.length - 1) next = requestAnimationFrame(step);
    });
    return () => cancelAnimationFrame(next);
  });
</script>

<svg class="face" width={size} height={size} viewBox="-18 -18 36 36" fill="none" stroke="currentColor" stroke-width={face.stroke} stroke-linecap="round" aria-hidden="true">
  <path transform="translate({pose[1]} {face.neck + pose[2]!}) rotate({pose[0]}) translate(0 {-face.neck})"
    d="{eye(-face.eyeX, pose[3]!)}{eye(face.eyeX, pose[4]!)}M{-face.mouthX} {face.mouthY}Q0 {face.mouthPull} {face.mouthX} {face.mouthY}" />
</svg>

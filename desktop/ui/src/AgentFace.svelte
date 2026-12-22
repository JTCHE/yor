<!-- The face of an agent at work (AgentFace.swift): a drop, round but for its sharp top left corner, with two eyes that blink and
     look about, or along `look`. -->
<script lang="ts">
  let { side, fill = "currentColor", eyes = "#fff", outline, look, still = false }: {
    side: number; fill?: string; eyes?: string; outline?: string; /** Where the eyes look, each way from -1 to 1. */ look?: number[]; still?: boolean;
  } = $props();
  const big = $derived(side / 2), tip = $derived(side * 0.14), line = $derived(outline ? Math.max(1.5, side / 12) : 0);
  const eye = $derived({ w: Math.max(1.6, side * 0.15), h: Math.max(2.2, side * 0.23), gap: side * 0.13 });
  const drop = $derived(`M0 ${tip}A${tip} ${tip} 0 0 1 ${tip} 0H${big}A${big} ${big} 0 0 1 ${big} ${side}A${big} ${big} 0 0 1 0 ${big}Z`);
</script>

<svg class={{ still, about: !look && !still }} width={side} height={side} viewBox="0 0 {side} {side}" aria-hidden="true">
  <path d={drop} {fill} stroke={outline} stroke-width={line} />
  <g style:translate={look ? `${look[0]! * side * 0.09}px ${look[1]! * side * 0.09}px` : undefined}>
    {#each [0, eye.w + eye.gap] as x (x)}<rect x={side * 0.54 - eye.w - eye.gap / 2 + x} y={side * 0.53 - eye.h / 2} width={eye.w} height={eye.h} rx={eye.w / 2} fill={eyes} />{/each}
  </g>
</svg>

<style>
  svg { display: block; flex: none; overflow: visible; }
  g { transition: translate 0.18s ease-out; }
  rect { transform-box: fill-box; transform-origin: center; animation: blink 3.7s infinite; }
  .about g { animation: glance 6.4s infinite; }
  .still rect { animation: none; }
  @keyframes blink { 0%, 95.6%, 100% { scale: 1 1; } 97.5% { scale: 1 0.1; } }
  @keyframes glance { 0%, 24%, 50%, 74%, 100% { translate: 0; } 28%, 46% { translate: -6% 0; } 78%, 96% { translate: 6% 2%; } }
  @media (prefers-reduced-motion: reduce) { rect, .about g { animation: none; } }
</style>

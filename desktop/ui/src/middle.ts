/** .byTruncatingMiddle over the parts of a line: what doesn't fit goes from its middle, "…" in its place. `width` measures a text. */
export function cutMiddle(parts: string[], room: number, width: (text: string) => number): string[] {
  const all = parts.join("");
  if (room <= 0 || width(all) <= room) return parts;
  // By code points: half an emoji is no letter.
  const points = [...all];
  const kept = (n: number) => [points.slice(0, Math.ceil(n / 2)).join(""), points.slice(points.length - Math.floor(n / 2)).join("")] as const;
  let lo = 0, hi = points.length - 1;
  while (lo < hi) { const n = Math.ceil((lo + hi) / 2); if (width(kept(n).join("…")) <= room) lo = n; else hi = n - 1; }
  const [head, tail] = kept(lo), from = head.length, to = all.length - tail.length;
  let at = 0, dotted = false;
  return parts.map((part) => {
    const start = at, end = (at += part.length);
    const before = part.slice(0, Math.max(0, Math.min(end, from) - start)), after = part.slice(Math.max(0, Math.max(start, to) - start));
    const here = !dotted && end > from && start <= from;
    dotted ||= here;
    return before + (here ? "…" : "") + (end > to ? after : "");
  });
}

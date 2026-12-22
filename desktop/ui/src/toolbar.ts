// Where a page's bar puts its address and what it leaves out when it is narrow: PaneToolbarView.layout with CraCore's
// ToolbarRoom and ToolbarAddressPlacement, on widths only the interface can measure.
import type { BarItem } from "./host";

export const navBox = 37, box = 32, gap = 4, copyLead = 20;
const isBox = (i?: BarItem) => !!i && i.kind !== "close";
/** From the first item to the bar's end, 5 px in. */
const widths = (items: BarItem[]) => items.map((it, i) => box + (isBox(it) && isBox(items[i + 1]) && it.kind !== "options" ? gap : 0));
const sum = (list: number[]) => list.reduce((a, b) => a + b, 0);

/** `text`: the address's width. Its pill starts `copyLead` in when the copy glyph shows, with 7 px on both sides of the text.
 *  `taken`: what Windows' buttons have of the bar beyond `width`; the bar's middle counts it. */
export function layBar(left: BarItem[], right: BarItem[], text: number, width: number, inSplit: boolean, taken = 0) {
  const start = 2.5, plain = text + 14, copied = plain + copyLead;
  const plan = (pins: number[], reload: number, settings: number, needed: number, room: number) => {
    let hidden = 0;
    while (hidden < pins.length && room < needed) room += pins[hidden++]!;
    const hidesReload = room < needed && reload > 0;
    if (hidesReload) room += reload;
    return { hidden, hidesReload, hidesSettings: settings > 0 && room < Math.min(needed, 100) };
  };
  // Every pane of a width agrees on the copy glyph: judged on a focused one's buttons.
  const full = width - (start + 3 * navBox + 6) - ((inSplit ? 73 : 41) + box + 6) - 28;
  const copy = !plan([], navBox, box + gap, copied, full).hidesSettings;
  const needed = copy ? copied : plain, all = widths(right), leftEnd = left.length ? start + left.length * navBox + 6 : 0;
  const pins = right.flatMap((it, i) => (it.kind === "extension" ? [all[i]!] : [])), sites = right.findIndex((i) => i.kind === "sites");
  const room = width - (right.length ? 5 : 0) - sum(all) - 6 - leftEnd - 28;
  const { hidden, hidesReload, hidesSettings } = plan(pins, left.some((i) => i.kind === "reload") ? navBox : 0, sites < 0 ? 0 : all[sites]!, needed, room);
  const shownLeft = left.filter((i) => !(hidesReload && i.kind === "reload"));
  let pin = 0;
  const shownRight = right.filter((i) => (i.kind === "extension" ? ++pin > hidden : !(hidesSettings && i.kind === "sites")));
  // Centred on the bar, moved only as far as it takes to clear the buttons.
  const a = shownLeft.length ? start + shownLeft.length * navBox + 6 : 0, b = width - (shownRight.length ? 5 + sum(widths(shownRight)) + 6 : 0);
  const w = Math.min(needed, Math.max(0, b - a - 28));
  const x = Math.max(a + 14, Math.min((width + taken - (copy ? copyLead : 0) - w) / 2, b - 14 - w));
  return { left: shownLeft, right: shownRight, copy, x, width: w };
}

import { expect, it } from "vitest";
import { core, css, number } from "./mac";

it("Media's first visit has the Mac's card, close button and preview rows [MediaWelcomeLook, MediaOptInCard]", () => {
  const m = core("MediaWelcomeLook"), of = (s: string) => css("Media.svelte", s);
  expect(of(".card")).toContain("width: 249px; padding: 31px 13.5px 14px;");
  expect(of(".card")).toContain(`border-radius: ${number(m, "cardCorner")}px`);
  expect(of(".card strong")).toContain(`font-size: ${number(m, "titleSize")}px`);
  expect(of(".card p")).toContain(`font-size: ${number(m, "bodySize")}px`);
  expect(of(".show")).toContain(`border-radius: ${number(m, "buttonCorner")}px; font-size: ${number(m, "buttonTitleSize")}px`);
  expect(of(".dark .card")).toContain(`rgb(${[0, 0, 0].map(() => Math.round(number(m, "darkCard") * 255)).join(" ")})`);
  // From a corner to the other: nearly level on a button this wide, where "to bottom right" would run down it.
  expect(of(".show")).toContain("linear-gradient(100deg,");
  expect(of(".rows b")).toContain(`font-size: ${number(m, "sectionTitleSize")}px`);
  expect(of(".rows i")).toContain(`rgb(var(--w) / ${number(m, "rowFill")})`);
});

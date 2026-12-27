// The download on the Library button, and the list that fans out of it (DownloadMotionTests, DesktopDownloadBinTests).
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { bin, drop, falls, tray, trayEase, tuck } from "../src/flight";
import type { Download } from "../src/host";
import { core, css, mac, number } from "./mac";
import { theWindow } from "./window";

const rows = (...ids: string[]): Download[] => ids.map((id) => ({ id, name: id, line: "", picture: id.startsWith("live") ? "badge" : "file", progress: id.startsWith("live") ? 0.5 : undefined, path: `/d/${id}`, menu: [] }));

describe("their motion", () => {
  const motion = core("DownloadMotion");
  it("has the Mac's numbers", () => {
    expect(motion).toContain(`times: [Double] = [${drop.times.join(", ")}]`);
    expect(motion).toContain(`offsets: [CGFloat] = [${drop.file.join(", ")}]`);
    expect(motion).toContain(`glyphOffsets: [CGFloat] = [${drop.glyph.join(", ")}]`);
    expect([number(motion, "bouncePeak"), number(motion, "turn"), number(motion, "bounceDuration") * 1000]).toEqual([tuck.peak, tuck.turn, tuck.bounceMs]);
    expect([number(motion, "openOmega"), number(motion, "openDuration") * 1000, number(motion, "closeOffset"), number(motion, "closeDuration") * 1000]).toEqual([tray.omega, tray.ms, tray.close, tray.closeMs]);
    expect(motion).toContain(`${tray.from} + ${tray.each} * CGFloat(row)`);
    expect(motion).toContain("binShown ? 0 : 0.125");
    expect(motion).toContain("pointerInDock ? 0.5 : 0.07");
    expect(mac("Sidebar/List/SidebarView")).toContain(`binOffset = CGSize(width: ${bin.x}, height: ${bin.y})`);
    expect(falls(drop.file)[1]).toEqual({ translate: "0 12px", offset: 0.375, easing: "linear" });
    expect(trayEase.startsWith("linear(0, ") && trayEase.endsWith(", 1)")).toBe(true);
  });
  it("draws a file's icon whole in its row, whatever size the system has it in", () => {
    expect(css("Downloads.svelte", ".picture img")).toContain("width: 100%; height: 100%; object-fit: contain");
  });
  it("brings the tabs back once the rows have gone", () => {
    expect(css("Sidebar.svelte", ".spaces")).toContain("--shade 0.13s ease-in-out 0.11s");
    expect(css("Sidebar.svelte", ".spaces.shaded")).toContain("--shade 0.18s ease-in-out");
  });
});

describe("the Library button", () => {
  const w = theWindow();
  const on = () => document.querySelector<HTMLElement>("[data-library] .bin"), list = () => document.querySelector("ul[aria-label=Downloads]")!;
  it("has the file of a finished download, faint while its window is behind, and goes to Downloads", () => {
    const tell = w.retell((s) => ({ ...s, downloads: {}, bin: { n: 3, name: "cra.zip", running: false } }));
    expect(on()!.querySelector("img")!.getAttribute("src")).toContain("cloud.zip");
    expect(on()!.style.left).toBe("9px");
    w.place({ active: false, maximized: false, hovered: "", pressed: "" });
    expect(on()!.classList.contains("away")).toBe(true);
    w.place({ active: true, maximized: false, hovered: "", pressed: "" });
    w.fire(document.querySelector("[data-library]")!, "click");
    expect(w.last("library")).toEqual({ do: "library", title: "show", url: "downloads" });
    tell({ ...w.now, library: undefined, downloads: { progress: 0.5 }, bin: { n: 4, name: "b.zip", running: true } });
    expect(on()!.querySelector("[role=progressbar]")).not.toBeNull();
    tell({ ...w.now, downloads: {}, bin: undefined });
    expect(on()).toBeNull();
  });
  it("opens its list as a fan, the highest from furthest and its own download from the button", () => {
    vi.useFakeTimers();
    try {
      const tell = w.retell((s) => ({ ...s, library: undefined, downloads: { rows: rows("a", "b", "live-3"), progress: 0.5 }, bin: { n: 3, name: "c", running: true, row: "live-3" } }));
      const from = () => [...list().querySelectorAll("li")].map((e) => e.style.getPropertyValue("--from"));
      expect(from().slice(0, 2)).toEqual(["108px", "66px"]);
      expect(list().querySelectorAll("li.button")).toHaveLength(1);
      expect(on()!.classList.contains("listed")).toBe(true);
      tell({ ...w.now, downloads: { progress: 0.5 }, bin: { n: 3, name: "c", running: true } });
      expect(list().classList.contains("shown")).toBe(false);
      expect(list().querySelectorAll("li")).toHaveLength(3);
      vi.advanceTimersByTime(300);
      flushSync();
      expect(list().querySelectorAll("li")).toHaveLength(0);
    } finally { vi.useRealTimers(); }
  });
});

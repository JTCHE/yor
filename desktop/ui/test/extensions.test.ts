import { describe, expect, it } from "vitest";
import type { ExtensionsState, ShellState } from "../src/host";
import { theWindow } from "./window";

const page = (extensions: ExtensionsState) => (s: ShellState): ShellState => ({ ...s, settings: { page: "extensions", tab: "extensions", tabs: [{ id: "extensions", title: "Extensions", first: "extensions", pages: [] }], sections: [], extensions } as unknown as ShellState["settings"] });
const button = (text: string) => [...document.querySelectorAll<HTMLButtonElement>("button")].find((b) => b.textContent!.trim().startsWith(text))!;

describe("Settings ▸ Extensions", () => {
  const w = theWindow();
  const own = { id: "b", name: "Buoy", version: "1.2", description: "Floats", lines: [], profile: "Default", shares: true };
  const shared = { id: "b", name: "Buoy", version: "1.2", lines: ["Shared with every profile"], on: true, stop: "Stop Sharing (uncheck the other profiles first)", canStop: false,
    menu: [{ folder: "Default", title: "Personal (its settings)", on: true, off: true }, { folder: "Profile W", title: "Work", on: true }] };

  it("lists each profile's, and adds one", () => {
    const tell = w.retell(page({ sections: [{ title: "Personal", rows: [own] }] }));
    expect(document.querySelector(".setting b")!.textContent).toBe("Buoy 1.2");
    w.fire(button("Remove…"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "remove", url: "b", text: "Default" });
    w.fire(button("Share across"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "sheet", url: "b", text: "Default" });
    w.fire(button("Install from .crx"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "addFile" });
    tell(page({ sections: [], problem: "Not a package" })(w.now));
    expect(document.querySelector(".none")!.textContent).toContain("No extensions installed.");
    expect(document.querySelector("[role=alert]")!.textContent).toBe("Not a package");
  });
  it("a shared one has a switch and its profiles", () => {
    w.retell(page({ sections: [{ title: "Shared across Profiles", rows: [shared] }] }));
    const box = document.querySelector<HTMLInputElement>("[role=switch]")!;
    box.checked = false; w.fire(box, "change");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "switch", url: "b", on: false });
    w.fire(button("Profiles"), "click");
    const rows = [...document.querySelectorAll<HTMLButtonElement>(".menu button")];
    expect(rows.map((r) => [r.disabled, r.getAttribute("aria-checked")])).toEqual([[true, "true"], [false, "true"], [true, null]]);
    // Escape closes the menu alone.
    w.key("Escape", 27);
    expect(document.querySelector(".menu")).toBeNull();
    expect(w.last("closeSettings")).toBeUndefined();
    w.fire(button("Profiles"), "click");
    w.fire(document.querySelectorAll(".menu button")[1]!, "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "include", url: "b", text: "Profile W", on: false });
  });
  it("the sheet picks who gets it", () => {
    const sheet = { id: "b", home: "Default", title: "Share “Buoy” across Profiles", message: "…", profiles: [{ folder: "Default", title: "Personal (set up here)", on: true, off: true }, { folder: "P1", title: "Work", on: true }, { folder: "P2", title: "School", on: false }] };
    w.retell(page({ sections: [], sheet }));
    const boxes = () => [...document.querySelectorAll<HTMLInputElement>(".sheet input")].map((b) => b.checked);
    expect(boxes()).toEqual([true, true, false]);
    w.fire(button("Select All"), "click");
    expect(boxes()).toEqual([true, true, true]);
    w.fire([...document.querySelectorAll(".sheet button")].find((b) => b.textContent === "Share")!, "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "share", url: "b", text: "Default\nP1\nP2" });
    w.fire(button("Select None"), "click");
    expect((button("Share") as HTMLButtonElement).disabled).toBe(true);
    w.key("Escape", 27);
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "closeSheet" });
  });
});

describe("A pinned extension's button", () => {
  const w = theWindow();
  it("has its menu, with its own rows and its access to the site", () => {
    const tile = { id: "b", name: "Buoy", pinned: true, ringed: false, menu: [[{ action: "store", title: "Buoy" }], [{ action: "item:slock", title: "Lock", on: true }], [{ action: "", title: "This Can Read and Change Site Data", under: [[{ action: "access:onClick", title: "When You Click the Extension" }]] }]] };
    w.retell((s) => ({ ...s, siteControls: { tiles: [tile], more: [], settings: [], canBoost: false, boosts: [], secure: true } }));
    w.fire(document.querySelector(".tile[aria-label=Buoy]")!, "contextmenu");
    const rows = [...document.querySelectorAll("[role^=menuitem]")];
    expect(rows.map((r) => r.textContent!.replace(/[✓▸›]/g, "").trim())).toEqual(["Buoy", "Lock", "This Can Read and Change Site Data"]);
    w.fire(rows[1]!, "click");
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", title: "item:slock", url: "b" });
  });
});

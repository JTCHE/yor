// Air Traffic Control's rules in the window, which tells them anew at each change.
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import type { ShellState } from "../src/host";
import { theWindow } from "./window";

describe("Air Traffic Control", () => {
  const w = theWindow(), by = (label: string) => document.querySelector<HTMLElement>(`[aria-label="${label}"]`)!;
  const type = (field: HTMLInputElement, value: string) => { field.value = value; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync(); };
  it("a route has as many addresses as it needs", async () => {
    const settings = (more?: string[], text = "mail.test") => (s: ShellState): ShellState => ({ ...s, settings: { page: "behavior", tab: "behavior", tabs: [{ id: "behavior", title: "Behavior", first: "behavior", pages: [] }], sections: [],
      routes: { routes: [{ id: "r1", match: "contains", text, ...(more && { more }), to: { opens: "recent" } }], usual: { opens: "recent" } } } as unknown as ShellState["settings"] });
    const told = w.retell(settings()), tell = (more?: string[], text?: string) => told(settings(more, text)(w.now));
    const fields = () => [...document.querySelectorAll<HTMLInputElement>(".route input")];
    by("Add Address").click();
    expect(w.sent.at(-1)).toEqual({ do: "routes", title: "addAddress", id: "r1" });
    tell([""]);
    await vi.waitFor(() => expect(document.activeElement).toBe(fields()[1]));   // ready to type in
    expect(fields().map((f) => f.getAttribute("aria-label"))).toEqual(["URL", "Link URL 2"]);
    type(fields()[1]!, "post.test");
    expect(w.sent.at(-1)).toEqual({ do: "routes", title: "text", id: "r1", url: "post.test", n: 1 });
    tell(["post.test"]);
    expect([document.querySelector("[aria-label=Remove]"), document.querySelectorAll("[aria-label='Remove Address']").length]).toEqual([null, 2]);
    by("Remove Address").click();
    expect(w.sent.at(-1)).toEqual({ do: "routes", title: "removeAddress", id: "r1", n: 0 });
    tell(undefined, "post.test");
    await vi.waitFor(() => expect(document.activeElement).toBe(fields()[0]));
    expect(fields().map((f) => f.value)).toEqual(["post.test"]);
    // The last one's takes the route with it.
    by("Remove").click();
    expect(w.sent.at(-1)).toEqual({ do: "routes", title: "remove", id: "r1" });
  });
});

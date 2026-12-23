// A page whose process ended takes no key: the window asks for them, again when what was over the page goes.
import { describe, expect, it } from "vitest";
import { theWindow } from "./window";

const w = theWindow();
const asked = () => w.sent.filter((c) => c.do === "takeKeys").length;

describe("a crashed page", () => {
  it("leaves the keys to the window", () => {
    const tell = w.retell((s) => ({ ...s, page: undefined, bar: undefined }));
    expect(asked()).toBe(0);
    const page = { ...w.now.page, crashes: [{ page: "a", before: "Maybe ", link: "reload", after: "", code: "Error code: 9" }] };
    tell({ ...w.now, page });
    expect(asked()).toBe(1);
    tell({ ...w.now, page: { ...page, crashes: [{ ...page.crashes[0]!, page: "b" }] } });
    expect(asked()).toBe(2);
    tell({ ...w.now, page: undefined });
    expect(asked()).toBe(2);
  });
});

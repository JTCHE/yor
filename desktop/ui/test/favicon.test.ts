import { flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach, expect, it } from "vitest";
import Favicon from "../src/Favicon.svelte";
import type { Command } from "../src/host";
import { icons } from "../src/icons.svelte";

let got: Command[], shown: Record<string, unknown>[];
const show = (props: { url?: string; row?: { id: string; profile?: string }; asks?: boolean }) => { shown.push(mount(Favicon, { target: document.body, props })); flushSync(); };
const sources = () => [...document.querySelectorAll("img")].map((i) => i.getAttribute("src")!);
const query = (src: string) => Object.fromEntries(new URL(src, "chrome://yor/").searchParams);

beforeEach(() => { window.craEngine = { send: () => {} }; got = []; shown = []; icons.turns = {}; icons.send = (c) => got.push(c); });
afterEach(() => { for (const one of shown) unmount(one); delete window.craEngine; });

it("asks for a tab's icon in its own profile", () => {
  show({ url: "https://chat.example/c/1?a=b&c", row: { id: "T1", profile: "Profile 2" } });
  expect(query(sources()[0]!)).toEqual({ tab: "T1", profile: "Profile 2", page: "https://chat.example/c/1?a=b&c", size: "32", n: "0.0.0" });
});

it("asks again as an icon comes, for the rows it is for alone", () => {
  show({ url: "https://chat.example/", row: { id: "T1" } });
  show({ url: "https://chat.example/old", row: { id: "T2" } });
  show({ url: "https://other.example/", row: { id: "T3" } });
  const before = sources();
  icons.turns = { T1: 1 }; flushSync();
  expect(sources().map((s, i) => s !== before[i])).toEqual([true, false, false]);
  const own = sources();
  icons.turns = { T1: 1, "chat.example": 2 }; flushSync();
  expect(sources().map((s, i) => s !== own[i])).toEqual([true, true, false]);
  const both = sources();
  icons.turns = { ...icons.turns }; flushSync();
  expect(sources()).toEqual(both);
});

it("has the square until one comes, and says so once", () => {
  show({ url: "https://chat.example/", row: { id: "T1" } });
  document.querySelector("img")!.dispatchEvent(new Event("error")); flushSync();
  expect(document.querySelector("img")).toBeNull();
  expect(document.querySelector("span[data-icon='sidebar T1']")).not.toBeNull();
  expect(got).toEqual([{ do: "iconWanted", url: "https://chat.example/", id: "T1" }]);
  icons.turns = { "chat.example": 1 }; flushSync();
  expect(query(sources()[0]!).n).toBe("0.1.0");
});

it("a page nobody asked for isn't asked for its icon", () => {
  show({ url: "https://popup.example/" });
  document.querySelector("img")!.dispatchEvent(new Event("error")); flushSync();
  expect(got).toEqual([]);
});

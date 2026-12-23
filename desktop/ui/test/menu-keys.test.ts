import { describe, expect, it } from "vitest";
import type { MenuItem } from "../src/menus";
import { addressMenu, folderMenu, spaceMenu, splitMenu, tabMenu } from "../src/menus";
import type { Row } from "../src/host";
import { theWindow } from "./window";

/** The shortcut of each row that has one, by its title. */
const keysOf = (items: MenuItem[]) => Object.fromEntries(items.flatMap((i) => (i !== "line" && i.keys ? [[i.title, i.keys]] : [])));

describe("a menu's rows have their commands' shortcuts at the right [MenuItems.add(_:action:)]", () => {
  const w = theWindow();
  const keys = Object.fromEntries(["copyURL", "renameTab", "cast", "addSplitView", "duplicateTab", "unloadTab", "muteTab", "closeTab", "flipSplitOrientation", "newFolder", "manageSpaces", "capturePage", "captureFullPage", "toggleToolbar"].map((id) => [id, `<${id}>`]));
  const shell = () => ({ ...w.now, tipKeys: keys }), space = () => w.now.spaces[0]!;
  const row = (): Row => ({ ...space().today[0]!, id: "x", url: "https://x.test/", children: [] });
  it("a tab's", () => {
    expect(keysOf(tabMenu(row(), false, space(), shell()))).toMatchObject({ "Copy Link": "<copyURL>", "Rename…": "<renameTab>", Duplicate: "<duplicateTab>", "Archive Tab": "<closeTab>", Mute: "<muteTab>", "Unload Tab": "<unloadTab>", "Cast…": "<cast>" });
    expect(keysOf(tabMenu(row(), true, space(), shell()))["Remove Pin"]).toBeUndefined();
  });
  it("a split's, whose rows aren't the open tab's", () => {
    const split = { ...row(), split: { vertical: true, full: false, named: false } } as unknown as Row;
    expect(keysOf(splitMenu(split, false, space(), shell()))).toEqual({ "Add Tab…": "<addSplitView>", "Convert to Horizontal Split View": "<flipSplitOrientation>" });
  });
  it("a space's and a folder's", () => {
    expect(keysOf(spaceMenu(space(), shell(), "list"))).toEqual({ "New Folder": "<newFolder>", "Manage Spaces…": "<manageSpaces>" });
    expect(keysOf(folderMenu({ ...row(), folder: true } as Row, true, space(), shell()))).toEqual({});
  });
  it("the sidebar's address'", () => {
    expect(keysOf(addressMenu(row(), keys))).toEqual({ "Copy URL": "<copyURL>", "Capture…": "<capturePage>", "Capture Full Page": "<captureFullPage>", "Show as Toolbar": "<toggleToolbar>" });
  });
});

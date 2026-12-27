declare module "virtual:glyphs" { const made: { symbols: Record<string, string>; glyphs: Record<string, import("../icons").Glyph> }; export default made; }
declare module "virtual:glyphs-more" { const made: import("../icons").More; export default made; }
declare module "virtual:emoji" { const made: import("../icons").Emoji[]; export type Entry = import("../icons").Entry; export default made; }
declare module "virtual:art" { const made: Record<string, import("../icons").Glyph>; export default made; }

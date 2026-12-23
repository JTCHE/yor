// What the interface draws, next to the Mac app's own source: a component's CSS, and a number of CraCore or of Sources/Cra.
import { existsSync, readFileSync } from "node:fs";

/** What a component's CSS says for a selector, its declarations in one line. */
export const css = (file: string, selector: string) => [...readFileSync(`src/${file}`, "utf8").matchAll(/^ {2}([^{}\n]+) \{([^}]*)\}/gm)].filter((r) => r[1] === selector).map((r) => r[2]!.replace(/\s+/g, " ").trim()).join(" ");
// In the test's container they are at its root.
const at = (path: string) => [`../../${path}`, `/${path}`].find(existsSync)!;
export const core = (file: string) => readFileSync(at(`Packages/CraCore/Sources/CraCore/${file}.swift`), "utf8");
export const mac = (file: string) => readFileSync(at(`Sources/Cra/UI/${file}.swift`), "utf8");
/** `static let name … = 12.5` */
export const number = (source: string, name: string) => Number(new RegExp(`static let ${name}\\b[^=\\n]*= (-?[\\d.]+)`).exec(source)![1]);

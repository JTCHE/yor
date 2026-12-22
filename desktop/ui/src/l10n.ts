// The interface's text in Cra's language, as L10n.tr is the shell's: English is the key, "%@" its values. The shell sends
// the translations once (Host's `texts`), before the interface is drawn (main.ts); without one, a text is its English.
let texts: Readonly<Record<string, string>> = {}, language = "en";

export function install(to: string | undefined, table: Readonly<Record<string, string>> = {}): void { language = to ?? "en"; texts = table; }

/** `key` with "%@" (or "%1$@") as its values and "%%" as "%" (L10nFormat.fill). */
function fill(text: string, values: readonly unknown[]): string {
  let next = 0;
  return text.replace(/%(?:(\d+)\$)?@|%%/g, (found, at?: string) => found === "%%" ? "%" : String(values[at ? Number(at) - 1 : next++] ?? ""));
}
/** What the app is called where its English says "Cra", as CraCore's DesktopBrand.words: the shell's texts come with it. The Mac's browser and
    the folder both write keep theirs. */
export const named = (text: string): string => /Cra|:\/\//.test(text)
  ? text.replace(/(?<![\p{L}\p{N}“/\\._-]|«[ \u00a0\u202f]?)Cra(?![\p{L}\p{N}_]| by Victor| de Victor| for Mac| pour Mac| \(Mac\))/gu, "Yor").replace(/(?:chrome|cra):\/\//g, "yor://") : text;
/** L10nPseudo: brackets around whatever went through here (CRA_PSEUDO_L10N=1). */
const has = (key: string) => Object.hasOwn(texts, key);
const shown = (key: string): string => language === "pseudo" ? `[${named(key)}]` : has(key) ? texts[key]! : named(key);

export const t = (key: string, ...values: unknown[]): string => fill(shown(key), values);

/** Text written elsewhere, looked up as it is (L10n.lookup). `english`: of a word with two meanings, under a key of its own. */
export const lookup = (text: string, english = text): string => { const key = text.replaceAll("%", "%%"); return has(key) || language === "pseudo" ? fill(shown(key), []) : named(english); };

/** What is before and after the one value of `key`, for a value drawn another way. */
export function halves(key: string): [string, string] {
  const [before = "", after = ""] = shown(key).split(/%(?:1\$)?@/);
  return [fill(before, []), fill(after, [])];
}

/** Counted text (L10n.plural): "%lld tabs", with its English for one. The forms come as "%lld tabs|few". */
export function plural(key: string, one: string, n: number): string {
  const kind = language === "en" || language === "pseudo" ? undefined : new Intl.PluralRules(language).select(n);
  const form = (kind && (texts[`${key}|${kind}`] ?? texts[`${key}|other`])) ?? named(n === 1 ? one : key);
  return (language === "pseudo" ? `[${form}]` : form).replace(/%(?:1\$)?lld/, String(n));
}

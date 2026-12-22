// The interface's text in Cra's language, as L10n.tr is the shell's: English is the key, "%@" its values. The shell sends
// the translations once (Host's `texts`), before the interface is drawn (main.ts); without one, a text is its English.
let texts: Readonly<Record<string, string>> = {}, language = "en";

export function install(to: string | undefined, table: Readonly<Record<string, string>> = {}): void { language = to ?? "en"; texts = table; }

/** `key` with "%@" (or "%1$@") as its values and "%%" as "%" (L10nFormat.fill). */
function fill(text: string, values: readonly unknown[]): string {
  let next = 0;
  return text.replace(/%(?:(\d+)\$)?@|%%/g, (found, at?: string) => found === "%%" ? "%" : String(values[at ? Number(at) - 1 : next++] ?? ""));
}
/** L10nPseudo: brackets around whatever went through here (CRA_PSEUDO_L10N=1). */
const has = (key: string) => Object.hasOwn(texts, key);
const shown = (key: string): string => language === "pseudo" ? `[${key}]` : has(key) ? texts[key]! : key;

export const t = (key: string, ...values: unknown[]): string => fill(shown(key), values);

/** Text written elsewhere, looked up as it is (L10n.lookup). `english`: of a word with two meanings, under a key of its own. */
export const lookup = (text: string, english = text): string => { const key = text.replaceAll("%", "%%"); return has(key) || language === "pseudo" ? fill(shown(key), []) : english; };

/** What is before and after the one value of `key`, for a value drawn another way. */
export function halves(key: string): [string, string] {
  const [before = "", after = ""] = shown(key).split(/%(?:1\$)?@/);
  return [fill(before, []), fill(after, [])];
}

/** Counted text (L10n.plural): "%lld tabs", with its English for one. The forms come as "%lld tabs|few". */
export function plural(key: string, one: string, n: number): string {
  const kind = language === "en" || language === "pseudo" ? undefined : new Intl.PluralRules(language).select(n);
  const form = (kind && (texts[`${key}|${kind}`] ?? texts[`${key}|other`])) ?? (n === 1 ? one : key);
  return (language === "pseudo" ? `[${form}]` : form).replace(/%(?:1\$)?lld/, String(n));
}

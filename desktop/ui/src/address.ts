/** What typed text opens: an address as it is or with https://, anything else a search. */
export function addressFor(typed: string, search = "https://www.google.com/search?q="): string | undefined {
  const text = typed.trim();
  if (!text) return undefined;
  if (/^(https?|file|chrome|about|view-source|data|blob):/i.test(text)) return text;
  const host = text.split(/[/?#]/, 1)[0] ?? "";
  const name = host.replace(/:\d+$/, "");
  const local = name === "localhost" || /^\d{1,3}(\.\d{1,3}){3}$/.test(name) || /^\[[0-9a-f:]+\]$/i.test(name);
  if (!/\s/.test(text) && (local || /^[^\s.@]+(\.[^\s.@]+)*\.[a-z\u00a1-\uffff][a-z0-9\u00a1-\uffff-]+$/i.test(name))) {
    return `${local ? "http" : "https"}://${text}`;
  }
  return search + encodeURIComponent(text);
}

/** An address as the toolbar shows it: its site, or Chromium's page by the app's name (ChromePageAddress). */
export function shownAddress(url: string | undefined): string {
  if (!url) return "";
  try {
    const u = new URL(url);
    if (u.protocol === "chrome:") return `yor://${u.host}`;
    return u.host ? u.host.replace(/^www\./, "") : url;
  } catch {
    return url;
  }
}

// Reading and working on pages (shell_test reading): Reader. A part of shell_test.cc.

// What the engine says of the page `id`.
bool Says(const std::string& verb, const std::string& id, const std::string& more = "") { return Do(verb, id, more); }
std::string Loaded(const std::string& title, const std::string& address) {
  Expect(Send("{\"do\":\"openTab\",\"url\":\"" + address + "\",\"title\":\"" + title + "\"}"), "a tab");
  const std::string id = IdOf(title);
  Expect(Says("pageCommitted", id, Quoted("url", address)) && Says("pageNav", id, ",\"on\":true") && Says("pageNav", id, ",\"on\":false"), "and its page");
  return id;
}

void Reader() {
  Expect(!Has("\"reader\":"), "no page, no Reader");
  orders.clear();
  const std::string page = Loaded("Lighthouses", "https://read.test/article");
  Expect(orders.find("bestScore") != std::string::npos && AnswerTo("evaluate", page, "900"), "a loaded page says how much text it has");
  Expect(!Has("\"reader\":"), "its button is off, as on the Mac");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"pages\"}") && Send("{\"do\":\"setSetting\",\"title\":\"showReaderButton\",\"url\":\"on\"}") && Send("{\"do\":\"closeSettings\"}") && Has("\"reader\":false"), "and shows once asked for");
  orders.clear();
  Expect(Key('R', kCtrl | kAlt, kBefore) == 0 && Key('R', kCtrl | kAlt, kAfter) == 1 && Ordered("attachShadow") && Ordered("--size: 19px"), "Ctrl+Alt+R, which the page may take first, reads the article");
  Expect(!Has("\"readers\":") && AnswerTo("evaluate", page, "open") && Has("\"readers\":[{\"close\":\"Hide Reader (Ctrl+Alt+R)\"") && Has("\"reader\":true"), "and lays it over the page");
  Expect(Has("\"title\":\"Hide Reader\"") && Ordered("\"do\":\"focusPage\""), "which has the keys");
  Expect(Do("reader", page, Quoted("title", "menu")) && Has("\"size\":\"19 pt\""), "Aa");
  orders.clear();
  Expect(Do("reader", page, Quoted("title", "theme:sepia")) && Has("\"dark\":false") && Ordered("--ground: #f5ecd9") && !Ordered("attachShadow"), "restyles it in place");
  Expect(!Do("reader", page, Quoted("title", "theme:pink")) && Do("reader", page, Quoted("title", "menuClosed")) && !Has("\"size\":\"19 pt\""), "and closes");
  orders.clear();
  Expect(Key(0x1B, 0, kBefore) == 1 && !Has("\"readers\":") && Ordered("__craReader?.close()") && Has("\"reader\":false"), "Escape goes back to the page");
  Expect(Key(0x1B, 0, kBefore) == 0, "which has the next one");
  Expect(Send("{\"do\":\"perform\",\"title\":\"readerMode\"}") && AnswerTo("evaluate", page, "open") && Has("\"readers\":["), "again");
  Expect(Says("pageCommitted", page, Quoted("url", "https://read.test/next")) && !Has("\"readers\":") && !Has("\"reader\":"), "another page ends it");
  Expect(Send("{\"do\":\"perform\",\"title\":\"readerMode\"}") && AnswerTo("evaluate", page, "") && !Has("\"readers\":") && Has("No article to read on this page"), "one with nothing to read says so");
  Expect(Act(page, "archive") && Send("{\"do\":\"pageAnswered\",\"id\":\"" + page + "\",\"on\":true}"), "put away");
}

// A tab's Cast… is about its page: that tab shows, then Chrome's dialog opens.
void Cast() {
  const std::string first = Tab("CastOne"), second = Tab("CastTwo");
  orders.clear();
  Expect(Act(first, "cast") && Selected() == first && Ordered("\"do\":\"cast\",\"id\":\"" + first + "\""), "Cast… shows the tab it is on");
  Expect(Act(first, "archive") && Act(second, "archive"), "put away");
}

// Install Page as App…: the engine reads the site, the sheet names it, and it opens; its links leave it by the setting.
void Apps() {
  const std::string page = Loaded("(3) Mail", "https://mail.test/inbox");
  orders.clear();
  Expect(Send("{\"do\":\"perform\",\"title\":\"installApp\"}") && AnswerTo("prepareApp", page, "") && Has("This Page Can\u2019t Be Installed"), "one that can't be says so");
  Expect(Send("{\"do\":\"perform\",\"title\":\"installApp\"}") && AnswerTo("prepareApp", page, "{\\\"name\\\":\\\"(3) Mail\\\",\\\"start\\\":\\\"https://mail.test/\\\",\\\"icon\\\":\\\"aGk=\\\"}"), "read");
  Expect(Has("\"title\":\"Install Page as App\"") && Has("\"input\":\"Mail\"") && Has("\"picture\":\"aGk=\""), "the sheet has its name, without the count, and its icon");
  Expect(Send("{\"do\":\"dialog\",\"n\":0,\"title\":\" My  Mail \"}") && Ordered("\"do\":\"finishApp\"") && Ordered("\"text\":\"My Mail\""), "Install, under the name typed");
  Expect(AnswerTo("finishApp", page, "abcd") && Has("Installed My Mail") && Ordered("\"do\":\"launchApp\",\"profile\":\"Default\",\"text\":\"abcd\""), "it opens at once");
  Expect(AnswerTo("apps", "", "[{\\\"id\\\":\\\"abcd\\\",\\\"name\\\":\\\"My Mail\\\",\\\"start\\\":\\\"https://mail.test/\\\",\\\"scope\\\":\\\"https://mail.test/\\\"}]"), "and is listed");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"behavior\"}") && Send("{\"do\":\"setSetting\",\"title\":\"installedApps\"}") && Has("\"apps\":{\"rows\":[{\"host\":\"mail.test\",\"name\":\"My Mail\"}]}"), "in the settings");
  const char* away = "{\"do\":\"appLink\",\"url\":\"https://other.test/away\",\"text\":\"https://mail.test/\"}";
  Expect(!Send("{\"do\":\"appLink\",\"url\":\"https://mail.test/two\",\"text\":\"https://mail.test/\"}"), "its own links stay");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"appLinks\",\"url\":\"stayInApp\"}") && !Send(away), "others too, when asked");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"appLinks\",\"url\":\"openInCra\"}") && Send("{\"do\":\"closeSettings\"}"), "or open in Cra");
  orders.clear();
  Expect(Send(away) && Ordered("newWindow"), "else they open in Cra, where Air Traffic Control sends them");
  Expect(Send("{\"do\":\"apps\",\"title\":\"remove\",\"n\":0}") && Ordered("\"do\":\"removeApp\"") && AnswerTo("removeApp", "", "removed") && AnswerTo("apps", "", "[]"), "removed");
  Expect(!Send("{\"do\":\"apps\",\"title\":\"open\",\"n\":0}"), "and gone");
  Expect(Act(page, "archive"), "put away");
}

// Notify Me: a page is read by the engine, compared here, and the system says what changed.
void Watching() {
  const std::string page = Loaded("Shoes", "https://shop.test/shoes");
  const auto read = [&](const char* price) { return AnswerTo("readPage", "", std::string("{\\\"url\\\":\\\"https://shop.test/shoes\\\",\\\"truncated\\\":false,\\\"contentType\\\":\\\"text/html\\\",\\\"title\\\":\\\"Shoes\\\",\\\"text\\\":\\\"Red shoes for running on roads and paths, with laces and a sole that lasts for years\\\\nPrice: ") + price + "\\\"}"); };
  Expect(!Has("\"watches\":true") && Act(page, "notifyMe") && !Has("\"notifyMe\":{"), "off, it is nowhere");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"pages\"}") && !Has("Watched Pages") && Send("{\"do\":\"setSetting\",\"title\":\"notifyMe\",\"url\":\"on\"}") && Has("Watched Pages") && Send("{\"do\":\"closeSettings\"}") && Has("\"watches\":true"), "on");
  Expect(Act(page, "notifyMe") && Has("\"notifyMe\":{\"interval\":\"daily\"") && Has("\"page\":\"Shoes\""), "a tab's menu asks what to look for");
  orders.clear();
  Expect(Send("{\"do\":\"notifyMe\",\"title\":\"confirm\",\"text\":\"price below $300\",\"url\":\"hourly\"}") && !Has("\"notifyMe\":{") && Has("Yor will check this page every hour"), "and watches");
  Settle();
  Expect(Ordered("\"do\":\"readPage\"") && Ordered("https://shop.test/shoes") && read("$349.99"), "read once, to compare with");
  Settle();
  Expect(!Ordered("\"do\":\"notify\""), "which is no news");
  Expect(Act(page, "notifyMe") && Has("\"lookFor\":\"price below $300\"") && Has("\"watched\":true") && Send("{\"do\":\"notifyMe\",\"title\":\"close\"}"), "the page's watch is edited");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"pages\"}") && Send("{\"do\":\"setSetting\",\"title\":\"watchedPages\"}") && Has("price below $300 \u00b7 Every Hour"), "and listed");
  const size_t row = state.find("\"rows\":[", state.find("\"watches\":{"));
  const std::string watch = state.substr(state.find("\"id\":\"", row) + 6, 36);
  orders.clear();
  Expect(Do("notifyMe", watch, Quoted("title", "checkNow")), "Check Now");
  Settle();
  Expect(read("$279.99"), "reads it again");
  Settle();
  Expect(Ordered("\"do\":\"notify\"") && Ordered("$279.99, was $349.99"), "and a match is the system's to say");
  Expect(Send("{\"do\":\"mayRead\",\"url\":\"https://shop.test/two\"}") && !Send("{\"do\":\"mayRead\",\"url\":\"http://192.168.1.1/\"}") && !Send("{\"do\":\"notified\",\"title\":\"nobody\"}"), "a watched page never goes to the local network");
  Expect(Do("notifyMe", watch, Quoted("title", "remove")) && !Do("notifyMe", watch, Quoted("title", "remove")) && Send("{\"do\":\"notifyMe\",\"title\":\"closeList\"}") && Send("{\"do\":\"closeSettings\"}"), "removed");
  Expect(Act(page, "archive"), "put away");
}

void Reading() {
  Reader();
  Cast();
  Apps();
  Watching();
}

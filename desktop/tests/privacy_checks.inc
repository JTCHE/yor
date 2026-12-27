// What the person deleted or hid (shell_test privacy): history deleted on Chromium's pages leaves Yor's too, and a locked space
// shows nothing. A part of shell_test.cc.

// The number of the last message to the DevTools of the page `id` that has `words`.
std::string Asked(const std::string& id, const std::string& words) {
  const std::string from = "\"do\":\"agent\",\"id\":\"" + id + "\",\"text\":\"{\\\"id\\\":";
  for (size_t at = orders.rfind(from); at != std::string::npos; at = at ? orders.rfind(from, at - 1) : std::string::npos) {
    if (orders.substr(at, orders.find("{\"run\":", at) - at).find(words) == std::string::npos) continue;
    const size_t n = at + from.size();
    return orders.substr(n, orders.find(',', n) - n);
  }
  return "";
}
// The page answers message `n` with a text, itself JSON; its quotes are `'` here.
bool Answers(const std::string& id, const std::string& n, const std::string& text) {
  std::string value;
  for (const char c : text) value += c == '\'' ? std::string("\\\\\\\"") : std::string(1, c);
  return Send("{\"do\":\"agentPage\",\"id\":\"" + id + "\",\"title\":\"said\",\"text\":\"{\\\"id\\\":" + n + ",\\\"result\\\":{\\\"result\\\":{\\\"type\\\":\\\"string\\\",\\\"value\\\":\\\"" + value + "\\\"}}}\"}");
}
// The page left before it answered.
void Leaves(const std::string& id, const std::string& n) {
  Send("{\"do\":\"agentPage\",\"id\":\"" + id + "\",\"title\":\"said\",\"text\":\"{\\\"id\\\":" + n + ",\\\"error\\\":{\\\"message\\\":\\\"Inspected target navigated or closed\\\"}}\"}");
}
bool Loads(const std::string& id, const std::string& url) { return Send("{\"do\":\"pageCommitted\",\"id\":\"" + id + "\",\"url\":\"" + url + "\"}"); }

// A page typed in the bar, opened and closed: in the history and in the archive.
void Visits(const std::string& site) {
  Expect(Perform("newTab") && Send("{\"do\":\"barQuery\",\"title\":\"" + site + "\",\"on\":true}") && Send(R"({"do":"barReturn"})") && Has("https://" + site), "an address typed");
  const std::string tab = IdOf(site);
  Expect(Send("{\"do\":\"pageChanged\",\"id\":\"" + tab + "\",\"url\":\"https://" + site + "/\"}") && Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}"), "loaded and closed");
}
// Whether a row of the bar has the page, once the first letters are typed.
bool Suggests(const std::string& site) {
  Expect(Perform("newTab") && Send("{\"do\":\"barQuery\",\"title\":\"" + site.substr(0, 4) + "\",\"on\":true}"), "the bar");
  Settle();
  const size_t bar = state.find("\"bar\":{");
  Expect(bar != std::string::npos, "open");
  const bool has = state.find("\"url\":\"https://" + site, state.find("\"rows\":[", bar)) != std::string::npos;
  Expect(Send(R"({"do":"barClose"})"), "shut");
  return has;
}

void DeletedHistory() {
  for (const char* site : {"walrus.example", "narwhal.example", "beluga.example"}) Visits(site);
  Expect(Suggests("walrus.example") && Suggests("narwhal.example") && Suggests("beluga.example"), "what was visited is suggested");

  // Visits deleted on chrome://history: beluga.example has another day's.
  orders.clear();
  const std::string tab = Tab("History");
  Expect(Loads(tab, "chrome://history/") && !Asked(tab, "removeVisits").empty(), "chrome://history is heard");
  Expect(Answers(tab, Asked(tab, "removeVisits"), "['https://walrus.example/','https://beluga.example/']"), "a page deleted there");
  Until([] { return !Suggests("walrus.example"); }, "is suggested no more");
  Expect(Suggests("narwhal.example") && Suggests("beluga.example"), "the others are");

  // Delete browsing data, for all time.
  std::string n = Asked(tab, "removeVisits");
  orders.clear();
  Expect(Loads(tab, "chrome://settings/clearBrowserData") && !Asked(tab, "clearBrowsingData").empty(), "and Delete browsing data");
  Leaves(tab, n);
  Expect(orders.find("\"title\":\"leave\"") == std::string::npos, "still");
  n = Asked(tab, "clearBrowsingData");
  orders.clear();
  Expect(Answers(tab, n, "[['browser.clear_data.cookies'],4]") && Suggests("narwhal.example"), "the cookies alone take no history");
  n = Asked(tab, "clearBrowsingData");
  Expect(!n.empty() && Answers(tab, n, "[['browser.clear_data.browsing_history'],4]"), "the next press is heard too, with the history");
  Settle();
  Expect(!Suggests("narwhal.example") && !Suggests("beluga.example"), "nothing is left to suggest");
  Expect(Send(R"({"do":"library","title":"show","url":"archive"})") && !Has("narwhal.example") && Send(R"({"do":"library","title":"leave"})"), "nor in the archive");

  // Somewhere else, its DevTools are let go of: the tab may sleep again.
  n = Asked(tab, "clearBrowsingData");
  orders.clear();
  Expect(Loads(tab, "https://example.com/") && Asked(tab, "evaluate").empty(), "a website is asked nothing");
  Leaves(tab, n);
  Expect(orders.find("\"title\":\"leave\"") != std::string::npos, "and let go of");
}

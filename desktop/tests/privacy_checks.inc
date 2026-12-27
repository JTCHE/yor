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

// A space with tabs in every place, for `shell_test locked` once lock_space.py has locked it.
void Secrets() {
  Expect(Send(R"({"do":"createSpace","title":"Family","emoji":"🔑"})"), "another space");
  Expect(Send("{\"do\":\"pinTab\",\"id\":\"" + Tab("Secret plans", "one") + "\"}"), "with a pinned tab");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + Tab("Secret letter", "two") + "\"}"), "a closed one");
  Send("{\"do\":\"selectTab\",\"id\":\"" + Tab("Secret list", "three") + "\"}");
  Settle();
}

void Answer(const char* with) {
#ifdef _WIN32
  _putenv_s("CRA_TEST_UNLOCK", with);
#else
  setenv("CRA_TEST_UNLOCK", with, 1);
#endif
}

void LockedSpace() {
  const std::string family = Space(), unlock = "header.unlock";
  const auto hidden = [] { return Has("\"locked\":true") && !Has("Secret") && !Has("side.test/one") && !Has("side.test/three") && !Has("\"home\":{"); };
  Expect(Has("\"title\":\"Family\"") && hidden(), "a space locked on a Mac: its name, and nothing of its tabs");
  Expect(Has("\"header\":[[\"changeIcon\",\"rename\",\"editTheme\"],[\"unlock\",\"removeLock\"]"), "and its menu opens it");

  // Nothing else says what is in it.
  Expect(Send(R"({"do":"library","title":"show","url":"archive"})") && hidden() && Send(R"({"do":"library","title":"leave"})"), "not the archive");
  Expect(Send(R"({"do":"openSettings","title":"shortcuts"})") && hidden() && Send(R"({"do":"closeSettings"})"), "not the pinned tabs' shortcuts");
  Expect(Perform("newTab") && Send(R"({"do":"barQuery","title":"Secre","on":true})"), "typed");
  Settle();
  Expect(hidden() && !Has("side.test/two") && Send(R"({"do":"barClose"})"), "not the command bar");
  orders.clear();
  Send(R"({"do":"setSetting","title":"exportData","url":""})");
  Expect(orders.find("side.test/History") != std::string::npos && orders.find("Family") == std::string::npos && orders.find("side.test/one") == std::string::npos, "nor the export");

  // A stranger.
  Answer("no");
  Expect(Act(family, unlock) && hidden() && !Has("\"dialog\":{"), "a wrong password opens nothing");
  Expect(Act(family, "header.removeLock") && hidden(), "nor takes the lock off");
  Expect(!Act(family, "header.delete") && Act(family, "delete") && hidden() && !Has("\"dialog\":{"), "the space can't be deleted");
  Expect(!Act(family, "clearToday") && !Act(family, "newFolder"), "nor its tabs cleared");
  Expect(Send(R"({"do":"openTab","url":"https://side.test/behind","title":"Behind"})"), "a page opened in it");
  Settle();
  Expect(hidden() && !Has("Behind"), "is behind the lock");
  // Where nothing can ask.
  Answer("failed");
  Expect(Act(family, unlock) && Has("\"locked\":true") && Has("can’t ask for your password") && Has("Remove Space Lock on the Mac"), "said, with what opens it");
  Answer(0);

  // Its owner.
  Answer("yes");
  Expect(Act(family, unlock) && !Has("\"locked\":true") && In("pinned", "Secret plans") && In("today", "Secret list") && In("today", "Behind"), "the password brings the tabs back");
  Expect(Has("\"lockNow\""), "until it locks again");
  const std::string list = IdOf("Secret list");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + list + "\"}") && Loads(list, "https://side.test/three"), "a page");
  orders.clear();
  Expect(Send("{\"do\":\"pageAudible\",\"id\":\"" + list + "\",\"on\":true}") && Act(family, "header.lockNow"), "Lock Space Now");
  Expect(Has("\"locked\":true") && !Has("Secret") && !Has("\"selectedTab\":\"" + list), "hides them at once");
  Expect(orders.find("\"do\":\"mutePage\",\"id\":\"" + list) != std::string::npos, "and is quiet");
  Expect(state.find("\"id\":\"" + list, state.find("\"peeks\":[")) != std::string::npos, "its page stays as it is, for the engine");
  Expect(Send(R"({"do":"openTab","url":"https://side.test/new","title":"New one"})"), "a page opened in it by its owner");
  Until([] { return !Has("\"locked\":true") && In("today", "New one"); }, "asks for the password, and shows");
  Expect(orders.find("\"do\":\"unmutePage\",\"id\":\"" + list) != std::string::npos, "with its sound");
  Expect(Act(family, "header.lockNow") && Act(family, "header.removeLock") && !Has("\"locked\":true") && !Has("\"lockNow\"") && In("pinned", "Secret plans"), "and the lock comes off");
}

// CRA_TEST_UNLOCK is the tests' (shell_test released, on a shell built as it is released).
void ReleasedLock() {
  Answer("yes");
  Act(Space(), "header.unlock");
  for (int i = 0; i < 5; ++i) Settle();
  Expect(Has("\"locked\":true") && !Has("Secret"), "a released Yor asks the person, whatever the environment says");
}

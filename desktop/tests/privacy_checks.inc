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
  Expect(hidden() && !Has("Behind") && !Has("side.test/behind"), "is behind the lock, and the engine has nothing to load");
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

// The JSON list at `"key":[`, looked for from `from`.
std::string ListAt(const std::string& key, size_t from) {
  const size_t start = state.find("\"" + key + "\":[", from);
  if (start == std::string::npos) return "";
  size_t end = start + key.size() + 3;
  int depth = 0;
  // A key may be a bracket.
  bool said = false;
  do {
    if (state[end] == '\\') ++end;
    else if (state[end] == '"') said = !said;
    else if (!said) depth += state[end] == '[' ? 1 : state[end] == ']' ? -1 : 0;
    ++end;
  } while (depth > 0 && end < state.size());
  return state.substr(start, end - start);
}

// What acts behind the lock, or shows what is there, without the sidebar (shell_test behind): the commands and their keys, a Little
// Window, a notification, a sound. The answer to the password is "no" but where it is said.
void BehindTheLock() {
  const std::string family = Space(), main = window;
  const auto unlock = [&] { Answer("yes"); Expect(Act(family, "header.unlock") && !Has("\"locked\":true"), "its owner opens it"); Answer("no"); };
  const auto lock = [&] { orders.clear(); Expect(Act(family, "header.lockNow") && Has("\"locked\":true"), "and locks it"); };
  const auto things = [&] {
    const size_t at = state.find("\"id\":\"" + family), from = state.rfind("\"favorites\":[", at), end = state.find("\"today\":[", at);
    return ListAt("pinned", at) + ListAt("today", at) + (state.substr(from, end - from).find("\"folded\":true") != std::string::npos ? "folded" : "");
  };
  unlock();
  const std::string pinned = IdOf("Secret plans"), list = IdOf("Secret list"), page = "\"id\":\"" + pinned + "\"", other = "\"id\":\"" + list + "\"";
  Expect(Act(family, "header.newFolder") && Send("{\"do\":\"renameItem\",\"id\":\"" + IdOf("New Folder") + "\",\"title\":\"Papers\"}"), "with a folder");
  Expect(Send(R"({"do":"openSettings","title":"shortcuts"})"), "every command");
  std::vector<std::string> commands;
  const std::string rows = ListAt("shortcuts", 0);
  for (size_t at = 0; (at = rows.find("\"id\":\"", at)) != std::string::npos; ++at) commands.push_back(rows.substr(at + 6, rows.find('"', at + 6) - at - 6));
  Expect(commands.size() > 150, "is listed");
  // Those of the Help menu, and a live folder's.
  for (const char* each : {"releaseNotes", "exportDiagnostics", "revealData", "copyAppInfo", "liveFolderPlugin:cra.rss"}) if (std::find(commands.begin(), commands.end(), each) == commands.end()) commands.push_back(each);
  // The pinned tab's own keys.
  Expect(Send("{\"do\":\"setShortcut\",\"title\":\"pinnedTab:" + pinned + "\",\"n\":" + std::to_string('E') + ",\"x\":3}") && Send(R"({"do":"closeSettings"})"), "and a pinned tab has its keys");
  // It went to another page, where a form is being filled.
  Expect(Send("{\"do\":\"selectTab\"," + page + "}") && Loads(pinned, "https://side.test/one") && Send("{\"do\":\"pageChanged\"," + page + ",\"url\":\"https://side.test/away-form\"}"), "it is on another page than its own");
  Expect(Send("{\"do\":\"selectTab\"," + other + "}") && Loads(list, "https://side.test/three") && Send("{\"do\":\"pageAudible\"," + other + ",\"on\":true}"), "beside one that plays");
  Expect(Send(R"({"do":"setSetting","title":"notifyMe","url":"on"})") && Act(list, "notifyMe") && Send(R"({"do":"notifyMe","title":"confirm","text":"price below $300","url":"hourly"})"), "which is watched");
  const auto reads = [](const char* price) { return AnswerTo("readPage", "", std::string(R"({\"url\":\"https://side.test/three\",\"truncated\":false,\"contentType\":\"text/html\",\"title\":\"Secret list\",\"text\":\"Red shoes for running on roads and paths, with laces and a sole that lasts for years\\nPrice: )") + price + R"(\"})"); };
  Settle();
  Expect(reads("$349.99"), "read once");
  Settle();
  Expect(Send(R"({"do":"openSettings","title":"pages"})") && Send(R"({"do":"setSetting","title":"watchedPages"})"), "the watched pages");
  const std::string watch = state.substr(state.find("\"id\":\"", state.find("\"rows\":[", state.find("\"watches\":{"))) + 6, 36);
  Expect(Send(R"({"do":"notifyMe","title":"closeList"})") && Send(R"({"do":"closeSettings"})"), "closed");
  // A Little Window from a link of the space, and one from another application.
  Expect(Send("{\"do\":\"openLinkInLittle\"," + other + ",\"url\":\"https://small.test/secret-little\"}") && NewWindow(false) == 1 && Has("secret-little"), "a Little Window of its link");
  const std::string little = window, its = state.substr(state.find("\"selectedTab\":\"") + 15, 36);
  Expect(Loads(its, "https://small.test/secret-little") && Send("{\"do\":\"pageChanged\",\"id\":\"" + its + "\",\"url\":\"https://small.test/secret-little\",\"title\":\"Secret small\"}"), "loaded");
  Turn(main);
  Send(R"({"do":"activateWindow"})");
  Expect(Send(R"({"do":"outsideLink","url":"https://small.test/outside"})") && NewWindow(false) == 1 && Has("small.test/outside"), "and one of another application's");
  const std::string outside = window;
  Turn(main);
  Send(R"({"do":"activateWindow"})");
  Settle();
  std::string before = things();
  Expect(before.find("Papers") != std::string::npos && before.find("away-form") != std::string::npos, "what is in it");

  lock();
  Settle();
  Expect(!Ordered("pictureLook"), "no small window comes out of a hidden page");
  // The Little Window.
  const auto told = [&](const char* verb, const std::string& id) { return Ordered(std::string("\"do\":\"") + verb + "\",\"id\":\"" + id); };
  Expect(Ordered("minimizeWindow") && !Ordered("closeWindow"), "the Little Window goes, and isn't closed");
  Expect(states[little].find("secret-little") == states[little].rfind("secret-little") && states[little].find("\"selectedTab\":\"") == std::string::npos && states[little].find("Secret") == std::string::npos && states[little].find("\"locked\":true") != std::string::npos,
         "it shows a lock, and says nothing of its page");
  Expect(states[little].find("{\"id\":\"" + its, states[little].find("\"peeks\":[")) != std::string::npos && told("mutePage", its), "its page is kept, and is quiet");
  Expect(states[outside].find("\"selectedTab\":\"") != std::string::npos && states[outside].find("small.test/outside") != std::string::npos, "the other application's stays");
  Turn(little);
  orders.clear();
  Expect(Perform("copyURL") && Perform("promoteLittleWindow") && Perform("editURL") && Perform("captureFullPage") && orders.find("secret-little") == std::string::npos && orders.find(its) == std::string::npos && !Has("\"bar\":{"), "its commands say nothing either");
  Turn(main);
  Send(R"({"do":"activateWindow"})");

  // The watched page changes.
  orders.clear();
  Expect(Do("notifyMe", watch, Quoted("title", "checkNow")), "looked at again");
  Settle();
  Expect(reads("$279.99"), "with news");
  Settle();
  Expect(!Ordered("\"do\":\"notify\"") && !Has("Secret"), "which the computer doesn't tell");

  // Every command, with the space in front.
  const auto hidden = [&] {
    // The pages the engine keeps are listed for it alone.
    std::string seen = state;
    if (const std::string kept = ListAt("peeks", 0); !kept.empty()) seen.erase(seen.find(kept), kept.size());
    for (const char* each : {"Secret", "Papers", "side.test/one", "side.test/three", "away-form", "secret-little"}) if (seen.find(each) != std::string::npos) return false;
    return true;
  };
  Expect(hidden(), "nothing of it is in sight");
  const auto tidy = [&] {
    for (const char* each : {R"({"do":"barClose"})", R"({"do":"dialog","n":1})", R"({"do":"profileDialog","on":false})", R"({"do":"notifyMe","title":"close"})", R"({"do":"closeSettings"})", R"({"do":"library","title":"leave"})", R"({"do":"cancelSpace"})", R"({"do":"import","title":"close"})"}) Send(each);
    Send("{\"do\":\"focusSpace\",\"id\":\"" + family + "\"}");
  };
  // The dot of the news is on its row, for its owner.
  if (const size_t at = before.find("\"unread\":false", before.find(list)); at != std::string::npos) before.replace(at, 14, "\"unread\":true");
  std::string touched, changed;
  for (const std::string& id : commands) {
    if (id == "closeWindow" || id == "closeTab") continue;  // with no tab in sight, the window's: seen in LockedSpace
    tidy();
    orders.clear();
    Perform(id.c_str());
    // A second for what is answered later.
    for (int i = 0; i < 3; ++i) cra_shell_pump();
    // The order of every page the engine holds, told to it alone (#2862): it loads and shows none.
    for (size_t at; (at = orders.find("{\"run\":{\"do\":\"orderPages\"")) != std::string::npos;) orders.erase(at, orders.find("}}", at) + 2 - at);
    const bool acts = orders.find(pinned) != std::string::npos || orders.find(list) != std::string::npos || orders.find(its) != std::string::npos;
    // Pause All Media pauses it with the rest, which is what it is for.
    if ((acts && id != "pauseAllMedia") || !hidden() || Has("\"profileDialog\":{\"change\":true") || Has("\"renaming\":\"")) touched += " " + id;
    tidy();
    unlock();
    if (things() != before) {
      changed += " " + id;
      before = things();
    }
    lock();
  }
  std::printf("%zu commands behind the lock\n", commands.size());
  // As on the Mac, which folds without asking: nothing is lost, nor seen.
  if (changed != " collapseAllFolders collapsePinned expandAllFolders") std::fprintf(stderr, "changed by:%s\n", changed.c_str());
  Expect(changed == " collapseAllFolders collapsePinned expandAllFolders", "nor changes the space, but for its folds");
  if (!touched.empty()) std::fprintf(stderr, "touched by:%s\n", touched.c_str());
  Expect(touched.empty(), "no command touches a page of it, or shows one");
  // The pinned tab's keys, from another space too.
  Expect(!Key('E', kCtrl | kAlt, kBefore) && Send(R"({"do":"createSpace","title":"Elsewhere"})") && !Key('E', kCtrl | kAlt, kBefore) && Space() != family, "nor do the pinned tab's keys");
  Expect(Send("{\"do\":\"focusSpace\",\"id\":\"" + family + "\"}"), "back");

  // An address typed: asked first, and refused nothing opens. The same for its background, the clipboard and a page of Chromium's.
  const auto types = [&](const char* how) { return Perform("newTab") && Send(R"({"do":"barQuery","title":"typed.example","on":true})") && Send(how); };
  Expect(types(R"({"do":"barReturn"})") && types(R"({"do":"barReturn","on":true})"), "an address");
  Send(R"({"do":"barClose"})");
  orders.clear();
  Expect(Perform("pasteAndGo") && Send(R"({"do":"clipboard","text":"https://pasted.example/","on":false})"), "and the clipboard's");
  Settle();
  Expect(!Ordered("\"do\":\"load\""), "load nothing");
  unlock();
  if (things() != before) std::fprintf(stderr, "before: %s\nafter: %s\n", before.c_str(), things().c_str());
  Expect(things() == before, "the space is as it was left: its page, its folder, and nothing more");
  Turn(little);
  Expect(Has("\"selectedTab\":\"" + its) && Has("secret-little") && Ordered("activateWindow") && told("unmutePage", its), "the Little Window is back with its page");
  Turn(main);
  lock();
  Answer("yes");
  Expect(Perform("releaseNotes") && !Has("\"locked\":true") && things() != before, "with the password the page opens in it");

  // On Wayland no window comes back from the dock by itself: the Little Window stays, with the lock in place of its page.
  Send(R"({"do":"windowMade","on":false})");
  lock();
  Expect(!Ordered("minimizeWindow") && states[little].find("\"locked\":true") != std::string::npos && states[little].find("\"selectedTab\":\"") == std::string::npos, "its lock alone, on Wayland");
  unlock();
  Send(R"({"do":"windowMade","on":true})");

  // A page that a hidden one opened makes no sound.
  lock();
  Answer("no");
  char made[37] = "";
  Expect(Open("https://side.test/popup", list.c_str(), 0, made) && !Has("side.test/popup"), "a hidden page opens another");
  orders.clear();
  Expect(Loads(made, "https://side.test/popup") && told("mutePage", made), "which starts quiet");
  unlock();
  Expect(Send("{\"do\":\"pageCapturing\"," + other + ",\"on\":true}") && Send("{\"do\":\"pageAudible\"," + other + ",\"on\":true}"), "a call");
  lock();
  Expect(!told("mutePage", list), "goes on behind the lock");
  orders.clear();
  Expect(Send("{\"do\":\"pageCapturing\"," + other + ",\"on\":false}") && told("mutePage", list), "is quiet once it ends");
  orders.clear();
  Send("{\"do\":\"pictureInPicture\"," + other + ",\"on\":true}");
  Expect(told("pictureExit", list), "and its video doesn't leave the page");

  // An archived tab that a rule sends to it.
  Send(R"({"do":"createSpace","title":"Shop"})");
  const std::string shop = Space();
  Closed("Basket");
  Route("side.test/Basket", family);
  Expect(PickRow("basket", "Basket") && Space() == shop && !Has("\"dialog\":{"), "with a wrong password it goes nowhere");
  Expect(Send(R"({"do":"library","title":"show","url":"archive"})") && Has("Basket") && Send(R"({"do":"library","title":"leave"})"), "and is still in the archive");
  Answer("yes");
  Expect(PickRow("basket", "Basket") && Space() == family && !Has("\"locked\":true") && In("today", "Basket"), "with the right one it is there, and in sight");
}

// CRA_TEST_UNLOCK is the tests' (shell_test released, on a shell built as it is released).
void ReleasedLock() {
#ifdef _WIN32
  // Wine's account has no password, so Windows says yes unasked: a test's no is not heard.
  Answer("no");
  Act(Space(), "header.unlock");
  Until([] { return !Has("\"locked\":true"); }, "a released Yor asks Windows, whatever the environment says");
#else
  // Nothing here can ask: a test's yes is not heard.
  Answer("yes");
  Act(Space(), "header.unlock");
  Until([] { return Has("can’t ask for your password"); }, "a released Yor asks the computer, whatever the environment says");
  Expect(Has("\"locked\":true") && !Has("Secret"), "and stays locked");
#endif
}

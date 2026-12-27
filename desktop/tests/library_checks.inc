// The Library's archive and downloads, and Delete Space's way back (shell_test library), as upstream's #2320 has them. A part of
// shell_test.cc.

std::string Closed(const std::string& title) {
  const std::string tab = Tab(title);
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}") && !In("today", title), "a closed tab");
  return tab;
}

bool InLibrary(const std::string& title, const std::string& more = "") { return Send("{\"do\":\"library\",\"title\":\"" + title + "\"" + more + "}"); }
bool Archive() { return InLibrary("show", ",\"url\":\"archive\""); }
std::string Of(const std::string& id) { return ",\"id\":\"" + id + "\""; }

// A click on a row previews its page, and only the arrow restores it.
void Previews() {
  const std::string front = Tab("Front"), kept = Closed("Kept");
  Send("{\"do\":\"selectTab\",\"id\":\"" + front + "\"}");
  orders.clear();
  Expect(Archive() && InLibrary("preview", Of(kept)) && Has("\"peek\":{") && Has("\"library\":true") && Has("https://side.test/Kept"), "its page, in a Peek over the Library");
  Expect(orders.find("\"do\":\"peekSource\"") != std::string::npos, "which the engine makes");
  Expect(Has("\"page\":\"archive\"") && !In("today", "Kept") && Has("\"selectedTab\":\"" + front + "\""), "the tab still archived");
  const auto peek = [] { const size_t at = state.find("\"id\":\"", state.find("\"peek\":{")); return state.substr(at + 6, 36); };
  Expect(Send("{\"do\":\"peek\",\"title\":\"close\",\"id\":\"" + peek() + "\"}"), "closed");
  Until([] { return !Has("\"peek\":{"); }, "it goes");
  Expect(Has("\"page\":\"archive\"") && Has("\"title\":\"Kept\"") && !In("today", "Kept"), "and the archive is as it was");
  Expect(InLibrary("preview", Of(kept)), "again");
  Expect(Send("{\"do\":\"peek\",\"title\":\"expand\",\"id\":\"" + peek() + "\"}") && In("today", "https://side.test/Kept") && !Has("\"library\":{"), "expanded, it is a tab, and the Library gone");
  Expect(Archive() && Has("\"id\":\"" + kept + "\"") && !InLibrary("preview", Of(front)), "its row stays; no preview of what isn't there");
  Expect(InLibrary("restore", Of(kept)) && Has("Click to view."), "the arrow restores");
  Expect(InLibrary("leave"), "done");
}

// Restore goes where Air Traffic Control says.
void RestoresByRoute() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Harbour","emoji":"⚓"})") && Space() != home, "another space");
  const std::string harbour = Space();
  Expect(Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}") && Space() == home, "back home");
  const std::string routed = Closed("Routed"), little = Closed("Little"), plain = Closed("Plain");
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"routes","url":""})"), "Air Traffic Control");
  const auto add = [](const std::string& text, const std::string& opens) {
    Expect(Send(R"({"do":"routes","title":"add"})"), "a route");
    const size_t at = state.rfind("{\"id\":\"", state.find("\"usual\":{", state.find("\"routes\":{")));
    const std::string id = state.substr(at + 7, 36);
    Expect(Do("routes", id, Quoted("title", "text") + Quoted("url", text)) && Do("routes", id, Quoted("title", "match") + Quoted("url", "equals")) && Do("routes", id, Quoted("title", "opens") + Quoted("url", opens)), "to a place");
  };
  add("side.test/Routed", harbour);
  add("side.test/Little", "little");
  Expect(Send(R"({"do":"closeSettings"})") && Archive() && InLibrary("restore", Of(routed)) && Has("Harbour") && Has("Click to view."), "restored in the space its route names");
  orders.clear();
  Expect(InLibrary("restore", Of(little)) && orders.find("\"do\":\"newWindow\"") != std::string::npos && !Has("\"id\":\"" + little + "\""), "in a Little Window, and out of the archive");
  Expect(InLibrary("restore", Of(plain)) && In("today", "Plain"), "any other where it was closed");
  Expect(InLibrary("view", Of(routed)) && Space() == harbour && In("today", "Routed"), "the toast goes to it, in that space's Today");
  Expect(Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}"), "home again");
}

// Clear Archive asks first.
void ClearsArchive() {
  const std::string kept = Closed("Asked");
  Expect(Archive() && Perform("clearArchive") && Has("Are you sure you\u2019d like to Clear Archive?") && Has("This action is permanent.") && Has("\"icon\":\"archive\"") && Has("\"title\":\"Asked\""), "asks, in Arc's words");
  Expect(Send(R"({"do":"dialog","n":1})") && Has("\"id\":\"" + kept + "\""), "Cancel keeps it all");
  Expect(Perform("clearArchive") && Send(R"({"do":"dialog","n":0})") && !Has("\"id\":\"" + kept + "\"") && Has("\"canClear\":false"), "then it is gone");
  Expect(InLibrary("leave"), "done");
}

// Ctrl+Z brings back an empty space Delete Space took.
void SpaceComesBack() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Empty","emoji":"🌵"})") && Has("\"title\":\"Empty\""), "an empty space");
  const std::string empty = Space();
  Expect(Perform("deleteSpace") && !Has("\"dialog\":{") && !Has("\"id\":\"" + empty + "\""), "goes without a question");
  Expect(Has("\"text\":\"Space deleted! Use Ctrl+Z to undo.\"") && Has("\"keys\":\"Ctrl+Z\""), "a notice says how to have it back");
  Expect(Key('Z', 1, 2) == 1 && Space() == empty && Has("\"title\":\"Empty\"") && Has("🌵"), "Ctrl+Z does");
  Expect(Perform("deleteSpace") && Space() != empty, "gone again");
  const std::string after = Tab("After");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + after + "\"}") && Key('Z', 1, 2) == 1 && In("today", "After") && !Has("\"id\":\"" + empty + "\""), "a tab closed since comes back first");
  Expect(Key('Z', 1, 2) == 1 && Space() == empty && Perform("deleteSpace"), "then the space");
  Expect(Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}"), "home again");
}

// A click on a downloaded picture previews it.
void DownloadedPictures() {
  const std::string folder = getenv("CRA_TEST_DOWNLOADS_DIR");
  const auto land = [&](int n, const std::string& name) {
    std::ofstream(folder + "/" + name) << "p";
    Expect(Send("{\"do\":\"download\",\"n\":" + std::to_string(n) + ",\"title\":\"" + name + "\",\"url\":\"https://a.example/" + name + "\",\"path\":\"" + folder + "/" + name + "\",\"state\":\"complete\",\"x\":1,\"y\":1}"), "lands");
  };
  land(71, "Cat.png");
  land(72, "Notes.txt");
  land(73, "Dog.jpg");
  orders.clear();
  Expect(InLibrary("show", ",\"url\":\"downloads\"") && Has("\"pictures\":["), "the downloads, and the pictures among them");
  const std::string pictures = state.substr(state.find("\"pictures\":["), state.find("]", state.find("\"pictures\":[")) - state.find("\"pictures\":["));
  Expect(pictures.find("Cat.png") != std::string::npos && pictures.find("Dog.jpg") < pictures.find("Cat.png") && pictures.find("Notes.txt") == std::string::npos, "in the list's order, nothing else");
  Expect(orders.find("\"do\":\"mediaFiles\"") != std::string::npos && orders.find("/Cat.png") != std::string::npos, "the engine may draw them");
  orders.clear();
  const std::string cat = ",\"url\":\"" + folder + "/Cat.png\"";
  Expect(InLibrary("mediaOpen", cat) && orders.find("openFile") != std::string::npos && InLibrary("mediaCopy", cat) && orders.find("copyFile") != std::string::npos && InLibrary("mediaShow", cat) && orders.find("showFile") != std::string::npos, "the preview's menu");
  Expect(!InLibrary("mediaOpen", ",\"url\":\"" + folder + "/Notes.txt\"") && !InLibrary("mediaOpen", ",\"url\":\"/etc/passwd\""), "for the pictures alone");
  Expect(InLibrary("mediaHide", cat) && !Has("Cat.png") && Has("Dog.jpg") && std::filesystem::exists(folder + "/Cat.png"), "Hide from Yor takes it off the list, not the disk");
  Expect(InLibrary("leave"), "done");
}

// Ctrl+W with Ctrl+Tab's cards up closes the highlighted card's tab, and they stay (#2473).
void SwitcherCloses() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Cards","emoji":"🃏"})"), "a space of its own");
  const std::string one = Tab("One"), two = Tab("Two"), three = Tab("Three"), four = Tab("Four");
  for (const auto& tab : {one, two, three, four}) Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + tab + "\"}"), "each seen");
  const auto cards = [] { const size_t at = state.find("\"switcher\":{\"cards\":["); return at == std::string::npos ? "" : state.substr(at, state.find("]", at) - at); };
  const auto at = [](int n) { return Has("\"selected\":" + std::to_string(n) + "}") || Has("\"selected\":" + std::to_string(n) + ","); };
  Expect(Key(0x09, 1, 0) == 1, "held");
  Until([&] { return !cards().empty(); }, "the cards show");
  Expect(cards().find(four) < cards().find(three) && cards().find(three) < cards().find(two) && at(1), "the latest first, the one before highlighted");
  orders.clear();
  Expect(Key('W', 1, 0) == 1 && cards().find(three) == std::string::npos && at(1), "its card is gone, the next in its place");
  Expect(Key('W', 1 | 8, 0) == 1 && cards().find(two) != std::string::npos, "one a press");
  // Its page may still be asked.
  if (orders.find("\"do\":\"leavePage\"") != std::string::npos) Expect(Send("{\"do\":\"pageAnswered\",\"id\":\"" + three + "\",\"on\":true}"), "lets go");
  Expect(!In("today", "Three") && In("today", "Two"), "closed");
  Key(0x11, 0, 3);
  Expect(!Has("\"switcher\":{") && Selected() == two, "letting go goes to the card highlighted then");
  Expect(Perform("reopenClosedTab") && In("today", "Three"), "and Ctrl+Shift+T brings the closed one back");
  Expect(Key(0x09, 1, 0) == 1, "again");
  Until([&] { return !cards().empty(); }, "the cards again");
  for (int i = 0; i < 30 && !cards().empty(); ++i) Key('W', 1, 0);
  Expect(cards().empty(), "with the last one closed it goes");
  Key(0x11, 0, 3);
  Expect(Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}"), "home again");
}

std::string Setting(const std::string& id, const std::string& value) { return R"({"do":"setSetting","title":")" + id + R"(","url":")" + value + "\"}"; }

// A plain click on a pinned tab opens its saved page in Today, with its setting on; and a folder's Open All in New Tabs (#2420).
void PinnedInToday() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Pins","emoji":"📌"})"), "a space of its own");
  const std::string pin = Tab("Pin"), front = Tab("Ahead");
  Expect(Send("{\"do\":\"pinTab\"" + Of(pin) + "}") && Send("{\"do\":\"selectTab\"" + Of(front) + "}"), "pinned");
  const auto click = [&] { return Send("{\"do\":\"selectTab\",\"title\":\"row\"" + Of(pin) + "}"); };
  Expect(click() && Selected() == pin && !Has("\"opensInToday\":true"), "off, a click shows it");
  Expect(Send(Setting("openPinnedTabsInToday", "on")) && Has("\"opensInToday\":true"), "on");
  Expect(Send("{\"do\":\"pageChanged\"" + Of(pin) + ",\"url\":\"https://side.test/away\",\"title\":\"Away\"}"), "gone elsewhere");
  Expect(click() && Selected() != pin && In("today", "https://side.test/Pin") && In("pinned", "https://side.test/away"), "a copy of its saved page, the pin as it was");
  const std::string copy = Selected();
  Expect(click() && Selected() != pin && Selected() != copy, "another each time");
  Expect(Send("{\"do\":\"selectTab\"" + Of(pin) + "}") && Selected() == pin, "what isn't a click on its row shows it");
  Expect(Send(Setting("openPinnedTabsInToday", "off")), "off again");
  Expect(Act(pin, "newFolderWith"), "in a folder");
  const size_t at = state.find("\"renaming\":\"");
  Expect(at != std::string::npos, "which waits for its name");
  const std::string folder = state.substr(at + 12, 36);
  Expect(Act(folder, "openAll") && Selected() != pin && In("today", "https://side.test/Pin"), "its tabs open in Today, whatever the setting");
  Expect(Act(pin, "archive") && !Act(folder, "openAll") && Has("\"openAll\""), "none in it, nothing to open");
  Expect(Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "home again");
}

// The searches made on a site before: those that begin with what is typed are above it, the first completing it (#2478).
void PastSearches() {
  const auto search = [](const std::string& words) {
    orders.clear();
    Expect(Perform("newTab") && Send(R"({"do":"barQuery","title":"youtube.com","on":true})"), "a site");
    Settle();
    Expect(Send(R"({"do":"barTab"})") && Has("\"scope\":\"YouTube\""), "Tab searches it");
    orders.clear();
    Expect(Send(R"({"do":"barQuery","title":")" + words + R"(","on":true})"), "typed");
    Settle();
    const size_t at = orders.rfind("\"do\":\"searchHistory\",\"id\":\"");
    return at == std::string::npos ? std::string() : orders.substr(at + 27, 36);
  };
  const std::string asked = search("cat");
  Expect(!asked.empty(), "the engine is asked, without a setting to find");
  Expect(Send("{\"do\":\"historyFound\"" + Of(asked) + R"(,"rows":[{"url":"https://www.youtube.com/results?search_query=cats+playing","title":"cats playing - YouTube","visitCount":1,"typedCount":0,"lastVisit":1790000000.5}]})"), "and answers");
  Settle();
  const size_t past = state.find("\"id\":\"past:cats playing\""), typed = state.find("\"id\":\"typed\"");
  Expect(past != std::string::npos && past < typed, "the search made before is above what is typed");
  Expect(Has("\"completion\":\"cats playing\"") && Has("\"selected\":0"), "and completes it");
  Send(R"({"do":"barClose"})");
  Expect(Send(Setting("siteSearchHistory", "off")) && search("cat").empty(), "off, the engine isn't asked");
  Send(R"({"do":"barClose"})");
  Send(Setting("siteSearchHistory", "on"));
}

// Settings ▸ Profiles says which of its spaces search with another engine (#2481).
void SpaceSearches() {
  const auto engine = [](const std::string& name, const std::string& host, int n) {
    return R"({"id":1,"name":")" + name + R"(","keyword":")" + host + R"(","url":"https://)" + host + R"(/search?q={searchTerms}","suggest":"","icon":"","prepopulated":)" + std::to_string(n) + R"(,"replaceable":true,"active":1,"starter":0,"guid":"g-)" + host + "\"}";
  };
  Expect(Send(R"({"do":"searchEngines","on":false,"back":false,"title":"google.com","engines":[)" + engine("Google", "google.com", 1) + "," + engine("DuckDuckGo", "duckduckgo.com", 92) + "]}"), "two engines");
  Expect(Send(R"({"do":"openSettings","title":"profiles"})") && !Has("searches with"), "every space on the profile's");
  Expect(Send(R"({"do":"spaceEngine","title":"duckduckgo.com")" + Of(Space()) + "}") && Has("searches with DuckDuckGo"), "one on its own");
  Expect(Send(Setting("spaceEngine:" + Space(), "")) && !Has("searches with"), "Reset gives it the profile's");
  Expect(!Send(Setting("spaceEngine:nowhere", "")) && Send(R"({"do":"closeSettings"})"), "no other");

  // Arc's sites go into the profile's list once, and that list decides from then on (SiteSearchSeed, #2563).
  const auto told = [&](const std::string& sites) { return Send(R"({"do":"searchEngines","profile":"Profile Seeded","on":false,"back":true,"title":"google.com","engines":[)" + engine("Google", "google.com", 1) + sites + "]}"); };
  orders.clear();
  Expect(told("") && Ordered("seedSiteSearches") && Ordered("Profile Seeded") && Ordered("youtube.com") && Ordered("github.com"), "the engine is given Arc's sites");
  orders.clear();
  Expect(told("," + engine("Wiki", "w", 0)) && !Ordered("seedSiteSearches"), "once");
  const auto scoped = [](const std::string& typed) {
    const bool takes = Perform("newTab") && Send("{\"do\":\"barQuery\",\"title\":\"" + typed + "\",\"on\":true}") && Send(R"({"do":"barTab"})") && Has("\"scope\":\"");
    Send(R"({"do":"barClose"})");
    return takes;
  };
  Expect(scoped("gith") && scoped("yout"), "Arc's list stands in until they are there");
  Expect(Send(R"({"do":"searchEngines","on":false,"back":true,"title":"google.com","engines":[)" + engine("Google", "google.com", 1) + "," + engine("YouTube", "youtube.com", 0) + "]}"), "one is, the others were removed");
  Expect(scoped("yout") && !scoped("gith"), "and only it takes Tab");
}

// A pinned tab's own keys show it from any space, and are nobody else's.
void PinShortcuts() {
  Expect(Send(R"({"do":"createSpace","title":"Jumps"})"), "a space with a pin");
  const std::string home = Space(), pin = Tab("Jump"), action = "pinnedTab:" + pin;
  Expect(Send("{\"do\":\"pinTab\"" + Of(pin) + "}") && Send(R"({"do":"createSpace","title":"Far"})") && Space() != home, "and another in front");
  const auto keys = [&](const std::string& id, int code, int held) { return Send("{\"do\":\"setShortcut\",\"title\":\"" + id + "\",\"n\":" + std::to_string(code) + ",\"x\":" + std::to_string(held) + "}"); };
  Expect(Send(R"({"do":"openSettings","title":"shortcuts"})") && Has("\"pinShortcuts\":{") && Has("\"id\":\"" + action + "\"") && Has("Jumps \u00b7 side.test"), "Settings lists it, with its space and site");
  Expect(keys(action, 'T', 1) && Has("already uses this shortcut."), "a command's keys stay its own");
  Expect(keys(action, 'E', 2) && Has("Include Ctrl in your shortcut."), "and Alt alone won't do");
  Expect(keys(action, 'E', 3) && Has("\"Ctrl+Alt+E\"") && !Has("\"shortcutNote\":"), "these are free");
  Expect(keys("muteTab", 'E', 3) && Has("\u201cJump\u201d already uses this shortcut."), "until now");
  Expect(!keys("pinnedTab:" + home, 'K', 3), "a space is no tab");
  Expect(Send(R"({"do":"closeSettings"})") && Send(R"({"do":"perform","title":"newTab"})") && Has("\"bar\":{"), "with the bar open");
  Expect(Key('E', kCtrl | kAlt, kBefore) && Space() == home && Selected() == pin && !Has("\"bar\":{"), "its keys show it, in its space");
  Expect(Send("{\"do\":\"unpinTab\"" + Of(pin) + "}") && !Key('E', kCtrl | kAlt, kBefore), "one no longer pinned has none");
  Expect(Send(R"({"do":"openSettings","title":"shortcuts"})") && Has("\"gone\":true") && keys("muteTab", 'E', 3) && Has("Remove this shortcut from Unavailable Tabs"), "though they are kept for it");
  Expect(Send("{\"do\":\"resetShortcut\",\"title\":\"" + action + "\"}") && !Has("\"gone\":true") && Send(R"({"do":"closeSettings"})"), "until they are removed");
}

// Another tab in the same space closes the open bar, however it came there; another space keeps it.
void BarOverTabs() {
  const std::string back = Tab("Under"), front = Tab("Over");
  Expect(Send(R"({"do":"perform","title":"newTab"})") && Has("\"bar\":{"), "the bar over a tab");
  char id[37];
  Expect(Open("https://side.test/elsewhere", front.c_str(), 0, id) != 0 && Has("\"bar\":{"), "stays over a tab opened behind");
  Expect(Open("https://side.test/another", front.c_str(), 1, id) != 0, "a page in front");
  Until([] { return !Has("\"bar\":{"); }, "closes it");
  Expect(Selected() == id, "and is shown");
  const std::string here = Space();
  Expect(Send(R"({"do":"createSpace","title":"Elsewhere"})") && !Tab("There").empty() && Send(R"({"do":"perform","title":"newTab"})") && Send("{\"do\":\"focusSpace\"" + Of(here) + "}") && Has("\"bar\":{") && Send(R"({"do":"barEscape"})"), "another space keeps it");
}

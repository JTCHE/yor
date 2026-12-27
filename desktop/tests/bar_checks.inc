// What a pick in the command bar does around it: Air Traffic Control for an archived tab, the Library over the tab list, File >
// Close Group, and the order of the pinned extensions (shell_test library). A part of shell_test.cc.

// Types in the open bar, and says which of its rows is titled so.
std::string RowOf(const std::string& typed, const std::string& title) {
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"" + typed + "\",\"on\":true}"), "types in the bar");
  const size_t rows = state.find("\"rows\":[", state.find("\"bar\":{")), its = state.find("\"title\":\"" + title + "\"", rows);
  Expect(rows != std::string::npos && its != std::string::npos && its < state.find("\"selected\":", rows), ("a row for " + title).c_str());
  int n = -1;
  for (size_t at = rows; (at = state.find("\"kind\":", at + 1)) < its;) ++n;
  return std::to_string(n);
}
// Picks it in a new tab's bar: a click, or with `how` its Return.
bool PickRow(const std::string& typed, const std::string& title, const std::string& how = "") {
  Expect(Perform("newTab"), "a bar");
  const std::string n = RowOf(typed, title);
  return how.empty() ? Send("{\"do\":\"barPick\",\"n\":" + n + "}") : Send("{\"do\":\"barMove\",\"n\":" + n + "}") && Send("{\"do\":\"barReturn\"" + how + "}");
}
// A page typed there, then Return.
bool Typed(const std::string& url, const std::string& how = "") { return Perform("newTab") && Send("{\"do\":\"barQuery\",\"title\":\"" + url + "\",\"on\":true}") && Send("{\"do\":\"barReturn\"" + how + "}"); }

void Route(const std::string& text, const std::string& opens) {
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"routes","url":""})") && Send(R"({"do":"routes","title":"add"})"), "a route");
  const size_t at = state.rfind("{\"id\":\"", state.find("\"usual\":{", state.find("\"routes\":{")));
  const std::string id = state.substr(at + 7, 36);
  Expect(Do("routes", id, Quoted("title", "text") + Quoted("url", text)) && Do("routes", id, Quoted("title", "opens") + Quoted("url", opens)) && Send(R"({"do":"routes","title":"close"})") && Send(R"({"do":"closeSettings"})"), "to a place");
}

// An archived tab picked in the bar comes back where its route says, as from the Library (#2320).
void PicksByRoute() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Quay","emoji":"🛶"})") && Space() != home, "another space");
  const std::string quay = Space();
  Expect(Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "home");
  Closed("Barnacle"); Closed("Limpet"); Closed("Whelk");
  const std::string front = Tab("Beacon");
  Route("side.test/Barnacle", quay);
  Route("side.test/Limpet", "little");
  Expect(PickRow("barnacle", "Barnacle") && Space() == quay && In("today", "Barnacle"), "picked in the bar, it is in the space its route names");
  Expect(Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "home again");
  orders.clear();
  Expect(PickRow("limpet", "Limpet") && Ordered("\"do\":\"newWindow\"") && Selected() == front && !In("today", "Limpet"), "or in a Little Window, and the tab in front stays");
  const std::string main = window;
  // Those a check before this one ordered and never opened come first.
  bool its = false;
  for (int n = 0; n < 5 && !its; ++n) {
    Expect(NewWindow(false) == 1 && Send(R"({"do":"activateWindow"})") && Has("\"little\":{"), "it opens");
    if (!(its = Has("side.test/Limpet"))) cra_shell_window_closed(window.c_str());
  }
  Expect(its, "with its page");
  cra_shell_window_closed(window.c_str());
  Turn(main);
  Expect(PickRow("whelk", "Whelk") && Space() == home && In("today", "Whelk"), "any other where it was closed");

  // A Little Window's own bar is not asked: a page from the archive loads in it (LittleBarRows, #599).
  Expect(Send(R"({"do":"activateWindow"})") && Send("{\"do\":\"closeTab\"" + Of(IdOf("Barnacle")) + "}"), "closed again");
  Expect(Perform("newLittleWindow") && NewWindow(false) == 1 && Send(R"({"do":"activateWindow"})") && Has("\"card\":true"), "a card");
  Expect(Send("{\"do\":\"barPick\",\"n\":" + RowOf("barnacle", "Barnacle") + "}") && Has("\"card\":false") && Has("\"host\":\"side.test\""), "picked there, it loads there");
  cra_shell_window_closed(window.c_str());
  Turn(main);
  Expect(Send(R"({"do":"activateWindow"})") && Space() == home, "and the browser stays where it was");
}

// A pick that puts another tab or space in front closes the Library, which is over the tab list; any other leaves it.
void PicksCloseLibrary() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Shoal","emoji":"🐟"})") && Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "another space");
  const std::string first = Tab("Lagoon"), second = Tab("Marsh");
  Closed("Oyster");
  const auto open = [] { return Has("\"library\":{"); };
  const auto over = [&] { Expect(Archive() && open(), "the Library over the tabs"); orders.clear(); };
  over();
  Expect(PickRow("lagoon", "Lagoon") && Selected() == first && !open() && Ordered("\"do\":\"focusPage\""), "an open tab picked closes it");
  over();
  Expect(PickRow("oyster", "Oyster") && In("today", "Oyster") && !open(), "an archived one");
  over();
  Expect(Typed("https://lagoon.test/new") && Has("https://lagoon.test/new") && !open(), "a page typed");
  const std::string typed = Selected();
  over();
  Expect(Perform("editURL") && Send(R"({"do":"barQuery","title":"https://lagoon.test/other","on":true})") && Send(R"({"do":"barReturn"})") && Selected() == typed && open(), "not an address changed in the tab in front");
  Expect(PickRow("copy url as", "Copy URL as Markdown") && open(), "nor a command that shows no tab");
  Expect(Typed("https://lagoon.test/behind", ",\"on\":true") && open() && Has("\"bar\":{"), "nor a page opened behind");
  Expect(Send(R"({"do":"barClose"})"), "the bar goes");
  over();
  Expect(PickRow("marsh", "Marsh", ",\"title\":\"split\"") && Has("2 Tabs") && !open(), "a pick into a split");
  Expect(Send("{\"do\":\"closeTab\"" + Of(first) + "}"), "one closed");
  over();
  Expect(PickRow("restore last", "Restore Last Closed Tab") && In("today", "Lagoon") && !open(), "a command that brings a tab back");
  over();
  Expect(PickRow("shoal", "Focus on") && Space() != home && !open(), "another space");
  Expect(Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "home");
}

// File > Close Group, with Open folders on cards: the open tab's group and all in it, back whole with one Ctrl+Shift+T.
void ClosesGroup() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Groups","emoji":"🫧"})"), "a space of its own");
  Expect(!Has(R"("action":"closeGroup")"), "no such row with folders");
  Expect(Send(R"({"do":"openSettings","title":"sidebar"})") && Send(Setting("folderCards", "on")) && Send(R"({"do":"closeSettings"})") && Has(R"("action":"closeGroup")"), "on cards the File menu has it");
  const std::string loose = Tab("Loose"), one = Tab("Urchin"), two = Tab("Starfish");
  const auto dimmed = [] { const size_t at = state.find(R"("action":"closeGroup")"), end = state.find('}', at); return state.substr(at, end - at).find("\"off\":true") != std::string::npos; };
  Expect(dimmed(), "dimmed for a tab in no group");
  Expect(Perform("closeGroup") && In("today", "Starfish"), "where it does nothing");
  Expect(Pick("Urchin") && Perform("newGroupWithTab") && !dimmed(), "a group of two");
  Expect(Send("{\"do\":\"selectTab\"" + Of(one) + "}") && Send(R"({"do":"pageCommitted","url":"https://side.test/Urchin")" + Of(one) + "}"), "one with its page");
  const auto answers = [&](const char* leaves) { return Send(R"({"do":"pageAnswered","on":)" + std::string(leaves) + Of(one) + "}"); };
  orders.clear();
  Expect(Perform("closeGroup") && Ordered("\"do\":\"leavePage\"") && In("today", "Urchin") && answers("false") && In("today", "Urchin") && In("today", "Starfish"), "Close Group asks each page first, and one that stays keeps all");
  Expect(Perform("closeGroup") && answers("true") && !In("today", "Urchin") && !In("today", "Starfish") && In("today", "Loose"), "else it closes both, and no other");
  Expect(Perform("reopenClosedTab") && In("today", "Urchin") && In("today", "Starfish"), "and one Reopen brings the group back");
  Expect(Send(R"({"do":"openSettings","title":"sidebar"})") && Send(Setting("folderCards", "off")) && Send(R"({"do":"closeSettings"})") && Send("{\"do\":\"focusSpace\"" + Of(home) + "}"), "as before");
}

// The pinned extensions take the order they are dragged to, in every window and the next time.
void ReordersPins() {
  Expect(Send(R"({"do":"extensions","extensions":[{"id":"k","name":"Kelp","options":false,"fromWebStore":true},{"id":"l","name":"Lobster","options":false,"fromWebStore":true},{"id":"m","name":"Mussel","options":false,"fromWebStore":true}]})"), "three");
  const auto act = [](const std::string& id, const std::string& title, const std::string& more = "") { return Send("{\"do\":\"extensionAct\",\"url\":\"" + id + "\",\"title\":\"" + title + "\"" + more + "}"); };
  Expect(act("k", "pin") && act("l", "pin") && act("m", "pin"), "pinned");
  const auto order = [] { const size_t at = state.find("\"sidePins\":{"), k = state.find("\"name\":\"Kelp\"", at), l = state.find("\"name\":\"Lobster\"", at), m = state.find("\"name\":\"Mussel\"", at); return std::string(k < l ? "kl" : "lk") + (l < m ? "lm" : "ml") + (k < m ? "km" : "mk"); };
  Tab("Reef");
  Expect(Has("\"sidePins\":{") && order() == "kllmkm", "in the order they were pinned");
  orders.clear();
  Expect(act("k", "moveOnto", R"(,"text":"m")") && order() == "lklmmk" && !Ordered("runExtension"), "the first dropped on the last goes after it, and none runs");
  Expect(act("m", "moveOnto", R"(,"text":"l")") && order() == "lkmlmk", "one dropped on the first goes before it");
  Expect(!act("k", "moveOnto", R"(,"text":"k")") && !act("k", "moveOnto", R"(,"text":"gone")") && !act("k", "moveOnto") && order() == "lkmlmk", "nowhere else");
  Until([] {
    std::ifstream file(std::string(getenv("CRA_DATA_DIR")) + "/pinned-extensions.json");
    const std::string saved(std::istreambuf_iterator<char>(file), {});
    const size_t m = saved.find("\"m\""), l = saved.find("\"l\""), k = saved.find("\"k\"");
    return k != std::string::npos && m < l && l < k;
  }, "and saved so");
  Expect(act("k", "pin") && act("l", "pin") && act("m", "pin") && Send(R"({"do":"extensions","extensions":[]})"), "put away");
}

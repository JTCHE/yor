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

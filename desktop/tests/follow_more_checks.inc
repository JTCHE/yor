// What the Mac's Cra learned between beta 3 and beta 4 (shell_test library). A part of shell_test.cc.

// New Folder takes the tabs picked (#2516).
void FolderOfPicks() {
  Expect(Send(R"({"do":"createSpace","title":"Folders"})"), "a space");
  const std::string one = Tab("Gull"), two = Tab("Heron"), three = Tab("Ibis");
  Expect(Pick("Gull") && Picked() == 2, "two picked");
  Expect(Perform("newFolder") && Picked() == 0 && In("pinned", "Gull") && In("pinned", "Ibis") && In("today", "Heron"), "New Folder takes them");
  const auto named = [] { const size_t at = state.find("\"renaming\":\""); return at == std::string::npos ? "" : state.substr(at + 12, 36); };
  Expect(!named().empty(), "its name ready to type");
  Expect(Send("{\"do\":\"renameItem\",\"id\":\"" + named() + "\",\"title\":\"Waders\"}") && Perform("newFolder") && In("today", "Heron"), "with none picked it is empty");
  Expect(Send("{\"do\":\"renameItem\",\"id\":\"" + named() + "\",\"title\":\"Nobody\"}"), "named");
  Expect(Send(R"({"do":"openSettings","title":"sidebar"})") && Send(Setting("folderCards", "on")), "on cards");
  const std::string four = Tab("Jay");
  Expect(Pick("Heron") && Picked() == 2, "two again");
  Expect(Perform("newFolder") && Picked() == 0 && Has("\"title\":\"Group 1\"") && In("today", "Heron") && In("today", "Jay"), "the group takes them");
  Expect(Send(Setting("folderCards", "off")) && Send(R"({"do":"closeSettings"})"), "flat again");
}

// A middle click on Reload, or one with Ctrl, opens the tab twice: behind, or in front with Shift.
void ReloadTwice() {
  Expect(Send(R"({"do":"createSpace","title":"Twice"})"), "a space");
  const std::string tab = Tab("Kite");
  orders.clear();
  const auto click = [&](const char* more) { return Send(std::string(R"({"do":"reloadClick","n":)") + more + "}"); };
  Expect(click("0") && Ordered("\"do\":\"reload\"") && Count("\"title\":\"Kite\"") == 1, "a plain one reloads");
  orders.clear();
  Expect(click("1") && !Ordered("\"do\":\"reload\"") && Selected() == tab && Count("https://side.test/Kite\"") >= 2, "the middle button copies it, behind");
  const int copies = Count("\"title\":\"Kite\"");
  Expect(click("0,\"on\":true") && Count("\"title\":\"Kite\"") == copies + 1 && Selected() == tab, "so does Ctrl");
  Expect(click(("1,\"back\":true,\"id\":\"" + tab + "\"").c_str()) && Selected() != tab && Has("\"title\":\"Kite\""), "Shift shows the copy");
}

// Ctrl+Tab after Duplicate lands on the copy (#2575), and the keys go on from their own card after the pointer (#2320).
void SwitcherFollows() {
  Expect(Send(R"({"do":"createSpace","title":"Cards"})"), "a space");
  const std::string lark = Tab("Lark"), merle = Tab("Merle"), nene = Tab("Nene");
  const auto open = [] {
    Expect(Key(0x09, kCtrl, kBefore) == 1, "Ctrl+Tab");
    Until([] { return Has("\"switcher\":{"); }, "the cards show");
  };
  const auto cards = [] { const size_t at = state.find("\"switcher\":{"); return state.substr(at, state.find("\"window\":", at) - at); };
  open();
  Expect(cards().find("\"selected\":1") != std::string::npos, "the one before");
  Expect(Send(R"({"do":"switcherHover","n":0})") && cards().find("\"selected\":0") != std::string::npos, "the pointer picks one");
  Expect(Key(0x09, kCtrl, kBefore) == 1 && cards().find("\"selected\":2") != std::string::npos, "and the keys go on from theirs");
  Expect(cards().find("\"slide\":{") == std::string::npos, "no card slides");
  Key(0x25, kCtrl, kBefore);
  Expect(Key('W', kCtrl, kBefore) == 1 && !In("today", "Merle") && cards().find("\"places\":[0,1,1") != std::string::npos, "a closed card's place is taken from the right");
  Key(0x1B, kCtrl, kBefore);
  Key(0x11, 0, 3);
  Expect(Perform("duplicateTab") && Selected() == nene, "a copy, behind");
  Key(0x09, kCtrl, kBefore);
  Key(0x11, 0, 3);
  Expect(Selected() != nene && Selected() != lark && Has("\"title\":\"Nene\""), "is the next one");
}

// The Site Control Center is its tab's (#2565).
void ControlsOfATab() {
  const std::string owl = Tab("Oriole"), pie = Tab("Pipit");
  Expect(Send(R"({"do":"siteControls","on":true})") && Has("\"siteControls\":{"), "open");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + owl + "\"}") && !Has("\"siteControls\":{"), "another tab shuts it");
  Expect(Send(R"({"do":"siteControls","on":true})") && !Tab("Quail").empty() && !Has("\"siteControls\":{"), "and a new one");
}

// Ctrl+Shift+T brings back the tab, not the Little Window closed after it (#2320).
void ReopensATab() {
  const std::string robin = Tab("Robin");
  const std::string first = window;
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + robin + "\"}") && Send(R"({"do":"outsideLink","url":"https://example.com/small"})") && NewWindow(false) == 1, "a Little Window after a closed tab");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  Expect(Perform("reopenClosedTab") && In("today", "Robin") && !In("today", "example.com/small"), "the tab is back");
}

// Tab on the empty bar lists every command (#2588), and they answer to Arc's other words for them (#2590).
void EveryAction() {
  Expect(Perform("newTab") && Send(R"({"do":"barQuery","title":"","on":true})") && Send(R"({"do":"barTab"})") && Has("\"scope\":\"Actions\""), "Tab on the empty bar");
  Expect(Count("\"id\":\"cmd:") > 40 && Has("\"id\":\"cmd:closeWindow\""), "all of them");
  Expect(Send(R"({"do":"barQuery","title":"mood board","on":true})") && Has("\"id\":\"cmd:newEasel\""), "by another word");
  Expect(Send(R"({"do":"barClose"})"), "closed");
}

// Media's introduction leaves with its ×, and the page stays, until Yor starts again (#2320).
void MediaIntroduction() {
  Expect(Perform("viewMedia") && Has("\"page\":\"media\"") && !Has("\"empty\":{") && !Has("\"closed\":true"), "the introduction");
  Expect(InLibrary("mediaClosed") && Has("\"page\":\"media\"") && Has("\"closed\":true") && Has("Nothing here yet"), "its \u00d7 leaves the page open, and empty");
  Expect(InLibrary("leave") && Perform("viewMedia") && Has("\"closed\":true") && InLibrary("leave"), "for good");
}

// An address typed follows its route to a Little Window, and leaves this window as it is (#2320).
void TypedToLittle() {
  const std::string before = Selected();
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"routes","url":""})") && Send(R"({"do":"routes","title":"add"})"), "a route");
  const auto route = [] { const size_t end = state.rfind("\"match\":", state.find("\"usual\":")), at = state.rfind("\"id\":\"", end); return state.substr(at + 6, 36); };
  const std::string id = route();
  Expect(Do("routes", id, Quoted("title", "text") + Quoted("url", "small.test")) && Do("routes", id, Quoted("title", "opens") + Quoted("url", "little")), "to a Little Window");
  Expect(Send(R"({"do":"routes","title":"close"})") && Send(R"({"do":"closeSettings"})"), "set");
  const auto typed = [](const char* url) { return Perform("newTab") && Send(std::string(R"({"do":"barQuery","title":")") + url + "\"}") && Send(R"({"do":"barReturn"})"); };
  orders.clear();
  Expect(typed("https://small.test/page") && Ordered("\"do\":\"newWindow\"") && Selected() == before && !Has("https://small.test/page"), "its address opens in one");
  Expect(typed("https://big.test/page") && Has("https://big.test/page") && Selected() != before, "another here");
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"routes","url":""})") && Do("routes", id, Quoted("title", "remove")) && Send(R"({"do":"routes","title":"close"})") && Send(R"({"do":"closeSettings"})"), "removed");
}

// Fade tabs that aren't loaded: each pane of a split on its own page, a named one as a whole (#2549).
void FadedSplits() {
  Expect(Send(R"({"do":"createSpace","title":"Fades"})"), "a space");
  const std::string swan = Tab("Swan"), teal = Tab("Teal");
  Expect(Pick("Swan") && Picks("openInSplitView", "Swan") && Has("2 Tabs"), "a split");
  const std::string split = IdOf("2 Tabs");
  Tab("Front");
  Expect(Send(R"({"do":"openSettings","title":"sidebar"})") && Send(Setting("fadeUnloadedTabs", "today")) && Send(R"({"do":"closeSettings"})"), "on, in Today");
  const auto gone = [](const std::string& id) { return Send("{\"do\":\"pageGone\",\"id\":\"" + id + "\"}"); };
  const auto faded = [](const std::string& id, const char* first) { const size_t at = state.find("\"id\":\"" + id), from = state.rfind(first, at); return state.substr(from, at - from).find("\"faded\":true") != std::string::npos; };
  Expect(gone(swan) && gone(teal) && faded(swan, "\"audible\"") && faded(split, "\"expanded\""), "with no page loaded, its panes and its name fade");
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + swan + "\",\"url\":\"https://side.test/Swan\"}") && !faded(swan, "\"audible\"") && faded(teal, "\"audible\"") && !faded(split, "\"expanded\""), "one loaded is whole, and so is the name");
  Expect(Send(R"({"do":"openSettings","title":"sidebar"})") && Send(Setting("fadeUnloadedTabs", "off")) && Send(R"({"do":"closeSettings"})") && !Has("\"faded\":true"), "off");
}

// View History in an incognito window goes to the History tab there is (#2320).
void HistoryFromIncognito() {
  const std::string first = window;
  Expect(Perform("viewArchive") && Has("chrome://history"), "History");
  const std::string tab = Selected();
  Tab("Before");
  Expect(Perform("newIncognitoWindow") && NewWindow(true) == 1 && Has("\"incognito\":true"), "an incognito window");
  orders.clear();
  Expect(Perform("viewArchive") && !Has("chrome://history") && Ordered("activateWindow"), "has none of its own");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  Expect(Selected() == tab, "it is the one that was open");
}

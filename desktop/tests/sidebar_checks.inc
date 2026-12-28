// The sidebar by hand (shell_test sidebar): tabs picked, the rows' menus, drops, undo. A part of shell_test.cc.

std::string Quoted(const std::string& name, const std::string& value) { return ",\"" + name + "\":\"" + value + "\""; }
bool Do(const std::string& verb, const std::string& id, const std::string& more = "") { return Send("{\"do\":\"" + verb + "\"" + (id.empty() ? "" : Quoted("id", id)) + more + "}"); }
bool Pick(const std::string& title, bool range = false) { return Do("picks", IdOf(title), std::string(",\"title\":\"pick\",\"on\":") + (range ? "true" : "false")); }
bool Picks(const std::string& action, const std::string& row, const std::string& more = "") { return Do("picks", IdOf(row), Quoted("title", action) + more); }
std::string Tab(const std::string& title, const std::string& path = "") {
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://side.test/" + (path.empty() ? title : path) + "\",\"title\":\"" + title + "\"}"), "opens a tab");
  return IdOf(title);
}
// How many of `ids` are picked.
int Picked() {
  const size_t at = state.find("\"picks\":{");
  if (at == std::string::npos) return 0;
  const size_t from = state.find("\"ids\":[", at), to = state.find("]", from);
  int n = 0;
  for (size_t i = from; (i = state.find("-4", i)) < to; i = state.find(",", i)) ++n;
  return n;
}
bool Copied(const std::string& text) {
  const bool there = orders.find("\"do\":\"copy\"") != std::string::npos && orders.find(text) != std::string::npos;
  orders.clear();
  return there;
}
// The list `section` of the space in front, by its id.
std::string ListOf(const std::string& section) { return state.substr(state.find("\"" + section + "List\":\"") + section.size() + 8, 36); }

void PickedTabs() {
  Tab("Ant"); Tab("Bee"); Tab("Cat"); Tab("Dog");
  Expect(Pick("Bee") && Picked() == 2, "Ctrl on a tab picks it with the open one");
  Expect(Selected() == IdOf("Dog"), "which stays open");
  Expect(Has("\"title\":\"Share 2 Items…\"") && Has("\"title\":\"New Folder with 2 Items\"") && Has("\"title\":\"Archive Tabs\""), "with Arc's menu for two");
  Expect(Pick("Ant", true) && Picked() >= 2, "Shift takes the range");
  Expect(Key(27, 0, kInterface) == 1 && Picked() == 0, "Escape ends it");
  Expect(Pick("Bee") && Key('C', kCtrl | kShift, kInterface) == 1 && Copied("https://side.test/Bee"), "the address keys copy every pick's");
  Expect(Picks("copyLinks", "Bee") && Copied("https://side.test/Dog"), "and so does the menu");
  Expect(!Picks("archiveBelow", "Bee") && !Picks("mute", "Bee") && !Picks("nonsense", "Bee"), "what is dimmed does nothing");
  Expect(Picks("share", "Bee") && Has("\"dialog\":{") && Has("Copy Link to Folder"), "sharing asks first");
  Answer(1);
  Expect(orders.find("\"do\":\"copy\"") == std::string::npos && Picks("share", "Bee"), "Cancel copies nothing");
  Expect(Send(R"({"do":"dialog","n":0,"on":true})") && Copied("#"), "the button copies a link that holds them");
  Expect(Picks("share", "Bee") && !Has("\"dialog\":{") && Copied("#"), "and never asks again once told to");
  Expect(Do("selectTab", IdOf("Ant")) && Picked() == 0, "opening a tab ends the picks");

  Expect(Pick("Cat") && Key('W', kCtrl, kInterface) == 1 && !In("today", "Ant") && !In("today", "Cat"), "Ctrl+W closes every pick");
  Expect(Key('T', kCtrl | kShift, kInterface) == 1 && In("today", "Ant") && In("today", "Cat") && Picked() == 2, "one Ctrl+Shift+T has them back, picked");
  Expect(Picks("newFolder", "Cat") && In("pinned", "Ant") && In("pinned", "Cat") && Has("\"renaming\":\"" + IdOf("New Folder") + "\""), "a folder of them, its name ready to type");
  Expect(Do("renameItem", IdOf("New Folder"), Quoted("title", "Zoo")), "named");
  Do("selectTab", IdOf("Bee"));
  Expect(Pick("Dog") && Picks("moveTo", "Dog") && Has("\"makingSpace\":true"), "New Space… asks for the space");
  Expect(Send(R"({"do":"createSpace","title":"Farm","emoji":""})") && In("today", "Bee") && Picked() == 0, "and they go into it");
  const std::string farm = IdOf("Farm");
  Expect(Space() == farm, "which opens");
  Do("selectTab", IdOf("Bee"));
  Expect(Pick("Dog") && Picks("openInSplitView", "Dog") && Has("\"title\":\"2 Tabs\"") && Picked() == 0, "a split of two");
  Expect(Act(IdOf("2 Tabs"), "separateAll") && Pick("Bee"), "apart again");
  Do("picks", "", Quoted("title", "clear"));
  Expect(Picked() == 0, "the empty part ends the picks");

  // The open tab stays in sight under its closed folder, and is none of the rows listed (crash-picked-row-not-listed on the Mac).
  const std::string vole = Tab("Vole"), wren = Tab("Wren"), xerus = Tab("Xerus");
  Expect(Send(R"({"do":"perform","title":"newFolder"})") && Do("renameItem", IdOf("New Folder"), Quoted("title", "Burrow")), "a folder");
  const std::string burrow = IdOf("Burrow");
  Expect(Do("moveItem", vole, Quoted("url", burrow) + ",\"n\":0") && Do("moveItem", wren, Quoted("url", burrow) + ",\"n\":1") && Do("selectTab", vole), "with two tabs");
  if (Has("\"peeked\":[")) Do("toggleFolder", burrow);
  Expect(Pick("Wren") && Picked() == 2 && !Has("\"tucked\":{") && Do("toggleFolder", burrow) && Has("\"peeked\":[") && Picked() == 2, "it closes over two picks");
  orders.clear();
  Expect(Has("\"tucked\":{") && Picks("copyLinks", "Vole") && Copied("https://side.test/Vole"), "the menu of the one in sight acts on it");
  Do("picks", "", Quoted("title", "clear"));
  Expect(Do("selectTab", xerus) && Act(burrow, "removeGroup"), "gone");
}

// The Create a Space page: a draft that only becomes a space at the end of its animation.
bool Perform(const std::string& id);
void NewSpacePage() {
  const std::string home = Space(), open = Selected();
  auto page = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"newSpace\",\"title\":\"" + title + "\"" + more + "}"); };
  auto told = [](const std::string& key) { const std::string all = state.substr(state.find("\"newSpace\":{")); const size_t at = all.find("\"" + key + "\":"); return all.substr(at + key.size() + 3, all.find_first_of(",}", at + key.size() + 3) - at - key.size() - 3); };
  Expect(!page("name", Quoted("text", "Nothing")), "no page, nothing to name");
  auto drawn = [&] { return state.substr(state.find("\"ground\":", state.find("\"id\":\"" + home)), 120); };
  const std::string ground = drawn(), open_mark = "\"selectedTab\":\"" + open;
  Expect(Perform("newSpace") && Has("\"makingSpace\":true") && Has("\"newSpace\":{") && !Has(open_mark), "New Space… opens the page, on an empty one");
  Expect(drawn() != ground, "in its own colours");
  Expect(!Has("\"home\":{"), "with nothing beside it");
  Expect(told("ready") == "false" && !page("create"), "nameless, it can't be made");
  Expect(page("name", Quoted("text", "Tide")) && told("ready") == "true" && Has("\"name\":\"Tide\",\"profileName\":\""), "a name");
  const std::string id = told("id").substr(1, 36);
  Expect(Do("setIcon", id, Quoted("emoji", "🌊")) && told("emoji") == "\"🌊\"", "an icon from the picker");
  Expect(!Has("\"chosen\":true") && page("theme") && Has("\"theme\":{") && Send(R"({"do":"theme","title":"swatch","n":3})") && (Has("\"chosen\":true") || (Send(R"({"do":"theme","title":"swatch","n":4})") && Has("\"chosen\":true"))), "a theme from the editor");  // The page began in one of the swatches' colours, by chance.
  const std::string mine = told("button");
  Expect(Send(R"({"do":"closeTheme"})") && !Has("\"theme\":{") && told("button") == mine, "which stays once that is closed");
  Expect(!page("engine", Quoted("keyword", "nobody")) && page("engine"), "an engine there is");
  Expect(!page("made") && page("create") && Has("\"making\":true") && !page("name", Quoted("text", "Late")), "Create Space plays first");
  Expect(!Has("\"title\":\"Tide\""), "and makes nothing yet");
  Expect(page("made") && !Has("\"newSpace\":{") && !Has("\"makingSpace\":true") && Has("\"title\":\"Tide\"") && Space() != home, "then the space is there, and open");
  const std::string tide = Space();

  Expect(Do("focusSpace", home) && Selected() == open, "the first is as it was");
  Expect(Perform("newSpace") && Send(R"({"do":"cancelSpace"})") && !Has("\"newSpace\":{") && Selected() == open, "Cancel leaves nothing");
  Expect(drawn() == ground, "not even its colours");
  Expect(Perform("newSpace") && page("name", Quoted("text", "Gone")) && Do("focusSpace", tide) && !Has("\"newSpace\":{") && !Has("\"title\":\"Gone\""), "going to another space cancels it");
  Do("focusSpace", home);
  Expect(Perform("newSpace") && page("name", Quoted("text", "Kept")) && page("create") && Do("focusSpace", tide) && Has("\"title\":\"Kept\"") && Space() == tide, "but once Create Space was pressed it is made, behind");
  Expect(Perform("deleteSpace") && Perform("nextSpace") && Perform("deleteSpace") && !Has("\"title\":\"Kept\""), "gone again");
  Do("focusSpace", home);
  Do("selectTab", open);
}

void RowMenus() {
  const std::string ant = IdOf("Ant"), zoo = IdOf("Zoo");
  Expect(Send(R"({"do":"perform","title":"previousSpace"})"), "back in the first space");
  Expect(Has("\"places\":[{\"depth\":0,\"id\":\"" + zoo + "\",\"title\":\"Zoo\"}"), "Move to Folder has the folder");
  const std::string elk = Tab("Elk"), fox = Tab("Fox"), gnu = Tab("Gnu");
  Expect(Act(elk, "moveToFolder", Quoted("url", zoo)) && In("pinned", "Elk"), "a tab goes into it");
  Expect(!Act(fox, "moveToFolder", Quoted("url", gnu)), "not into a tab");
  Expect(Act(fox, "newFolderWith") && In("pinned", "Fox") && Has("\"renaming\":"), "or into a new one");
  Do("renameItem", IdOf("New Folder"), Quoted("title", "Den"));
  Expect(Act(ant, "editPinned") && Has("\"input\":\"https://side.test/Ant\""), "a pinned address can be changed");
  Answer(0, "side.test/Ants");
  Expect(Act(ant, "copyLink") && !Copied("nothing"), "copies");
  Expect(Act(ant, "editPinned") && Has("https://side.test/Ants"), "and is the new one");
  Answer(1);
  Expect(!Act(gnu, "editPinned"), "a tab of Today's has none");
  orders.clear();
  Expect(Act(zoo, "share") && Copied("#"), "a folder is shared");
  // The middle button and the ×.
  Expect(Act(gnu, "middleClick") && !In("today", "Gnu"), "the middle button closes a tab");
  // By its id: back on the address it is pinned to, it has that page's title again.
  Expect(Do("selectTab", ant) && Act(ant, "middleClick") && Has("\"id\":\"" + ant) && Selected() != ant, "a pinned one is closed, and stays");
  Expect(Act(ant, "middleClick") && Has("\"id\":\"" + ant), "also when it isn't open");
  Expect(Act(elk, "middleClick") && In("pinned", "Elk"), "and in a folder");
  Expect(Act(IdOf("Den"), "removeGroup") && !In("pinned", "Fox"), "a folder goes with its tabs");
  Expect(Key('Z', kCtrl, kInterface) == 1 && In("pinned", "Fox") && In("pinned", "Den"), "Ctrl+Z has it back at once");
  Expect(Key('Z', kCtrl, kBefore) == 0, "the page has Ctrl+Z first");
}

void Drops() {
  const std::string zoo = IdOf("Zoo"), today = ListOf("today"), pinned = ListOf("pinned");
  const std::string hen = Tab("Hen"), ibis = Tab("Ibis"), jay = Tab("Jay");
  Expect(Pick("Hen") && Do("moveItem", jay, Quoted("url", zoo) + ",\"n\":0") && In("pinned", "Hen") && In("pinned", "Jay") && Picked() == 2, "the picks go together into a folder");
  Expect(!Do("moveItem", zoo, Quoted("url", zoo) + ",\"n\":0"), "a folder doesn't go into itself");
  Do("picks", "", Quoted("title", "clear"));
  const size_t before = state.find("\"title\":\"Ibis\"");
  Expect(Do("moveItem", ibis, Quoted("url", pinned) + ",\"n\":1,\"on\":true") && In("today", "Ibis") && In("pinned", "Ibis") && before != std::string::npos, "with Alt a copy goes, and it stays");
  Expect(Do("moveItem", hen, Quoted("url", today) + ",\"n\":0") && In("today", "Hen"), "back to Today");

  // Links, text and files.
  Expect(Do("dropLink", today, Quoted("url", "https://drop.test/one") + Quoted("name", "Dropped one") + ",\"n\":0") && In("today", "Dropped one"), "a link is a new tab");
  Expect(Selected() != IdOf("Dropped one"), "behind the page");
  Expect(Do("dropLink", pinned, Quoted("text", "drop.test/two") + ",\"n\":0") && In("pinned", "https://drop.test/two"), "an address in text too, where it is let go");
  Expect(Do("dropLink", today, Quoted("text", "two words")) && Has("q=two+words") + Has("q=two%20words") > 0, "other text is searched");
  Expect(Do("dropLink", today, Quoted("path", "file:///tmp/a%20file.html")) && Has("file:///tmp/a%20file.html"), "a file opens");
  Expect(!Do("dropLink", today, Quoted("url", "javascript:alert(1)")) && !Do("dropLink", hen, Quoted("url", "https://drop.test/x")), "not a script, nor onto a tab");

  const std::string farm = IdOf("Farm");
  Expect(Do("dropOnSpace", hen, Quoted("url", farm)) && Has(hen), "a tab let go on a space goes to it");
  Expect(!Do("dropOnSpace", hen, Quoted("url", farm)), "once");
  // Split with every pick.
  const std::string kea = Tab("Kea"), lark = Tab("Lark"), mole = Tab("Mole");
  Expect(Pick("Kea") && Do("combine", mole, Quoted("url", lark) + ",\"on\":false") && Has("\"title\":\"3 Tabs\"") && Picked() == 0, "all the picks make a split with the tab they are let go on");
  Expect(Act(IdOf("3 Tabs"), "share") && Copied("#") && Act(IdOf("3 Tabs"), "archiveAbove"), "a split's own rows");
  Expect(Act(IdOf("3 Tabs"), "separateAll"), "apart");
}

// A drag that rests on a closed folder opens it, and it closes again unless the drag was let go in it (SidebarSpring).
void Springs() {
  const std::string wasp = Tab("Wasp"), toad = Tab("Toad"), newt = Tab("Newt"), today = ListOf("today");
  Expect(Send(R"({"do":"perform","title":"newFolder"})") && Do("renameItem", IdOf("New Folder"), Quoted("title", "Hollow")), "a folder");
  const std::string hollow = IdOf("Hollow");
  Expect(Do("moveItem", wasp, Quoted("url", hollow) + ",\"n\":0") && Do("selectTab", newt), "with a tab, another open");
  const auto shows = [&] { return state.compare(state.rfind("\"expanded\":", state.find("\"id\":\"" + hollow)), 15, "\"expanded\":true") == 0; };
  if (shows()) Do("toggleFolder", hollow);
  Expect(!shows() && Do("spring", hollow, Quoted("title", "open")) && shows(), "a rest opens it");
  Expect(!Do("spring", hollow, Quoted("title", "open")), "once");
  Expect(Do("spring", "", Quoted("title", "end")) && !shows(), "let go elsewhere, it closes");
  Expect(Do("spring", hollow, Quoted("title", "open")) && Do("moveItem", toad, Quoted("url", hollow) + ",\"n\":0") && Do("spring", hollow, Quoted("title", "end")) && shows(), "let go in it, it stays open");
  Expect(Do("spring", toad, Quoted("title", "open")) && Selected() == toad, "a tab a link rests on opens");
  Expect(!Do("spring", "", Quoted("title", "bounce")), "nothing else");
  Expect(Act(hollow, "removeGroup"), "gone");
}

// A pinned tab away from its page: its icon takes it back, or leaves that page in Today with Ctrl.
void PinnedElsewhere() {
  const std::string yak = Tab("Yak");
  Expect(Do("moveItem", yak, Quoted("url", ListOf("pinned"))) && In("pinned", "Yak") && !Has("\"home\":"), "pinned, on its page");
  Expect(!Act(yak, "separatePinned"), "with nothing to leave");
  Expect(Do("pageChanged", yak, Quoted("url", "https://side.test/elsewhere")) && Has("\"home\":\""), "away, it says where it goes back to");
  Expect(Act(yak, "separatePinned") && Has("https://side.test/elsewhere") && In("pinned", "Yak") && Selected() == yak && !Has("\"away\":true"), "Ctrl leaves that page in Today, and it is back on its own");
  Act(yak, "archive");
}

// Its pinned tabs folded under a space's name.
void Folded() {
  const std::string space = Space();
  Expect(!Has("\"folded\":true") && Act(space, "togglePinned") && Has("\"folded\":true"), "folded, the space says so");
  Expect(Act(space, "togglePinned") && !Has("\"folded\":true"), "and no more once unfolded");
}

void Favourites() {
  const std::string emu = Tab("Emu"), nest = state.substr(state.find("\"focusedSpace\":\"") + 16, 36);
  Expect(Do("favoriteTab", emu) && In("favorites", "Emu"), "a favorite");
  Expect(Do("pageChanged", emu, Quoted("url", "https://side.test/away")) && Has("\"away\":true"), "goes elsewhere");
  Expect(Act(emu, "separateFavorite") && Has("https://side.test/away") && In("favorites", "Emu") && Selected() == emu && !Has("\"away\":true"), "Ctrl leaves that page in Today, and it is back on its own");
  Do("pageChanged", emu, Quoted("url", "https://side.test/again"));
  Expect(Act(emu, "backToPinned") && !Has("\"away\":true") && Selected() == emu, "two clicks go back too");
  Expect(Act(emu, "middleClick") && In("favorites", "Emu") && Selected() != emu, "the middle button closes it, and it stays");
  // The other spaces have theirs.
  const auto cards = [] { int n = 0; for (size_t at = 0; (at = state.find("\"favoritesCard\":true", at)) != std::string::npos; ++at) ++n; return n; };
  const int others = cards();
  Expect(Act(emu, "removeFavorite") && !In("favorites", "Emu") && cards() == others + 1, "taken off, and a card says where they go");
  Expect(Key('Z', kCtrl, kInterface) == 1 && In("favorites", "Emu"), "Ctrl+Z puts it back");
  Expect(Act(emu, "removeFavorite") && Act(nest, "closeFavoritesCard") && cards() == others, "the card closes");
  Expect(Key('Z', kCtrl, kInterface) == 1 && In("favorites", "Emu"), "the favorite comes back");
  Expect(Act(emu, "removeFavorite") && cards() == others, "and it stays closed");
  Expect(Key('Z', kCtrl, kInterface) == 1 && In("favorites", "Emu"), "put back");
}

// The card beside a favorite, with the engine's part played here.
void SitePreviews() {
  const std::string owl = Tab("Owl"), rat = Tab("Rat"), elk = Tab("Elk");
  const auto card = [](const char* what, const std::string& id, const std::string& more = "") { return Do("sitePreview", id, Quoted("title", what) + more); };
  Expect(Do("pageChanged", owl, Quoted("url", "https://calendar.google.com/calendar/u/0/r")) && !Has("\"previews\":true") && !card("hover", owl), "a Today tab has no card");
  orders.clear();
  Expect(Send(R"({"do":"windowCovered","on":true})") && Send(R"({"do":"hiddenPage","title":"ready"})") && Do("favoriteTab", owl) && Has("\"previews\":true") && Has("\"calendar\":{"), "a Calendar favorite has one");
  Do("selectTab", elk);
  const auto read = [] { return orders.find("https://calendar.google.com/calendar/u/0/embed\",\"title\":\"open\"") != std::string::npos; };
  for (int i = 0; i < 20; ++i) Settle();
  Expect(!read() && Send(R"({"do":"windowCovered","on":false})"), "not read while something else covers the window");
  Until(read, "its day is read on a hidden page");
  const size_t at = orders.rfind("\"id\":\"", orders.find("/embed\"")) + 6;
  const std::string page = orders.substr(at, 36);
  const auto tells = [&](const char* what, const std::string& text = "") { return Send("{\"do\":\"hiddenPage\",\"id\":\"" + page + "\",\"title\":\"" + what + "\"" + Quoted("text", text) + "}"); };
  Expect(tells("committed", "https://calendar.google.com/") && orders.find("Runtime.evaluate") == std::string::npos && tells("loaded") && orders.find("Runtime.evaluate") != std::string::npos, "asked once it is there");
  Expect(card("hover", owl) && !Has("\"sitePreview\":{"), "nothing to show yet");
  // In the past and in the future, whatever the hour.
  const auto when = [](int minutes) { char out[32]; const time_t t = time(nullptr) + minutes * 60; strftime(out, sizeof out, "%Y-%m-%dT%H:%M:%SZ", gmtime(&t)); return std::string(out); };
  const std::string items = R"({\\\"items\\\":[{\\\"summary\\\":\\\"Stand-up\\\",\\\"hangoutLink\\\":\\\"https://zoom.us/j/1\\\",\\\"start\\\":{\\\"dateTime\\\":\\\")" + when(-1) + R"(\\\"},\\\"end\\\":{\\\"dateTime\\\":\\\")" + when(30) + R"(\\\"}}]})";
  Expect(tells("said", R"({\"id\":1,\"result\":{\"result\":{\"type\":\"string\",\"value\":\")" + items + R"(\"}}})"), "the answer");
  Until([] { return Has("\"sitePreview\":{") && Has("\"kind\":\"day\"") && Has("\"title\":\"Stand-up\""); }, "the card has it");
  Expect(orders.find("\"title\":\"close\"") != std::string::npos && !tells("loaded"), "the page is gone");
  Expect(Has("\"countdown\":\"Now\"") && Has("\"meeting\":{") , "the tile counts, and the meeting shows");
  Expect(Do("perform", "", Quoted("title", "joinNextMeeting")) && Has("https://zoom.us/j/1"), "Join Meeting opens it");
  Expect(Send(R"({"do":"meeting","title":"dismiss"})") && !Send(R"({"do":"meeting","title":"join"})"), "closed once");
  Until([] { return !Has("\"meeting\":{"); }, "it stays closed");
  Expect(Act(owl, "calendar:countdown") && !Has("\"countdown\":\"Now\"") && Act(owl, "calendar:countdown") && Act(owl, "calendar:never") && !Act(owl, "calendar:later"), "its menu");
  Do("selectTab", elk);
  Expect(card("hover", owl) && !card("open", owl, Quoted("url", "javascript:alert(1)")), "only a page");
  orders.clear();
  Expect(card("open", owl, Quoted("url", "https://calendar.google.com/calendar/event?e=1")) && Selected() == owl && Ordered("navigate"), "an event opens in the favorite");
  Expect(!card("off", elk) && card("off", owl) && Has("\"calendar\":{\"countdown\":true,\"hover\":true,\"link\"") && Act(owl, "calendar:on"), "Live Calendar off, and on");

  // Recent pages come from the history; unread mail from its feed.
  Expect(Do("pageChanged", rat, Quoted("url", "https://linear.app/team")) && Do("favoriteTab", rat), "Linear");
  Do("selectTab", elk);
  Expect(card("hover", rat) && Has("\"kind\":\"empty\"") && card("close", rat) && !Has("\"sitePreview\":{"), "with no page yet");
  Expect(Do("pageChanged", rat, Quoted("url", "https://mail.google.com/mail/u/0/#inbox")), "Gmail");
  Expect(Send(R"({"do":"fetches","on":true})"), "the engine fetches");
  orders.clear();
  Expect(card("hover", rat) && !Has("\"sitePreview\":{") && Ordered("fetch"), "asks for the mail");
  const std::string mail = orders.substr(orders.find("\"id\":\"", orders.find("\"fetch\"")) + 6, 36);
  Expect(Send("{\"do\":\"fetched\",\"id\":\"" + mail + R"(","n":200,"url":"https://mail.google.com/mail/u/0/feed/atom","title":"<feed><fullcount>1</fullcount><entry><title>Lunch</title><summary>At one</summary><author><name>Ada</name></author></entry></feed>"})"), "the feed");
  Until([] { return Has("\"kind\":\"mails\"") && Has("\"subject\":\"Lunch\""); }, "the mail");
  for (const std::string& id : {owl, rat}) Act(id, "removeFavorite");
}

void Groups() {
  const auto set = [](const char* what, const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"") + what + "\",\"url\":\"" + to + "\"}"); };
  const std::string newt = Tab("Newt"), owl = Tab("Owl");
  Expect(!Has("\"groups\":{") && !Act(newt, "colour:green"), "no colours yet");
  Expect(set("tabColors", "on") && Has("\"groups\":{") && Act(newt, "colour:green") && Has("\"tint\":{\"box\":\"color(display-p3 "), "a tab takes a colour");
  Expect(Act(newt, "colour:green") && !Has("\"tint\":{"), "the same again takes it off");
  Expect(set("tabColors", "off") && !Has("\"groups\":{"), "or the setting");
  Expect(set("folderCards", "on") && Has("\"cards\":true"), "folders as cards");
  Expect(Act(newt, "newGroupWith") && Has("\"title\":\"Group 1\""), "a group with a tab");
  const std::string group = IdOf("Group 1");
  Expect(In("today", "Group 1") && Has("\"renaming\":\"" + group + "\""), "in its place, its name ready to type");
  Expect(Act(group, "undoNew") && !Has(group) && In("today", "Newt"), "and Ctrl+Z there takes it back");
  Expect(Act(newt, "newGroupWith"), "again");
  const std::string made = IdOf("Group 1");
  Do("renameItem", made, Quoted("title", "Pond"));
  Expect(Act(owl, "moveToFolder", Quoted("url", made)) && Act(made, "colour:#102030") && Has("\"id\":\"#102030\",\"own\":true"), "takes another tab, and a colour of one's own");
  Expect(state.find("\"id\":\"#102030\"}", state.find("\"recents\":[")) != std::string::npos, "which is first under Recent");
  Expect(Has("\"logo\":{\"id\":\"" + newt + "\"") && Has("\"picks\":\"logo\"") && Do("setIcon", made, Quoted("title", "folder")) && Has("\"picks\":\"folder\"") && Has("\"look\":{\"picks\":\"folder\"}"), "it shows its first tab's icon, or Arc's folder");
  Expect(Do("setIcon", made, Quoted("path", "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==") + Quoted("title", "emoji")) && Has("\"logo\":{\"icon\":\"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==\"") && Has("\"picks\":\"picked\""), "or the one picked");
  Expect(set("siteIconsOnFolders", "off") && Has("\"picks\":\"picked\"") && Do("setIcon", made, "") && !Has("\"picks\":") && set("siteIconsOnFolders", "on") && Has("\"logo\":{\"id\":\"" + newt + "\""), "or none of its own");
  orders.clear();
  Expect(Act(made, "copyAllLinks") && Copied("https://side.test/Owl"), "all its links are copied");
  // Its name on the space's own colour: Dia's purple where that reads, another on a mid-tone teal (#1268).
  const auto nameOn = [&](const char* hex) {
    Expect(Send("{\"do\":\"openTheme\",\"id\":\"" + Space() + "\"}") && Send(std::string(R"({"do":"theme","title":"hex","url":")") + hex + "\"}") && Send(R"({"do":"closeTheme"})"), "a theme");
    const size_t at = state.find("\"id\":\"purple\"", state.find("\"spaces\":[")), from = state.rfind("\"tint\":{", at);
    const std::string tint = state.substr(from, state.find("}", at) - from);
    return tint.substr(tint.find("\"title\":\""), 60);
  };
  Expect(Act(made, "colour:purple"), "purple");
  const std::string pale = nameOn("#F7F7F7"), teal = nameOn("#547C7B");
  Expect(pale.starts_with("\"title\":\"color(display-p3 ") && teal.starts_with("\"title\":\"color(display-p3 ") && pale != teal, "a coloured group's name follows the space");
  Expect(Act(made, "pinGroup") && In("pinned", "Pond") && Act(made, "pinGroup") && In("today", "Pond"), "pinned, and back");
  Expect(Act(made, "newGroupInside") && Has("\"renaming\":"), "a group in it");
  Expect(Act(made, "newTabInGroup") && Has("\"bar\":{"), "a new tab in it");
  Send("{\"do\":\"barClose\"}");
  Expect(Act(made, "separateTabs") && In("today", "Owl") && !Has(made), "and its tabs without it");
  Expect(set("folderCards", "off") && !Has("\"cards\":true"), "flat again");

  // More folder icons.
  Expect(Send(R"({"do":"perform","title":"newFolder"})"), "a folder");
  const std::string box = IdOf("New Folder");
  Expect(!Do("tintIcon", box, ",\"on\":true") && !Has("\"replaces\":"), "Arc's folder keeps its icon on it");
  Expect(set("moreFolderIcons", "on") && Has("\"replaces\":false") && Do("setIcon", box, Quoted("title", "emoji:\xF0\x9F\x8D\x95")) && Has("\"icon\":\"emoji:\xF0\x9F\x8D\x95\""), "or an emoji");
  Expect(Do("tintIcon", box, ",\"on\":true") && Has("\"alone\":true") && Has("\"replaces\":true"), "in its place");
  Expect(set("moreFolderIcons", "off") && !Has("\"alone\":true") && !Has("\"icon\":\"emoji:"), "until the setting is off");

  // Create Today headers manually.
  Expect(Do("selectTab", newt) && Pick("Owl") && Has("New Folder with 2 Items") && !Has("New Header with"), "picked tabs make a folder");
  Expect(set("manualTabHeaders", "on") && Has("\"action\":\"newHeader\",\"title\":\"New Header with 2 Items\""), "or a header");
  Expect(Has("\"newHeader\":\"New Header with 1 Item\""), "one tab too");
  Expect(Picks("newHeader", "Owl") && Has("New Tab Header") && !Send(R"({"do":"dialog","n":0,"title":" "})") && Send(R"({"do":"dialog","n":0,"title":"Birds"})"), "which needs a name");
  Expect(In("today", "Birds") && Picked() == 0, "and stands over them");
  // One tab alone starts one from its own menu (#2526), but for a tab under a header already.
  const std::string loner = Tab("Loner");
  Expect(Act(loner, "newHeader") && Has("New Tab Header") && Send(R"({"do":"dialog","n":0,"title":"Alone"})") && In("today", "Alone"), "one tab has a header of its own");
  Expect(!Act(loner, "newHeader") && set("manualTabHeaders", "off") && !Has("\"newHeader\":"), "once, and none with the setting off");
  Expect(Act(loner, "archive") && Do("selectTab", newt), "gone again");

  // A closed folder's tabs beside it.
  Expect(Act(newt, "newFolderWith"), "a folder");
  const size_t named = state.find("\"renaming\":\"");
  const std::string pond = state.substr(named + 12, 36);
  Expect(Do("renameItem", pond, Quoted("title", "Reeds")) && Has("\"folderPreviews\":true"), "with a tab");
  const auto preview = [&](const char* what, const std::string& id, const char* more = "") { return Do("folderPreview", id, Quoted("title", what) + more); };
  if (!preview("open", pond)) Do("toggleFolder", pond); else preview("close", "");
  orders.clear();
  Expect(preview("open", pond, ",\"on\":true") && Has("\"folderPreview\":{\"adds\":false,\"height\":98,\"id\":\"" + pond) && Has("\"tabs\":[{\"age\":\"Just now\",\"id\":\"" + newt) && Ordered("focusInterface"), "lists them, and has the keys");
  orders.clear();
  Expect(preview("close", "") && !Has("\"folderPreview\":{") && Ordered("focusPage"), "which go back to the page");
  Expect(preview("open", pond) && preview("duplicate", newt) && !Has("\"folderPreview\":{") && Selected() != newt, "a tab of it is duplicated, and shown");
  // A split in it is one row (#2488).
  const std::string heron = Tab("Heron");
  Expect(Do("combine", heron, Quoted("url", newt) + ",\"on\":false") && preview("open", pond) && Has("\"split\":{\"opens\":\"") && Has("\"tip\":\""), "a split in it is one row");
  const size_t listed = state.find("\"id\":\"", state.find("\"tabs\":[{", state.find("\"folderPreview\":{")));
  const std::string duo = state.substr(listed + 6, 36);
  Expect(Has("\"height\":143,\"id\":\"" + pond) && preview("copyLinks", duo) && Copied("side.test/Heron"), "its addresses are copied");
  Expect(preview("duplicate", duo) && !Has("\"folderPreview\":{") && Selected() != heron && Selected() != newt, "all of it is duplicated, and shown");
  Expect(set("folderPreviews", "off") && !preview("open", pond) && !Has("\"folderPreviews\":") && set("folderPreviews", "on"), "or Settings has them off");

  // A favorite with something unread.
  Expect(Send(R"({"do":"openTab","url":"https://mail.google.com/mail/u/0/","title":"Inbox (3) - me - Gmail"})"), "a mailbox");
  const std::string mail = Selected();
  Expect(Do("favoriteTab", mail) && Has("\"badge\":[\"#EA4335\",\"#EA4335\"],\"badges\":true"), "has its dot");
  Expect(Act(mail, "unreadBadge") && !Has("\"badge\":[") && Has("\"badges\":false") && Act(mail, "unreadBadge") && Has("\"badge\":["), "or not");
  Expect(Act(mail, "removeFavorite") && !Has("\"badges\":"), "a favorite's alone");
}

// Tidy beside Clear: six tabs in Today, sorted by subject, site and kind of site, and Ctrl+Z takes the groups back.
void TidiedToday() {
  Expect(Act(Space(), "clearToday"), "an empty Today");
  Expect(!Has("\"tidy\":"), "has nothing to tidy");
  auto open = [](const char* url, const char* title) { Expect(Send(std::string("{\"do\":\"openTab\",\"url\":\"") + url + "\",\"title\":\"" + title + "\"}"), title); };
  open("https://www.amazon.com/one", "Best 4-Slice Toasters");
  open("https://github.com/one", "Fix the build");
  open("https://www.nytimes.com/one", "The toaster we like most");
  open("https://github.com/two", "Release notes");
  Expect(!Has("\"tidy\":\"offered\"") && !Act(Space(), "tidy"), "not with a few tabs");
  open("https://www.google.com/search?q=toaster", "toaster - Google Search");
  Expect(Has("\"tidy\":\"offered\""), "but from six on");
  Expect(Act(Space(), "tidy") && Has("\"tidy\":\"running\"") && !Act(Space(), "tidy"), "it sorts them once");
  Until([] { return In("today", "Toaster") && In("today", "GitHub"); }, "a group for the subject and one for the site");
  Expect(!Has("\"tidy\":"), "with nothing more to sort");
  Expect(Key('Z', kCtrl, kInterface) == 1 && !In("today", "GitHub") && In("today", "Fix the build") && Has("\"tidy\":\"offered\""), "Ctrl+Z has the tabs loose again");
}

// Clear, then Ctrl+Z: every tab it took is back at once.
void ClearedToday() {
  Tab("Pig"); Tab("Quail");
  const std::string open = Tab("Rat");
  Expect(Act(Space(), "clearToday") && !In("today", "Pig") && !In("today", "Quail"), "Clear takes Today's tabs");
  Expect(Key('Z', kCtrl, kInterface) == 1 && In("today", "Pig") && In("today", "Quail"), "and Ctrl+Z has them all back");
}

// Settings ▸ Show Favorites in dragged-out windows (#2589): its window opens them as tabs of its own.
void LentFavorites() {
  const std::string home = window;
  Expect(NewWindow(false) == 1 && In("today", "Swan"), "Swan's window opens");
  cra_shell_window_closed(window.c_str());
  Turn(home);
  const std::string dove = Tab("Dove"), finch = Tab("Finch");
  const auto selected = [] { return state.substr(state.find("\"selectedTab\":\"") + 15, 36); };
  Expect(Send("{\"do\":\"favoriteTab\",\"id\":\"" + dove + "\"}") && In("favorites", "Dove") && !Has("\"lent\":"), "Dove is a favorite");
  orders.clear();
  Expect(Send("{\"do\":\"tearOff\",\"id\":\"" + finch + "\",\"x\":1500,\"y\":700}") && NewWindow(false) == 1 && In("today", "Finch") && !In("favorites", "Dove"), "Finch's window has no favorites");
  Expect(Send(R"({"do":"setSetting","title":"favoritesInDraggedOutWindows","url":"on"})") && In("favorites", "Dove") && Has(R"("lent":{})"), "but with the setting");
  const auto click = [&](const std::string& id) { return Send("{\"do\":\"selectTab\",\"id\":\"" + id + "\"}"); };
  Expect(click(dove) && In("today", "Dove") && selected() != dove && Has("\"lent\":{\"lit\":\"" + dove + "\"}"), "a click opens one as a tab here, and lights it");
  const std::string made = selected();
  Expect(click(finch) && Has(R"("lent":{})") && click(dove) && selected() == made, "and goes back to it");
  Expect(click(finch) && Send(R"({"do":"perform","title":"revealTab"})") && Send(R"({"do":"ring","title":"ArrowUp"})") && Has("\"ring\":"), "the keys go over the rows");
  for (int i = 0; i < 9 && !Has("\"ring\":\"" + dove + "\""); ++i) Send(R"({"do":"ring","title":"ArrowUp"})");
  Expect(Send(R"({"do":"ring","title":"Enter"})") && selected() == made, "and to it");
  cra_shell_window_closed(window.c_str());
  Turn(home);
  Expect(In("favorites", "Dove") && !In("today", "Dove") && !Has("\"lent\":"), "it stays where it lives");
  Expect(Send(R"({"do":"setSetting","title":"favoritesInDraggedOutWindows","url":"off"})"), "off again");
}

// A tab let go outside the windows has one of its own: a Today tab goes, a pinned one leaves a copy.
void TornOff() {
  Expect(Send("{\"do\":\"windowFrame\",\"x\":40,\"y\":50,\"width\":900,\"height\":600,\"screen\":[0,0,1920,1080]}"), "it knows its place");
  const std::string swan = Tab("Swan");
  orders.clear();
  Expect(Send("{\"do\":\"tearOff\",\"id\":\"" + swan + "\",\"x\":300,\"y\":300}") && In("today", "Swan") && !Ordered("newWindow"), "not over a window of Cra");
  Expect(Send("{\"do\":\"tearOff\",\"id\":\"" + swan + "\",\"x\":1500,\"y\":700}") && !In("today", "Swan") && Ordered("newWindow"), "outside it goes to one of its own");
  Expect(!Send("{\"do\":\"tearOff\",\"id\":\"" + swan + "\"}"), "but from a place");
  LentFavorites();
}

void Hung() {
  Expect(!Has("\"tabCards\":") && Send("{\"do\":\"setSetting\",\"title\":\"tabHoverCard\",\"url\":\"on\"}") && Has("\"tabCards\":true"), "a tab's card, with the setting");
  Expect(Has("\"hardReload\":\"Ctrl+Shift+R\"") && Has("\"tipKeys\":{") && Has("\"closeTab\":\"Ctrl+W\"") && Has("\"newTab\":\"Ctrl+T\"") && Has("\"openLibrary\":\"Ctrl+Shift+L\"") && Has("\"space1\":") && Has("\"clearToday\":\""), "the keys help shows");
  Expect(!Has("\"swipeOff\":") && Send("{\"do\":\"setSetting\",\"title\":\"swipeBetweenSpaces\",\"url\":\"off\"}") && Has("\"swipeOff\":true"), "no swipe between spaces");
}

// Settings > Design: what isn't Arc's is told once, and nothing when all is.
void Look() {
  const auto set = [](const char* what, const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"") + what + "\",\"url\":\"" + to + "\"}"); };
  Expect(!Has("\"look\":{\"corner\""), "Arc's look needs no word");
  Expect(set("pageEdges", "0") && Has("\"look\":{\"corner\"") && Has("\"margin\":0") && set("pageEdges", "10") && !Has("\"look\":{\"corner\""), "the page's margin");
  Expect(set("sidebarSide", "on") && Has("\"right\":true") && set("sidebarSide", "off") && !Has("\"look\":{\"corner\""), "the sidebar on the right");
  // The window has the screen: with the sidebar hidden the page fills it, and it reaches out from the edge.
  Expect(Send("{\"do\":\"windowFrame\",\"on\":true}") && Has("\"fullScreen\":true") && !Has("\"fills\":true"), "a full screen window keeps its sidebar");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"fills\":true") && Has("\"margin\":0") && Has("\"tracks\":true"), "without it the page has it all");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Send("{\"do\":\"windowFrame\",\"x\":40,\"y\":50,\"width\":900,\"height\":600,\"screen\":[0,0,1920,1080]}") && !Has("\"fullScreen\":true") && !Has("\"look\":{\"corner\""), "and back");
  // "Hide the toolbar until you need it": the page's top brings the bar out.
  const auto pointer = [](int x, int y) { return Send("{\"do\":\"pointer\",\"x\":" + std::to_string(x) + ",\"y\":" + std::to_string(y) + ",\"width\":1200,\"height\":800,\"n\":6}"); };
  const std::string tern = Tab("Tern");
  Expect(Send("{\"do\":\"paneArea\",\"x\":862,\"y\":758}") && set("addressBarPlacement", "toolbar") && Has("\"bar\":{") && !Has("\"floatBar\":"), "a bar over the page");
  Expect(set("autoHideToolbar", "on") && set("revealToolbarAtOnce", "on") && Has("\"floatBar\":{\"ms\":[60,80],\"out\":false}") && Has("\"floats\":true") && Has("\"tracks\":true"), "that hides, and the pointer is followed");
  Expect(Send("{\"do\":\"barArea\",\"x\":328,\"y\":32,\"width\":862,\"height\":758,\"n\":32}") && pointer(600, 34), "the pointer at the page's top");
  Until([] { return Has("\"out\":true"); }, "brings it out");
  pointer(600, 300);
  Until([] { return Has("\"out\":false"); }, "and leaving it sends it away");
  Expect(Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"out\":true") && pointer(600, 300) && Send("{\"do\":\"sidebarHold\",\"on\":false}") && Has("\"out\":true"), "what hangs from it holds it");
  Expect(Send("{\"do\":\"siteControls\",\"on\":false}") && pointer(600, 301), "until it closes");
  Until([] { return Has("\"out\":false"); }, "then it goes");
  Expect(set("revealToolbarAtOnce", "off") && set("autoHideToolbar", "off") && !Has("\"floatBar\":") && !Has("\"floats\":true") && set("addressBarPlacement", "sidebar"), "in its place again");
  // "Window buttons" ▸ Hide the title bar: a pointer that rests at the top brings it out, and one that passes doesn't.
  Expect(set("windowButtons", "hidden") && Has("\"hidesTitle\":true") && Has("\"floatBar\":{\"ms\":[160,120],\"out\":false,\"title\":true}") && Has("\"tracks\":true"), "the title bar hides");
  Expect(Send("{\"do\":\"barArea\",\"x\":328,\"y\":10,\"width\":862,\"height\":780,\"n\":32}") && pointer(600, 12) && pointer(600, 300) && Has("\"out\":false"), "a quick pass at the top leaves it away");
  // The window tells where the pointer is again and again (CraView::TellPointer), still or not.
  Until([&] { return pointer(600, 12) && Has("\"out\":true"); }, "a rest there brings it out");
  Until([&] { return pointer(600, 300) && Has("\"out\":false"); }, "and it goes with the pointer");
  Expect(set("titleBarWait", "0") && pointer(600, 12), "with no delay the pointer needn't rest");
  Until([] { return Has("\"out\":true"); }, "it comes out at once");
  Until([&] { return pointer(600, 300) && Has("\"out\":false"); }, "and goes again");
  const auto rested = std::chrono::steady_clock::now();
  Expect(set("titleBarWait", "500"), "the longest delay");
  Until([&] { return pointer(600, 12) && Has("\"out\":true"); }, "brings it out as well");
  Expect(std::chrono::steady_clock::now() - rested >= std::chrono::milliseconds(500), "but no sooner");
  Until([&] { return pointer(600, 300) && Has("\"out\":false"); }, "and it goes");
  Expect(set("addressBarPlacement", "toolbar") && !Has("\"hidesTitle\"") && set("addressBarPlacement", "sidebar") && set("windowButtons", "top") && !Has("\"floatBar\":"), "a toolbar keeps the window's buttons");
  // ▸ In the sidebar: it has them, and nothing hides or comes out over the page.
  Expect(!Has("\"sideButtons\"") && set("windowButtons", "sidebar") && Has("\"sideButtons\":true") && !Has("\"hidesTitle\"") && !Has("\"floatBar\":"), "the sidebar has the window's buttons");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sideButtons\":true") && Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}"), "hidden as well");
  Expect(set("addressBarPlacement", "toolbar") && !Has("\"sideButtons\"") && set("addressBarPlacement", "sidebar") && Has("\"sideButtons\":true"), "but for a toolbar's");
  Expect(Send("{\"do\":\"windowFrame\",\"on\":true}") && !Has("\"sideButtons\"") && Send("{\"do\":\"windowFrame\",\"x\":40,\"y\":50,\"width\":900,\"height\":600,\"screen\":[0,0,1920,1080]}") && Has("\"sideButtons\":true"), "and a full screen window has none");
  Expect(!set("windowButtons", "attic") && set("windowButtons", "top") && !Has("\"sideButtons\""), "at the top right again");
  Do("closeTab", tern);
  const std::string emu = IdOf("Emu");
  Expect(Act(emu, "tile:#FF453A") && Has("\"tile\":\"#FF453A\"") && Act(emu, "tile:") && !Has("\"tile\":\"#FF453A\""), "a favorite's own colour, and back");
  Expect(!Act(emu, "tile:red"), "only a colour");
}

// "Artwork gradient" on Arc's cards: the covers of the ones in sight in the open player are read, and nothing else.
void Covers() {
  const std::string song = Tab("Song"), quiet = Tab("Quiet");
  const auto told = [](const std::string& what) { return orders.find(what) != std::string::npos; };
  const auto answer = [&](const std::string& verb, const std::string& text) {
    const size_t token = orders.find("\"title\":\"", orders.rfind("\"do\":\"" + verb + "\",\"id\":\"" + song)) + 9;
    return Do("evaluated", song, Quoted("title", orders.substr(token, orders.find('"', token) - token)) + ",\"text\":\"" + text + "\"");
  };
  orders.clear();
  Expect(Do("pageAudible", song, ",\"on\":true") && Do("pageMedia", song, ",\"state\":\"active\",\"on\":true") && Has("\"player\":{") && Has("\"gradient\":true") && !told("mediaSession"), "folded, it reads nothing");
  const auto show = [](const std::string& ids) { return Send(R"({"do":"player","title":"covers","ids":[)" + ids + "]}"); };
  Expect(show("\"" + song + "\"") && told("mediaSession") && told("4096"), "open, the card's cover alone is read");
  Expect(answer("evaluate", R"({\"artwork\":[{\"src\":\"https://song.example/cover.png\",\"sizes\":\"128x128\"}]})") && told("https://song.example/cover.png"), "and asked for");
  Expect(answer("mediaArtwork", "data:image/png;base64,AA==") && Has("\"cover\":\"data:image"), "for its colours");
  orders.clear();
  Expect(show("") && !Has("\"cover\":"), "folded, it is forgotten");
  std::this_thread::sleep_for(std::chrono::milliseconds(2200));
  Settle();
  Expect(!told("mediaSession"), "and read no more");
  Expect(Do("pageAudible", song, ",\"on\":false") && Act(song, "archive") && Act(quiet, "archive"), "all put away");
}

void Sidebar() {
  PickedTabs();
  NewSpacePage();
  RowMenus();
  Drops();
  Springs();
  PinnedElsewhere();
  Folded();
  Favourites();
  SitePreviews();
  Groups();
  ClearedToday();
  TidiedToday();
  TornOff();
  Hung();
  Look();
  Covers();
}

// The menu bar's commands, the "⋯" menu, Air Traffic Control and Quick Actions (shell_test sidebar). A part of shell_test.cc.

bool Perform(const std::string& id) { return Send("{\"do\":\"perform\",\"title\":\"" + id + "\"}"); }
bool Clipboard(const std::string& text, bool typing) { return Send("{\"do\":\"clipboard\",\"text\":\"" + text + "\",\"on\":" + (typing ? "true" : "false") + "}"); }
// The engine's answer to the last "evaluate".
void Answered(const std::string& text, const std::string& verb = "evaluate") {
  const size_t at = orders.rfind("\"do\":\"" + verb + "\""), title = orders.find("\"title\":\"", at) + 9;
  Expect(at != std::string::npos && Send("{\"do\":\"evaluated\",\"title\":\"" + orders.substr(title, orders.find('"', title) - title) + "\",\"text\":\"" + text + "\"}"), "the page answers");
}


void Captures();
// Help > Troubleshooting, and About's version.
void Troubleshooting() {
  Expect(Has("\"exportDiagnostics\"") && Has("\"revealData\"") && Has("\"copyAppInfo\""), "Help > Troubleshooting has the Mac's rows");
  Expect(Send(R"({"do":"engineVersion","title":"159.0.1.2"})"), "the engine says its version");
  orders.clear();
  Expect(Perform("copyAppInfo") && Has("Copied Yor Info!") && Copied("\\nChromium 159.0.1.2\\n"), "Copy Cra Info");
  orders.clear();
  Expect(Perform("revealData") && orders.find("\"do\":\"showFile\"") != std::string::npos, "Reveal Cra Data shows its folder");
  Expect(Send(R"({"do":"openSettings","title":"about"})") && Has("Chromium 159.0.1.2") && Send(R"({"do":"setSetting","title":"about","url":""})") && Has("Yor version copied to clipboard") &&
         Copied(" \u00b7 Chromium 159.0.1.2"), "a click on the version copies it");
  Expect(Send(R"({"do":"closeSettings"})"), "closed");
  orders.clear();
  Expect(Send(R"({"do":"videosReady"})") && Has("play once Yor restarts"), "Widevine that came while Cra runs is told");
  // A zip starts with PK\3\4.
  Expect(Perform("exportDiagnostics") && orders.find("\"do\":\"saveFile\"") != std::string::npos && orders.find("\"n\":3") != std::string::npos && orders.find("\"UEsDB") != std::string::npos &&
         orders.find("Yor Diagnostics 2") != std::string::npos, "Export Diagnostics… offers a zip");
}

// Settings > App Icon: files for the desktop's launcher, and the engine told.
void AppIcons() {
  const auto png = [](int side) {
    std::string head("\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0", 18), out;
    head += {static_cast<char>(side >> 8), static_cast<char>(side), 0, 0, static_cast<char>(side >> 8), static_cast<char>(side)};
    constexpr char kLetters[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (size_t i = 0; i < head.size(); i += 3) {
      const unsigned three = static_cast<unsigned char>(head[i]) << 16 | static_cast<unsigned char>(head[i + 1]) << 8 | static_cast<unsigned char>(head[i + 2]);
      for (int shift : {18, 12, 6, 0}) out += kLetters[three >> shift & 63];
    }
    return "\"" + out + "\"";
  };
  std::string all;
  for (int side : {16, 24, 32, 48, 64, 128, 256}) all += (all.empty() ? "" : ",") + png(side);
#ifdef _WIN32
  // The windows and shortcuts take theirs from the engine: there is no launcher's folder.
  const std::string launcher = std::string(getenv("CRA_DATA_DIR")) + "/AppIcon/yor.ico";
#else
  const char* shared = getenv("XDG_DATA_HOME");
  const std::string launcher = (shared ? std::string(shared) : std::string(getenv("HOME")) + "/.local/share") + "/icons/hicolor/48x48/apps/yor.png";
#endif
  Expect(Send(R"({"do":"openSettings","title":"appIcon"})") && Has("\"current\":\"original\"") && Has("Midnight") && !Has("Fluted Glass"), "Settings > App Icon");
  orders.clear();
  Expect(Send("{\"do\":\"appIcon\",\"title\":\"neon\",\"paths\":[" + all + "]}") && Has("\"current\":\"neon\"") && std::ifstream(launcher).good(), "the launcher has the icon picked");
  Expect(orders.find("\"do\":\"appIcon\"") != std::string::npos && orders.find("yor.ico") != std::string::npos, "and the engine is told");
  Expect(!Send("{\"do\":\"appIcon\",\"title\":\"paper\",\"paths\":[" + png(16) + "]}") && Has("\"current\":\"neon\""), "not one that isn't whole");
  Expect(Send("{\"do\":\"appIcon\",\"title\":\"custom\",\"paths\":[" + all + "]}") && Has("\"own\":\"iVBOR"), "one's own");
  Expect(Send(R"({"do":"appIcon","title":"remove"})") && Has("\"current\":\"original\"") && !Has("\"own\":\"iVBOR") && !std::ifstream(launcher).good(), "removed, the program's own is back");
  Expect(Send(R"({"do":"closeSettings"})"), "closed");
}

// Settings' first tab: the member card. Share Cra, and the shimmer as Cra starts.
void MemberCard() {
  Expect(Send(R"({"do":"openSettings","title":"sync"})") && Has("\"nickname\":\"") && Has("\"since\":\""), "the first tab has the member card");
  const std::string since = state.substr(state.find("\"nickname\":"), 40);
  Expect(Send(R"({"do":"memberCard","title":"name","text":"  Ada   Lovelace "})") && Has("\"name\":\"Ada Lovelace\"") && Has("\"chosen\":\"Ada Lovelace\"") && Has("\"title\":\"Ada\""), "a name of one's own, on the tab too");
  Expect(Send(R"({"do":"memberCard","title":"name","text":" "})") && Has("\"chosen\":\"\"") && Has(since), "none: the same card as before");
  orders.clear();
  Expect(!Send(R"({"do":"memberCard","title":"save","text":"bm90IGEgcGljdHVyZQ=="})") && Send(R"({"do":"memberCard","title":"save","text":"iVBORw0KGgo="})") &&
             orders.find("My Yor Card.png") != std::string::npos && orders.find("\"n\":2") != std::string::npos, "its picture is saved where one says");
  Expect(Send(R"({"do":"closeSettings"})") && !Has("\"nickname\":\""), "closed");
  Expect(Perform("shareCra") && Has("move-from-arc") && Send(R"({"do":"shareCra"})") && !Has("move-from-arc"), "Share Cra");
  Expect(Has("\"launches\":true") && Send(R"({"do":"launched"})") && !Has("\"launches\":true"), "the shimmer rises once");
}

void PageCommands() {
  Tab("Quoted");
  orders.clear();
  Expect(Key('C', kCtrl | kShift, kInterface) == 1, "copies the address");
  orders.clear();
  Expect(Perform("copyURLQuote") && orders.find("getSelection()") != std::string::npos, "Copy URL as Quote asks the page for its selection");
  Answered("a crab walks");
  Expect(Has("Copied URL as Quote") && Copied("https://side.test/Quoted"), "and copies it with the address");
  Expect(Perform("copyURLQuote"), "again");
  Answered("");
  Expect(Has("Select Text to Copy as a Quote"), "with nothing selected it says so");

  orders.clear();
  Expect(Key('V', kCtrl | kAlt, kBefore) == 1 && orders.find("\"do\":\"readClipboard\"") != std::string::npos && orders.find("\"n\":1") != std::string::npos, "Paste and Go reads the clipboard");
  Expect(Key('V', kCtrl | kAlt | 16, kBefore) == 0 && Key('V', kCtrl | kAlt | 16, kAfter) == 1, "but a page's own field has the keys first");
  // The engine answers each.
  Clipboard("", false); Clipboard("", false);
  orders.clear();
  Expect(Send(R"({"do":"newTabPaste","on":true})") && Ordered("readClipboard") && Clipboard("https://row.test/a", false) && Has(R"("newTabPaste":{"text":"https://row.test/a","title":"Paste and Go"})"), "Ctrl over New Tab says what is on the clipboard");
  Expect(Send(R"({"do":"newTabPaste","on":false})") && !Has("\"newTabPaste\":") && !Send(R"({"do":"newTabPaste"})"), "until it is let go");
  Expect(Send(R"({"do":"newTabPaste","on":true})") && Clipboard("crab  row", false) && Has(R"("text":"crab row","title":"Paste and Search")") && !Has("https://row.test/a") && Send(R"({"do":"newTabPaste"})") && Clipboard("https://row.test/b", false) && Has("https://row.test/b") && !Has("\"newTabPaste\":"), "and a click opens it");
  Expect(Perform("closeTab"), "put away");
  orders.clear();
  Expect(Clipboard("https://pasted.test/a\\n", false) && Has("https://pasted.test/a\""), "an address opens as a new tab");
  Expect(Clipboard("crab cakes", false) && (Has("crab%20cakes") || Has("crab+cakes")), "other words are searched");
  orders.clear();
  Expect(Clipboard("https://pasted.test/b", true) && !Has("https://pasted.test/b") && orders.find("\"do\":\"paste\"") != std::string::npos, "in a field it only pastes");

  const std::string tab = Selected();
  Expect(Send("{\"do\":\"pageAudible\",\"id\":\"" + tab + "\",\"on\":true}") && Perform("muteTab") && Has("\"muted\":true") && Perform("muteTab") && !Has("\"muted\":true"), "Mute and Unmute Tab");

  Expect(Send(R"({"do":"windowMade","on":true})") && Perform("stayOnTop") && orders.find("\"do\":\"stayOnTop\"") != std::string::npos && Has(R"("action":"stayOnTop","on":true)"), "Stay On Top, with a tick");
  Expect(Perform("stayOnTop") && !Has(R"("action":"stayOnTop","on":true)") && Send(R"({"do":"windowMade","on":false})") && !Has(R"("action":"stayOnTop")"), "and not where no window can");
  // Nor has Settings the row that tucks the video away: no window can be moved there (#2680).
  const std::string behavior = R"({"do":"openSettings","title":"behavior"})", closes = R"({"do":"closeSettings"})", tucks = "\"id\":\"pictureInPictureTucksAway\"";
  Expect(Send(behavior) && Has("\"id\":\"autoPictureInPicture\"") && !Has(tucks) && Send(closes), "no window moves: Settings doesn't offer to tuck one away");
  Expect(Send(R"({"do":"windowMade","on":true})") && Send(behavior) && Has(tucks) && Send(closes) && Send(R"({"do":"windowMade","on":false})"), "where they do, it does");

  Expect(Send(R"({"do":"windowFrame","on":true})") && Has("Exit Full Screen"), "the window fills the screen");
  orders.clear();
  Expect(Send(R"({"do":"windowMade","on":true})") && orders.find("\"do\":\"fillScreen\"") != std::string::npos, "and does again when Cra opens");
  Expect(Send(R"({"do":"windowFrame","x":1,"y":2,"width":900,"height":600})") && Has("Exit Full Screen"), "its place before that doesn't count");
  Expect(Send(R"({"do":"windowFrame","on":true})") && Send(R"({"do":"windowFrame","x":1,"y":2,"width":900,"height":600})") && Has("Enter Full Screen"), "until it leaves it");
}

void PinnedAway() {
  const std::string tab = Tab("Home");
  Expect(Perform("pinTab") && Has(R"("title":"Unpin Tab")"), "pins the open tab, and the menu says how to undo it");
  Expect(Send("{\"do\":\"pageChanged\",\"id\":\"" + tab + "\",\"url\":\"https://side.test/away\"}") && Has("\"away\":true"), "it goes elsewhere");
  orders.clear();
  Expect(Perform("resetSpaceTabs") && orders.find("https://side.test/Home") != std::string::npos && !Has("\"away\":true"), "Reset all tabs in this Space takes it back");
  Expect(Perform("pinTab"), "unpinned");
}

void SpaceCommands() {
  Expect(Perform("editTheme") && Has("\"theme\":{") && Send(R"({"do":"closeTheme"})"), "Edit Theme…");
  Expect(Perform("renameSpace") && Has("\"dialog\":{") && Send(R"({"do":"dialog","n":0,"title":"Harbour"})") && Has("\"title\":\"Harbour\""), "Rename Space");
  Expect(Send(R"({"do":"createSpace","title":"Short","emoji":"🦀"})") && Has("\"title\":\"Short\"") && Perform("deleteSpace"), "Delete Space");
  if (Has("\"dialog\":{")) Expect(Send(R"({"do":"dialog","n":0})"), "asks first");
  Expect(!Has("\"title\":\"Short\""), "it is gone");
  for (int i = 0; i < 20 && Perform("deleteSpace") && !Has("You need at least one space."); ++i) {
    if (Has("\"dialog\":{")) Expect(Send(R"({"do":"dialog","n":0})"), "and the others");
  }
  Expect(Has("You need at least one space.") && Send(R"({"do":"dialog","n":0})"), "but not the last one");
}

void SomeWindows() {
  Expect(Perform("essentialShortcuts") && Has("\"essentials\":[") && Has("Switch to a Recent Tab") && Has(R"("keys":["Ctrl","T"])"), "Essential Keyboard Shortcuts, with this keyboard's keys");
  Expect(Send(R"({"do":"essentials","title":"all"})") && !Has("\"essentials\":[") && Has("\"shortcuts\":["), "View All opens Settings");
  Expect(Send(R"({"do":"closeSettings"})") && Perform("newChatGPTMessage") && Has("\"bar\":{") && !Has("Send a Message…"), "New ChatGPT Message opens the bar");
  Expect(Send(R"({"do":"barClose"})"), "closed");
  orders.clear();
  Expect(Perform("setDefaultBrowser") && orders.find("\"do\":\"defaultBrowser\"") != std::string::npos, "Set as Default Browser");
}

void BarsRow() {
  Tab("Crow"); Tab("Deer");
  Expect(Send(R"({"do":"openBar"})") && Send(R"({"do":"barQuery","title":"https://typed.test/x","on":true})"), "types an address in the bar");
  orders.clear();
  Expect(Perform("copyURL") && Copied("https://typed.test/x") && !Has("\"bar\":{"), "Copy URL has the row's page, and closes the bar");
}

void AppMenu() {
  Expect(Has(R"("title":"File","under":[[)") && Has(R"("title":"Troubleshooting","under":[[)") && Has(R"("action":"copyURLQuote")"), "the Mac's menus are in the ⋯ menu");
  Expect(Has(R"("title":"Websites will use:")") && Has(R"("action":"appearanceAutomatic","on":true)"), "with what is in force ticked");
  Expect(Has(R"("action":"readerMode")") && Has(R"("action":"newEasel")"), "Reader and easels among them");
  Expect(Has(R"("action":"connectAgent")") && !Has(R"("action":"rebuildArcProfiles")"), "Connect an Agent\u2026 too, but nothing Cra doesn't have here");
}

void Routes() {
  const auto route = [&] { const size_t at = state.find("\"routes\":[{\"id\":\""); return state.substr(at + 17, 36); };
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Has("1 route set.") && Send(R"({"do":"setSetting","title":"routes","url":""})") && Has("meet.google.com"), "Air Traffic Control has Arc's first route");
  const std::string first = route(), space = Space();
  Expect(Do("routes", first, Quoted("title", "remove")) && !Has("meet.google.com") && Send(R"({"do":"routes","title":"add"})"), "a new one in its place");
  std::string id = route();
  Expect(Do("routes", id, Quoted("title", "text") + Quoted("url", "side.test/routed")) && Do("routes", id, Quoted("title", "opens") + Quoted("url", space)) && Has("\"opens\":\"" + space + "\""), "sends a site to a space");
  Expect(!Do("routes", id, Quoted("title", "opens") + Quoted("url", first)) && !Do("routes", first, Quoted("title", "remove")) && !Do("routes", id, Quoted("title", "match") + Quoted("url", "near")), "not to one there isn't");
  Expect(Do("routes", id, Quoted("title", "match") + Quoted("url", "equals")) && Has("\"match\":\"equals\""), "Is equal to");
  Expect(Do("routes", id, Quoted("title", "match") + Quoted("url", "host")) && Has("\"match\":\"host\""), "Host equals");
  // Several addresses, any of which will do; − on the last one takes the route out.
  const auto address = [&](const std::string& what, const std::string& n, const std::string& text = "") { return Do("routes", id, Quoted("title", what) + ",\"n\":" + n + (text.empty() ? "" : Quoted("url", text))); };
  Expect(Do("routes", id, Quoted("title", "addAddress")) && Has("\"more\":[\"\"]") && address("text", "1", "side.test/second") && Has("\"more\":[\"side.test/second\"]") && Has("\"text\":\"side.test/routed\""), "a second address");
  Expect(!address("text", "2", "side.test/none") && !address("removeAddress", "2") && !Do("routes", id, Quoted("title", "removeAddress")), "no other");
  Expect(address("removeAddress", "0") && Has("\"text\":\"side.test/second\"") && !Has("\"more\":["), "the first gone, the next is the first");
  Expect(address("removeAddress", "0") && !Has("side.test/second") && Has("\"routes\":[]"), "the last one takes the route with it");
  Expect(Send(R"({"do":"routes","title":"add"})"), "a new one");
  id = route();
  Expect(Do("routes", id, Quoted("title", "text") + Quoted("url", "side.test/elsewhere")) && Do("routes", id, Quoted("title", "addAddress")) && address("text", "1", "side.test/routed") && Do("routes", id, Quoted("title", "opens") + Quoted("url", space)) && Do("routes", id, Quoted("title", "match") + Quoted("url", "host")), "whose second address is the site's");
  // Dragged by its handle: the first that matches wins (#2529).
  Expect(Send(R"({"do":"routes","title":"add"})") && route() == id && Do("routes", id, R"(,"title":"move","n":1)") && route() != id, "a route moves under the next");
  const std::string other = route();
  Expect(Do("routes", id, R"(,"title":"move","n":0)") && route() == id && !Do("routes", id, Quoted("title", "move")) && !Do("routes", first, R"(,"title":"move","n":0)"), "and back over it");
  Expect(Do("routes", other, Quoted("title", "remove")) && route() == id, "which goes");
  Expect(Send(R"({"do":"routes","title":"opens","url":"little"})") && Has(R"("usual":{"little":"recent","opens":"little"})"), "the rest to a Little Window");
  Expect(Send("{\"do\":\"routes\",\"title\":\"little\",\"url\":\"" + space + "\"}") && Has("\"usual\":{\"little\":\"" + space + "\""), "in that space");
  Expect(Send(R"({"do":"routes","title":"opens","url":"recent"})") && Send(R"({"do":"routes","title":"close"})") && !Has("\"routes\":{"), "closed");
  Expect(Send(R"({"do":"closeSettings"})") && Send(R"({"do":"createSpace","title":"Other","emoji":"🐚"})") && Space() != space, "from another space");
  Expect(Send(R"({"do":"outsideLink","url":"https://www.side.test/routed/"})") && Space() == space && Has("https://www.side.test/routed/"), "a link of another program goes to its own");
  // The tab switcher over to a tab of another space, with a ring when asked for.
  const auto over = [&] { return Send("{\"do\":\"focusSpace\",\"id\":\"" + IdOf("Other") + "\"}") && Space() != space && Perform("recentTab") && Space() == space; };
  Expect(over() && !Has("\"switcherRing\":"), "Ctrl+Tab goes over to another space's tab");
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"tabSwitcherRingsAcrossSpaces","url":"on"})") && Send(R"({"do":"closeSettings"})"), "Settings has the ring");
  Expect(over() && Has("\"switcherRing\":\"" + Selected() + "\""), "which is on the tab it brought");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + Selected() + "\"}") && !Has("\"switcherRing\":"), "until it is clicked");
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"tabSwitcherRingsAcrossSpaces","url":"off"})") && Send(R"({"do":"closeSettings"})"), "as before");
}

void AliasList() {
  Expect(Perform("quickActions") && Has("\"quickActions\":{") && Has("\"alias\":\"hop\""), "Quick Actions… opens their list");
  Expect(Send(R"({"do":"quickActions","title":"save","name":"Reef","url":"nowhere"})") && Has("Enter an HTTP or HTTPS URL"), "an address has to be one");
  Expect(Send(R"({"do":"quickActions","title":"save","name":"Reef","url":"https://reef.test/"})") && Has("\"alias\":\"reef\"") && !Has("\"problem\":"), "adds one");
  Expect(Send(R"({"do":"quickActions","title":"save","name":"atoll","path":"reef","text":"return null"})") && Has("\"alias\":\"atoll\"") && !Has("\"alias\":\"reef\""), "changes it, for a script");
  Expect(Send(R"({"do":"quickActions","title":"remove","name":"atoll"})") && !Has("\"alias\":\"atoll\"") && !Send(R"({"do":"quickActions","title":"remove","name":"atoll"})"), "takes it out");
  Expect(Send(R"({"do":"quickActions","title":"save","name":"reef","url":"https://reef.test/"})") && Send(R"({"do":"closeSettings"})"), "added again");
  Expect(Send(R"({"do":"openBar"})") && Send(R"({"do":"barQuery","title":"reef","on":true})") && Send(R"({"do":"barReturn"})") && Has("https://reef.test/"), "typed in the bar it opens its page");
}

void Commands() {
  PageCommands();
  Captures();
  Troubleshooting();
  AppIcons();
  MemberCard();
  PinnedAway();
  SomeWindows();
  BarsRow();
  AppMenu();
  Routes();
  AliasList();
  SpaceCommands();

  // The loading bar: when the open tab's load began, kept through its news, and gone with it.
  Expect(Send(R"({"do":"openTab","url":"https://slow.test/"})"), "a page");
  const std::string slow = Selected();
  const auto nav = [&](const char* on) { return Send(R"({"do":"pageNav","id":")" + slow + R"(","back":false,"forward":false,"on":)" + on + "}"); };
  Expect(nav("true") && Has("\"loadingSince\":"), "it loads");
  const std::string since = state.substr(state.find("\"loadingSince\":"), 28);
  Expect(nav("true") && Has(since), "since the same moment");
  // Loaded, and still white: the bar stays until the page says it drew.
  orders.clear();
  Expect(nav("false") && Has(since) && !Has("\"loading\":true"), "loaded, with nothing drawn yet");
  const auto drew = [&](const char* said) {
    Until([] { return orders.find("first-contentful-paint") != std::string::npos; }, "the page is asked whether it drew");
    const size_t at = orders.find("\"title\":\"", orders.rfind("return String(document.contentType"));
    const std::string n = orders.substr(at + 9, orders.find('"', at + 9) - at - 9);
    orders.clear();
    return Send("{\"do\":\"evaluated\",\"id\":\"" + slow + "\",\"title\":\"" + n + "\",\"text\":\"" + said + "\"}");
  };
  Expect(drew("false") && Has(since), "not yet");
  Expect(drew("true"), "it drew");
  Until([] { return !Has("\"loadingSince\":"); }, "and the bar goes");
  Expect(Send(R"({"do":"closeTab","id":")" + slow + "\"}"), "closed");

  // The address edited in place, and the bar hanging from it.
  Expect(Send(R"({"do":"openTab","url":"https://typed.test/a"})"), "a page");
  const std::string typed = Selected();
  Expect(!Has("\"editAddress\":") && Send(R"({"do":"address"})") && Has("\"over\":\"sidebar\"") && Has("https://typed.test/a") && Send(R"({"do":"barClose"})"), "Arc's panel over the sidebar");
  const auto set = [](const std::string& id, const char* to) { return Send(R"({"do":"openSettings","title":"addressBar"})") && Send(R"({"do":"setSetting","title":")" + id + R"(","url":")" + to + "\"}") && Send(R"({"do":"closeSettings"})"); };
  Expect(set("editAddressInPlace", "on") && Has("\"editAddress\":\"https://typed.test/a\""), "in place");
  orders.clear();
  Expect(Send(R"({"do":"address","id":")" + typed + R"(","title":"typed.test/b"})") && orders.find("https://typed.test/b") != std::string::npos && orders.find("focusPage") != std::string::npos && Selected() == typed, "Return goes there");
  orders.clear();
  Expect(Send(R"({"do":"address","id":")" + typed + R"(","title":""})") && orders.find("navigate") == std::string::npos && orders.find("focusPage") != std::string::npos, "Escape only gives the keys back");
  Expect(Perform("editURL") && !Has("\"over\":") && Send(R"({"do":"barClose"})"), "Ctrl+L's is still in the middle");
  Expect(set("editAddressInPlace", "off") && Has("\"reloadMenu\":[[{\"action\":\"reload\"") && Has("Clear Cookies and Refresh"), "Refresh's menu");
  Expect(Send(R"({"do":"closeTab","id":")" + typed + "\"}"), "closed");
}

// Settings ▸ Profiles: the private session link beside Kagi.
void KagiLink() {
  const auto kagi = [&](const std::string& pasted, int n) { return Send(R"({"do":"setSetting","title":"kagiLink","url":""})") && Has("\"secret\":true") && Send(R"({"do":"dialog","n":)" + std::to_string(n) + R"(,"title":")" + pasted + "\"}"); };
  Expect(Send(R"({"do":"openSettings","title":"profiles"})"), "Settings");
  Expect(!Has("\"kagiLink\"") && !Send(R"({"do":"setSetting","title":"kagiLink","url":""})"), "only Kagi has a session link");
  Expect(Send(R"({"do":"searchEngines","on":false,"back":true,"title":"kagi.com","engines":[{"id":1,"name":"Kagi","keyword":"kagi.com","url":"https://kagi.com/search?q={searchTerms}","suggest":"","icon":"","prepopulated":0,"replaceable":true,"active":1,"starter":0,"guid":"k"}]})") && Has(R"("key":{"on":false,"title":"Add a Kagi private session link…","value":"kagiLink"})"), "a key beside it");
  Expect(kagi("https://example.org/?token=abcdefgh1234", 0) && Has("That isn't a Kagi session link") && Send(R"({"do":"dialog","n":0})"), "another address isn't one");
  Expect(kagi("https://kagi.com/search?token=abcdefgh1234", 0) && Has("••••1234") && !Has("abcdefgh1234"), "the link is kept, and shows its end alone");
  Expect(Send(R"({"do":"clipboard","text":"crab cakes","on":false})") && Has("token=abcdefgh1234&q=crab") && Send(R"({"do":"perform","title":"closeTab"})"), "searches carry it");
  Expect(kagi("", 2) && !Has("••••1234") && Has("Add a Kagi private session link"), "and it is taken off");
  Expect(Send(R"({"do":"closeSettings"})"), "and closes");
}

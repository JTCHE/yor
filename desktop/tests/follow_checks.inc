// What the Mac's app gained and Windows and Linux with it (shell_test reading): the question before another profile, the page's
// colour while the next one loads, a key two commands share, Reader's look at pages out of sight. A part of shell_test.cc.

bool Setting(const std::string& page, const std::string& row, const std::string& to) {
  return Send("{\"do\":\"openSettings\",\"title\":\"" + page + "\"}") && Send("{\"do\":\"setSetting\"" + Quoted("title", row) + Quoted("url", to) + "}") && Send(R"({"do":"closeSettings"})");
}

void OtherProfile() {
  const std::string here = Space();
  Expect(Send(R"({"do":"createSpace","title":"Harbour","emoji":""})") && Space() != here, "a second space");
  const std::string there = Space(), to = Quoted("url", there);
  Expect(Do("focusSpace", here), "back in the first");
  const std::string roam = Tab("Roam"), stay = Tab("Stay");
  Expect(Act(roam, "moveToSpace", to) && !Has("\"dialog\":{"), "on the same profile it moves at once");
  Expect(Do("dropOnSpace", roam, Quoted("url", here)) && Do("focusSpace", here) && !Has("\"dialog\":{"), "and back");
  Expect(Send("{\"do\":\"newProfile\",\"title\":\"Tide\",\"ids\":[\"" + there + "\"]}"), "the second takes another profile");

  const auto space = [](const std::string& tab) {
    // The space whose row lists the tab.
    const size_t at = state.find("\"id\":\"" + tab + "\"", state.find("\"spaces\":["));
    const size_t list = state.rfind("\"todayList\":\"", at), next = state.find("\"todayList\":\"", at);
    return at == std::string::npos ? std::string() : list == std::string::npos ? "first" : next == std::string::npos ? "last" : "between";
  };
  const std::string before = space(roam);
  Expect(Act(roam, "moveToSpace", to) && Has("\"title\":\"Move tab to Harbour?\"") && Has("\"strong\":\"Harbour\"") && Has("This can\u2019t be undone!") && space(roam) == before, "Move to asks first");
  Expect(Send(R"({"do":"dialog","n":1,"on":true})") && !Has("\"dialog\":{") && space(roam) == before, "Cancel leaves it there");
  Expect(Do("dropOnSpace", roam, to) && Has("Move tab to Harbour?") && Send(R"({"do":"dialog","n":1})") && space(roam) == before, "so does a drop, whatever was ticked then");
  Expect(Do("selectTab", stay) && Perform("moveTabToSpace2") && Has("Move tab to Harbour?") && Send(R"({"do":"dialog","n":1})") && Space() == here, "and the shortcut");
  Expect(Pick("Roam") && Picks("moveTo", "Roam", to) && Has("\"title\":\"Move tabs to Harbour?\"") && Has("\"title\":\"Move them\"") && Picked() == 2, "two are asked about together");
  Expect(Send(R"({"do":"dialog","n":0,"on":true})") && Picked() == 0 && Space() == there && In("today", "Roam") && In("today", "Stay"), "and go once agreed to");
  Expect(Do("moveItem", roam, Quoted("url", ListOf("today")) + ",\"n\":0") && !Has("\"dialog\":{"), "within a space nothing is asked");
  Expect(Act(roam, "moveToSpace", Quoted("url", here)) && !Has("\"dialog\":{") && space(roam) == before, "nor any more, once told not to");
  Expect(Do("focusSpace", here) && Act(roam, "archive") && Act(stay, "archive"), "put away");
}

void PageColour() {
  Expect(Setting("sidebar", "sidebarFollowsPage", "on"), "Sidebar follows the page");
  const std::string dark = Tab("Dark");
  Expect(Do("pageNav", dark, ",\"on\":false,\"colour\":\"#101010\"") && Has("rgb(16 16 16)"), "the sidebar has the page's colour");
  const std::string next = Tab("Next");
  Expect(Selected() == next && Do("pageNav", next, ",\"on\":true") && Has("rgb(16 16 16)"), "kept while the next page loads");
  Expect(Do("pageNav", next, ",\"on\":false,\"colour\":\"#fafafa\"") && !Has("rgb(16 16 16)") && Has("rgb(250 250 250)"), "until it has its own");
  Expect(Setting("sidebar", "sidebarFollowsPage", "off") && !Has("rgb(250 250 250)") && Do("selectTab", dark) && !Has("rgb(16 16 16)"), "off, the space's");
  Expect(Act(dark, "archive") && Act(next, "archive"), "put away");
}

void SharedKey() {
  Expect(Setting("sidebar", "folderCards", "on") && Send(R"({"do":"openSettings","title":"shortcuts"})") && Send(R"({"do":"setShortcut","title":"newGroupWithTab","n":71,"x":1})") && Send(R"({"do":"closeSettings"})"), "New Group with Tab on Find Next's Ctrl+G");
  const std::string lamb = Tab("Lamb"), moth = Tab("Moth");
  const auto press = [] { return Key('G', kCtrl, kBefore) == 1 || Key('G', kCtrl, kAfter) == 1; };
  press();
  Expect(!Has("\"Group 1\""), "with nothing picked the key finds");
  Expect(Pick("Lamb") && Picked() == 2 && press() && Has("\"title\":\"Group 1\"") && Has("\"renaming\":\"" + IdOf("Group 1")) && Picked() == 0, "with rows picked it groups them");
  Expect(Do("renameItem", IdOf("Group 1"), Quoted("title", "Flock")) && In("today", "Flock"), "named");
  const std::string newt = Tab("Newt"), owl = Tab("Owl");
  Expect(Send(R"({"do":"resetShortcuts"})") || (Send(R"({"do":"openSettings","title":"shortcuts"})") && Send(R"({"do":"resetShortcuts"})") && Send(R"({"do":"closeSettings"})")), "its own keys again");
  Expect(Pick("Newt") && Picked() == 2 && Perform("newGroupWithTab") && Has("\"title\":\"Group 1\"") && Picked() == 0, "the command takes the picks too");
  Expect(Setting("sidebar", "folderCards", "off"), "flat again");
  for (const std::string& id : {lamb, moth, newt, owl}) Act(id, "archive");
}

void ReaderWaits() {
  const std::string front = Loaded("Front", "https://read.test/front");
  char id[37] = "";
  Expect(Open("https://read.test/behind", front.c_str(), 0, id) == 1, "a tab opens behind");
  orders.clear();
  Expect(Says("pageCommitted", id, Quoted("url", "https://read.test/behind")) && Says("pageNav", id, ",\"on\":true") && Says("pageNav", id, ",\"on\":false") && !Ordered("bestScore"), "and loads there, not looked at");
  Expect(Says("pageNav", id, ",\"on\":true") && Do("selectTab", id) && Ordered("bestScore") && AnswerTo("evaluate", id, "900"), "until it shows, a frame loading again or not");
  orders.clear();
  Expect(Do("selectTab", front) && Do("selectTab", id) && !Ordered("bestScore"), "once");
  Expect(Act(id, "archive") && Act(front, "archive"), "put away");
}

void Follow() {
  OtherProfile();
  PageColour();
  SharedKey();
  ReaderWaits();
}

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
  Expect(Has("\"text\":\"Space deleted! Use\"") && Has("\"key\":\"Ctrl+Z\"") && Has("\"after\":\"to undo.\""), "a notice says how to have it back");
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

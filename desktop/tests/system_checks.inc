// The computer around Yor (shell_test system): the shortcut everywhere, power, the icon's menu and its count, a finger at the
// window's edge, the performance recording. What the engine does with the orders is desktop/tests/system_test.mjs. A part of shell_test.cc.

bool Tells(const std::string& what, const std::string& more = "") { return Send("{\"do\":\"system\",\"title\":\"" + what + "\"" + more + "}"); }
bool Set(const std::string& setting, const std::string& to) { return Send("{\"do\":\"setSetting\"" + Quoted("title", setting) + Quoted("url", to) + "}"); }
bool Settings(const std::string& page) { return Send("{\"do\":\"openSettings\"" + Quoted("title", page) + "}"); }

void System() {
  // At the start, before anyone does anything.
  Until([] { return Ordered("\"do\":\"globalKey\",\"n\":846"); }, "Ctrl+Alt+N is asked of the system");
  Expect(Ordered("\"do\":\"powerSaving\"") && Ordered("\"do\":\"linksInFront\",\"n\":0") && Ordered("\"do\":\"perf\",\"n\":1"), "with what else the engine does by the settings");

  Expect(Settings("views") && Tells("globalKey", Quoted("text", "taken")) && Has("Another app already has Ctrl+Alt+N") && Has("\"failed\":true"), "taken: the settings say it");
  Expect(Tells("globalKey", Quoted("text", "on")) && !Has("Another app already has") && Has("opens a Little Window from anywhere"), "given");
  Expect(!Tells("globalKey", Quoted("text", "maybe")), "no other answer");
  orders.clear();
  Expect(Set("littleWindowShortcutEverywhere", "off"), "switched off");
  Until([] { return Ordered("\"do\":\"globalKey\",\"n\":0"); }, "it is given back");

  orders.clear();
  Expect(Settings("newTabs") && Has("Switch to links opened in new tabs") && Set("openLinksInForeground", "on"), "links in front");
  Until([] { return Ordered("\"do\":\"linksInFront\",\"n\":1"); }, "the pages' menu is told");

  Expect(Settings("environment") && Has("Power saving mode") && Set("powerSavingMode", "always"), "power saved always");
  Until([] { return Ordered("\"do\":\"powerSaving\",\"n\":3"); }, "Chromium's saver is told");
  Expect(Send("{\"do\":\"closeSettings\"}") && Tells("power", ",\"on\":true") && !Has("\"loadingStill\":true"), "in front, the loading bar still moves");
  Expect(Send("{\"do\":\"deactivateWindow\"}"), "another application comes in front");
  Until([] { return Has("\"loadingStill\":true"); }, "behind it, the bar rests");
  Expect(Send("{\"do\":\"activateWindow\"}") && !Has("\"loadingStill\":true") && Tells("power", ",\"on\":false"), "and moves again in front");

  // The icon.
  orders.clear();
  const auto download = [](const char* state, int received) {
    return Send(std::string("{\"do\":\"download\",\"n\":7,\"title\":\"a.zip\",\"path\":\"/nowhere/a.zip\",\"y\":200,\"x\":") + std::to_string(received) + ",\"state\":\"" + state + "\"}");
  };
  Expect(download("running", 50), "a download");
  Until([] { return Ordered("\"do\":\"downloads\",\"n\":1,\"text\":\"0.25\",\"title\":\"1 file is downloading\""); }, "is counted on the icon");
  Expect(download("cancelled", 50), "stopped");
  Until([] { return Ordered("\"do\":\"downloads\",\"n\":0"); }, "it goes");

  // Its menu: a space, then a Little Window.
  const std::string first = Space();
  Expect(Send("{\"do\":\"createSpace\",\"title\":\"Icon\",\"emoji\":\"\"}") && Space() != first, "a second space");
#ifdef _WIN32
  Until([] { return Ordered("new-little-window") && Ordered("Icon"); }, "which the jump list has, with New Little Window");
#endif
  orders.clear();
  Expect(Send("{\"do\":\"launcher\",\"title\":\"space\",\"text\":\"" + first + "\"}") && Space() == first && Ordered("activateWindow"), "one is asked for by the icon's menu");
  Expect(Send("{\"do\":\"launcher\",\"title\":\"space\",\"text\":\"00000000-0000-0000-0000-000000000000\"}") && Space() == first, "a deleted one only brings Yor in front");
  orders.clear();
  Expect(Send("{\"do\":\"launcher\",\"title\":\"little\"}") && Ordered("\"do\":\"newWindow\""), "and a Little Window");
  Expect(!Send("{\"do\":\"launcher\",\"title\":\"other\"}"), "nothing else");
  if (const char* entry = getenv("CRA_TEST_ENTRY")) {
    const auto read = [entry] { std::ifstream file(entry); return std::string(std::istreambuf_iterator<char>(file), {}); };
    Until([&] { return read().find("Name=Icon\nExec=/opt/yor/yor-browser --space=") != std::string::npos; }, "the desktop's entry has the spaces");
  }

  // A finger from the edge.
  const auto finger = [](int x, int n) { return Send("{\"do\":\"pointer\",\"x\":" + std::to_string(x) + ",\"y\":300,\"width\":1200,\"height\":800,\"n\":" + std::to_string(n) + "}"); };
  Expect(Tab("Under a finger") != "" && Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sidebar\":false") && !Has("\"floating\":{"), "the sidebar hidden");
  const auto floats = [] { return Has("\"floating\":{"); };
  Expect(finger(3, 31), "a finger in from the edge");
  Until(floats, "brings it out");
  Expect(finger(900, 6) && finger(900, 6), "wherever the mouse rests");
  Settle();
  Expect(floats(), "it stays");
  Expect(finger(900, 15), "one on the page");
  Until([&] { return !floats(); }, "sends it back");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}"), "shown again");

  // Performance.
  const std::string sample = R"({\"passes\":{\"buckets\":[9],\"count\":9,\"totalMs\":4,\"maxMs\":0.9},\"processes\":[{\"pid\":1,\"kind\":\"browser\",\"cpu\":10,\"memory\":209715200},{\"pid\":2,\"kind\":\"renderer\",\"cpu\":1,\"memory\":104857600}]})";
  Expect(Tells("stall", ",\"n\":1200") && Tells("perf", Quoted("text", sample)), "the engine's numbers");
  Expect(Settings("reports") && Has("200 MB") && Has("Yor froze once for a second or more") && Has("Freeze 1.2 s"), "are Settings' Performance");
  orders.clear();
  Expect(Set("perfCopy", "") && Ordered("\"do\":\"copy\"") && Ordered("Main thread: 1 freezes"), "Copy Summary");
  Expect(Set("perfClear", "") && Has("Clear the performance recording?"), "Clear asks");
  Answer(0);
  Expect(!Has("200 MB"), "and clears");
  Expect(Set("perfRecording", "off"), "off");
  Until([] { return Ordered("\"do\":\"perf\",\"n\":0"); }, "nothing is measured");
  Expect(Has("Recording is off") && Tells("perf", Quoted("text", sample)) && !Has("200 MB") && Send("{\"do\":\"closeSettings\"}"), "nor kept");
}

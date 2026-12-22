// Easels (Shell+Easels.swift): files of the Mac's form, open once for every window, and Library ▸ Easels.

std::string ReadAll(const std::filesystem::path& path) {
  std::ifstream file(path, std::ios::binary);
  return {std::istreambuf_iterator<char>(file), {}};
}

void Easels() {
  const std::filesystem::path folder = std::filesystem::path(getenv("CRA_DATA_DIR")) / "Easels";
  const std::string kPixel = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==";
  const auto told = [](const std::string& text) { return orders.find(text) != std::string::npos; };
  // `more`: the event's other fields.
  std::string page;
  const auto act = [&](const std::string& what, const std::string& more = "") {
    return Send("{\"do\":\"easel\",\"id\":\"" + page + "\",\"easel\":{\"act\":\"" + what + "\"" + (more.empty() ? "" : "," + more) + "}}");
  };
  const auto files = [&](const std::string& ending) {
    std::vector<std::filesystem::path> found;
    if (std::filesystem::exists(folder)) for (const auto& each : std::filesystem::directory_iterator(folder)) if (each.path().extension() == ending) found.push_back(each.path());
    return found;
  };

  Expect(Send(R"({"do":"openTab","url":"https://example.com/under","title":"Under"})"), "a page");
  orders.clear();
  Expect(Send(R"({"do":"perform","title":"newEasel"})") && In("today", "Untitled Easel") && Has("\"easels\":[{\"board\":{"), "New Easel opens one in a tab");
  Expect(Has("\"easel\":true") && !Has("easel://"), "with no address, which the engine would open");
  Expect(told("focusInterface") && told("mediaFolders") && told("/Easels/") && files(".json").size() == 1, "written before its tab is there, its pictures' folder one the interface may show");
  const std::filesystem::path file = files(".json")[0];
  const std::string easel = file.stem().string(), empty = ReadAll(file);
  page = IdOf("Untitled Easel");
  const std::string made = page;

  Expect(act("view", "\"view\":{\"x\":0,\"y\":0,\"width\":800,\"height\":600},\"width\":800") && act("tool", "\"text\":\"rectangle\"") && act("press", "\"x\":100,\"y\":200") &&
             act("drag", "\"x\":180,\"y\":260") && Has("\"preview\":{"), "a rectangle on its way");
  Expect(act("release", "\"x\":180,\"y\":260") && Has("\"kind\":\"rectangle\"") && Has("\"tool\":\"pointer\"") && !Has("\"preview\":{"), "and drawn");
  Expect(!act("nonsense") && !act("stroke", "\"points\":[1,2]") && !Send("{\"do\":\"easel\",\"id\":\"" + Space() + "\",\"easel\":{\"act\":\"undo\"}}"), "nothing it can't");
  Until([&] { return ReadAll(file) != empty; }, "the file follows");
  Expect(ReadAll(file).find("\"rectangle\"") != std::string::npos, "in the Mac's form");
  Expect(act("title", "\"text\":\"Trip\"") && In("today", "Trip"), "the tab has its title");

  // Ctrl+Z is the easel's, not a closed tab's.
  Expect(Key('Z', 1, 2) == 1 && In("today", "Untitled Easel") && Key('Z', 1, 2) == 1 && !Has("\"kind\":\"rectangle\""), "Ctrl+Z undoes on it");
  Expect(act("redo") && act("redo") && In("today", "Trip") && Has("\"kind\":\"rectangle\""), "and back");
  Expect(Send(R"({"do":"perform","title":"zoomIn"})") && Has("\"zoom\":{\"n\":1,\"to\":\"zoomIn\"}"), "it zooms by itself");
  orders.clear();
  Expect(Send(R"({"do":"perform","title":"reload"})") && !told("reload"), "it has no page to load again");

  Expect(act("picture", "\"text\":\"" + kPixel + "\",\"x\":300,\"y\":300") && Has("\"kind\":\"image\""), "a picture dropped");
  Expect(!act("picture", "\"text\":\"PHN2Zy8+\""), "nothing that isn't one");
  const auto pictures = [&] { size_t n = 0; for ([[maybe_unused]] const auto& each : std::filesystem::directory_iterator(folder / easel)) ++n; return n; };
  Expect(pictures() == 1 && Has("\"folder\":\"" + (folder / easel).string() + "\""), "in the folder beside the file");
  orders.clear();
  Expect(act("duplicate") && pictures() == 2, "a copy has a file of its own");
  Expect(act("tool", "\"text\":\"image\"") && told("\"do\":\"pickFile\""), "the picture tool asks for a file");
  std::filesystem::path chosen = folder / easel;
  for (const auto& each : std::filesystem::directory_iterator(folder / easel)) chosen = each.path();
  Expect(Send("{\"do\":\"filePicked\",\"path\":\"" + chosen.string() + "\"}") && pictures() == 3 && !Has("file://"), "which goes on it, not in the tab");

  // Copied to another easel, by the token on the clipboard.
  Expect(act("all") && act("copy", "\"text\":\"token\"") && Send(R"({"do":"perform","title":"newEasel"})"), "copied, and another easel");
  page = IdOf("Untitled Easel");
  Expect(!act("paste", "\"text\":\"other\"") && act("paste", "\"text\":\"token\"") && files(".json").size() == 2, "pasted, by its own token alone");
  Until([&] { size_t n = 0; for (const auto& each : files("")) n += std::distance(std::filesystem::directory_iterator(each), {}); return n == 6; }, "with its pictures");
  Expect(act("menu", "\"x\":2000,\"y\":2000,\"at\":[10,20]") && Has("\"title\":\"Use Alignment Guides\"") && act("choose", "\"text\":\"guides\"") && act("menu", "\"x\":2000,\"y\":2000,\"at\":[10,20]") &&
             Has("\"action\":\"guides\",\"on\":false"), "the canvas's menu");
  orders.clear();
  Expect(act("choose", "\"text\":\"paste\"") && told("\"do\":\"paste\",\"n\":1"), "Paste of the menu is the engine's, into the interface");
  Expect(act("title", "\"text\":\"Second\""), "named");

  // The Library.
  const auto library = [](const std::string& what, const std::string& more = "") { return Send("{\"do\":\"library\",\"title\":\"" + what + "\"" + more + "}"); };
  Expect(Send(R"({"do":"perform","title":"viewEasels"})") && Has("\"page\":\"easels\"") && Has("\"tiles\":[{"), "Library ▸ Easels");
  const size_t tiles = state.find("\"tiles\":[");
  Expect(state.find("\"title\":\"Second\"", tiles) < state.find("\"title\":\"Trip\"", tiles), "the latest edited first");
  Expect(library("search", ",\"url\":\"tri\"") && state.find("\"title\":\"Second\"", state.find("\"tiles\":[")) > state.find("\"page\":\"easels\""), "searched by title");
  Expect(library("search", ",\"url\":\"nowhere\"") && Has("\"No matches\"") && library("search", ",\"url\":\"\""), "or none");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + IdOf("Under") + "\"}") && !Has("\"easels\":[{\"board\""), "over a page");
  Expect(!library("easelOpen", ",\"id\":\"" + Space() + "\"") && library("easelOpen", ",\"id\":\"" + easel + "\"") && Has("\"phase\":\"opening\"") && Has("\"page\":\"easels\""), "one opens in a Peek, the Library staying");
  const size_t peeked = state.find("\"peeks\":[{");
  Expect(state.substr(peeked, 90).find("\"url\":\"\"") != std::string::npos, "which has no page for the engine");
  page = state.substr(state.find("\"id\":\"", peeked) + 6, 36);
  Expect(act("tool", "\"text\":\"ellipse\"") && act("press", "\"x\":500,\"y\":900") && act("release", "\"x\":500,\"y\":900") && Has("\"kind\":\"ellipse\""), "and is drawn on there");
  orders.clear();
  Expect(Send("{\"do\":\"peek\",\"id\":\"" + page + "\",\"title\":\"landed\"}") && Send("{\"do\":\"peek\",\"id\":\"" + page + "\",\"title\":\"close\"}") && Has("\"phase\":\"leaving\"") && !told("peekLeave"), "and closes by itself");
  Expect(Send("{\"do\":\"peek\",\"id\":\"" + page + "\",\"title\":\"gone\"}") && !Has("\"peek\":{"), "gone");

  // A capture shown live: a page of the engine's while it is on screen.
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + made + "\"}"), "back on the first");
  page = made;

  // Shared: the interface draws the pictures smaller, then the link is made.
  Expect(library("easelShare", ",\"id\":\"" + easel + "\"") && Has("Send this Easel to anyone"), "Share Easel… asks first");
  Answer(0);
  Expect(Has("\"easelShrink\":{"), "the interface has the pictures to draw");
  orders.clear();
  for (int left = 40; Has("\"easelShrink\":{") && left; --left) {
    const size_t at = state.find("\"easelShrink\":{"), n = state.find("\"n\":", at), name = state.find("\"file\":\"", at) + 8, side = state.find("\"side\":", at) + 7;
    const std::string named = state.substr(name, state.find('"', name) - name), wide = std::to_string(std::atoi(state.c_str() + side)), turn = std::to_string(std::atoi(state.c_str() + n + 4));
    Expect(Send("{\"do\":\"easel\",\"easel\":{\"act\":\"shrunk\",\"n\":" + turn + ",\"at\":[" + wide + "],\"text\":\"" + named + "|" + kPixel + "\"}}"), "one drawn");
  }
  Until([&] { return told("crabrowser.app/easel#"); }, "the link is copied");
  Expect(Has("Copied Easel URL"), "and said");
  const size_t from = orders.find("easel#") + 6;
  const std::string link = "cra-easel:" + orders.substr(from, orders.find('"', from) - from);
  Expect(Send("{\"do\":\"outsideLink\",\"url\":\"" + link + "\"}") && Has("Add the “Trip” Easel?"), "a shared one is asked about");
  Answer(0);
  Expect(Has("Easel Added") && files(".json").size() == 3, "and added beside the others");

  // Deleted: asked first, with its pictures and its tab.
  Expect(Send(R"({"do":"perform","title":"viewEasels"})") && library("easelDelete", ",\"id\":\"" + easel + "\"") && Has("Are you sure you want to delete this Easel?"), "Delete asks");
  Answer(0);
  Expect(!std::filesystem::exists(file) && !std::filesystem::exists(folder / easel) && !Has(made + "\",\"kind"), "and it is gone");
  usleep(1200000);
  Settle();
  Expect(!std::filesystem::exists(file), "for good");
}

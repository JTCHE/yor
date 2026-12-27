// Capture…, the whole page, Portrait and Share… (shell_test sidebar). A part of shell_test.cc.

bool Captured(const std::string& n, bool taken = true) {
  return Send("{\"do\":\"captured\",\"n\":" + n + (taken ? ",\"on\":true,\"x\":2000,\"y\":1600}" : ",\"on\":false,\"x\":0,\"y\":0}"));
}
// The number of the picture asked for last.
std::string Asked() {
  const size_t at = orders.rfind("\"do\":\"capturePage\""), n = orders.find("\"n\":", at) + 4;
  Expect(at != std::string::npos, "a picture of the page is asked for");
  return orders.substr(n, orders.find_first_of(",}", n) - n);
}
std::string Mode(const std::string& name) {
  const size_t at = state.find("\"" + name + "\":{"), n = state.find("\"n\":", at) + 4;
  Expect(at != std::string::npos, name.c_str());
  return state.substr(n, state.find_first_of(",}", n) - n);
}
bool Capture(const std::string& title, const std::string& more = "") { return Send("{\"do\":\"capture\",\"title\":\"" + title + "\",\"n\":" + Mode("capture") + more + "}"); }
const std::string kUnder = R"({\"view\":{\"w\":1000,\"h\":800},\"stack\":[{\"tag\":\"IMG\",\"inline\":false,\"shadow\":false,\"w\":200,\"h\":150,\"x\":40,\"y\":60,\"width\":400,\"height\":300}]})";

void Captures() {
  const auto count = [](const std::string& what) { size_t n = 0; for (size_t at = 0; (at = orders.find(what, at)) != std::string::npos; ++at) ++n; return n; };
  const std::string tab = Tab("Captured");
  // The whole page: onto the clipboard, and the toast's Save puts it in a file.
  orders.clear();
  Expect(Perform("captureFullPage") && Has("Capture in Progress") && orders.find("\"title\":\"full\"") != std::string::npos, "the whole page is asked for");
  const std::string whole = Asked();
  Expect(Captured(whole) && orders.find("{\"do\":\"copyCapture\",\"n\":" + whole + "}") != std::string::npos, "and copied");
  Expect(Send("{\"do\":\"captureKept\",\"n\":" + whole + ",\"title\":\"copy\",\"on\":true}") && Has("Screenshot Copied to Clipboard") && Has("\"saves\":" + whole), "the toast offers to save it");
  Expect(Send("{\"do\":\"capture\",\"title\":\"keep\",\"n\":" + whole + "}") && orders.find("\"do\":\"saveCapture\",\"n\":" + whole + ",\"text\":\"Save Capture Image\",\"title\":\"Yor Capture ") != std::string::npos, "under a name with its time");
  Expect(Send("{\"do\":\"captureKept\",\"n\":" + whole + ",\"title\":\"save\",\"on\":false}") && Has("Failed to Save Capture"), "and says when it can't");
  Expect(Perform("captureFullPage") && Captured(Asked(), false) && Has("Capture Failed"), "a page that gives none");

  // A part of it.
  orders.clear();
  Expect(Perform("capturePage") && !Has("\"capture\":{"), "nothing shows before the picture is there");
  const std::string first = Asked();
  Expect(Captured(first) && Has("\"shot\":" + first) && Has("\"size\":[2000,1600]") && orders.find("focusInterface") != std::string::npos, "then the mode does, with the keys");
  Expect(!Has("\"action\":\"message\""), "no Messages here");
  Expect(Capture("point", ",\"x\":100,\"y\":100,\"on\":false") && orders.find("elementsFromPoint") != std::string::npos, "the page is asked what is under the pointer");
  Answered(kUnder);
  Expect(Has("\"element\":[40,60,400,300]"), "which a click takes");
  Expect(Capture("out") && !Has("\"element\":["), "until the pointer leaves");
  Expect(Capture("wheel", ",\"x\":100,\"y\":100,\"width\":0,\"height\":120") && orders.find("\"do\":\"captureWheel\",\"id\":\"" + tab + "\",\"text\":\"100.0 100.0 0.0 120.0\"") != std::string::npos, "the wheel goes to the page");
  Answered("true", "captureWheel");
  const std::string second = Asked();
  Expect(second != first && Captured(second) && Has("\"shot\":" + second) && orders.find("{\"do\":\"dropCapture\",\"n\":" + first + "}") != std::string::npos, "and its picture is taken again");
  const std::string mode = Mode("capture");
  Expect(Send("{\"do\":\"captureDrawn\",\"n\":" + mode + ",\"title\":\"copy\",\"on\":true}") && orders.find("{\"do\":\"copyCapture\",\"n\":" + mode + "}") != std::string::npos, "Copy");
  Expect(Send("{\"do\":\"captureKept\",\"n\":" + mode + ",\"title\":\"copy\",\"on\":true}") && Has("Screenshot Copied to Clipboard") && !Has("\"saves\"") && Has("\"capture\":{"), "leaves the capture up");
  Expect(Send("{\"do\":\"captureDrawn\",\"n\":" + mode + ",\"title\":\"save\",\"on\":true}") && orders.find("\"do\":\"saveCapture\",\"n\":" + mode) != std::string::npos, "and so does Save");
  const size_t before = count("\"do\":\"capturePage\"");
  Expect(Capture("retake") && !Has("\"capture\":{") && count("\"do\":\"capturePage\"") == before + 1 && Captured(Asked()) && Mode("capture") != mode, "Retake starts again");
  Expect(!Send("{\"do\":\"capture\",\"title\":\"close\",\"n\":" + mode + "}") && Has("\"capture\":{"), "a mode that went closes no other");
  Expect(Perform("capturePage") && !Has("\"capture\":{"), "its shortcut closes it");
  Expect(Perform("capturePage") && Captured(Asked()) && Perform("toggleSidebar") && !Has("\"capture\":{") && Perform("toggleSidebar"), "and any other command");
  const std::string late = (Perform("capturePage"), Asked());
  Expect(Perform("capturePage") && Captured(late) && !Has("\"capture\":{"), "a picture that comes too late shows nothing");

  // Edit: an easel's tools over it, kept for the next Edit, and never a file.
  const std::string kPixel = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==";
  const std::filesystem::path easels = std::filesystem::path(getenv("CRA_DATA_DIR")) / "Easels";
  const auto files = [&] { size_t n = 0; if (std::filesystem::exists(easels)) for (const auto& each : std::filesystem::directory_iterator(easels)) n += each.path().extension() == ".json"; return n; };
  orders.clear();
  Expect(Perform("capturePage") && Captured(Asked()), "a capture for the editor");
  const size_t at = state.find("\"shutter\":"), heard = at == std::string::npos ? 0 : std::stoul(state.substr(at + 10));
  Expect(Capture("taken") && Has("\"shutter\":" + std::to_string(heard + 1)), "a capture is heard");
  const auto sounds = [](const char* value) { return Send(std::string(R"({"do":"setSetting","title":"soundEffects","url":")") + value + "\"}"); };
  Expect(sounds("off") && Capture("taken") && Has("\"shutter\":" + std::to_string(heard + 1)) && sounds("on"), "but with the sounds off");
  Expect(!Capture("edited") && Capture("edit") && Has("\"editor\":{\"board\":{\"capture\":true"), "Edit opens over it");
  const size_t inside = state.find("\"editor\":{"), named = state.find("\"page\":\"", inside) + 8;
  const std::string board = state.substr(named, 36);
  const auto act = [&](const std::string& what, const std::string& more = "") { return Send("{\"do\":\"easel\",\"id\":\"" + board + "\",\"easel\":{\"act\":\"" + what + "\"" + (more.empty() ? "" : "," + more) + "}}"); };
  Expect(act("view", "\"view\":{\"x\":0,\"y\":0,\"width\":400,\"height\":300}") && act("tool", "\"text\":\"arrow\"") && act("press", "\"x\":20,\"y\":20") && act("drag", "\"x\":90,\"y\":80") && act("release", "\"x\":90,\"y\":80") && Has("\"kind\":\"arrow\""), "which draws as an easel does");
  Expect(act("picture", "\"text\":\"" + kPixel + "\"") && std::filesystem::exists(easels / board) && orders.find("/Easels/" + board) != std::string::npos, "with pictures of its own");
  Expect(act("undo") && !Has("\"kind\":\"image\"") && act("tool", "\"text\":\"text\"") && act("press", "\"x\":50,\"y\":50,\"longest\":200,\"height\":28") && Has("\"kind\":\"text\""), "and texts");
  Expect(Capture("edited") && !Has("\"editor\":{") && !act("undo") && Capture("edit") && Has("\"kind\":\"arrow\"") && !Has("\"kind\":\"text\"") && Has(board), "Edit again goes on, without the box left empty");
  Expect(files() == 0 && Capture("taken") && !std::filesystem::exists(easels / board) && Capture("edit") && !Has("\"kind\":\"arrow\""), "another capture starts clean");

  // Save to Library: in Media's folder of captures until its row is clicked again, with what is drawn on it since (#2154).
  const std::filesystem::path captures = std::filesystem::path(getenv("CRA_DATA_DIR")) / "Captures";
  const auto kept = [&] { size_t n = 0; if (std::filesystem::exists(captures)) for ([[maybe_unused]] const auto& each : std::filesystem::directory_iterator(captures)) ++n; return n; };
  const auto weight = [&] { return std::filesystem::file_size(std::filesystem::directory_iterator(captures)->path()); };
  Expect(Capture("edited") && Has("\"title\":\"Save to Library\"") && !Capture("library") && Capture("library", ",\"text\":\"" + kPixel + "\""), "Save to Library takes the picture");
  Expect(kept() == 1 && Has("\"kept\":true") && Has("\"title\":\"Saved to Library\"") && Has("\"capture\":{"), "and its row says so, still there");
  // The same picture with two bytes more after its end.
  const auto light = weight();
  Expect(Capture("edit") && Capture("edited", ",\"text\":\"" + kPixel.substr(0, kPixel.size() - 4) + "ggAA\"") && kept() == 1 && weight() == light + 2, "what is drawn on it goes there too");
  Expect(Capture("library") && kept() == 0 && Has("\"title\":\"Save to Library\""), "a second click takes it out");
  Expect(Capture("library", ",\"text\":\"" + kPixel + "\"") && Capture("taken") && kept() == 1 && Has("\"title\":\"Save to Library\""), "another capture is not there yet");

  // Onto an easel: a new one with the part of the page it was, then that one again.
  const std::string where = ",\"text\":\"" + kPixel + "\",\"x\":200,\"y\":100,\"width\":1600,\"height\":400";
  Expect(!Capture("newEasel") && Capture("newEasel", where) && !Has("\"capture\":{") && orders.find("scrollX") != std::string::npos, "New Easel asks the page where it is");
  Answered("[0,250,1000,800]");
  Expect(files() == 1 && Has("\"kind\":\"capture\"") && Has("\"url\":\"https://side.test/Captured\"") && Has("\"frame\":{\"height\":160,\"width\":640,\"x\":120,\"y\":160}"), "and has it, at its size there");
  Expect(Has("\"name\":\"showLive\""), "which can go live");
  const std::string easel = std::filesystem::directory_iterator(easels)->path().stem().string(), board2 = "easel:" + easel;
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + tab + "\"}") && Perform("capturePage") && Captured(Asked()) && Has("\"action\":\"" + board2 + "\"") && Has("\"action\":\"edit\"") && Has("\"action\":\"newEasel\""), "the menu has every easel");
  Expect(!Capture("easel:" + tab, where) && Capture(board2, where), "one takes it as well");
  Until([&] { return Has("\"kind\":\"capture\""); }, "a page that doesn't answer is not waited for");
  Expect(files() == 1 && Has("\"y\":360}"), "below what it has");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + tab + "\"}"), "back to the page");

  // Capture Image…
  orders.clear();
  Expect(Send("{\"do\":\"captureImage\",\"id\":\"" + tab + "\",\"x\":120,\"y\":90}") && orders.find("capturePage") == std::string::npos, "an image is looked for first");
  Answered(R"({\"x\":10,\"y\":20,\"width\":300,\"height\":200})");
  Expect(Captured(Asked()) && Has("\"lift\":[10,20,300,200]") && Capture("close") && !Has("\"capture\":{"), "then taken at once");

  // Portrait.
  Expect(Perform("capturePortrait") && Captured(Asked()) && Has("\"website\":true"), "Portrait opens on the page's colour");
  const auto portrait = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"portrait\",\"title\":\"" + title + "\",\"n\":" + Mode("portrait") + more + "}"); };
  Expect(portrait("color", ",\"x\":0.25") && Has("\"position\":0.25") && Has("\"website\":false") && portrait("watermark") && Has("\"mark\":false"), "takes another, and no mark");
  const std::string framed = Mode("portrait");
  Expect(portrait("close") && !Has("\"portrait\":{") && Perform("capturePortrait") && Captured(Asked()) && Has("\"position\":0.25") && Has("\"mark\":false"), "and keeps them");
  Expect(portrait("watermark") && portrait("website") && portrait("close"), "as they were");
  Expect(Send("{\"do\":\"captureDrawn\",\"n\":" + framed + ",\"title\":\"portrait\",\"on\":true}") && Send("{\"do\":\"captureKept\",\"n\":" + framed + ",\"title\":\"copy\",\"on\":true}") && Has("\"saves\":" + framed), "a framed page can be saved too");

  // Share…
  orders.clear();
  Expect(Perform("share"), "Share…");
#ifdef _WIN32
  Expect(orders.find("\"do\":\"sharePage\",\"text\":\"https://side.test/Captured\"") != std::string::npos, "opens Windows' panel");
#else
  Expect(Has("\"shares\":\"") && Send(R"({"do":"share","title":"copy"})") && Copied("https://side.test/Captured") && !Has("\"shares\":\""), "copies the link");
  Expect(Perform("share") && Send(R"({"do":"share","title":"mail"})") && orders.find("mailto:?subject=") != std::string::npos && orders.find("body=https%3A%2F%2Fside.test%2FCaptured") != std::string::npos, "or starts a message with it");
  Expect(!Send(R"({"do":"share","title":"copy"})"), "nothing is shared once it closed");
#endif

  // The copied address' toast has Arc's Share button (ShinyToast.Action.share), and goes with a swipe (ToastSwipe).
  orders.clear();
#ifdef _WIN32
  Expect(Perform("copyURL") && Has("\"text\":\"Copied Current URL\"") && Has("\"share\":\"panel\""), "the copied address can be shared");
  Expect(Send(R"({"do":"share","title":"toast.panel"})") && orders.find("\"do\":\"sharePage\",\"text\":\"https://side.test/Captured\"") != std::string::npos, "in Windows' panel");
#else
  Expect(Perform("copyURL") && Has("\"text\":\"Copied Current URL\"") && Has("\"share\":\"menu\""), "the copied address can be shared");
  Expect(Send(R"({"do":"share","title":"toast.mail"})") && orders.find("body=https%3A%2F%2Fside.test%2FCaptured") != std::string::npos && Has("Copied Current URL"), "by mail, and the toast stays");
#endif
  const auto swiped = [](const char* title, int right = 0, int up = 0) { return Send("{\"do\":\"toastSwiped\",\"title\":\"" + std::string(title) + "\",\"x\":" + std::to_string(right) + ",\"y\":" + std::to_string(up) + "}"); };
  Expect(swiped("begin") && swiped("move", -40) && swiped("move", 0, -40) && swiped("end") && Has("Copied Current URL"), "a swipe to the page keeps it");
  Expect(swiped("move", 40) && Has("Copied Current URL"), "as does one that began elsewhere");
  Expect(swiped("begin") && swiped("move", 10) && Has("Copied Current URL") && swiped("move", 10) && !Has("Copied Current URL"), "one to its edge sends it away");
  Expect(Perform("copyURL") && swiped("begin") && swiped("move", 0, 20) && !Has("Copied Current URL"), "and one up");
}

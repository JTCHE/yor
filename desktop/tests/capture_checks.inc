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
  Expect(Capture("wheel", ",\"x\":100,\"y\":100,\"width\":0,\"height\":120") && orders.find("scrollBy") != std::string::npos, "the wheel scrolls the page");
  Answered("true");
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
}

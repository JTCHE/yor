// yor:// (CraCore's DesktopAddress): typed in the command bar, from another program, and from a page.
void OwnAddresses() {
  const auto outside = [](const std::string& link, bool page = false) { return Send("{\"do\":\"outsideLink\",\"url\":\"" + link + "\",\"on\":" + (page ? "true" : "false") + "}"); };
  const auto type = [](const char* typed) { return Send(R"({"do":"openBar"})") && Send(std::string(R"({"do":"barQuery","title":")") + typed + "\"}") && Send(R"({"do":"barReturn"})"); };
  Expect(type("yor://version") && Has("\"url\":\"chrome://version\"") && Perform("editURL") && Has("yor://version") && Send(R"({"do":"barClose"})"), "yor://version typed is Chromium's page, shown by Yor's name");
  Expect(type("yor://archive") && !Has("chrome://archive"), "yor://archive is the app's, not a page");
  Expect(outside("yor://downloads?x=1") && Has("\"url\":\"chrome://downloads\"") && outside("yor://history", true) && Has("\"url\":\"chrome://history\""), "a program's link and a clicked one open a page");
  Expect(!outside("yor://restart") && !outside("yor://quit", true) && !Has("chrome://restart") && !Has("chrome://quit"), "never one that does something as it opens");
  Expect(!outside("yor://open?url=https://from.page.test/", true) && !outside("yor://preferences", true) && !Has("from.page.test"), "and a page gives the app no order");
  Expect(outside("yor://open?url=https%3A%2F%2Ffrom.program.test%2Fa") && Has("https://from.program.test/a"), "yor://open opens a program's page");
  Expect(outside("yor://commandbar?query=reef%20fish") && Has("reef fish") && outside("yor://dismiss") && !Has("reef fish"), "yor://commandbar fills the bar, yor://dismiss closes it");
}

#ifndef _WIN32
// The person's folders from when the app was Cra, made by scripts/test-desktop-shell.sh: no CRA_DATA_DIR.
int Moved(const std::string& what) {
  const std::string config = getenv("XDG_CONFIG_HOME"), data = getenv("XDG_DATA_HOME"), profile = config + (what == "open" ? "/cra" : "/yor") + "/Chromium";
  char folder[4096] = "", tight[4] = "";
  Expect(cra_shell_profile(tight, sizeof(tight)) == 0 && !tight[0] && cra_shell_profile(folder, sizeof(folder)) == 1 && folder == profile, "the engine is told where its profiles are");
  Expect(cra_shell_start(&Listen, nullptr) == 1, "starts");
  double frame[4] = {};
  Expect(NewWindow(false, frame) == 1 && Has("Kept from Cra"), "with the tabs that were there");
  cra_shell_stop();
  const auto there = [](const std::string& path) { return std::filesystem::exists(path); };
  if (what == "open") {
    Expect(there(data + "/Cra/sidebar.json") && !there(data + "/Yor") && !there(config + "/yor"), "all of it where it was while Cra is open");
    return 0;
  }
  Expect(there(data + "/Yor/sidebar.json") && !there(data + "/Cra") && !there(config + "/cra") && Read(profile + "/Default/Cookies") == "cookies", "the folders are Yor's");
  Expect(!there(config + "/autostart/cra.desktop") && Read(config + "/autostart/yor.desktop").find("Name=Yor") != std::string::npos, "it still opens at login");
  Expect(Read(config + "/mimeapps.list").find("x-scheme-handler/https=yor.desktop") != std::string::npos, "it is still the default browser");
  const std::string site = Read(data + "/applications/chrome-abc-Default.desktop");
  Expect(site.find("cra-browser") == std::string::npos && site.find("shell_test --app-id=abc") != std::string::npos, "a site installed as an app starts it");
  return 0;
}
#endif

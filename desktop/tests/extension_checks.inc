// Extensions (shell_test extensions): their menus, the command bar's, Settings' page, and sharing one between profiles. A part of shell_test.cc.

// Answers the last `verb` asked of the profile `folder`, whose answers are JSON.
bool Lists(const std::string& verb, const std::string& folder, std::string answer) {
  const std::string asked = "\"do\":\"" + verb + "\",\"profile\":\"" + folder + "\"";
  const size_t at = orders.rfind(asked), title = at == std::string::npos ? at : orders.find("\"title\":\"", at);
  if (title == std::string::npos) return false;
  const std::string token = orders.substr(title + 9, orders.find('"', title + 9) - title - 9);
  for (size_t i = 0; (i = answer.find('"', i)) != std::string::npos; i += 2) answer.insert(i, "\\");
  return Send("{\"do\":\"evaluated\",\"title\":\"" + token + "\",\"text\":\"" + answer + "\"}");
}

void ExtensionMenus() {
  const std::string page = Loaded("Sea", "https://sea.test/");
  Expect(Send(R"({"do":"extensions","extensions":[{"id":"b","name":"Buoy","icon":"AAAA","options":false,"fromWebStore":true,"items":[{"id":"slock","title":"Lock"},{},{"id":"smode","title":"Mode","under":[{"id":"sday","title":"Day","on":true}]}],"access":{"site":"sea.test","current":"onSite","enabled":["onClick","onSite","onAllSites"]}}]})"), "the engine tells an extension's own rows and its access");
  Expect(Send(R"({"do":"siteControls","on":true})") && Has("\"action\":\"item:slock\"") && Has("\"action\":\"access:onAllSites\"") && Has("On sea.test"), "which its menu has");
  orders.clear();
  Expect(Send(R"({"do":"extensionAct","title":"item:sday","url":"b"})") && Ordered(R"("do":"extensionItem","text":"b","title":"sday")"), "a row of its own is run");
  Expect(Send(R"({"do":"extensionAct","title":"access:onClick","url":"b"})") && Ordered(R"("do":"extensionAccess","text":"b","title":"onClick")"), "and the access is Chromium's");
  orders.clear();
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Send("{\"do\":\"barQuery\",\"title\":\"buo\"}") && Has("\"title\":\"Extension: Buoy\"") && Has("\"icon\":\"AAAA\""), "the command bar lists it, with its icon");
  const size_t rows = state.find("\"rows\":["), its = state.find("Extension: Buoy");
  int n = 0;
  for (size_t at = rows; (at = state.find("\"kind\":", at + 1)) < its;) ++n;
  Expect(Send("{\"do\":\"barPick\",\"n\":" + std::to_string(n - (state.rfind("\"kind\":", its) > rows ? 1 : 0)) + "}") && Ordered(R"("do":"runExtension","text":"b")"), "and runs it as a click does");
  Expect(Send(R"({"do":"extensions","extensions":[]})") && Act(page, "archive"), "put away");
}

void ExtensionSettings() {
  Expect(Send("{\"do\":\"newProfile\",\"title\":\"Work\"}"), "another profile");
  orders.clear();
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"extensions\"}") && Has("\"extensions\":{\"sections\":[]"), "Settings \u25b8 Extensions");
  const size_t at = orders.find("\"profile\":\"Profile ");
  Expect(at != std::string::npos && Ordered("\"profile\":\"Default\""), "asks each profile");
  const std::string work = orders.substr(at + 11, orders.find('"', at + 11) - at - 11);
  const std::string buoy = R"([{"id":"b","name":"Buoy","version":"1.2","description":"Floats","on":true,"store":true}])";
  Expect(Lists("listExtensions", "Default", buoy) && Lists("listExtensions", work, "[]") && Has("\"version\":\"1.2\"") && Has("\"shares\":true"), "and lists what each has");

  Expect(Send("{\"do\":\"extensionList\",\"title\":\"sheet\",\"url\":\"b\",\"text\":\"Default\"}") && Has("Share \u201cBuoy\u201d across Profiles"), "Share across Profiles\u2026");
  Expect(!Send("{\"do\":\"extensionList\",\"title\":\"share\",\"url\":\"b\",\"text\":\"Default\"}"), "with another");
  Expect(Send("{\"do\":\"profileSettings\",\"profile\":\"Default\",\"on\":true}") && Send("{\"do\":\"profileSettings\",\"profile\":\"" + work + "\",\"on\":true}"), "both have loaded");
  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"share\",\"url\":\"b\",\"text\":\"Default\\n" + work + "\"}") && Has("Shared across Profiles") && Has("Settings and sign-in from"), "shares it");
  Expect(Ordered("\"do\":\"shareExtensions\"") && Ordered("\\\"home\\\":\\\"Default\\\""), "Chromium keeps it, with the first one's data");
  Expect(Lists("listExtensions", work, "[]") && Ordered("\"do\":\"addExtension\",\"profile\":\"" + work + "\",\"text\":\"b\""), "and the other gets it from the store");
  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"switch\",\"url\":\"b\",\"on\":false}") && Ordered("\"do\":\"switchExtension\",\"n\":0,\"profile\":\"Default\""), "one switch");
  Expect(Lists("listExtensions", "Default", buoy) && !Ordered("\"n\":1,\"profile\":\"Default\""), "turned back on Chromium's page");
  Expect(!Send("{\"do\":\"extensionList\",\"title\":\"stop\",\"url\":\"b\"}") && !Send("{\"do\":\"extensionList\",\"title\":\"include\",\"url\":\"b\",\"text\":\"Default\",\"on\":false}"), "it can't leave the profile whose data it is");
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"include\",\"url\":\"b\",\"text\":\"" + work + "\",\"on\":false}") && Has("from Work?") && Send("{\"do\":\"dialog\",\"n\":0}") && Has("\"stop\":\"Stop Sharing\""), "taken out of the other");
  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"remove\",\"url\":\"b\"}") && Has("It is shared") && Send("{\"do\":\"dialog\",\"n\":0}") && !Has("Shared across Profiles"), "and removed everywhere");
  Expect(Lists("listExtensions", "Default", buoy) && Ordered("\"do\":\"dropExtension\",\"profile\":\"Default\",\"text\":\"b\""), "in each profile");
  Expect(Lists("dropExtension", "Default", "") && Lists("listExtensions", "Default", "[]") && Has("\"extensions\":{\"sections\":[]"), "none is left");

  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"addFile\"}") && Ordered("\"do\":\"pickCrx\",\"profile\":\"Default\"") && Lists("pickCrx", "Default", "Not a package") && Has("\"problem\":\"Not a package\""), "one that can't be added says why");
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"manager\"}") && !Has("\"settings\":{") && Has("chrome://extensions"), "and Chromium's own page");
}

void Extensions() {
  ExtensionMenus();
  ExtensionSettings();
}

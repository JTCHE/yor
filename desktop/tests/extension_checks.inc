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
  Expect(Has(R"("extension":"b","icon":"AAAA","title":"Buoy")") && !Has(R"("action":"pin","extension":"b","on":true)"), "the \u22ef menu lists it");
  Expect(Send(R"({"do":"extensionAct","title":"pin","url":"b"})") && Has(R"("action":"pin","extension":"b","on":true)") && Send(R"({"do":"extensionAct","title":"pin","url":"b"})"), "and pins it");
  const auto icon = [](const std::string& action, const std::string& more = "") { return Send("{\"do\":\"extensionAct\",\"url\":\"b\",\"title\":\"icon:" + action + "\"" + more + "}"); };
  Expect(Has(R"("title":"Toolbar Icons")") && !Has("\"extensionIcons\":") && icon("monochrome") && Has(R"("extensionIcons":{"b":{"mono":true}})"), "Toolbar Icons: in one ink");
  Expect(icon("symbol:key") && Has(R"("extensionIcons":{"b":{"mono":true,"symbol":"key"}})") && Has(R"("symbol":"key")") && !icon("symbol:trash"), "or a symbol");
  Expect(!icon("image", R"(,"path":"AAAA")") && icon("image", R"(,"path":"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")") && Has(R"("extensionIcons":{"b":{"image":"iVBOR)"), "or a picture of one's own");
  Expect(icon("original") && !Has("\"extensionIcons\":"), "or its own again");
  orders.clear();
  Expect(Send(R"({"do":"menuAct","title":"undo"})") && Ordered(R"("do":"editPage","id":")") && Ordered(R"("text":"undo")") && !Send(R"({"do":"menuAct","title":"format"})"), "its Edit menu is the page's");
  Expect(Send(R"({"do":"menuAct","title":"about"})") && Has(R"("page":"about")") && Send(R"({"do":"closeSettings"})"), "and About is Settings'");
  Expect(Send(R"({"do":"engineVersion","title":"158.0.1.2"})") && Has(R"("title":"Chromium 158.0.1.2")"), "Help says the engine's version");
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

  // uBlock Origin, which the store no longer has: its own signed file, and off where it was off (#2521).
  setenv("CRA_UBLOCK_PACKAGE", "/packages/ublock.crx", 1);
  const std::string blocker = R"([{"id":"fkgkibajhfbepljeaefdnfnegdcjomkh","name":"uBlock Origin","version":"1.77.4","on":false,"store":false}])", its = "\"url\":\"fkgkibajhfbepljeaefdnfnegdcjomkh\"";
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"extensions\"}") && Lists("listExtensions", "Default", blocker) && Has("\"shares\":true"), "it can be shared");
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"sheet\"," + its + ",\"text\":\"Default\"}"), "asks where");
  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"share\"," + its + ",\"text\":\"Default\\n" + work + "\"}") && Lists("listExtensions", work, "[]") &&
         Ordered("\"do\":\"addPackage\",\"json\":\"/packages/ublock.crx\",\"profile\":\"" + work + "\",\"text\":\"fkgkibajhfbepljeaefdnfnegdcjomkh\"") && !Ordered("addExtension"), "and the other gets its own releases' file");
  Expect(Lists("addPackage\",\"json\":\"/packages/ublock.crx", work, "") && Lists("listExtensions", work, std::string(blocker).replace(blocker.find("false"), 5, "true")) && Ordered("\"do\":\"switchExtension\",\"n\":0,\"profile\":\"" + work + "\""), "off, as it is at home");
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"remove\"," + its + "}") && Send("{\"do\":\"dialog\",\"n\":0}") && Lists("listExtensions", "Default", "[]"), "put away");

  orders.clear();
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"addFile\"}") && Ordered("\"do\":\"pickCrx\",\"profile\":\"Default\"") && Lists("pickCrx", "Default", "Not a package") && Has("\"problem\":\"Not a package\""), "one that can't be added says why");
  Expect(Send("{\"do\":\"extensionList\",\"title\":\"manager\"}") && !Has("\"settings\":{") && Has("chrome://extensions"), "and Chromium's own page");
  Expect(Send(R"({"do":"openSettings","title":"shortcuts"})") && Send(R"({"do":"setSetting","title":"extensionShortcuts","url":""})") && !Has("\"settings\":{") && Has("chrome://extensions/shortcuts"), "as their shortcuts are");
}

// The programs' manifests that test-desktop-shell.sh put in the other browsers' folders, before the shell started.
void NativeHosts() {
  const std::string to = std::string(getenv("CRA_DATA_DIR")) + "/Chromium/NativeMessagingHosts/";
  const auto holds = [&](const char* name, const char* what) {
    std::ifstream file(to + name);
    return std::string(std::istreambuf_iterator<char>(file), {}).find(what) != std::string::npos;
  };
  Expect(holds("com.locker.json", "from Chrome") && holds("com.kelp.json", "from Chromium"), "a program that knows Chrome or Chromium is found by its extension");
  Expect(!holds("com.openai.codexextension.json", "a") && !holds("com.anthropic.claude_code_browser_extension.json", "a"), "but not one that would drive the browser");
}

// Its popup's window and its side panel (Shell+SidePanel.swift).
void ExtensionWindows() {
  Expect(!Has("\"extensionLook\"") && Send(R"({"do":"popupMoved","x":-30.4,"y":12})") && Has(R"("extensionLook":{"x":-30,"y":12})"), "a popup dragged away opens there again");
  Expect(Send(R"({"do":"setSetting","title":"extensionPopupsAttachedToIcon","url":"on"})") && Has(R"("extensionLook":{"popover":true})"), "but one that points at its button");
  Expect(Send(R"({"do":"setSetting","title":"extensionPopupsAttachedToIcon","url":"off"})") && Has(R"("x":-30)") && Send(R"({"do":"popupMoved","x":0,"y":0})") && !Has("\"extensionLook\""), "back");
  const std::string page = Loaded("Sea", "https://sea.test/"), other = Loaded("Rock", "https://rock.test/");
  orders.clear();
  Expect(Send(R"({"do":"popupShown","on":true})") && Send(R"({"do":"perform","title":"closeTab"})") && Ordered(R"("do":"closePopup")") && Has("\"title\":\"Rock\""), "Close Tab closes the popup, not the tab");
  Expect(Send(R"({"do":"popupShown","on":false})"), "it is gone");

  const std::string ask = R"({"do":"sidePanel","text":"b","name":"Buoy","profile":"Default","url":"chrome-extension://b/panel.html","title":")";
  Expect(!Send(R"({"do":"sidePanel","title":"open","text":"b","url":"https://sea.test/"})"), "a side panel is the extension's own page");
  Expect(Send(ask + "toggle\",\"on\":true,\"id\":\"" + other + "\"}") && Has(R"("sidePanel":{"key":"window","name":"Buoy","pages":400,"width":360})") && Has(R"("sidePanels":[{"extension":"b","key":"window","profile":"Default","url":"chrome-extension://b/panel.html"}])"), "one for every tab");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + page + "\"}") && Has("\"sidePanel\":{"), "is beside the next too");
  Expect(Send(R"({"do":"sidePanel","title":"width","x":900})") && Has("\"width\":640"), "no wider than the Mac's");
  Expect(Send(R"({"do":"sidePanel","title":"shut","url":"window"})") && !Has("\"sidePanel") && !Send(R"({"do":"sidePanel","title":"shut","url":"window"})"), "and closes");
  Expect(Send(ask + "open\",\"on\":false,\"id\":\"" + page + "\"}") && Has("\"sidePanel\":{\"key\":\"" + page), "one for its own tab");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + other + "\"}") && !Has("\"sidePanel\":{") && Has("\"sidePanels\":["), "is out of sight on another, and kept");
  Expect(Says("pageGone", page, "") && Act(page, "archive") && !Has("\"sidePanels\""), "until its tab goes");
  Expect(Send(ask + "open\",\"on\":true}") && Send(R"({"do":"sidePanel","title":"gone","text":"b","profile":"Default"})") && !Has("\"sidePanel"), "or its extension");
  Expect(Act(other, "archive"), "put away");
}

// A live folder plugin of the person's own, from a ZIP (Shell+Plugins.swift), in a process apart (shell_test plugins <folder>).
void Plugins(const std::string& zips) {
  Expect(Send(R"({"do":"openSettings","title":"extensions"})"), "Settings \u25b8 Extensions");
  Until([] { return Has(R"("id":"cra.rss","name":"RSS Feed","on":true,"own":true)"); }, "lists the plugins that come with it");
  Expect(Has("\"adds\":true"), "and offers to add one");
  const auto add = [&](const char* zip) {
    orders.clear();
    Expect(Send(R"({"do":"plugins","title":"add"})") && Ordered("\"do\":\"pickFile\"") && Send("{\"do\":\"filePicked\",\"path\":\"" + zips + "/" + zip + "\"}"), zip);
  };
  add("broken.zip");
  Until([] { return Has("Unsupported plugin ZIP"); }, "what is no plugin is refused");
  add("tides.zip");
  Until([] { return Has("Add \u201cTides\u201d?") && Has("\u2022 https://tides.test"); }, "it says what the plugin may read");
  Expect(Send(R"({"do":"dialog","n":1})") && !Has("test.tides"), "Cancel adds nothing");
  add("tides.zip");
  Until([] { return Has("Add \u201cTides\u201d?"); }, "asked again");
  Expect(Send(R"({"do":"dialog","n":0})"), "added");
  Until([] { return Has(R"("id":"test.tides","name":"Tides","on":true,"own":false)"); }, "it is there");
  Until([] { return !Has("Unsupported plugin ZIP"); }, "with nothing wrong");
  Expect(!Send(R"({"do":"plugins","title":"remove","url":"cra.rss"})"), "those that come with it stay");
  Expect(Send(R"({"do":"plugins","title":"turn","url":"test.tides","on":false})"), "turned off");
  Until([] { return Has(R"("id":"test.tides","name":"Tides","on":false)"); }, "it is off");
  Expect(Send(R"({"do":"plugins","title":"remove","url":"test.tides"})") && Has("Remove \u201cTides\u201d?") && Send(R"({"do":"dialog","n":0})"), "and removed");
  Until([] { return !Has("test.tides"); }, "once asked");
}

void Extensions() {
  NativeHosts();
  ExtensionWindows();
  ExtensionMenus();
  ExtensionSettings();
}

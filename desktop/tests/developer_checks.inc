// Developer Mode (shell_test developer): its switch, its bar, its address, its extensions, how its site refreshes. A part of shell_test.cc.

bool Pane(const std::string& id, const std::string& title) { return Do("paneAct", id, Quoted("title", title)); }

bool PutAway(const std::string& id) { return Act(id, "archive") && Send("{\"do\":\"pageAnswered\",\"id\":\"" + id + "\",\"on\":true}") && !Has("\"id\":\"" + id + "\",\"loaded"); }

void DeveloperSwitch() {
  const std::string page = Loaded("Work", "https://work.test/a?b=1");
  Expect(!Has("\"developer\":{") && Send(R"({"do":"siteControls","on":true})") && Has(R"("detail":"Off","id":"developerMode","on":false,"title":"Developer Mode")"), "the Site Control Center has its switch");
  Expect(Send(R"({"do":"siteAct","title":"developerMode"})") && Has(R"("id":"developerMode","on":true)") && Has("\"siteControls\":{"), "which leaves it open");
  Expect(Has("\"address\":\"https://work.test/a?b=1\""), "the bar reads the whole address");
  Expect(Has("\"glyph\":\"lock\"") && Has("\"kind\":\"jsConsole\"") && Has("\"kind\":\"capturePortrait\"") && Has("\"kind\":\"capturePage\""), "with its tools, the two captures among them");
  Expect(Has("\"refreshMenu\":true") && !Has("\"navigationInBar\""), "the sidebar keeps back, forward and refresh");
  Expect(Has("Turn off Developer Mode for this Site"), "the menu says what it would do");
  Expect(Send(R"({"do":"siteControls","on":false})") && Perform("toggleDeveloperMode") && !Has("\"developer\":{") && Has("Turn on Developer Mode for this Site"), "the command takes it away");
  Expect(PutAway(page), "closed");
  const std::string local = Loaded("Local", "http://localhost:3000/");
  Expect(Has("\"developer\":{") && Has("\"glyph\":\"info\"") && Has("localhost:3000\""), "a page of this computer has it by itself");
  Expect(Perform("toggleToolbar") && Has("\"developer\":{") && Perform("toggleToolbar"), "whatever the toolbar does");
  Expect(PutAway(local), "closed");
}

void DeveloperTools() {
  const std::string page = Loaded("Local", "http://localhost:3000/app");
  orders.clear();
  Expect(Pane(page, "networkPanel") && Ordered("\"do\":\"networkPanel\",\"id\":\"" + page + "\"") && Pane(page, "jsConsole") && Ordered("\"do\":\"jsConsole\"") && Pane(page, "inspectElement") && Ordered("\"do\":\"inspectElement\""), "its tools");
  Expect(Pane(page, "capturePage") && Ordered("\"do\":\"capturePage\",\"id\":\"" + page + "\""), "Capture takes the page");
  Expect(!Pane(page, "nothing"), "nothing else");
  Expect(Send(R"({"do":"extensions","extensions":[{"id":"b","name":"zebra","options":false,"fromWebStore":true},{"id":"a","name":"Anchor","options":true,"fromWebStore":false}]})") && Pane(page, "extensions"), "its puzzle piece");
  Expect(Has("\"developerExtensions\":{\"tiles\"") && Key(27, 0, kBefore) == 1 && !Has("\"developerExtensions\":{") && Pane(page, "extensions") && !Has("\"siteControls\":{") && state.find("\"Anchor\"") < state.find("\"zebra\""), "lists the profile's extensions, by name");
  Expect(Send(R"({"do":"extensionAct","title":"pin","url":"b"})") && Has("\"developerExtensions\":{") && Has("\"kind\":\"extension\""), "a pin puts one on the bar, and the list stays");
  orders.clear();
  Expect(Send(R"({"do":"extensionAct","title":"run","url":"a"})") && Ordered(R"("do":"runExtension","text":"a")") && !Has("\"developerExtensions\":{"), "a click runs one");
  Expect(Pane(page, "sites") && Has("\"siteControls\":{") && !Has("\"developerExtensions\":{") && Send(R"({"do":"siteControls","on":false})"), "the glyph opens the Site Control Center");
  Expect(Send(R"({"do":"extensionAct","title":"pin","url":"b"})") && Send(R"({"do":"extensions","extensions":[]})") && PutAway(page), "put away");
}

void DeveloperAddress() {
  const std::string page = Loaded("Local", "http://localhost:3000/app");
  Expect(Has("\"edit\":\"http:") && Pane(page, "typed:21:http://localhost:3000/ap") && Has("\"over\":\"toolbar\"") && Has("\"caret\":21"), "the first change drops the suggestions, the caret where it was");
  Expect(Send(R"({"do":"barClose"})") && Has("\"typed\":true"), "a click elsewhere leaves what was typed");
  Expect(Perform("editURL") && Has("\"over\":\"toolbar\"") && Send(R"({"do":"barEscape"})"), "Ctrl+L opens it there too");
  Expect(!Has("\"typed\":true"), "and Escape puts the address back");
  Expect(Pane(page, "typed:3:abc") && Send(R"({"do":"barClose"})") && Has("\"typed\":true"), "left once more");
  const std::string other = Loaded("Other", "https://other.test/");
  Expect(Do("selectTab", page, "") && Selected() == page && Has("\"developer\":{") && !Has("\"typed\":true"), "another tab takes it away for good");
  orders.clear();
  Expect(Do("address", page, Quoted("title", "localhost:4000")) && Ordered("localhost:4000") && Ordered("focusPage"), "Return goes there");
  Expect(!Pane(other, "typed:1:x") && PutAway(other) && PutAway(page), "an ordinary bar has none of it");
}

void DeveloperRefresh() {
  const std::string page = Loaded("Local", "http://localhost:3000/app");
  Expect(Has(R"("action":"reload","keys":"Ctrl+R","on":true)"), "it refreshes as any other");
  orders.clear();
  Expect(Send(R"({"do":"siteAct","title":"refresh:hardReload"})") && Ordered("\"do\":\"hardReload\"") && Has(R"("action":"hardReload","keys":"Ctrl+Shift+R","on":true)"), "picked in the menu, without the cache");
  orders.clear();
  Expect(Perform("reload") && Ordered("\"do\":\"hardReload\"") && !Ordered("\"do\":\"reload\""), "from then on, Ctrl+R too");
  orders.clear();
  Expect(Send(R"({"do":"siteAct","title":"refresh:reload"})") && Ordered("\"do\":\"reload\"") && Has(R"("action":"reload","keys":"Ctrl+R","on":true)"), "until the other is picked");
  Expect(PutAway(page) && !Send(R"({"do":"siteAct","title":"refresh:reload"})"), "no page, nothing to refresh");
}

void DeveloperMode() {
  Expect(Send(R"({"do":"paneArea","x":900,"y":700})"), "a window");
  DeveloperSwitch();
  DeveloperTools();
  DeveloperAddress();
  DeveloperRefresh();
}

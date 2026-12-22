
// Settings, the import and the first launch in windows of their own (Shell+Panel.swift): what the engine does with each order.
void PanelWindows() {
  const auto asked = [](const char* what) {
    const bool is = orders.find(std::string("\"do\":\"") + what + "\"") != std::string::npos;
    orders.clear();
    return is;
  };
  const auto close = [](const std::string& id) {
    states.erase(id);
    cra_shell_window_closed(id.c_str());
  };
  // The first launch is the first window, and the browser's comes with its end.
  const std::string first = window;
  Expect(Has("\"panel\":\"importing\"") && Has("\"step\":\"cover\"") && !Has("\"sidebar\":true"), "the first launch has the first window");
  Expect(Send(R"({"do":"windowMade","on":true})") && Send(R"({"do":"activateWindow"})"), "which the engine shows");
  Expect(Send(R"({"do":"perform","title":"newTab"})") && Has("\"step\":\"cover\"") && !Has("\"bar\":{"), "no command goes round it");
  orders.clear();
  const auto act = [](const std::string& title) { return Send("{\"do\":\"importing\",\"title\":\"" + title + "\"}"); };
  Expect(act("introOver") && act("next") && act("skip") && act("next") && Has("\"step\":\"source\""), "its steps are those over the page");
  Expect(act("skip") && Has("\"step\":\"pins\"") && act("next") && Has("\"step\":\"personalize\"") && act("next") && Has("\"step\":\"outro\""), "without an import");
  orders.clear();
  Expect(act("next"), "to the end");
  Expect(asked("newWindow"), "Start browsing asks for the browser's window");
  Expect(NewWindow(false) == 1 && Has("\"sidebar\":true") && !Has("\"panel\":") && !Has("\"importing\":{"), "which is a whole one");
  Expect(asked("closeWindow"), "and the first launch's closes");
  close(first);
  const std::string browser = window;

  // Settings.
  Expect(Send(R"({"do":"activateWindow"})") && Send(R"({"do":"perform","title":"settings"})") && !Has("\"settings\":{") && asked("newWindow"), "Settings asks for a window");
  double frame[4] = {};
  Expect(NewWindow(false, frame) == 1 && Has("\"panel\":\"settings\"") && Has("\"settings\":{") && frame[2] == 864 && frame[3] == 650, "of the Mac's size, with Settings in it");
  const std::string settings = window;
  Expect(Send(R"({"do":"activateWindow"})") && Send(R"({"do":"setSetting","title":"translucentSidebar","url":"on"})") && states[browser].find("\"sharp\":\"") != std::string::npos, "a setting changes the browser window");
  Expect(Send(R"({"do":"setSetting","title":"translucentSidebar","url":"off"})") && Send(R"({"do":"setSetting","title":"about"})") && Has("Cra version copied") && states[browser].find("Cra version copied") == std::string::npos, "its toasts are its own");
  Turn(browser);
  orders.clear();
  Expect(Send(R"({"do":"perform","title":"settings"})") && asked("activateWindow") && !Has("\"settings\":{"), "asked for again it comes in front");
  Turn(settings);
  Expect(Send(R"({"do":"perform","title":"closeTab"})") && asked("closeWindow"), "Ctrl+W closes it");
  close(settings);
  Turn(browser);
  Expect(Send(R"({"do":"perform","title":"settings"})") && asked("newWindow") && NewWindow(false) == 1 && Has("\"page\":\"general\""), "and it opens again");
  const std::string again = window;
  Expect(Send(R"({"do":"closeSettings"})") && asked("closeWindow"), "closed from inside it goes as well");
  close(again);

  // The import, and a browser window that takes its panel with it.
  Turn(browser);
  Expect(Send(R"({"do":"perform","title":"importData"})") && asked("newWindow") && NewWindow(false, frame) == 1 && Has("\"panel\":\"importing\"") && frame[2] == 928 && frame[3] == 544, "the import has one too");
  const std::string import = window;
  close(browser);
  Expect(orders.find("\"do\":\"closeWindow\"") != std::string::npos, "which goes with the browser window");
  close(import);
}

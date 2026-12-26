// Agents (shell_test agents <control>): the settings page, the lines and marks, and a real client (agents_client.py), which starts
// yor-mcp and has this process press for the person. The engine's part is as little as opening and closing a page. A part of
// shell_test.cc.

std::string Between(const std::string& text, const std::string& from, const std::string& to, size_t at = 0) {
  const size_t start = text.find(from, at);
  if (start == std::string::npos) return "";
  const size_t end = text.find(to, start + from.size());
  return end == std::string::npos ? "" : text.substr(start + from.size(), end - start - from.size());
}

// Every order to a page of an agent's, answered as the engine would.
size_t answered_to = 0;
void AnswerAsTheEngine() {
  for (;;) {
    const size_t at = orders.find("{\"run\":{\"do\":\"agent\"", answered_to);
    if (at == std::string::npos) return;
    size_t next = orders.find("{\"run\":", at + 1);
    const std::string order = orders.substr(at, next == std::string::npos ? std::string::npos : next - at);
    answered_to = at + 1;
    const std::string id = Between(order, "\"id\":\"", "\""), title = Between(order, "\"title\":\"", "\"");
    const auto tell = [&](const std::string& what, const std::string& more = "") { Send("{\"do\":\"agentPage\",\"id\":\"" + id + "\",\"title\":\"" + what + "\"" + more + "}"); };
    if (title == "open") {
      tell("created");
      tell("committed", ",\"url\":\"" + Between(order, "\"text\":\"", "\"") + "\"");
      tell("loading", ",\"on\":false");
    } else if (title == "send") {
      const std::string n = Between(order, "{\\\"id\\\":", ",");
      tell("said", ",\"text\":\"{\\\"id\\\":" + n + ",\\\"result\\\":{}}\"");
    } else if (title == "tab") {
      tell("tab", ",\"n\":7");
    }
  }
}

void AgentSettingsPage() {
  Expect(Send("{\"do\":\"perform\",\"title\":\"connectAgent\"}") && Has("\"page\":\"agents\"") && Has("\"agents\":{"), "Connect an Agent\u2026 opens its settings");
  Expect(Has("\"allProfiles\":true") && Has("\"id\":\"codex\",\"installed\":true") && Has("\"id\":\"claude-code\",\"installed\":false"), "the agents there are on this computer");
  Expect(!Has("\"id\":\"agentScripts\""), "what they may do comes once they are let in");
  const std::string home = getenv("CRA_AGENT_CONFIG_HOME");
  const auto read = [&](const std::string& file) { std::ifstream in(home + "/" + file); return std::string(std::istreambuf_iterator<char>(in), {}); };
  Expect(Send("{\"do\":\"agents\",\"title\":\"connect\",\"name\":\"codex\"}") && Has("\"on\":true") && Has("\"state\":\"current\""), "a click adds Yor, and lets agents in");
  const std::string toml = read(".codex/config.toml");
  Expect(toml.find("[mcp_servers.yor]") != std::string::npos && toml.find("yor-mcp") != std::string::npos && toml.find("--mcp") != std::string::npos, toml.c_str());
  Expect(Send("{\"do\":\"agents\",\"title\":\"connect\",\"name\":\"vscode\"}"), "VS Code too");
#ifndef _WIN32
  Expect(read(".config/Code/User/mcp.json").find("\"yor\"") != std::string::npos, "in its own place here");
#endif
  Expect(Send("{\"do\":\"agents\",\"title\":\"disconnect\",\"name\":\"codex\"}") && read(".codex/config.toml").find("yor") == std::string::npos, "and out again");
  orders.clear();
  Expect(Send("{\"do\":\"agents\",\"title\":\"copyConfiguration\"}") && orders.find("mcpServers") != std::string::npos, "its configuration can be copied");
  Expect(Has("\"id\":\"agentScripts\"") && Send("{\"do\":\"setSetting\",\"title\":\"agentGlow\",\"url\":\"on\"}") && !Send("{\"do\":\"setSetting\",\"title\":\"agentLinger\",\"url\":\"3\"}"), "what they may do");
  Expect(Send("{\"do\":\"agents\",\"title\":\"installCommand\"}") && Has("\"word\":\"Installed\""), "the command");
#ifndef _WIN32
  Expect(read(".local/bin/yor").find("yor-mcp' --cli") != std::string::npos && read(".agents/skills/yor/SKILL.md").find("yor ") != std::string::npos, "in the person's own folder, with its skill");
#endif
  Expect(Send("{\"do\":\"agents\",\"title\":\"allow\",\"on\":false}") && Has("\"id\":\"agents\"") && Send("{\"do\":\"closeSettings\"}"), "off again");
}

void Agents(const std::string& control) {
  Expect(Do("openTab", "", ",\"url\":\"https://example.com/\",\"title\":\"Example\""), "a tab");
  const std::string own = window;
  Expect(NewWindow(true) && Do("openTab", "", ",\"url\":\"https://private.example/\",\"title\":\"Private\""), "an incognito window");
  Turn(own);
  AgentSettingsPage();
  orders.clear();
  // The client waits for it: agents were let in for a moment.
  std::ofstream(control + ".ready") << 1;
  bool ends = false;
  for (int idle = 0; !ends; ++idle) {
    Expect(idle < 6000, "the client says something");
    usleep(static_cast<useconds_t>(cra_shell_pump() * 1e6 / 10));
    AnswerAsTheEngine();
    std::ifstream in(control);
    if (!in) continue;
    idle = 0;
    std::string what((std::istreambuf_iterator<char>(in)), {}), answer;
    in.close();
    std::filesystem::remove(control);
    const auto pump = [] { for (int i = 0; i < 15; ++i) { usleep(static_cast<useconds_t>(cra_shell_pump() * 1e6 / 10)); AnswerAsTheEngine(); } };
    pump();
    if (what == "fail") Expect(false, "the client");
    else if (what == "on" || what == "off") Expect(Send(std::string("{\"do\":\"agents\",\"title\":\"allow\",\"on\":") + (what == "on" ? "true}" : "false}")), "the switch");
    else if (what == "question") answer = Between(state, "\"dialog\":{", "\"width\"");
    else if (what == "allow" || what == "deny") {
      // Its first button takes no press for a moment.
      for (int i = 0; i < 60 && !Send(std::string("{\"do\":\"dialog\",\"n\":") + (what == "allow" ? "0}" : "1}")); ++i) pump();
      Expect(!Has("\"dialog\":{"), "the question is answered");
    } else if (what == "dismiss") Send("{\"do\":\"dialog\",\"n\":1}");
    else if (what == "forget") {
      Expect(Send("{\"do\":\"openSettings\",\"title\":\"agents\"}"), "its settings");
      const std::string name = Between(state, "\"answered\":[{", "\"title\"");
      Expect(Send("{\"do\":\"agents\",\"title\":\"forget\",\"name\":\"" + Between(name, "\"id\":\"", "\"") + "\"}") && Has("\"answered\":[]") && Send("{\"do\":\"closeSettings\"}"), "an answer is forgotten");
    } else if (what == "orders") { answer = orders; orders.clear(); answered_to = 0; }
    else if (what == "state") answer = state;
    else if (what == "take over") Expect(Key(190, 1, 0) || Key(190, 1, 1), "Ctrl+. is taken");
    else if (what.starts_with("handoff ")) {
      Expect(Send("{\"do\":\"agents\",\"title\":\"cardHandoff\",\"id\":\"" + what.substr(8) + "\"}") && orders.find("\"newWindow\"") != std::string::npos, "it opens from its card");
      NewWindow(false);
      Expect(Has("\"handoff\":{") && Has("\"url\":\"https://sign.example/\"}]"), "a Little Window with the page");
      answer = state;
    } else if (what.starts_with("download ")) {
      const auto says = [&](const std::string& state) {
        Expect(Send("{\"do\":\"download\",\"id\":\"" + what.substr(9) + "\",\"n\":77,\"state\":\"" + state + "\",\"title\":\"report.pdf\",\"path\":\"/nowhere/report.pdf\",\"url\":\"https://example.com/report.pdf\",\"x\":5,\"y\":10}"), "a download");
      };
      // The tab was asleep, and its page has come now.
      for (const std::string is : {"created\"", "loading\",\"on\":false"}) Expect(Send("{\"do\":\"agentPage\",\"id\":\"" + what.substr(9) + "\",\"title\":\"" + is + "}"), "its page");
      pump(), pump();
      says("running");
      pump();
      says("complete");
    } else if (what == "return") {
      const std::string little = window;
      Expect(Send("{\"do\":\"agents\",\"title\":\"return\"}") && orders.find("\"closeWindow\"") != std::string::npos, "Return to Agent closes it");
      cra_shell_window_closed(little.c_str());
      states.erase(little);
      Turn(own);
    } else if (what == "end") ends = true;
    pump();
    { std::ofstream out(control + ".part"); out << answer; }
    std::filesystem::rename(control + ".part", control + ".done");
  }
}

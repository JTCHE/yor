// The shell through its C API, as the engine uses it. Run twice on one data folder (scripts/test-desktop-shell.sh):
// `shell_test make` opens tabs and spaces, `shell_test check` finds them again in a new process.
#ifdef _WIN32
#define setenv(name, value, over) _putenv_s(name, value)
#define unsetenv(name) _putenv_s(name, "")
#include <windows.h>
#include <dpapi.h>
#include <process.h>
static void usleep(double us) { Sleep(static_cast<DWORD>(us / 1000)); }
using useconds_t = double;
#else
#include <unistd.h>
#endif

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <ctime>
#include <filesystem>
#include <cstdlib>
#include <fstream>
#include <map>
#include <string>
#include <thread>
#include <vector>

#include "../include/cra_shell.h"

namespace {
std::string state;
std::string orders;  // every {"run":…} since it was last emptied
int calls = 0;

std::string window;                         // the one driven
std::map<std::string, std::string> states;  // every open window's

void Listen(void*, const char* of, const char* json) {
  if (std::string(json).starts_with("{\"run\":")) {
    orders += json;
    return;
  }
  states[of] = json;
  if (window.empty() || window == of) state = json;
  ++calls;
}

int KeyAnswer(int code, int modifiers, int phase) { return cra_shell_key(window.c_str(), code, modifiers, phase); }
// Whether it was run: 2 says only whose it is once the page has left it.
int Key(int code, int modifiers, int phase) { return KeyAnswer(code, modifiers, phase) == 1; }
int Open(const char* url, const char* opener, int select, char id[37]) { return cra_shell_open(window.c_str(), url, opener, select, id); }

// What the system itself has for the login: an entry, or on Windows a value of the Run key.
bool OpensAtLogin() {
#ifdef _WIN32
  return RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", L"Yor", RRF_RT_REG_SZ, nullptr, nullptr, nullptr) == ERROR_SUCCESS;
#else
  return std::filesystem::exists(std::string(getenv("XDG_CONFIG_HOME")) + "/autostart/yor.desktop");
#endif
}

// Drives another window.
void Turn(const std::string& to) {
  window = to;
  state = states[to];
}

// The engine's new window, and what cra_shell_window said of it.
int NewWindow(bool incognito, double* frame = nullptr) {
  char id[37] = "";
  double at[4] = {};
  const int made = cra_shell_window(incognito, id, frame ? frame : at);
  Turn(id);
  return made;
}

void Expect(bool ok, const char* what) {
  if (ok) return;
  std::fprintf(stderr, "FAILED: %s\n%s\n", what, state.c_str());
  std::exit(1);
}

bool Has(const std::string& text) { return state.find(text) != std::string::npos; }

void Settle() {
  for (int i = 0; i < 20; ++i) usleep(static_cast<useconds_t>(cra_shell_pump() * 1e6 / 10));
}

template <typename Done>
void Until(Done done, const char* what) {
  for (int i = 0; i < 60 && !done(); ++i) Settle();
  Expect(done(), what);
}

// The id of the row titled `title`: keys are sorted, so a row reads "folder":…,"id":"…","title":"…".
std::string IdOf(const std::string& title) {
  // Not the "⋯" menu's, which has spaces too.
  size_t at = state.find("\"title\":\"" + title + "\"", state.find("\"spaces\":["));
  if (at == std::string::npos) at = state.find("\"title\":\"" + title + "\"");
  Expect(at != std::string::npos, "a row with that title");
  size_t id = state.rfind("\"id\":\"", at);
  return state.substr(id + 6, 36);
}

// The part of the state that lists `section` ("pinned", "today") in the focused space's row.
bool In(const std::string& section, const std::string& title) {
  size_t from = 0;
  while ((from = state.find("\"" + section + "\":[", from)) != std::string::npos) {
    int depth = 0;
    size_t end = from + section.size() + 3;
    do { depth += state[end] == '[' ? 1 : state[end] == ']' ? -1 : 0; ++end; } while (depth > 0);
    if (state.substr(from, end - from).find("\"" + title + "\"") != std::string::npos) return true;
    from = end;
  }
  return false;
}
bool Send(const std::string& json) { return cra_shell_send(window.c_str(), json.c_str()) == 1; }

void Answer(int n, const std::string& typed = "") {
  Expect(Send("{\"do\":\"dialog\",\"n\":" + std::to_string(n) + (typed.empty() ? "" : ",\"title\":\"" + typed + "\"") + "}"), "the sheet takes the button");
}

std::string Space() { return state.substr(state.find("\"focusedSpace\":\"") + 16, 36); }

std::string Live(const std::string& id, const std::string& action, const std::string& more = "") {
  return "{\"do\":\"liveFolder\",\"id\":\"" + id + "\",\"title\":\"" + action + "\"" + more + "}";
}

// Asks for a feed's folder, with the address typed.
void AddFeed(const std::string& address) {
  Expect(Send(Live(Space(), "add", ",\"name\":\"cra.rss\"")) && Has("\"title\":\"Add an RSS Live Folder\""), "the sheet asks for the feed");
  Expect(Has("\"placeholder\":\"https://example.com/feed.xml\"") && Has("\"title\":\"Add Folder\""), "in the Mac's words");
  Answer(0, address);
}

// The last `fetch` order's id, once there is one after `from`.
std::string Asked(size_t from) {
  size_t at = 0;
  Until([&] { return (at = orders.find("\"do\":\"fetch\"", from)) != std::string::npos; }, "the engine is asked for the page");
  return orders.substr(orders.find("\"id\":\"", at) + 6, 36);
}

// The Mac's live folders, their plugins run here, on feeds of list_server.py's.
void LiveFolders() {
  Until([] { return Has("\"liveFolders\":["); }, "the plugins are read");
  size_t last = 0;
  for (const char* kind : {"Azure DevOps…", "Documents", "GitHub", "GitLab…", "Jira…", "RSS Feed…"}) {
    const size_t at = state.find("\"title\":\"" + std::string(kind) + "\"", state.find("\"liveFolders\":["));
    Expect(at != std::string::npos && at > last, "every kind is in the space's menu, by name");
    last = at;
  }
  Expect(Has("\"pluginIcons\":{\"cra.azure-devops\":\"<svg"), "with its icon");
  Expect(Send("{\"do\":\"activateWindow\"}"), "the window is in front");
  AddFeed("not an address");
  Expect(Has("\"title\":\"That isn’t a valid web address\""), "an address that is none is said to be");
  Answer(0);
  Expect(Send("{\"do\":\"perform\",\"title\":\"liveFolderPlugin:cra.rss\"}") && Has("\"title\":\"Add an RSS Live Folder\""), "the bar's command asks too");
  Answer(1);
  Expect(!Has("\"dialog\":{") && !Has("\"live\":{"), "and nothing comes of Cancel");

  AddFeed("https://localhost:8099/moved");
  Until([] { return Has("\"title\":\"Story 1 & more\""); }, "the feed's story is a tab of the folder");
  Until([] { return Has("\"title\":\"The News\""); }, "which is named after the feed");
  const std::string folder = IdOf("The News"), story = IdOf("Story 1 & more");
  Expect(In("pinned", "The News") && Has("\"liveIcon\":\"cra.rss\"") && Has("\"url\":\"https://news.example/1\""), "it is pinned, its tabs with its icon");
  Expect(Has("Updated just now") && Has("\"help\":\"Refresh · Updated just now\"") && Has("\"menuTitle\":\"RSS Feed\""), "it says when it was read");
  Expect(Has("\"on\":true,\"title\":\"15 minutes\"") && Has("\"on\":true,\"title\":\"25 items\""), "its menu has the plugin's defaults");

  Expect(Send(Live(folder, "option", ",\"name\":\"limit\",\"url\":\"5\"")) && Has("\"on\":true,\"title\":\"5 items\"") && Has("\"busy\":true") && Has("Updating…"), "an option is taken, and read again with it");
  Until([] { return Has("Story 2 & more") && !Has("\"busy\":true"); }, "the new story comes");
  Expect(IdOf("Story 1 & more") == story, "beside the tab that was there");
  Expect(!Send(Live(folder, "option", ",\"name\":\"limit\",\"url\":\"6\"")) && !Send(Live(folder, "interval", ",\"url\":\"1\"")), "one the plugin hasn't isn't");
  Expect(Send(Live(folder, "interval", ",\"url\":\"3600.0\"")) && Has("\"on\":true,\"title\":\"1 hour\""), "nor is an interval, but its own are");
  orders.clear();
  Expect(Send(Live(folder, "copyLinks")) && orders.find("- [Story 1 & more](https://news.example/1)") != std::string::npos, "its links are copied");

  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/mine\",\"title\":\"Mine\"}"), "a tab of one's own");
  Send("{\"do\":\"moveItem\",\"id\":\"" + IdOf("Mine") + "\",\"url\":\"" + folder + "\"}");
  Expect(In("today", "Mine") && !In("pinned", "Mine"), "doesn't go into a live folder");

  AddFeed("https://localhost:8099/nothing");
  Until([] { return Has("\"symbol\":\"exclamationmark.triangle\""); }, "a page without a feed is a warning");
  Expect(Has("Could not find or parse an RSS or Atom feed at that address. Click to try again.") && Has("\"status\":{\"text\":"), "that says so, as the open folder does");
  const std::string empty = IdOf("RSS Feed");
  Expect(Send(Live(empty, "delete")) && Has("\"title\":\"Delete your RSS Feed Live Folder?\""), "deleting asks");
  Answer(1);
  Expect(Has(empty) && Send(Live(empty, "delete")), "and can be cancelled");
  Answer(0);
  Expect(!Has(empty), "or not");

  // The engine's own requests, with the person's cookies.
  Expect(Send("{\"do\":\"fetches\",\"on\":true}"), "the engine makes the requests");
  orders.clear();
  Expect(Send(Live(Space(), "add", ",\"name\":\"cra.github\"")), "GitHub's folder needs no address");
  const std::string asked = Asked(0);
  Expect(orders.find("\"text\":\"https://github.com/") != std::string::npos && orders.find("\"profile\"") == std::string::npos, "its page, as the space's profile sees it: Default, not named");
  Expect(Send("{\"do\":\"fetched\",\"id\":\"" + asked + "\",\"n\":302,\"url\":\"https://github.com/login\",\"title\":\"\"}"), "GitHub sends to its login");
  Expect(!Send("{\"do\":\"fetched\",\"id\":\"" + asked + "\",\"n\":200,\"url\":\"https://github.com/\",\"title\":\"\"}"), "an answer counts once");
  size_t answered = orders.find(asked);
  Expect(Asked(answered) != asked && orders.find("\"text\":\"https://github.com/login\"") != std::string::npos, "and is asked for that");
  Until([&] {
    for (size_t at; (at = orders.find("\"do\":\"fetch\",\"id\":\"", answered)) != std::string::npos; answered = at + 20)
      Send("{\"do\":\"fetched\",\"id\":\"" + orders.substr(at + 19, 36) + "\",\"n\":401,\"url\":\"https://github.com/login\",\"title\":\"\"}");
    return Has("Sign back in to GitHub");
  }, "where nobody is signed in: the folder says so");
  Expect(Has("\"name\":\"cra.github\"") == false, "a second GitHub folder isn't offered");
  const std::string hub = IdOf("Pull Requests"), login = "\"url\":\"https://github.com/login?return_to=%2Fpulls\"";
  Expect(!Send(Live(hub, "open", ",\"url\":\"https://elsewhere.example/\"")), "the menu opens the plugin's own pages, no other");
  Expect(Send(Live(hub, "warning")) && In("today", "https://github.com/login?return_to=%2Fpulls"), "a click on the warning opens the login");
  Expect(Send(Live(hub, "status")) && Send(Live(hub, "open", "," + login)), "and so do the line in the folder and the menu");
}

constexpr int kCtrl = 1, kAlt = 2, kShift = 4, kRepeat = 8, kInField = 16, kBefore = 0, kAfter = 1, kInterface = 2;

// The Mac's bar and shortcuts, with nothing asked of the network.
void CommandBar() {
  Expect(Send("{\"do\":\"perform\",\"title\":\"previousSpace\"}"), "back in the first space");
  Expect(!Has("\"bar\":{"), "no bar yet");
  Expect(Key('T', kCtrl, kBefore) == 1 && Has("\"placeholder\":\"Search or Enter URL…\""), "Ctrl+T opens it before the page");
  Expect(Key('T', kCtrl, kInterface) == 1 && !Has("\"bar\":{"), "and closes it again");
  Expect(Key('K', kCtrl, kBefore) == 0 && Key('T', 0, kBefore) == 0, "other keys are the page's");
  Expect(Key('D', kCtrl, kBefore) == 0, "Ctrl+D is the page's first");
  Expect(Key('F', kCtrl, kBefore) == 0 && Key('F', kCtrl, kAfter) == 1, "find is Cra's, after the page");
  Expect(Key(0x26, kCtrl | kShift | kInField, kBefore) == 0 && Key(0x28, kCtrl | kShift | kInField, kBefore) == 0, "Ctrl+Shift+Up and Down select in a page's field, where they open no pane");
  Expect(KeyAnswer('F', kCtrl, kBefore) == 2 && KeyAnswer('T', kCtrl | kAlt | kShift, kBefore) == 0, "and no extension's before it, as a key of nobody's may be");
  Until([] { return Has("\"find\":{"); }, "its bar opens, with no page to ask for its selection");
  Expect(Send(R"({"do":"page","title":"findClose"})") && !Has("\"find\":{"), "and closes");

  Expect(Key('T', kCtrl, kBefore) == 1, "opens");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"fir\"}"), "types");
  Expect(Has("\"title\":\"First\",\"trailing\":\"Switch to Tab\""), "an open tab of this space is offered");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"pin\"}") && Has("\"trailing\":\"Ctrl+D\""), "a command, with this keyboard's keys");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"import\"}") && Has("\"title\":\"Import from Another Browser…\""), "the import, by its name");
  Expect(state.find("\"action\":\"importData\"", state.find("\"appMenu\":")) != std::string::npos, "and in the menu of the ⋯ button");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"easel\"}") && Has("\"title\":\"New Easel\""), "and New Easel");
  const auto notice = [](const char* what) { return Send(std::string(R"({"do":"barNotice","title":")") + what + "\"}"); };
  Expect(Has("\"notice\":{\"badge\":") && notice("show") && Has("\"notice\":{\"fill\":") && !notice("show"), "the (i) says what the search engine is asked");
  Expect(notice("settings") && Has("\"page\":\"profiles\"") && !Has("\"bar\":{") && Send("{\"do\":\"closeSettings\"}"), "and where to change it");
  Expect(Key('T', kCtrl, kBefore) == 1 && notice("show") && notice("dismiss") && !Has("\"notice\":{"), "and never again once dismissed");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"example.org/typed\"}") && Send("{\"do\":\"barReturn\"}"), "an address, and Return");
  Expect(!Has("\"bar\":{") && Has("\"url\":\"https://example.org/typed\"") , "opens it and closes the bar");
  Expect(Send("{\"do\":\"perform\",\"title\":\"editURL\"}") && Has("\"text\":\"https://example.org/typed\"") && Has("\"leadURL\":\"https://example.org/typed\""), "Ctrl+L has the address, its icon before it");
  orders.clear();
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"example.org/other\"}") && Send("{\"do\":\"barReturn\"}") &&
             orders.find("\"do\":\"navigate\"") != std::string::npos && orders.find("example.org/other") != std::string::npos,
         "and goes there in the same tab");
  Expect(Key('W', kCtrl, kBefore) == 1 && !Has("example.org/other"), "Ctrl+W closes it");
  Expect(!Send("{\"do\":\"barReturn\"}") && !Send("{\"do\":\"perform\",\"title\":\"nonsense\"}"), "nothing without a bar, nor a command that isn't here");
  Expect(Key('S', kCtrl, kInterface) == 1 && Has("\"sidebar\":false"), "Ctrl+S hides the sidebar");
  Expect(Key('S', kCtrl, kAfter) == 1 && Has("\"sidebar\":true"), "and shows it");
  Expect(Key('2', kAlt, kAfter) == 1, "Alt+2 is the second space");
  Expect(Send("{\"do\":\"openSettings\"}") && Send("{\"do\":\"setSetting\",\"title\":\"commandBarCurrentSpaceOnly\",\"url\":\"off\"}") && Send("{\"do\":\"closeSettings\"}"), "Search only the current space's tabs is off");
  Expect(Key('T', kCtrl, kBefore) == 1 && Has("\"lead\":\"magnifyingglass\"") && Send("{\"do\":\"barQuery\",\"title\":\"sec\"}") && Has("\"title\":\"Second\",\"trailing\":\"Personal\"") && Has("\"space\":{\"emoji\":") && !Has("\"lead\":"),
         "from there the tab is offered with its space");
  Expect(Send("{\"do\":\"barClose\"}"), "closed again");
  Expect(Send("{\"do\":\"openSettings\"}") && Send("{\"do\":\"setSetting\",\"title\":\"commandBarCurrentSpaceOnly\",\"url\":\"on\"}") && Send("{\"do\":\"closeSettings\"}"), "and on again");
  Expect(Key('2', kAlt | kShift, kBefore) == 0 || Has("\"spaces\""), "Alt+Shift+2 moves a tab when there is one");
}

void Addresses() {
  // One word and a path is a search, until the word was entered as an address (TypedURL.typedHosts).
  const auto enter = [](const char* typed) { return Key('T', kCtrl, kBefore) == 1 && Send(std::string("{\"do\":\"barQuery\",\"title\":\"") + typed + "\"}") && Send("{\"do\":\"barReturn\"}"); };
  Expect(enter("wiki/docs") && !Has("\"url\":\"http://wiki/docs\"") && Key('W', kCtrl, kBefore) == 1, "wiki/docs is searched");
  Expect(enter("wiki/") && Has("\"url\":\"http://wiki/\"") && Key('W', kCtrl, kBefore) == 1, "wiki/ is an address");
  Expect(enter("wiki/docs") && Has("\"url\":\"http://wiki/docs\"") && Key('W', kCtrl, kBefore) == 1, "then so is wiki/docs");
  // A Quick Action in JavaScript (main writes it): Return waits for its answer.
  Expect(enter("hop there"), "a quick action's alias and a word");
  Until([] { return Has("\"url\":\"https://example.org/hop/there\""); }, "the script names the page");
  Expect(Key('W', kCtrl, kBefore) == 1, "closed");
}

// The id a list of the first space goes by, for moveItem.
std::string List(const std::string& name) {
  const size_t at = state.find("\"" + name + "List\":\"");
  Expect(at != std::string::npos, "a list's id");
  return state.substr(at + name.size() + 8, 36);
}
bool Act(const std::string& id, const std::string& name, const std::string& more = "") {
  return Send("{\"do\":\"act\",\"id\":\"" + id + "\",\"title\":\"" + name + "\"" + more + "}");
}

// The sidebar's menus and drops. Leaves the tabs and spaces as it found them, but for a folder "Papers" with "Menu" in it.
void Menus() {
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/menu?utm_source=x\",\"title\":\"Menu\"}"), "a tab to act on");
  const std::string tab = IdOf("Menu");
  orders.clear();
  Expect(Act(tab, "mailLink") && orders.find("mailto:?subject=") != std::string::npos && orders.find("example.com%2Fmenu\"") != std::string::npos, "or starts a message with it");
  Expect(Act(tab, "copyLink") && orders.find("example.com/menu\"") != std::string::npos, "copies the link without its trackers");
  Expect(Act(tab, "mute") && Has("\"muted\":true") && orders.find("\"mutePage\"") != std::string::npos, "mutes the tab and its page");
  Expect(Act(tab, "mute") && !Has("\"muted\":true") && orders.find("\"unmutePage\"") != std::string::npos, "and unmutes them");
  Expect(Act(tab, "rename") && Has("\"renaming\":\"" + tab + "\""), "asks for a name");
  Expect(Send("{\"do\":\"renameItem\",\"id\":\"" + tab + "\"}") && !Has("\"renaming\":\"") && Has("\"Menu\""), "Escape keeps the old one");

  const size_t space = state.find("\"focusedSpace\":\"");
  const std::string here = state.substr(space + 16, 36);
  Expect(Act(here, "newFolder") && Has("\"New Folder\""), "makes a folder");
  const std::string folder = IdOf("New Folder");
  Expect(Has("\"renaming\":\"" + folder + "\""), "and asks for its name");
  Expect(Send("{\"do\":\"renameItem\",\"id\":\"" + folder + "\",\"title\":\" Papers \"}") && Has("\"Papers\""), "named, trimmed");
  Expect(Send("{\"do\":\"takeKeys\"}"), "a name's field asks for the keys");
  Until([&] { return orders.find("focusInterface") != std::string::npos; }, "and gets them");
  Expect(Send("{\"do\":\"moveItem\",\"id\":\"" + tab + "\",\"url\":\"" + folder + "\",\"n\":0}") && In("pinned", "Menu"), "a tab dropped in it");
  Expect(Send("{\"do\":\"moveItem\",\"id\":\"" + tab + "\",\"url\":\"" + List("today") + "\",\"n\":0}") && In("today", "Menu"), "and out, by the list's id");
  Expect(Send("{\"do\":\"moveItem\",\"id\":\"" + tab + "\",\"url\":\"" + folder + "\",\"n\":0}"), "and in again");
  Expect(Act(folder, "newFolderInside"), "a folder in the folder");
  Expect(Act(IdOf("New Folder"), "deleteFolder") && !Has("\"New Folder\"") && !Has("\"renaming\":"), "deleted");
  Expect(!Act(tab, "deleteFolder") && !Act(folder, "archive") && !Act(folder, "nonsense"), "nothing a row's menu hasn't");
  // The space's menu (Shell+SpaceMenu.swift), from another space.
  Expect(Send("{\"do\":\"perform\",\"title\":\"previousSpace\"}"), "to the other space");
  const std::string second = state.substr(state.find("\"focusedSpace\":\"") + 16, 36);
  Expect(second != here && Has("\"header\":[[\"changeIcon\",\"rename\",\"editTheme\",\"setProfile\",\"defaultContainer\",\"searchEngine\"],[\"newFolder\",\"liveFolders\"],[\"export\"],[\"manageSpaces\"],[\"delete\"]]"),
         "a space's menu has the Mac's rows");
  Expect(Act(here, "dock.rename") && Has("\"focusedSpace\":\"" + here) && Has("\"title\":\"Rename “"), "from the dock Rename Space… opens the space, and asks in a dialog");
  Expect(!Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"\"}") && Send("{\"do\":\"dialog\",\"n\":0,\"title\":\" Atelier \"}") && Has("\"title\":\"Atelier\"") && !Has("\"Travail\""), "takes a name, trimmed");
  Expect(Act(here, "library.rename") && Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"Travail\"}") && Has("\"title\":\"Travail\""), "so does a card's in the Library");
  Expect(Act(here, "header.rename") && Has("\"renaming\":\"" + here) && Send("{\"do\":\"renameItem\",\"id\":\"" + here + "\"}"), "in its header it renames in place");
  Expect(Has("\"usual\":\"Default (Google)\"") && !Has("\"engine\":\""), "the usual engine at first");
  const std::string engine = "{\"do\":\"spaceEngine\",\"id\":\"" + here + "\"";
  const size_t duck = state.find("\",\"name\":\"DuckDuckGo\"");
  Expect(duck != std::string::npos, "with DuckDuckGo to pick");
  const size_t from = state.rfind('"', duck - 1) + 1;
  const std::string keyword = state.substr(from, duck - from);
  Expect(!Send(engine + ",\"title\":\"nonsense\"}") && Send(engine + ",\"title\":\"" + keyword + "\"}") && Has("\"engine\":\"" + keyword + "\""), "the space takes it");
  Expect(Send(engine + "}") && !Has("\"engine\":\""), "and gives it back");
  Expect(Send("{\"do\":\"createSpace\",\"title\":\"Passing\",\"emoji\":\"\"}"), "a space of three");
  const std::string passing = state.substr(state.find("\"focusedSpace\":\"") + 16, 36);
  Expect(Act(passing, "header.newFolder") && Send("{\"do\":\"renameItem\",\"id\":\"" + IdOf("New Folder") + "\",\"title\":\"Gone\"}"), "with a folder");
  Expect(!Act(passing, "header.export") && !Act(passing, "header.export", ",\"url\":\"" + passing + "\"") && Act(passing, "header.export", ",\"url\":\"" + here + "\""), "is exported into another");
  Expect(Has("\"focusedSpace\":\"" + here) && !Has(passing) && In("pinned", "Passing") && In("pinned", "Gone"), "where it is a folder, and no longer a space");
  Expect(Act(IdOf("Passing"), "deleteFolder") && !Has("\"Passing\""), "deleted");
  Expect(Act(here, "header.manageSpaces") && Has("\"page\":\"spaces\"") && Send("{\"do\":\"library\",\"title\":\"show\",\"url\":\"downloads\"}") && Send("{\"do\":\"library\",\"title\":\"leave\"}"), "Manage Spaces… opens the Library");
  Expect(!Act(here, "header.hideSpaceHeader") && !Act(here, "header.liveFolders") && !Act(here, "library.manageSpaces"), "nothing its menu hasn't");
  Expect(Act(here, "list.editTheme") && Has("\"theme\":{") && Send("{\"do\":\"closeTheme\"}"), "Edit Theme Color… opens the editor");
  const std::string set = "{\"do\":\"setProfile\",\"id\":\"" + here + "\"";
  Expect(Send("{\"do\":\"perform\",\"title\":\"changeProfile\"}") && Has("\"profileDialog\":{\"change\":true") && Has("not synced"), "Change Profile asks");
  Expect(Send("{\"do\":\"profileDialog\",\"on\":false}") && !Has("\"profileDialog\":"), "and is called off");
  Expect(!Send("{\"do\":\"newProfile\",\"title\":\"  \"}") && !Send(set + ",\"title\":\"" + tab + "\"}"), "no profile without a name, none that isn't there");
  Expect(!Has("\"profile\":\""), "every page is Default's until then");
  // An incognito window is of its space's profile, whose extensions it has.
  const auto incognito = [](const std::string& folder) {
    const std::string from = window;
    orders.clear();
    const bool asked = Send("{\"do\":\"perform\",\"title\":\"newIncognitoWindow\"}") && orders.find("newIncognitoWindow") != std::string::npos &&
                       orders.find("\"profile\":\"" + folder) != std::string::npos && NewWindow(true) == 1;
    cra_shell_window_closed(window.c_str());
    Turn(from);
    return asked;
  };
  Expect(incognito("Default"), "an incognito window is of the space's profile");
  Expect(Send("{\"do\":\"newProfile\",\"title\":\" Work \",\"ids\":[\"" + here + "\"]}") && Has("\"name\":\"Work\"") && Has("\"profile\":\"Profile "),
         "a new profile, and its space's pages load in its folder");
  Expect(incognito("Profile "), "and so is an incognito window opened from it");
  Expect(Send(set + "}") && !Has("\"profile\":\"") && Has("\"name\":\"Work\""), "back on Default, the profile is kept");
  Expect(!Act(tab, "moveToSpace") && !Act(tab, "moveToSpace", ",\"url\":\"" + tab + "\""), "moves to a space only");
}


// The bar's rows of Chromium's history: asked of the engine, and its answer listed.
void History() {
  orders.clear();
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Send("{\"do\":\"barQuery\",\"title\":\"zebra\",\"on\":true}"), "a word is typed");
  Settle();
  const size_t at = orders.find("\"do\":\"searchHistory\",\"id\":\"");
  Expect(at != std::string::npos && orders.find("\"text\":\"zebra\"", at) != std::string::npos, "the engine is asked");
  const std::string id = orders.substr(at + 27, 36);
  const std::string found = "\"rows\":[{\"url\":\"https://animals.example/zebra\",\"title\":\"Zebra facts\",\"visitCount\":3,"
                            "\"typedCount\":0,\"lastVisit\":1790000000.5}]}";
  Expect(!Send("{\"do\":\"historyFound\",\"id\":\"" + IdOf("Second") + "\"," + found), "an old answer is dropped");
  Expect(Send("{\"do\":\"historyFound\",\"id\":\"" + id + "\"," + found), "the engine answers");
  Settle();
  Expect(Has("\"Zebra facts\"") && Has("https://animals.example/zebra"), "and the page is a row");
  Expect(Send("{\"do\":\"barClose\"}") && !Has("\"bar\":{"), "closed");
}


// Settings ▸ Profiles: each its own engine, folder, languages and spelling, from the engine and back to it.
void Profiles(const std::string& engines) {
  const auto value = [](const char* row) {
    size_t at = state.find(std::string("\"id\":\"") + row + "\"", state.find("\"sections\":"));
    // Its options come first, with values of their own.
    if (const std::string options = "\"options\":["; state.compare(state.find(',', at) + 1, options.size(), options) == 0) {
      at = state.find(']', at);
    }
    at = state.find("\"value\":\"", at);
    return state.substr(at + 9, state.find('"', at + 9) - at - 9);
  };
  const auto profile = [](const std::string& title, const std::string& id, const std::string& rest = "") {
    return Send("{\"do\":\"profile\",\"title\":\"" + title + "\"" + (id.empty() ? "" : ",\"id\":\"" + id + "\"") + rest + "}");
  };
  const auto set = [](const char* row, const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"") + row + "\",\"url\":\"" + to + "\"}"); };
  Expect(Send("{\"do\":\"newProfile\",\"title\":\"Studio\"}") && Has("\"count\":\"0 Spaces\""), "a profile no space uses is listed");
  const size_t list = state.find("\"list\":[{\"count\"");
  const std::string row = state.substr(0, state.find("\"name\":\"Studio\"", list)), id = row.substr(row.rfind("\"id\":\"") + 6, 36), folder = "Profile " + id;
  orders.clear();
  Expect(profile("choose", id) && Has("\"chosen\":\"" + id + "\"") && orders.find("loadProfile") != std::string::npos && orders.find(folder) != std::string::npos, "the one chosen loads");
  orders.clear();
  Expect(Send("{\"do\":\"searchEngines\",\"profile\":\"" + folder + "\",\"on\":false,\"back\":true,\"title\":\"google.com\"," + engines + "}") && value("searchEngine") == "google.com", "with its own engine");
  Expect(set("searchEngine", "duckduckgo.com") && value("searchEngine") == "duckduckgo.com" && orders.find("\"title\":\"" + folder + "\"") != std::string::npos, "picked for it");
  orders.clear();
  Expect(Send("{\"do\":\"profileSettings\",\"profile\":\"" + folder + "\",\"languages\":\"da,en\",\"on\":false}") && Has("Danish, English") && value("spellCheck") == "off", "its languages and spelling are Chromium's");
  Expect(orders.find("setProfileName") != std::string::npos && orders.find("Studio") != std::string::npos && orders.find("setDownloads") != std::string::npos, "which learns its name and folder");
  Expect(!set("spellCheck", "on") && !set("languages", ""), "no space to open them in");
  orders.clear();
  Expect(set("downloadLocation", "ask") && value("downloadLocation") == "ask" && orders.find("\"n\":1") != std::string::npos, "it asks where to save");
  Expect(set("downloadLocation", "other") && orders.find("pickFolder") != std::string::npos && orders.find("downloads " + id) != std::string::npos, "or a folder is picked");
  orders.clear();
  Expect(Send("{\"do\":\"folderPicked\",\"title\":\"downloads " + id + "\",\"path\":\"/tmp\"}") && value("downloadLocation") == "folder" && Has("\"title\":\"tmp\"") &&
             orders.find("\"text\":\"/tmp\"") != std::string::npos, "where its downloads go");
  Expect(set("autoArchive", "never") && value("autoArchive") == "never" && set("newDocuments", "googleDoc") && value("newDocuments") == "googleDoc", "its timer and documents");
  Expect(profile("choose", "") && value("autoArchive") != "never" && value("downloadLocation") == "folder" && !Has("\"title\":\"tmp\"") && value("newDocuments") == "none", "are not Default's");
  Expect(profile("rename", id) && Has("Rename your Profile") && Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"Atelier\"}") && Has("\"name\":\"Atelier\"") && !Has("\"name\":\"Studio\""), "it is renamed");
  Expect(!profile("delete", "") && !profile("page", "", ",\"url\":\"https://example.com\""), "Default stays, and only its own pages open");
  Expect(profile("delete", id) && Has("Delete “Atelier”?") && Send("{\"do\":\"dialog\",\"n\":0}") && !Has("\"name\":\"Atelier\""), "it is deleted");
  Expect(profile("page", "", ",\"url\":\"chrome://settings/privacy\"") && !Has("\"settings\":{") && Has("\"url\":\"chrome://settings/privacy\""), "a page of Chromium's opens in a tab");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"profiles\"}") && profile("page", "", ",\"url\":\"chrome://settings/privacy\"") &&
             state.find("chrome://settings/privacy") == state.rfind("chrome://settings/privacy"), "once");
}

void Settings() {
  Expect(Key(0xBC, kCtrl, kBefore) == 0 && Key(0xBC, kCtrl, kAfter) == 1 && Has("\"settings\":{") && Has("\"tab\":\"general\"") && Has("\"openAtLogin\"") && orders.find("defaultBrowser") != std::string::npos, "Ctrl+, opens Settings");
  Expect(Has("\"button\":\"Make Default\"") && Send("{\"do\":\"defaultBrowser\",\"on\":true}") && Has("\"note\":\"Default\""), "which says whether Cra opens links");
  const auto login = [](const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"openAtLogin\",\"url\":\"") + to + "\"}"); };
  const bool was = OpensAtLogin();
  Expect(login(was ? "off" : "on") && OpensAtLogin() != was && login(was ? "on" : "off") && OpensAtLogin() == was && !login("maybe"), "and has it open at login or not");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"about\"}") && Has("\"tab\":\"system\"") && Has("\"warnBeforeQuitting\""), "System has its page");
  const auto set = [](const std::string& what, const std::string& to) { return Send("{\"do\":\"setSetting\",\"title\":\"" + what + "\",\"url\":\"" + to + "\"}"); };
  Expect(!Has("\"newTabBelow\"") && set("newTabButtonAtTop", "off") && Has("\"newTabBelow\":true") && set("newTabButtonAtTop", "on") && !Has("\"newTabBelow\""), "the New Tab row goes under the tabs");
  Expect(set("favoritesPerRow", "6") && Has("\"favoritesPerRow\":6,") && set("favoritesPerRow", "4") && !Has("\"favoritesPerRow\":4,"), "more favorites in a row");
  Expect(set("spaceHeader", "never") && Has("\"headerHidden\":true") && set("spaceHeader", "always") && !Has("\"headerHidden\"") && !set("spaceHeader", "maybe"), "the space's header, or none");
  Expect(set("sharedFavorites", "on") && set("sharedFavorites", "off") && !set("sharedFavorites", "maybe"), "favorites shared and back");
  // A closed folder keeps its loaded tabs in sight.
  const std::string papers = IdOf("Papers"), menu = IdOf("Menu"), page = "\"id\":\"" + menu + "\"";
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + IdOf("First") + "\"}"), "from another tab");
  if (state.find("\"expanded\":true") == std::string::npos) Send("{\"do\":\"toggleFolder\",\"id\":\"" + papers + "\"}");
  Expect(Send("{\"do\":\"toggleFolder\",\"id\":\"" + papers + "\"}") && Send("{\"do\":\"pageCommitted\"," + page + ",\"url\":\"https://example.com/menu\"}") && !Has("\"peeked\":["), "a closed folder shows none of its tabs");
  Expect(set("showLoadedTabsInClosedFolders", "on") && Has("\"peeked\":["), "but the loaded ones when asked");
  Expect(Send("{\"do\":\"pageGone\"," + page + "}") && !Has("\"peeked\":["), "until their page goes");
  Expect(set("showLoadedTabsInClosedFolders", "off") && Send("{\"do\":\"toggleFolder\",\"id\":\"" + papers + "\"}") && Send("{\"do\":\"selectTab\",\"id\":\"" + menu + "\"}"), "and as it was");
  Expect(!Has("\"besideLeaves\"") && set("libraryClickBesideCloses", "on") && Send("{\"do\":\"library\",\"title\":\"open\"}") && Has("\"besideLeaves\":true") &&
             Send("{\"do\":\"library\",\"title\":\"leave\"}") && set("libraryClickBesideCloses", "off"), "a press beside the Library leaves it");
  // A renamed pinned tab, once browsed away from the page it is pinned to.
  const std::string first = IdOf("First");
  const auto at = [&](const char* url, const char* title) { return Send("{\"do\":\"pageChanged\",\"id\":\"" + first + "\",\"url\":\"" + url + "\",\"title\":\"" + title + "\"}"); };
  Expect(Send("{\"do\":\"renameItem\",\"id\":\"" + first + "\",\"title\":\"Mine\"}") && at("https://example.com/away", "Elsewhere there") && Has("\"title\":\"Mine\"") && !Has("\"title\":\"Elsewhere there\""), "a renamed tab keeps its name");
  Expect(set("renamedPinnedTabsShowPage", "on") && Has("\"title\":\"Elsewhere there\"") && set("renamedPinnedTabsShowPage", "off") && Has("\"title\":\"Mine\""), "or shows the page's title away from its own");
  Expect(at("https://example.com/a", "First") && Send("{\"do\":\"renameItem\",\"id\":\"" + first + "\",\"title\":\"\"}") && Has("\"title\":\"First\""), "until it is as it was");
  Expect(set("loadPinnedTabsOnLaunch", "on"), "pinned tabs load at the next launch");
  // The search over them.
  Expect(Send("{\"do\":\"settingsSearch\",\"title\":\"favourites per\"}") && Has("\"found\":[{") && Has("\"trail\":\"Design ▸ Sidebar ▸ Favorites\""), "the search finds a row");
  Expect(!Send("{\"do\":\"settingsSearch\",\"title\":\"favourites per\",\"n\":9}") && Send("{\"do\":\"settingsSearch\",\"title\":\"favourites per\",\"n\":0}") &&
             Has("\"page\":\"sidebar\"") && Has("\"lit\":{\"n\":1,\"row\":\"favoritesPerRow\"}") && !Has("\"found\""), "and goes to it");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"profiles\"}") && Has("\"searchEngine\""), "an engine is a profile's own");
  const auto engine = [](const char* name, const char* keyword, const char* url, int built_in) {
    return std::string("{\"id\":1,\"name\":\"") + name + "\",\"keyword\":\"" + keyword + "\",\"url\":\"" + url +
           "\",\"suggest\":\"\",\"icon\":\"\",\"prepopulated\":" + std::to_string(built_in) + ",\"replaceable\":true,\"active\":1,\"starter\":0,\"guid\":\"g-" + keyword + "\"}";
  };
  const std::string engines = "\"engines\":[" + engine("Google", "google.com", "https://www.google.com/search?q={searchTerms}", 1) + "," +
                              engine("DuckDuckGo", "duckduckgo.com", "https://duckduckgo.com/?q={searchTerms}", 92) + "," + engine("Wiki", "w", "https://en.wikipedia.org/w/?search={searchTerms}", 0) + "]";
  Expect(Send("{\"do\":\"searchEngines\",\"on\":false,\"back\":false,\"title\":\"google.com\"," + engines + "}") && Has("\"value\":\"google.com\"") && Has("DuckDuckGo"),
         "Chrome's engines are the choices");
  orders.clear();
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"searchEngine\",\"url\":\"duckduckgo.com\"}") && Has("\"value\":\"duckduckgo.com\"") &&
             orders.find("setSearchEngine") != std::string::npos && orders.find("g-duckduckgo.com") != std::string::npos,
         "chooses an engine");
  Expect(Send("{\"do\":\"engine\",\"title\":\"add\",\"url\":\"https://dict.example/find?w=%s\"}") && Has("\"address\":\"https://dict.example/find?w=%s\"") && Has("\"taken\":1"), "adds one of its own");
  Expect(Send("{\"do\":\"engine\",\"title\":\"add\",\"url\":\"https://dict.example/find?w=%s\"}") && Has("has this address already") && !Has("\"taken\":2"), "once");
  Expect(!Send("{\"do\":\"engine\",\"title\":\"add\",\"url\":\"https://dict.example/\"}"), "with a place for the words");
  const size_t list = state.find("\"list\":[");
  const std::string own = state.substr(state.find("\"id\":\"", list) + 6, 36);
  Expect(Send("{\"do\":\"engine\",\"title\":\"edit\",\"id\":\"" + own + "\",\"name\":\"Dictionary\",\"keyword\":\"w\"}") && Has("uses this keyword already"), "not with another's keyword");
  Expect(Send("{\"do\":\"engine\",\"title\":\"edit\",\"id\":\"" + own + "\",\"name\":\"Dictionary\",\"keyword\":\"dict\"}") && Has("\"keyword\":\"dict\""), "changes its name and keyword");
  Expect(Send("{\"do\":\"searchEngines\",\"on\":false,\"back\":true,\"title\":\"google.com\",\"url\":\"abcdef\",\"name\":\"Takeover\"," + engines + "}"), "an extension sets the engine");
  orders.clear();
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"searchEngine\",\"url\":\"dict\"}") && Has("\"blocked\":{") && Has("Takeover") && Has("\"value\":\"google.com\"") && orders.empty(), "which is asked about first");
  Expect(Send("{\"do\":\"engine\",\"title\":\"turnOff\"}") && orders.find("turnOffExtension") != std::string::npos && Has("\"value\":\"dict\"") && !Has("\"blocked\":{"), "then turned off");
  // The sites Tab searches by themselves, each with an address that can be changed (Discussion #2190).
  Expect(Has(R"({"address":"https://www.youtube.com/results?search_query=%s","host":"youtube.com","name":"YouTube"})"), "the sites Tab searches");
  Expect(Send(R"({"do":"engine","title":"site","url":"https://tube.example/find?q=%s","keyword":"youtube.com"})") && Has(R"({"address":"https://tube.example/find?q=%s","changed":true,"host":"youtube.com","name":"YouTube"})") && Has("\"taken\":3"), "one changed");
  Expect(Send(R"({"do":"engine","title":"site","url":"https://tube.example/","keyword":"youtube.com"})") && Has("\"problem\":") && !Has("\"taken\":4"), "not without a place for the words");
  Expect(!Send(R"({"do":"engine","title":"site","url":"https://a.example/?q=%s","keyword":"nowhere.example"})"), "nor one there isn't");
  Expect(Send(R"({"do":"engine","title":"siteReset","keyword":"youtube.com"})") && !Has("tube.example/find"), "and back");
  Expect(Send("{\"do\":\"engine\",\"title\":\"remove\",\"id\":\"" + own + "\"}") && !Has("\"address\":\"https://dict.example"), "and removed");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"searchEngine\",\"url\":\"duckduckgo.com\"}"), "back to another");
  Expect(!Send("{\"do\":\"setSetting\",\"title\":\"searchEngine\",\"url\":\"altavista\"}"), "of those there are");
  Profiles(engines);
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"shortcuts\"}") && Has("\"Ctrl+Shift+T\""), "Shortcuts lists this keyboard's keys");
  Expect(Has("\"detail\":\"Bring back the tab you closed last.\""), "and says what each command does");
  Expect(Send("{\"do\":\"setShortcut\",\"title\":\"pinTab\",\"n\":81,\"x\":3}") && Has("\"Ctrl+Alt+Q\""), "one is recorded");
  Expect(!Send("{\"do\":\"setShortcut\",\"title\":\"pinTab\",\"n\":81,\"x\":0}"), "not a key that types");
  Expect(!Has("\"conflict\":") && Send("{\"do\":\"setShortcut\",\"title\":\"muteTab\",\"n\":81,\"x\":3}") && Has("Ctrl+Alt+Q is already in use by \u201c"), "one another command has says whose it is");
  Expect(Send("{\"do\":\"resetShortcut\",\"title\":\"muteTab\"}") && !Has("\"conflict\":"), "until it has its own again");
  Expect(Send("{\"do\":\"closeSettings\"}") && !Has("\"settings\":{"), "and closes");
}


std::string Selected() {
  const size_t space = state.find("\"id\":\"" + state.substr(state.find("\"focusedSpace\":\"") + 16, 36) + "\"");
  const size_t at = state.find("\"selectedTab\":\"", space);
  return at == std::string::npos ? "" : state.substr(at + 15, 36);
}

// Edit Theme Color…: shown at once, written as it closes.
void Theme() {
  const std::string space = state.substr(state.find("\"focusedSpace\":\"") + 16, 36);
  Expect(!Send(R"({"do":"theme","title":"swatch","n":7})"), "no editor, nothing to change");
  Expect(Send(R"({"do":"openTheme","id":")" + space + "\"}") && Has("\"theme\":{"), "the editor opens");
  Expect(Send(R"({"do":"theme","title":"page","n":0})") && Send(R"({"do":"theme","title":"swatch","n":7})") && Has("\"hex\":\"#6CBAD9\""), "a swatch");
  Expect(Send(R"({"do":"theme","title":"appearance","url":"dark"})") && Has("\"light\":false") && Has("\"forcedDark\":true"), "the moon");
  Expect(Send(R"({"do":"theme","title":"hex","url":"#102030"})") && Has("\"hex\":\"#102030\"") && Has("\"dark\":true"), "a code");
  Expect(!Send(R"({"do":"theme","title":"hex","url":"nope"})"), "not a colour");
  Expect(Send(R"({"do":"theme","title":"turn","x":0.5})") && Has("\"blend\":\"hard-light\""), "the dial");
  Expect(Send(R"({"do":"closeTheme"})") && !Has("\"theme\":{") && Has("\"blend\":\"hard-light\""), "closed, the theme kept");
  Expect(Send(R"({"do":"perform","title":"appearanceAutomatic"})") && !Has("\"forcedDark\""), "back to the system's");
}

void Permissions() {
  const std::string tab = Selected();
  Expect(!Send(R"({"do":"permissionAsked","n":7,"id":"00000000-0000-0000-0000-000000000000","url":"https://a.example/","x":4})"), "no tab of ours");
  Expect(Send(R"({"do":"permissionAsked","n":7,"id":")" + tab + R"(","url":"https://a.example/","x":4})") &&
             Has("\"question\":\"Allow a.example to access your location?\""), "a page asks");
  orders.clear();
  Expect(Send(R"({"do":"permission","n":7,"on":true})") && orders == R"({"run":{"do":"allowPermission","n":7}})" && !Has("\"permission\":{"), "Allow");
  Expect(!Send(R"({"do":"permission","n":7,"on":false})"), "answered once");
  Expect(Send(R"({"do":"permissionAsked","n":8,"id":")" + tab + R"(","url":"https://a.example/","x":8})") && Has("\"permission\":{"), "asks again");
  Expect(Send(R"({"do":"permissionWithdrawn","n":8})") && !Has("\"permission\":{"), "and gives up");
}

// CRA_TEST_DOWNLOADS_DIR is the folder (scripts/test-desktop-shell.sh).
void Downloads() {
  const std::string folder = std::getenv("CRA_TEST_DOWNLOADS_DIR");
  const auto report = [&](const std::string& state, const std::string& received) {
    return Send(R"({"do":"download","n":3,"title":"cra.zip","url":"https://a.example/cra.zip","path":")" + folder + R"(/cra.zip","state":")" + state + R"(","x":)" + received + R"(,"y":2000})");
  };
  Expect(report("running", "500") && Has("\"downloads\":{\"progress\":0.25}"), "a download runs, its list closed");
  Expect(Has(R"("bin":{"n":3,"name":"cra.zip","running":true})"), "and stands on the Library button");
  Expect(Send(R"({"do":"downloadsOpen","on":true})") && Has("\"line\":\"0.5/2.0 KB\"") && Has("\"picture\":\"badge\""), "the list opens");
  Until([] { return Has("\"name\":\"other.txt\""); }, "with the folder's other files");
  Until([] { return Has("\"cloud\":true") && Has("\"name\":\"in the cloud.exe\""); }, "one of a cloud's is not to be opened");
  orders.clear();
  Expect(Send(R"({"do":"downloadAct","title":"cancel","url":"live-3"})") && orders == R"({"run":{"do":"cancelDownload","n":3}})", "cancels");
  Expect(!Send(R"({"do":"downloadAct","title":"open","url":"live-3"})"), "nothing to open yet");
  std::ofstream(folder + "/cra.zip") << "cra";
  Expect(report("complete", "2000") && !Has("\"progress\"") && Has("\"line\":\"1 second ago\""), "lands");
  Expect(Has(R"("bin":{"n":3,"name":"cra.zip","row":")") && Has("\"running\":false"), "on the button too, its row known while the list is open");
  std::ofstream(folder + "/Site.url") << "[InternetShortcut]\r\nURL=https://from-a-link.example/\r\n";
  std::ofstream(folder + "/page.html") << "<p>page";
  Expect(Send(R"({"do":"downloadsOpen","on":false})") && Has("\"downloads\":{}") && !Has("\"bin\":{"), "closes, and what was seen there is off the button");
  Expect(Send(R"({"do":"downloadsOpen","on":true})"), "opens again");
  Until([] { return Has("\"name\":\"Site.url\"") && Has("\"name\":\"page.html\""); }, "with what came since");
  const auto open = [](const std::string& name) {
    const size_t at = state.rfind("\"id\":\"", state.find("\"name\":\"" + name + "\"")) + 6;
    return Send("{\"do\":\"downloadAct\",\"title\":\"open\",\"url\":\"" + state.substr(at, state.find('"', at) - at) + "\"}");
  };
  orders.clear();
  Expect(open("page.html") && Has("page.html\",\"") && orders.find("openFile") == std::string::npos, "a page opens here, not in the default browser");
  Expect(open("Site.url"), "a link's file");
  Until([] { return Has("https://from-a-link.example/"); }, "goes where it points, here as well");
  Expect(orders.find("openFile") == std::string::npos, "and nowhere else");
  // Renamed from its row, its card, and back.
  const auto row = [](const std::string& name) {
    const size_t at = state.rfind("\"id\":\"", state.find("\"name\":\"" + name + "\"")) + 6;
    return state.substr(at, state.find('"', at) - at);
  };
  const auto rename = [&](const std::string& name, const std::string& to) {
    return Send("{\"do\":\"downloadAct\",\"title\":\"rename\",\"url\":\"" + row(name) + "\"}") && Has("\"dialog\":{") && Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"" + to + "\"}");
  };
  Expect(rename("cra.zip", "renamed") && std::filesystem::exists(folder + "/renamed.zip") && !std::filesystem::exists(folder + "/cra.zip"), "a file is renamed, its ending kept");
  Expect(Has("\"name\":\"renamed.zip\"") && Has("\"new\":\"renamed.zip\"") && Has("\"old\":\"cra.zip\""), "its row and its card say so");
  const auto card = [&](const std::string& what) {
    const size_t at = state.find("\"n\":", state.find("\"renamed\":{")) + 4;
    return Send("{\"do\":\"downloadRenamed\",\"title\":\"" + what + "\",\"n\":" + state.substr(at, state.find_first_of(",}", at) - at) + "}");
  };
  Expect(card("undo") && std::filesystem::exists(folder + "/cra.zip") && !Has("\"renamed\":{\"") && Has("\"name\":\"cra.zip\""), "and takes it back");
  std::ofstream(folder + "/taken.zip") << "mine";
  Expect(rename("cra.zip", "taken") && Has("already exists") && std::filesystem::file_size(folder + "/taken.zip") == 4 && std::filesystem::exists(folder + "/cra.zip"), "never over another file");
  std::filesystem::remove(folder + "/taken.zip");
  orders.clear();
  Expect(Send("{\"do\":\"downloadAct\",\"title\":\"drag\",\"url\":\"" + row("cra.zip") + "\"}") && orders == R"({"run":{"do":"dragFile","text":")" + folder + R"(/cra.zip"}})", "it goes out with the pointer");
  Expect(Send(R"({"do":"downloadStarted","x":40,"y":50})") && Has(R"("flight":{)") && Has(R"("x":40)"), "a new one is thrown from the pointer");
  // A screenshot of the day is in the list with Media on, with its picture.
  const std::string shots = folder + "/../shots";
  std::filesystem::create_directory(shots);
  setenv("CRA_TEST_SCREENSHOT_DIR", shots.c_str(), 1);
  std::ofstream(shots + "/Shot.png") << "p";
  const auto reopen = [] { return Send(R"({"do":"downloadsOpen","on":false})") && Send(R"({"do":"downloadsOpen","on":true})"); };
  Expect(reopen() && !Has("Shot.png"), "no screenshot while Media is off");
  Expect(Send(R"({"do":"library","title":"mediaOn","on":true})") && reopen(), "Media on");
  Until([] { return Has("\"name\":\"Shot.png\"") && Has("\"stamp\":"); }, "a fresh screenshot comes");
  Expect(orders.find("\"do\":\"mediaFiles\"") != std::string::npos && orders.rfind("/Shot.png") != std::string::npos, "the engine may draw it");
  Expect(Send("{\"do\":\"downloadAct\",\"title\":\"hide\",\"url\":\"" + row("Shot.png") + "\"}") && !Has("\"name\":\"Shot.png\""), "hidden, it goes");
  Expect(Send(R"({"do":"library","title":"mediaOn","on":false})"), "Media off");
  unsetenv("CRA_TEST_SCREENSHOT_DIR");
  std::filesystem::remove_all(shots);
  std::remove((folder + "/Site.url").c_str());
  std::remove((folder + "/page.html").c_str());
  Expect(Send(R"({"do":"downloadsOpen","on":false})"), "closes");
  Until([] { return Has("\"downloads\":{}"); }, "with nothing left in flight");
}

void Library() {
  auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"library\",\"title\":\"" + title + "\"" + more + "}"); };
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://archived.example/x\",\"title\":\"Kept\"}"), "a tab to archive");
  const std::string tab = IdOf("Kept");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}"), "and closed");
  Expect(Key('L', 5, 1) == 1 && Has("\"page\":\"downloads\""), "Ctrl+Shift+L opens the Library on its downloads");
  Expect(act("show", ",\"url\":\"archive\"") && Has("\"day\":\"Today\"") && Has("\"title\":\"Kept\""), "the archive has the closed tab");
  Expect(!act("show", ",\"url\":\"nonsense\"") && !act("nonsense"), "nothing this app hasn't");
  Expect(act("search", ",\"url\":\"nowhere\"") && Has("\"No matches\"") && !Has("\"title\":\"Kept\""), "a search narrows it");
  Expect(act("search", ",\"url\":\"ARCHIVED.ex\"") && Has("\"title\":\"Kept\""), "by address too");
  Expect(act("search", ",\"url\":\"\"") && act("filter", ",\"on\":true") && Has("\"Filter Archived Tabs\""), "the filter opens");
  Expect(act("chip", ",\"url\":\"auto\"") && Has("\"filterActive\":true") && !Has("\"title\":\"Kept\""), "and narrows it");
  Expect(act("chip", ",\"url\":\"auto\"") && act("filter", ",\"on\":false") && Has("\"title\":\"Kept\""), "until picked again");
  Expect(act("copyLink", ",\"id\":\"" + tab + "\"") && orders.find("https://archived.example/x") != std::string::npos, "copies its link");
  Expect(act("restore", ",\"id\":\"" + tab + "\"") && Has("Click to view.") && Has("\"page\":\"archive\"") && In("today", "Kept"), "restores it, the Library still there");
  Expect(!Has("\"selectedTab\":\"" + tab + "\""), "without going to it");
  Expect(act("view", ",\"id\":\"" + tab + "\"") && !Has("\"library\":{") && Has("\"selectedTab\":\"" + tab + "\""), "the toast goes to it");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}") && act("open") && Has("\"page\":\"archive\""), "the button comes back on the last page");
  Expect(act("remove", ",\"id\":\"" + tab + "\"") && !Has("\"title\":\"Kept\""), "removes it for good");
  Expect(Key('J', 5, 1) == 1 && Has("\"page\":\"downloads\"") && Key('J', 5, 1) == 1 && !Has("\"library\":{"), "Ctrl+Shift+J goes to the downloads, then leaves");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sidebar\":false") && act("open") && Has("\"sidebar\":true") && Has("\"fromHidden\":true"), "it docks over a hidden sidebar");
  Expect(act("leave") && Has("\"sidebar\":false") && act("open") && Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sidebar\":true") && !Has("\"library\":{"),
         "which is hidden again as it leaves, and stays when asked for");
}

// Library > Media: nothing read before Show Media, then the folders ticked, off the main thread.
void Media() {
  auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"library\",\"title\":\"" + title + "\"" + more + "}"); };
  const std::string folder = std::getenv("CRA_TEST_DOWNLOADS_DIR"), picture = folder + "/Sunset.PNG", film = folder + "/film.mp4";
  std::ofstream(picture) << "p";
  std::ofstream(film) << "f";
  const auto of = [&](const std::string& path) { return ",\"url\":\"" + path + "\""; };
  Expect(Send("{\"do\":\"perform\",\"title\":\"viewMedia\"}") && Has("\"page\":\"media\"") && Has("\"enabled\":false") && !Has("Sunset") && !Has("\"empty\":{"), "View Media shows its page, which reads nothing yet");
  Expect(!act("mediaCopy", of(picture)), "nor gives anything");
  for (const char* other : {"documents", "desktop", "screenshots", "captures"}) Expect(act("mediaFolder", ",\"url\":\"" + std::string(other) + "\""), "a folder is unticked");
  Expect(!act("mediaFolder", ",\"url\":\"music\""), "none there isn't");
  Expect(Has(R"({"id":"desktop","on":false,"title":"Desktop"})") && Has(R"({"id":"downloads","on":true,"title":"Downloads"})"), "the menu's ticks");
  Expect(act("mediaOn", ",\"on\":true") && Has("\"enabled\":true"), "Show Media");
  Until([] { return Has("\"name\":\"Sunset.PNG\""); }, "the pictures come");
  Expect(Has("\"name\":\"film.mp4\"") && Has("\"video\":true") && Has("\"age\":\"Just now\"") && !Has("\"name\":\"other.txt\""), "and the videos, nothing else");
  Expect(act("search", ",\"url\":\"SUN\"") && Has("Sunset.PNG") && !Has("film.mp4"), "a search narrows them at once");
  Expect(act("search", ",\"url\":\"nothing\"") && Has("\"No matches\"") && act("search", ",\"url\":\"\""), "to none");
  Until([] { return Has("film.mp4"); }, "and back");
  Expect(orders.rfind(R"({"run":{"do":"mediaFolders","text":"[\")" + folder + R"(\"]"}})") != std::string::npos, "the engine may give that folder's alone");
  orders.clear();
  Expect(act("mediaOpen", of(picture)) && orders == "{\"run\":{\"do\":\"openFile\",\"text\":\"" + picture + "\"}}", "opens one in its app");
  orders.clear();
  Expect(act("mediaCopy", of(picture)) && act("mediaShow", of(film)) && orders.find("copyFile") != std::string::npos && orders.find("showFile") != std::string::npos, "copies, shows");
  Expect(act("mediaDrag", of(film)) && orders.find("\"dragFile\",\"text\":\"" + film) != std::string::npos && !act("mediaDrag", of("/etc/passwd")), "takes one along with the pointer");
  Expect(!act("mediaOpen", of(folder + "/other.txt")) && !act("mediaHide", of("/etc/passwd")), "only what is there");
  Expect(act("mediaHide", of(film)) && !Has("film.mp4"), "hides one");
  Until([] { return Has("Sunset.PNG"); }, "alone");
  Expect(act("mediaFolder", ",\"url\":\"downloads\""), "with no folder");
  Until([] { return Has("you show appear here."); }, "there is nothing here yet");
  for (const char* each : {"documents", "desktop", "screenshots", "downloads"}) Expect(act("mediaFolder", ",\"url\":\"" + std::string(each) + "\""), "all ticked again");
  Expect(act("mediaOn", ",\"on\":false") && Has("\"enabled\":false") && orders.find(R"({"do":"mediaFolders","text":"[]"})") != std::string::npos && !Has("\"empty\":{") && act("leave") && !Has("\"library\":{"), "Hide Media");
  std::filesystem::remove(picture);
  std::filesystem::remove(film);
}

// Boosts: the Mac's store and editor, on a page the engine shows. What a script gives comes back with its number.
void Boosts() {
  const auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"boost\",\"title\":\"" + title + "\"" + more + "}"); };
  const auto text = [](const std::string& t) { return ",\"url\":\"" + t + "\""; };
  const auto ordered = [](const std::string& what) { return orders.find(what) != std::string::npos; };
  const auto of = [](const std::string& id) { return ",\"id\":\"" + id + "\""; };
  // By the number the last look at `what` was asked with.
  const auto answer = [&](const std::string& page, const std::string& what, const std::string& said) {
    const size_t look = orders.rfind("return String(" + what);
    if (look == std::string::npos) return false;
    const size_t at = orders.find("\"title\":\"", look);
    const std::string n = orders.substr(at + 9, orders.find('"', at + 9) - at - 9);
    const std::string found = "{\"do\":\"evaluated\",\"id\":\"" + page + "\",\"title\":\"" + n + "\"";
    return Send(found + ",\"text\":\"" + said + "\"}") && !Send(found + "}");
  };
  Expect(Send("{\"do\":\"openTab\",\"url\":\"chrome://version\",\"title\":\"Version\"}") && Send("{\"do\":\"perform\",\"title\":\"newBoost\"}") && Has("Boosts Work on Websites") && !Has("\"boost\":{"), "only a website takes one");
  Expect(Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"canBoost\":false") && Has(R"({"action":"","title":"New Boost…"})") && Send("{\"do\":\"siteControls\",\"on\":false}"), "the site's menu says so");
  const std::string version = IdOf("Version");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + version + "\"}"), "closed");

  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://www.boosted.example/a\",\"title\":\"Boosted\"}"), "a site");
  const std::string page = IdOf("Boosted");
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + page + "\",\"url\":\"https://www.boosted.example/a\"}"), "whose page is there");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newBoost\"}") && Has("\"boost\":{\"editor\":{") && Has("\"name\":\"My Boost\"") && Has("\"canUndo\":false"), "New Boost opens its editor");
  Expect(act("close") && !Has("\"boost\":{") && Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"boosts\":[]") && Has("\"canBoost\":true"), "closed untouched, it is gone");
  Expect(Send("{\"do\":\"siteAct\",\"title\":\"newBoost\"}") && Has("\"boost\":{\"editor\":{") && !Has("\"siteControls\":{"), "from the Site Control Center too");
  orders.clear();
  Expect(act("size", ",\"n\":5") && ordered("html { zoom: 1.5 !important; }") && ordered("__craBoost") && ordered(page), "an edit shows on the page at once");
  Expect(Has("\"canUndo\":true") && Has("\"boosted\":true"), "and lights the address's button");
  Expect(act("contrast", ",\"x\":80") && ordered("contrast(1.16"), "a filter");
  Until([&] { return ordered("return String(window.__craAnswer"); }, "looks at the page's background");
  Expect(answer(page, "window.__craAnswer", "yes"), "which has none");
  Until([&] { return ordered("background-color: Canvas"); }, "and gets one");
  Expect(act("undo") && Has("\"contrast\":50") && !act("contrast", ",\"x\":300") && !act("nonsense"), "steps back");
  Expect(!ordered("\"do\":\"boostTint\",\"id\":\"" + page + "\",\"text\":\"0") && act("press", ",\"x\":0,\"y\":28") && act("release") && Has("\"tinted\":true") &&
         ordered("\"do\":\"boostTint\",\"id\":\"" + page + "\",\"text\":\"0") && !ordered("sepia("), "the wheel tints, in the engine");
  orders.clear();
  Expect(act("code", ",\"on\":true") && act("css", text("h1 { color: teal }")) && ordered("h1 { color: teal }") && act("script", ",\"on\":true") && act("js", text("document.title")), "its own CSS and JavaScript");
  Expect(ordered("\"do\":\"evaluateInPage\"") && ordered("this page's boost is for"), "the script runs in the page's world, on its own site");
  Expect(act("devTools") && ordered("\"do\":\"devTools\"") && Has("\"devTools\":true") && act("reload") && ordered("\"do\":\"reload\"") && act("code", ",\"on\":false"), "the tools beside them");

  // Zap: the page is asked again and again for what it took.
  orders.clear();
  Expect(act("zap") && Has("\"zapping\":true") && Has("\"shelf\":{") && ordered("__craZap"), "Zap");
  Until([&] { return ordered("return String(window.__craZap"); }, "asks the page");
  Expect(answer(page, "window.__craZap", R"([\"#ad\",\".promo\",\"a{}\"])") && Has(R"("zapped":["#ad",".promo"])") && ordered("#ad, .promo { display: none !important; }"), "and hides what it took");
  Expect(act("unzap", ",\"n\":0") && Has(R"("zapped":[".promo"])") && act("dim", ",\"on\":true") && ordered(".dim(true)"), "until put back");
  orders.clear();
  Expect(act("pick") && Has("\"picking\":true") && Has("\"zapping\":false") && !Has("\"shelf\":{") && ordered("__craZap.stop()") && ordered("__craPick"), "the picker ends it");
  Until([&] { return ordered("return String(window.__craPick"); }, "and asks");
  Expect(answer(page, "window.__craPick", R"({\"this\":\"#one\",\"related\":\".row\",\"relatedCount\":4,\"x\":10,\"y\":20,\"viewportWidth\":0})") && Has("\"pick\":{") && Has("Copy selector for related"), "a click has its menu");
  orders.clear();
  Expect(act("picked", text("copyThis")) && ordered("\"text\":\"#one\"") && ordered("resume()") && !Has("\"pick\":{") && !act("picked", text("copyThis")), "which copies a selector");
  Until([&] { return ordered("return String(window.__craPick"); }, "it asks on");
  Expect(answer(page, "window.__craPick", R"({\"this\":\"#one\",\"related\":\".row\",\"relatedCount\":4,\"x\":10,\"y\":20,\"viewportWidth\":0})") && act("picked", text("zapRelated")) && Has(R"("zapped":[".promo",".row"])"), "or zaps them all");
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://plain.example/\",\"title\":\"Plain\"}"), "another tab");
  Until([] { return Has("\"picking\":false"); }, "ends it");
  const std::string plain = IdOf("Plain");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + plain + "\"}") && Send("{\"do\":\"selectTab\",\"id\":\"" + page + "\"}"), "back");

  Expect(act("askRename") && Has("Rename this Boost") && Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"Calm\"}") && Has("\"name\":\"Calm\""), "renamed");
  orders.clear();
  Expect(act("share") && ordered("/boost#") && Has("Copied Boost URL, Without Its JavaScript"), "shared, but for its script");
  Expect(act("all") && Has("\"page\":\"boosts\"") && Has("\"host\":\"boosted.example\"") && act("close"), "All Boosts");

  // Library > Boosts.
  const auto search = [](const std::string& q) { return Send("{\"do\":\"library\",\"title\":\"search\",\"url\":\"" + q + "\"}"); };
  Expect(search("calm") && Has("\"name\":\"Calm\"") && search("nowhere") && Has("\"No matches\"") && search(""), "found by name");
  const size_t at = state.find("\"host\":\"boosted.example\",\"id\":\"");
  Expect(at != std::string::npos, "its row");
  const std::string boost = state.substr(at + 31, 36);
  orders.clear();
  Expect(act("toggle", of(boost)) && Has("\"id\":\"" + boost + "\",\"name\":\"Calm\",\"on\":false") && !Has("\"boosted\":true") && ordered("replaceSync([\\\"\\\"]"), "turned off, the page is as it was");
  // Off, its look shows while its editor is open; its script doesn't run (#2320).
  orders.clear();
  Expect(act("edit", of(boost)) && Has("\"boost\":{\"editor\":{") && ordered("h1 { color: teal }") && !ordered("evaluateInPage"), "previewed");
  bool sized = false;
  for (int i = 0; i < 200 && !sized; ++i) sized = act("shuffle") && Has("\"text\":\"150%\"");
  Expect(sized && Has("\"id\":\"" + boost), "Shuffle says the size it picked");
  while (act("undo")) {}
  orders.clear();
  Expect(act("close") && ordered("replaceSync([\\\"\\\"]"), "and gone with it");
  Expect(act("toggle", of(boost)) && act("rename", of(boost) + text(" Warm ")) && Has("\"name\":\"Warm\"") && act("rename", of(boost) + text(" ")) && Has("\"name\":\"Warm\""), "on, and renamed in place");
  Expect(act("visit", of(boost)) && !Has("\"library\":{") && Has("https://boosted.example/"), "a click opens the site");
  const size_t chosen = state.rfind("\"selectedTab\":\"", state.find("\"title\":\"Travail\"", state.find("\"spaces\":[")));
  const std::string visited = state.substr(chosen + 15, 36);
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"pages\"}") && Has("Enable Boosts on websites you visit") && Send("{\"do\":\"setSetting\",\"title\":\"boostsEnabled\",\"url\":\"off\"}"), "Settings turns them all off");
  orders.clear();
  Settle();
  Expect(!Has("\"boosted\":true") && Send("{\"do\":\"closeSettings\"}"), "everywhere");

  // cra-boost: links.
  Expect(Send("{\"do\":\"outsideLink\",\"url\":\"cra-boost:cut\"}") && Has("This Boost Link Doesn’t Work") && Send("{\"do\":\"dialog\",\"n\":0}") && !Has("\"dialog\":{"), "a link cut short");
  // {"v":1,"name":"Ink","host":"inked.example","invert":true}, deflated
  const std::string link = "cra-boost:q1YqU7Iy1FHKS8xNVbJS8szLVtJRysgvLgFyMvOyU1P0UisScwtyUoHCmXllqUVAiZKi0tRaAA";
  Expect(Send("{\"do\":\"outsideLink\",\"url\":\"" + link + "\"}") && Has("Add the “Ink” Boost to inked.example?") && Has("adding this turns them on") && Send("{\"do\":\"dialog\",\"n\":0}") && Has("Boost Added"), "a whole one is asked about");
  Expect(Send("{\"do\":\"library\",\"title\":\"show\",\"url\":\"boosts\"}") && Has("\"host\":\"inked.example\"") && Has("\"boosted\":true"), "and added, with Boosts on again");
  Expect(act("delete", of(boost)) && !Has(boost) && !act("toggle", of(boost)), "deleted");
  Expect(Send("{\"do\":\"library\",\"title\":\"leave\"}"), "done");
  Until([] { return std::filesystem::exists(std::string(std::getenv("CRA_DATA_DIR")) + "/boosts.json"); }, "in the Mac's file");
  Expect(Send("{\"do\":\"pageGone\",\"id\":\"" + page + "\"}") && Send("{\"do\":\"closeTab\",\"id\":\"" + page + "\"}") && Send("{\"do\":\"closeTab\",\"id\":\"" + visited + "\"}"), "gone");
  for (const auto& tab : {version, plain, page, visited}) Expect(Send("{\"do\":\"library\",\"title\":\"remove\",\"id\":\"" + tab + "\"}"), "and from the archive");
}

void SiteControls() {
  Expect(Send(R"({"do":"extensions","extensions":[{"id":"b","name":"Buoy","icon":"AAAA","options":false,"fromWebStore":true},{"id":"a","name":"Anchor","options":true,"fromWebStore":false}]})") && !Has("\"siteControls\""), "extensions wait for the Site Control Center");
  Expect(Send(R"({"do":"siteControls","on":true})") && state.find("Anchor", state.find("\"siteControls\"")) < state.find("Buoy", state.find("\"siteControls\"")), "which lists them by name");
  Expect(Send(R"({"do":"extensionAct","title":"pin","url":"b"})") && state.find("\"name\":\"Buoy\"") < state.find("\"name\":\"Anchor\""), "the pinned first");
  orders.clear();
  Expect(Send(R"({"do":"extensionAct","title":"run","url":"a"})") && orders == R"({"run":{"do":"runExtension","text":"a"}})" && !Has("siteControls"), "a click runs one");
  Expect(!Send(R"({"do":"extensionAct","title":"run","url":"gone"})"), "not one that is gone");
  Expect(!Has("\"loosePins\":["), "with a tab the pinned ones are on its bar");
  orders.clear();
  Expect(Key('E', kCtrl, kAfter) == 1 && Has("\"ringed\":true"), "Ctrl+E rings the first");
  Expect(Key('E', kCtrl, kInterface) == 1, "and again the next");
  Key(0x11, 0, 3);
  Expect(orders == R"({"run":{"do":"runExtension","text":"a"}})" && !Has("siteControls"), "letting go runs it");
  orders.clear();
  const std::string tab = Selected();
  Expect(Send(R"({"do":"pageChanged","id":")" + tab + R"(","on":true,"x":0,"y":0})") && Send(R"({"do":"siteControls","on":true})") && Has("\"secure\":true"), "a page's connection is secure");
  Expect(Send(R"({"do":"pageChanged","id":")" + tab + R"(","on":true,"x":1,"y":0})") && Has("\"secure\":false"), "or not");
  const auto bars = [&](const char* row) { return Send(R"({"do":"paneAct","id":")" + tab + R"(","title":")" + row + "\"}"); };
  const auto placed = [](const char* to) { return Send(std::string(R"({"do":"setSetting","title":"addressBarPlacement","url":")") + to + "\"}"); };
  Expect(placed("toolbar"), "with its bar over the page");
  Expect(Has(R"({"action":"autoHide","title":"Automatically Hide Toolbar"})") && bars("autoHide") && Has(R"({"action":"autoHide","on":true,"title":"Automatically Hide Toolbar"})") && bars("autoHide"), "its address's menu hides the bar by itself");
  Expect(Has("\"title\":\"Show Full URL\"") && bars("fullURL") && Has("\"title\":\"Hide Full URL\"") && bars("fullURL") && Has("\"title\":\"Show Full URL\""), "and shows it whole");
  Expect(placed("sidebar"), "and back in the sidebar");
  Expect(Send(R"({"do":"siteAct","title":"allSiteSettings"})") && Has("\"peek\":{") && Has("chrome://settings/content/siteDetails?site="), "its settings open over the page");
  Expect(Send(R"({"do":"perform","title":"closeTab"})") && !Has("\"peek\":{") && Selected() == tab && Send(R"({"do":"siteControls","on":true})"), "which stays");
  Expect(Send(R"({"do":"siteAct","title":"clearCookies"})") && orders.find("Storage.clearDataForOrigin") != std::string::npos && orders.find("https://") != std::string::npos, "clears the site's cookies");
  // Its bar goes with the last tab: the pinned are at the window's top then.
  const std::string first = window;
  const auto bar = [](const char* to) { return Send(std::string(R"({"do":"setSetting","title":"addressBarPlacement","url":")") + to + "\"}"); };
  Expect(NewWindow(false) == 2 && !Has("\"selectedTab\":\""), "a window with no tab");
  Expect(Send(R"({"do":"extensions","extensions":[{"id":"b","name":"Buoy","icon":"AAAA","options":false,"fromWebStore":true},{"id":"a","name":"Anchor","options":true,"fromWebStore":false}]})") && bar("sidebar") && !Has("\"loosePins\":["), "its address in the sidebar, as the extensions");
  Expect(bar("toolbar") && Has("\"loosePins\":[") && Has("\"name\":\"Buoy\"") && !Has("\"name\":\"Anchor\""), "above the page, the pinned are at the window's top");
  Expect(!Has("\"sidePins\":{") && bar("sidebar") && Has("\"sidePins\":{\"tiles\":[{") && Send(R"({"do":"extensionAct","title":"pin","url":"b"})") && !Has("\"sidePins\":{") && Send(R"({"do":"extensionAct","title":"pin","url":"b"})"), "in the sidebar, the pinned are in its address");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  Expect(bar("sidebar"), "as it was");
}

// Arc's Ctrl+Tab: a tap switches, holding shows the cards, letting go of Ctrl picks.
void Switcher() {
  const std::string first = Selected();
  Expect(Key(0x09, kCtrl, kBefore) == 1 && !Has("\"switcher\":{"), "a press shows nothing at once");
  Key(0x11, 0, 3);
  const std::string second = Selected();
  Expect(second != first && !second.empty(), "a tap goes to the tab before");
  Expect(Key(0x09, kCtrl, kBefore) == 1, "and again");
  for (int i = 0; i < 20 && !Has("\"switcher\":{"); ++i) Settle();  // TabSwitcherReveal: 0.13 s
  Expect(Has("\"switcher\":{\"cards\":["), "held, the cards show");
  Expect(Key('T', kCtrl, kBefore) == 1 && Selected() == second && !Has("\"bar\":{"), "every key is its own meanwhile");
  Expect(Key(0x09, kCtrl | kShift, kBefore) == 1 && Key(0x1B, kCtrl, kBefore) == 1 && !Has("\"switcher\":{"), "Esc closes it");
  Key(0x11, 0, 3);
  Expect(Selected() == second, "where it was");
  Key(0x09, kCtrl, kBefore);
  Key(0x11, 0, 3);
  Expect(Selected() == first, "and back");
}

// How many times `text` is in the state.
int Count(const std::string& text) {
  int n = 0;
  for (size_t at = 0; (at = state.find(text, at)) != std::string::npos; at += text.size()) ++n;
  return n;
}

// The value of `key` in the Peek on screen's own state, "" for none.
std::string PeekIs(const std::string& key) {
  const size_t from = state.find("\"peek\":{");
  if (from == std::string::npos) return "";
  const std::string peek = state.substr(from, state.find("\"peeks\":[", from) - from);
  const size_t at = peek.find("\"" + key + "\":");
  if (at == std::string::npos) return "";
  const size_t start = at + key.size() + 3, end = peek[start] == '[' ? peek.find(']', start) + 1 : peek.find_first_of(",}", start);
  return peek.substr(start, end - start);
}
std::string PeekId() { const std::string id = PeekIs("id"); return id.size() == 38 ? id.substr(1, 36) : ""; }

// Arc's Peek: a link over the page it is on, closed back into it, waiting on its tab, or made a tab. Leaves the tabs it found.
void Peek() {
  const std::string before = Selected();
  Expect(Send(R"({"do":"openTab","url":"https://peek.test/one","title":"Source"})"), "a tab of today's");
  const std::string source = Selected();
  const auto link = [&](const std::string& url, const std::string& kind, const std::string& more = "") {
    return Send(R"({"do":"linkOpens","id":")" + source + R"(","url":")" + url + R"(","title":")" + kind + "\"" + more + "}");
  };
  const auto act = [&](const std::string& what, const std::string& more = "") { return Send(R"({"do":"peek","id":")" + PeekId() + R"(","title":")" + what + "\"" + more + "}"); };
  const auto open = [&](const std::string& url) {
    Expect(link(url, "window"), "Shift-click opens a Peek");
    const std::string id = PeekId();
    Expect(Send(R"({"do":"peekFrom","id":")" + id + R"(","x":0,"y":0,"width":100,"height":200,"screen":[25,50,0.1]})") && orders.find("\"do\":\"peekScript\"") != std::string::npos, "its page is asked for the link");
    Expect(Send(R"({"do":"peekFound","id":")" + id + R"(","title":"{\"x\":0.1,\"y\":0.1,\"width\":0.3,\"height\":0.06}"})") && PeekIs("phase") == "\"opening\"", "out of its link");
    Expect(act("landed") && PeekIs("phase") == "\"shown\"", "and lands");
    return id;
  };
  Expect(!link("https://other.test/", "link") && !link("javascript:void(0)", "window") && PeekId().empty(), "a plain link of a Today tab's doesn't peek");
  orders.clear();
  Expect(link("https://other.test/a", "window") && PeekIs("phase") == "\"finding\"", "a Shift-click does");
  const std::string first = PeekId();
  Expect(orders.find("\"do\":\"peekSource\",\"id\":\"" + first + "\",\"n\":0,\"text\":\"" + source) != std::string::npos, "the engine is asked for its link");
  Expect(Has(R"("peeks":[{"id":")" + first) && Selected() == source, "its page is the window's, and the tab stays");
  Expect(Key(0x1B, 0, kInterface) == 1 && PeekId().empty() && !Has(first), "closed before it was seen, it is gone");

  // Two fingers over the page around it: far enough to the right and it closes [PeekSwipe].
  {
    const std::string swiped = open("https://other.test/swiped");
    const auto fingers = [&](const char* what, const char* more = "") { return Send("{\"do\":\"peek\",\"id\":\"" + swiped + "\",\"title\":\"" + what + "\"" + more + "}"); };
    const auto swipe = [&](const char* step, int steps) {
      Expect(fingers("swipeBegan"), "two fingers on the pad");
      for (int i = 0; i < steps; ++i) {
        Expect(fingers("swipe", step), "go");
        Settle();
      }
      Expect(fingers("swipeEnded"), "and lift");
    };
    swipe(",\"x\":10,\"y\":0", 4);
    swipe(",\"x\":-30,\"y\":0", 6);
    Expect(PeekId() == swiped && PeekIs("phase") == "\"shown\"", "too short, or to the left, leaves it");
    orders.clear();
    swipe(",\"x\":30,\"y\":1", 6);
    Expect(orders.find("\"do\":\"peekLeave\",\"id\":\"" + swiped) != std::string::npos || PeekId().empty(), "to the right closes it");
    Until([] { return PeekId().empty(); }, "and it goes");
  }

  const std::string id = open("https://other.test/a");
  Expect(PeekIs("origin") == "[10,20,30,12]" && PeekIs("bar").empty(), "no bar with the address in the sidebar");
  Expect(Send(R"({"do":"pageChanged","id":")" + id + R"(","url":"https://other.test/b","title":"Other"})") && PeekIs("url") == "\"https://other.test/b\"" && PeekIs("title") == "\"Other\"", "its page moves on");
  Expect(Count("\"peek\":\"https://other.test/b\"") == 1, "the tab it came from has its icon");
  Expect(Send(R"({"do":"pageNav","id":")" + id + R"(","back":true,"forward":false,"on":false})") && Has("\"back\":true"), "the sidebar's arrows are its page's");
  orders.clear();
  Expect(Key('R', kCtrl, kAfter) == 1 || Key('R', kCtrl, kBefore) == 1, "reload");
  Expect(orders.find("\"do\":\"reload\",\"id\":\"" + id) != std::string::npos, "is its page's");
  Expect(Send(R"({"do":"perform","title":"copyURL"})") && orders.find("https://other.test/b") != std::string::npos, "and so is Copy URL");
  Expect(Send(R"({"do":"perform","title":"editURL"})") && Has("\"text\":\"https://other.test/b\""), "the bar has its address");
  Expect(Send(R"({"do":"barQuery","title":"third.test/c"})") && Send(R"({"do":"barReturn"})") && PeekIs("url") == "\"https://third.test/c\"" && orders.find("\"do\":\"navigate\",\"id\":\"" + id) != std::string::npos, "and goes elsewhere in it");
  Expect(Selected() == source, "not in its tab");

  // It waits on its tab.
  Expect(Send(R"({"do":"selectTab","id":")" + before + "\"}") && PeekId().empty() && Has(R"("peeks":[{"id":")" + id), "another tab leaves it waiting");
  Expect(Key('O', kCtrl, kBefore) == 0, "and Ctrl+O is the page's");
  Expect(Send(R"({"do":"selectTab","id":")" + source + "\"}") && PeekId() == id && PeekIs("phase") == "\"shown\"", "and brings it back as it was");

  // Escape: the page's first, then the Peek's.
  Expect(Key(0x1B, 0, kBefore) == 0 && PeekIs("phase") == "\"shown\"", "Escape is the page's first");
  Until([] { return PeekIs("help") == "\"Close\""; }, "a page that keeps it makes Close ask");
  Until([] { return PeekIs("help").empty(); }, "for a second");
  Expect(Key(0x1B, 0, kBefore) == 0 && Key(0x1B, 0, kAfter) == 1 && PeekIs("phase") == "\"asking\"", "one the page left closes it");
  Expect(orders.find("\"do\":\"peekLeave\",\"id\":\"" + id) != std::string::npos, "the engine is asked for its picture");
  Expect(Send(R"({"do":"peekGoes","id":")" + id + R"(","title":"{\"x\":0.1,\"y\":0.45,\"width\":0.3,\"height\":0.06}","x":0,"y":0,"width":100,"height":200})") && PeekIs("phase") == "\"leaving\"" && PeekIs("target") == "[10,90,30,12]", "back into its link");
  Expect(orders.find("\"do\":\"tellState\",\"id\":\"" + id) < orders.find("\"do\":\"peekLeave\""), "after its back and forward list");
  Expect(Send(R"({"do":"pageState","id":")" + id + R"(","text":"c3RhdGU=","n":1,"url":"https://third.test/c"})") && !Send(R"({"do":"pageState","id":")" + id + R"(","text":"b2xk","n":0,"url":"https://third.test/c"})"), "which it tells once");
  Expect(act("gone") && PeekId().empty() && !Has(id), "and it is gone");
  orders.clear();
  Expect(Key('T', kCtrl | kShift, kBefore) == 1 && PeekIs("url") == "\"https://third.test/c\"" && orders.find("\"n\":1") != std::string::npos, "Ctrl+Shift+T brings it back");
  const size_t given = orders.find("\"do\":\"peekState\",\"id\":\"" + PeekId() + "\",\"n\":1,\"text\":\"c3RhdGU=\"");
  Expect(given != std::string::npos && given < orders.find("\"do\":\"peekSource\""), "with its back and forward list, before its page is made");
  Expect(Send(R"({"do":"closeTab","id":")" + PeekId() + "\"}") && PeekId().empty(), "a page that closes itself takes it along");

  // A call asks first.
  open("https://call.test/");
  Expect(Send(R"({"do":"pageCapturing","id":")" + PeekId() + R"(","on":true})") && act("background") && PeekIs("help") == "\"Hang up\"" && PeekIs("phase") == "\"shown\"", "a call isn't hung up by a click");
  Expect(Key('W', kCtrl, kBefore) == 1 && PeekIs("phase") == "\"asking\"" && PeekIs("control") == "\"close\"", "Ctrl+W then closes, on its button");
  Until([] { return PeekId().empty(); }, "and it goes though nobody answers");

  // Expand: a tab right below its own.
  const std::string grown = open("https://grown.test/");
  orders.clear();
  Expect(Key('O', kCtrl, kBefore) == 1 && PeekId().empty() && Selected() != source && In("today", "https://grown.test/"), "Ctrl+O makes it a tab");
  const std::string tab = Selected();
  Expect(orders.find("\"do\":\"rename\",\"id\":\"" + grown + "\",\"text\":\"" + tab) != std::string::npos && Has("\"pops\":1"), "with its page, which swells");
  const size_t today = state.find("\"today\":[");
  Expect(state.find(source, today) < state.find(tab, today), "below the tab it came from");

  // Add To Split.
  Expect(Send(R"({"do":"selectTab","id":")" + source + "\"}"), "back");
  open("https://pane.test/");
  Expect(act("split") && PeekId().empty() && Selected() != source && Has("\"split\":{"), "Add To Split puts it beside the page");
  const std::string pane = Selected();

  // A pinned tab's link to another site, and to a new tab.
  Expect(Send(R"({"do":"closeTab","id":")" + pane + "\"}") && Send(R"({"do":"pinTab","id":")" + source + "\"}") && Send(R"({"do":"selectTab","id":")" + source + "\"}"), "pinned");
  Expect(!link("https://peek.test/two", "link") && link("https://peek.test/two", "newTab", R"(,"n":0,"y":0.1)") && !PeekId().empty(), "a pinned tab's new tab peeks");
  Expect(!link("https://peek.test/two", "newTab", R"(,"n":5,"y":0.1)"), "not a Ctrl+Shift-click's");
  char left[37] = "";
  Expect(Open("https://left.test/", PeekId().c_str(), 1, left) == 1 && Selected() == left && PeekId().empty(), "a link's new tab leaves the Peek");
  Expect(Send(R"({"do":"unpinTab","id":")" + source + "\"}"), "unpinned");
  for (const std::string& gone : {std::string(left), tab, source}) Expect(Send(R"({"do":"closeTab","id":")" + gone + "\"}"), "closed");
  Expect(Has("\"peeks\":[]"), "the Peek goes with its tab");
  Expect(Send(R"({"do":"selectTab","id":")" + before + "\"}"), "as it was");
}

// Alt+Shift-click with its switch, on a link of the tab in the folder "Papers".
// What pages ask and say (Shell+Page.swift).
void Pages() {
  const std::string before = Selected();
  const auto open = [&](const std::string& url) {
    Expect(Send(R"({"do":"openTab","url":")" + url + "\"}"), "a tab");
    const std::string id = Selected();
    Expect(Send(R"({"do":"pageCommitted","id":")" + id + R"(","url":")" + url + "\"}"), "with its page");
    return id;
  };
  const auto told = [&](const std::string& verb, const std::string& id) { return orders.find("\"do\":\"" + verb + "\",\"id\":\"" + id) != std::string::npos; };
  const auto answers = [&](const std::string& id, bool leaves) { return Send(R"({"do":"pageAnswered","id":")" + id + R"(","on":)" + (leaves ? "true}" : "false}")); };

  // "Leave site?": the tab stays until its page has let go.
  const std::string tab = open("https://asks.test/");
  orders.clear();
  Expect(Key('W', kCtrl, kBefore) == 1 && told("leavePage", tab) && Has(tab), "Ctrl+W asks the page, and the tab waits");
  Expect(answers(tab, false) && Has(tab) && Selected() == tab, "Cancel keeps it");
  Expect(!answers(tab, true) && Has(tab), "an answer nobody waits for closes nothing");
  Expect(Send(R"({"do":"closeTab","id":")" + tab + "\"}") && Has(tab) && answers(tab, true) && !Has(tab), "Leave closes it");
  const std::string menu = open("https://menu.test/");
  Expect(Send(R"({"do":"act","title":"archive","id":")" + menu + "\"}") && Has(menu) && answers(menu, true) && !Has(menu), "so does Archive Tab");
  const std::string crashed = open("https://gone.test/");
  Expect(Send(R"({"do":"pageGone","id":")" + crashed + "\"}") && Send(R"({"do":"closeTab","id":")" + crashed + "\"}") && !Has(crashed), "a page that went isn't asked");

  // A Peek comes back on Cancel.
  const std::string source = open("https://source.test/");
  Expect(Send(R"({"do":"linkOpens","id":")" + source + R"(","url":"https://peek.test/","title":"window","n":4,"y":0.1})") && !PeekId().empty(), "a Peek");
  const std::string peek = PeekId();
  const auto place = [&] {
    Expect(Send(R"({"do":"peekFrom","id":")" + peek + R"(","x":0,"y":0,"width":100,"height":200,"screen":[50,50,0]})") && Send(R"({"do":"peekFound","id":")" + peek + "\"}") &&
               Send(R"({"do":"peek","title":"landed","id":")" + peek + "\"}"), "stands");
  };
  place();
  Expect(Send(R"({"do":"pageCommitted","id":")" + peek + R"(","url":"https://peek.test/"})"), "with its page");
  const auto closes = [&] {
    orders.clear();
    return Key('W', kCtrl, kBefore) == 1 && Send(R"({"do":"peekGoes","id":")" + peek + R"(","x":0,"y":0,"width":100,"height":200})") &&
           Send(R"({"do":"peek","title":"gone","id":")" + peek + "\"}") && told("leavePage", peek);
  };
  Expect(closes() && PeekId().empty() && Has(peek), "closed, its page is asked behind it");
  Expect(answers(peek, false) && PeekId() == peek && told("peekSource", peek), "and Cancel brings it back");
  place();
  Expect(closes() && answers(peek, true) && !Has(peek), "Leave lets it go");

  // Back on the first page of a tab a link opened closes it, once it lets go.
  char child[37] = "";
  Expect(Open("https://child.test/", source.c_str(), 1, child) == 1 && Selected() == child && Has("\"back\":true"), "a link's tab goes back");
  Expect(Send(R"({"do":"pageCommitted","id":")" + std::string(child) + R"(","url":"https://child.test/"})") && Send(R"({"do":"perform","title":"goBack"})") && Selected() == child, "is asked");
  Expect(answers(child, true) && !Has(child) && Selected() == source, "to the page the link was on");
  // And two fingers do the same, where the engine finds nothing behind the page.
  const auto swipes = [&](const std::string& page, bool ends) { return Send(R"({"do":"swipesBack","id":")" + page + R"(","on":)" + (ends ? "true}" : "false}")); };
  Expect(!swipes(source, false) && Open("https://child.test/", source.c_str(), 1, child) == 1 && Send(R"({"do":"pageCommitted","id":")" + std::string(child) + R"(","url":"https://child.test/"})"), "a page that came from nowhere stays");
  orders.clear();
  Expect(swipes(child, false) && !told("leavePage", child) && swipes(child, true) && told("leavePage", child), "a swipe asks first, then closes a link's tab");
  Expect(answers(child, true) && !Has(child) && Selected() == source, "to the page it came from");

  // The link under the pointer, and what a click with the keys held does.
  Send(R"({"do":"deactivateWindow"})");
  Send(R"({"do":"activateWindow"})");
  Expect(Send(R"({"do":"linkHover","id":")" + source + R"(","url":"https://link.test/one"})"), "a link");
  Until([] { return Has("\"trail\":\"link.test/one\""); }, "is named");
  Key(0x10, kShift, kBefore);
  Expect(Has("\"trail\":\" in Peek\""), "with Shift, a Peek");
  cra_shell_key(window.c_str(), 0x10, 0, 3);
  Expect(Has("\"trail\":\"link.test/one\""), "without, its address again");
  Send(R"({"do":"linkHover","id":")" + source + R"(","url":""})");
  Until([] { return !Has("link.test/one"); }, "and goes with the pointer");

  // Find in page.
  orders.clear();
  Expect(Key('F', kCtrl, kAfter) == 1, "Ctrl+F");
  const size_t asked = orders.find("\"title\":\"", orders.find("\"do\":\"evaluate\""));
  Expect(asked != std::string::npos, "asks for the selection");
  const std::string n = orders.substr(asked + 9, orders.find('"', asked + 9) - asked - 9);
  Expect(Send(R"({"do":"evaluated","id":")" + source + R"(","title":")" + n + R"(","text":" crab "})") && Has("\"query\":\"crab\"") && told("findText", source), "which it searches");
  Expect(orders.find("\"text\":\"crab\"") != std::string::npos && Send(R"({"do":"findFound","id":")" + source + R"(","n":3,"x":1,"on":true})") && Has("\"matches\":\"1/3\""), "one of three");
  Expect(Send(R"({"do":"page","title":"find","text":"crabs"})") && !Has("\"matches\"") && orders.find("\"text\":\"crabs\"") != std::string::npos, "typing searches");
  Expect(Send(R"({"do":"findFound","id":")" + source + R"(","n":0,"x":0,"on":true})") && Has("\"none\":true"), "for nothing");
  orders.clear();
  Expect(Send(R"({"do":"page","title":"findPrevious"})") && orders.find("\"n\":0") != std::string::npos, "backwards");
  Expect(Send(R"({"do":"selectTab","id":")" + before + "\"}") && !Has("\"query\":") && Send(R"({"do":"selectTab","id":")" + source + "\"}") && Has("\"query\":\"crabs\""), "it stays with its tab");
  Expect(Send(R"({"do":"pageChanged","id":")" + source + R"(","url":"https://source.test/next"})") && !Has("\"query\":") && told("findStop", source), "and closes as its page is left");
  orders.clear();
  Expect(Key('J', kCtrl, kAfter) == 1 && told("showSelection", source), "Ctrl+J, Jump to Selection");

  Expect(Send(R"({"do":"pageZoomed","id":")" + source + R"(","x":1.2239})") && Has("\"text\":\"125%\""), "a new zoom is named");

  // Back's menu.
  const std::string history = R"({\"currentIndex\":2,\"entries\":[{\"id\":7,\"url\":\"https://a.test/\",\"title\":\"A\"},{\"id\":8,\"url\":\"https://b.test/\",\"title\":\"\"},{\"id\":9,\"url\":\"https://c.test/\",\"title\":\"C\"}]})";
  const auto lists = [&] { return Send(R"({"do":"page","title":"history","on":false})") && Send(R"({"do":"pageHistory","id":")" + source + R"(","text":")" + history + "\"}"); };
  orders.clear();
  Expect(lists() && told("tellHistory", source) && state.find("\"title\":\"b.test\"") < state.find("\"title\":\"A\""), "the nearest page first");
  Expect(Send(R"({"do":"page","title":"goTo","n":7})") && told("goToEntry", source) && !Has("\"title\":\"b.test\""), "a row goes there");
  Expect(lists() && Send(R"({"do":"page","title":"goTo","n":7,"on":true})") && Selected() != source && Has("https://a.test/"), "with Ctrl, in a new tab");
  Expect(Send(R"({"do":"closeTab","id":")" + Selected() + "\"}") && Send(R"({"do":"selectTab","id":")" + source + "\"}"), "which closes");

  // Pop-ups held back.
  const auto held = [&](const std::string& list) { return Send(R"({"do":"pagePopups","id":")" + source + R"(","text":")" + list + "\"}"); };
  Expect(held(R"({\"ids\":[1,2],\"urls\":[\"https://pop.test/one\",\"https://pop.test/two\"]})") && Has("\"title\":\"Pop-ups Blocked\"") && Has("Always Allow Pop-ups from source.test"), "are offered");
  Expect(Send(R"({"do":"page","title":"popup","n":2})") && Has("\"title\":\"Pop-up Blocked\"") == false && Has("https://pop.test/two") && Selected() != source, "one opens in a tab");
  const std::string popped = Selected();
  Expect(Send(R"({"do":"selectTab","id":")" + source + "\"}") && Has("\"title\":\"Pop-up Blocked\""), "the other waits");
  orders.clear();
  Expect(Send(R"({"do":"page","title":"allowPopups","on":true})") && told("allowPopups", source) && held(R"({\"ids\":[],\"urls\":[]})") && !Has("Pop-up Blocked"), "or its site is allowed");
  Expect(Send(R"({"do":"closeTab","id":")" + popped + "\"}"), "closed");

  orders.clear();
  Expect(Send(R"({"do":"openLinkInLittle","id":")" + source + R"(","url":"https://small.test/"})") && orders.find("\"do\":\"newWindow\"") != std::string::npos, "the page's menu opens a link in a Little Window");
  const std::string here = window;
  NewWindow(false);
  cra_shell_window_closed(window.c_str());
  Turn(here);

  // A page's own dialog, over it alone.
  const auto asks = [&](int n, int kind) {
    return Send(R"({"do":"pageAsked","id":")" + source + R"(","n":)" + std::to_string(n) + R"(,"x":)" + std::to_string(kind) + R"(,"title":"source.test says","text":"Name?","url":"Crab"})");
  };
  const auto presses = [&](int n, const std::string& text) { return Send(R"({"do":"page","title":"answer","id":")" + source + R"(","n":)" + std::to_string(n) + R"(,"text":")" + text + "\"}"); };
  Expect(Selected() == source && asks(1, 2) && Has("\"asks\":[{") && Has("\"input\":\"Crab\"") && Has("source.test says"), "prompt() is asked over the page");
  Until([&] { return orders.find("focusInterface") != std::string::npos; }, "and has the keys");
  Expect(!asks(2, 0), "one at a time");
  orders.clear();
  Expect(presses(0, "Lobster") && orders.find(R"("do":"answerPage")") != std::string::npos && orders.find(R"("text":"ok")") != std::string::npos && orders.find("Lobster") != std::string::npos && !Has("\"asks\""), "OK sends what is typed");
  Until([&] { return orders.find("focusPage") != std::string::npos; }, "and the page has the keys again");
  orders.clear();
  Expect(asks(3, 1) && presses(1, "") && orders.find(R"("text":"cancel")") != std::string::npos && !presses(0, ""), "Cancel, once");
  Expect(asks(4, 0) && !Send(R"({"do":"pageAskGone","id":")" + source + R"(","n":3})") && Send(R"({"do":"pageAskGone","id":")" + source + R"(","n":4})") && !Has("\"asks\""), "Chromium takes one back");
  Expect(asks(5, 0) && Has("\"asks\""), "one more");
  const std::string beside = open("http://plain.test/");
  Expect(!Has("\"asks\"") && Has("\"insecure\":true") && Send(R"({"do":"selectTab","id":")" + source + "\"}") && Has("\"asks\"") && presses(0, ""), "which stays with its tab");
  Expect(Send(R"({"do":"closeTab","id":")" + beside + "\"}") && answers(beside, true), "closed");

  // A page whose process ended by itself has Arc's card until it has one again.
  const auto ended = [&](const std::string& how) { return Send(R"({"do":"pageEnded","id":")" + source + R"(","n":11,"text":")" + how + "\"}"); };
  Expect(ended("normal exit") && !Has("\"crashes\""), "one Chromium ended itself has none");
  Expect(ended("crashed") && Has("\"crashes\":[{") && Has("Error code: 11"), "a crash has the card");
  orders.clear();
  Expect(Send(R"({"do":"takeKeys","on":true})") && orders.find("focusInterface") != std::string::npos, "and leaves the keys to the window, a page without a process takes none");
  orders.clear();
  Expect(Send(R"({"do":"page","title":"crashReload","id":")" + source + "\"}") && orders.find(R"("do":"reload")") != std::string::npos, "its link loads the page");
  orders.clear();
  Expect(ended("") && orders.find("focusPage") != std::string::npos, "they go back to it once it has one");
  Expect(!Send(R"({"do":"takeKeys","on":true})") && !Has("\"crashes\"") && !Send(R"({"do":"page","title":"crashReload","id":")" + source + "\"}"), "and it goes");

  // A pinned tab's sign-in window: the page it made is the Peek's, and answers it.
  Expect(Send(R"({"do":"pinTab","id":")" + source + "\"}"), "pinned");
  const auto signs = [&](const std::string& how) { return Send(R"({"do":"linkOpens","id":")" + source + R"(","url":"https://sign.test/","title":"newTab","n":0,"y":0.1,"on":)" + how + "}"); };
  char popped2[37] = "";
  Expect(!signs("true") && PeekId().empty() && Open("https://sign.test/", source.c_str(), 1, popped2) == 1 && PeekId() == popped2 && Selected() == source, "the sign-in is in a Peek");
  Expect(Send(R"({"do":"closeTab","id":")" + std::string(popped2) + "\"}") && PeekId().empty() && Has(source), "which goes as it closes itself");
  Expect(Open("https://later.test/", source.c_str(), 1, popped2) == 1 && Selected() == popped2 && PeekId().empty() && Send(R"({"do":"closeTab","id":")" + std::string(popped2) + "\"}"), "the next page is a tab");
  Expect(Send(R"({"do":"unpinTab","id":")" + source + "\"}") && Send(R"({"do":"selectTab","id":")" + source + "\"}"), "unpinned");

  // What the page takes.
  const auto took = [&](int n, const std::string& more = "") { return Send(R"({"do":"pageTook","id":")" + source + R"(","n":)" + std::to_string(n) + more + "}"); };
  Expect(Selected() == source && took(1) && Has("To exit full screen, press Esc.") && Has("\"full\":true"), "a page's full screen says the way out, over the page alone");
  orders.clear();
  Expect(!Send(R"({"do":"fullscreenEscape"})") && took(4) && !Send(R"({"do":"fullscreenEscape"})") && Has("Esc again to exit fullscreen"), "with the keyboard too, Esc is the page's first");
  Expect(Send(R"({"do":"fullscreenEscape"})") && orders.find(R"("do":"exitFullscreen")") != std::string::npos && took(0) && !Has("\"full\""), "the second leaves");
  Expect(took(3) && Has("Your cursor is hidden") && !Has("\"full\"") && took(0), "the pointer's");

  // Ctrl-click on Back.
  orders.clear();
  Expect(Send(R"({"do":"page","title":"historyTab","on":false})") && orders.find("tellHistory") != std::string::npos &&
             Send(R"({"do":"pageHistory","id":")" + source + R"(","text":"{\"currentIndex\":1,\"entries\":[{\"id\":1,\"url\":\"https://before.test/\",\"title\":\"Before\"},{\"id\":2,\"url\":\"https://source.test/\",\"title\":\"Source\"}]}"})") &&
             Selected() != source && !Has("\"history\":{") && Has("before.test"), "Ctrl-click on Back opens the page before in a tab in front");
  const std::string wentBack = Selected();
  Expect(Send(R"({"do":"closeTab","id":")" + wentBack + "\"}") && Send(R"({"do":"selectTab","id":")" + source + "\"}"), "closed");

  // The sites that open links.
  orders.clear();
  Expect(Send(R"({"do":"openSettings","title":"behavior"})") && Send(R"({"do":"setSetting","title":"linkHandlers","url":""})") && orders.find(R"("do":"linkHandlers")") != std::string::npos && Has("\"linkHandlers\":{\"groups\":[]}"), "Websites… asks the engine");
  Expect(Send(R"({"do":"linkHandlers","text":"{\"Default\":[{\"scheme\":\"mailto\",\"url\":\"https://mail.test/%s\",\"host\":\"mail.test\",\"isDefault\":true,\"blocked\":false}]}"})") && Has("Opens email links"), "and lists them");
  orders.clear();
  Expect(Send(R"({"do":"linkHandlers","title":"remove","url":"Default","n":0})") && orders.find(R"("do":"removeLinkHandler")") != std::string::npos && orders.find("mail.test") != std::string::npos && !Send(R"({"do":"linkHandlers","title":"remove","url":"Default","n":1})"), "one is removed");
  Expect(Send(R"({"do":"linkHandlers","title":"close"})") && !Has("\"linkHandlers\":{") && Send(R"({"do":"closeSettings"})"), "closed");
  // The sites' icons.
  {
    const auto turn = [&](const std::string& key) { const std::string all = state.substr(state.rfind("\"icons\":{")); const size_t at = all.find("\"" + key + "\":"); return at == std::string::npos || at > all.find('}') ? 0 : std::atoi(all.c_str() + at + key.size() + 3); };
    const auto shows = [&](const std::string& print, bool incognito) { return Send(R"({"do":"pageIcon","id":")" + source + R"(","url":"https://icons.test/a","title":")" + print + R"(","on":)" + (incognito ? "true}" : "false}")); };
    Expect(turn(source) == 0 && shows("one", true) && turn(source) > 0 && turn("icons.test") == 0, "an incognito page's icon is told to its row alone");
    const int first = turn(source);
    Expect(shows("two", false) && turn(source) > first && turn("icons.test") > 0, "a page's, to its site's rows too");
    const int host = turn("icons.test");
    Expect(shows("badge", false) && turn("icons.test") > host, "a badge");
    Expect(Send(R"({"do":"iconsTaken","text":"https://taken.test/1\nhttps://also.test/"})") && turn("taken.test") > 0 && turn("also.test") > 0, "and those Chromium was given");
    const auto asked = [&](const std::string& verb) { const size_t at = orders.find(R"("do":")" + verb); const size_t id = at == std::string::npos ? at : orders.find(R"("id":")", at); return id == std::string::npos ? std::string() : orders.substr(id + 6, 36); };
    orders.clear();
    Expect(!Send(R"({"do":"iconWanted","url":"https://never.test/deep/page?q=1"})") && orders.find("https://never.test/deep\"") != std::string::npos && orders.find("\"n\":0") != std::string::npos, "a site with none is asked for its own, without the page's address");
    const std::string site = asked("iconPage");
    orders.clear();
    Expect(!Send(R"({"do":"iconWanted","url":"https://never.test/deep/other"})") && orders.empty(), "once");
    Send(R"({"do":"iconPage","id":")" + site + R"(","on":true,"url":"https://www.never.test/","title":"<link rel=icon href=/a.svg><link rel=icon sizes=32x32 href=/b.png><link rel=icon href=http://192.168.1.1/x.png>"})");
    Expect(orders.find(R"(https://www.never.test/b.png\nhttps://www.never.test/a.svg\nhttps://www.never.test/favicon.ico)") != std::string::npos && orders.find("192.168") == std::string::npos && orders.find("https://never.test/deep/page?q=1") != std::string::npos,
           "then its icons, a picture before an SVG, none of the network here");
    for (const char* more : {"a", "b", "c"}) Send(std::string(R"({"do":"iconWanted","url":"https://)") + more + R"(.many.test/"})");
    Expect(orders.find("b.many.test") != std::string::npos && orders.find("c.many.test") == std::string::npos, "three sites at a time");
    Send(R"({"do":"iconFetched","id":")" + site + R"(","on":true})");
    Expect(orders.find("c.many.test") != std::string::npos, "the next as one ends");
  }
  orders.clear();
  Expect(Send(R"({"do":"setSetting","title":"fingerprintingProtection","url":"on"})"), "fingerprinting protection");
  Until([&] { return orders.find(R"("do":"fingerprinting","n":1)") != std::string::npos; }, "is the engine's to do");

  // "Save password?"
  const std::string password = R"({"do":"passwordAsked","n":9,"id":")" + source + R"(","title":"source.test","text":"crab"})";
  orders.clear();
  Expect(Send(password) && Has("Save password for source.test?") && !Send(password) && Send(R"({"do":"dialog","n":2})") && orders.find(R"("do":"answerPassword")") != std::string::npos && orders.find(R"("text":"never")") != std::string::npos,
         "a password is saved from Cra's sheet, one at a time");
  orders.clear();
  Expect(Send(password) && !Send(R"({"do":"passwordAskGone","n":8})") && Send(R"({"do":"passwordAskGone","n":9})") && !Has("Save password") && orders.find("answerPassword") == std::string::npos, "and Chromium takes it back");

  // DNS over HTTPS: what Chromium has, and what it is told.
  orders.clear();
  Expect(Send(R"({"do":"openSettings","title":"privacy"})") && orders.find(R"("do":"secureDNS")") != std::string::npos && !Has("DNS over HTTPS"), "Settings asks what it is");
  Expect(Send(R"({"do":"secureDNS","on":false,"text":"automatic","title":""})") && Has("DNS over HTTPS") && Has("\"value\":\"automatic\""), "and shows it");
  orders.clear();
  Expect(Send(R"({"do":"setSetting","title":"secureDNS","url":"off"})") && orders.find(R"("text":"off")") != std::string::npos && Has("\"value\":\"automatic\""), "a pick is Chromium's to make");
  Expect(Send(R"({"do":"secureDNS","on":false,"text":"off","title":""})") && Has("Lookups go in plain text"), "and then it is");
  orders.clear();
  Expect(Send(R"({"do":"setSetting","title":"secureDNS","url":"custom"})") && Has("Custom provider") && orders.find("secureDNS") == std::string::npos, "Custom asks for an address first");
  Expect(Send(R"({"do":"setSetting","title":"secureDNSCustom","url":"dns.test"})") && Has("Enter one or more https") && orders.find("secureDNS") == std::string::npos, "a wrong one is said");
  Expect(Send(R"({"do":"setSetting","title":"secureDNSCustom","url":"https://dns.test/q"})") && orders.find("https://dns.test/q") != std::string::npos && Send(R"({"do":"closeSettings"})"), "a right one is sent");

  // Another program.
  const auto wants = [&](int n) { return Send(R"({"do":"appAsked","id":")" + source + R"(","n":)" + std::to_string(n) + R"(,"title":"Mail","text":"mailto","url":"https://source.test","on":true})"); };
  orders.clear();
  Expect(wants(41) && Has("Open Mail?") && Has("source.test wants to open this application."), "is asked about");
  Expect(!wants(42), "one at a time: Chromium asks for the next");
  Answer(1);
  Expect(orders.find("\"n\":41,\"text\":\"cancel\"") != std::string::npos && wants(43), "Cancel opens nothing");
  Answer(2);
  Expect(orders.find("\"n\":43,\"text\":\"always\"") != std::string::npos, "or it opens from now on");

  for (const std::string& id : {source}) Expect(Send(R"({"do":"closeTab","id":")" + id + "\"}") && answers(id, true) && (Send(R"({"do":"pageGone","id":")" + id + "\"}"), !Has(id)), "its tabs go, and their icons");
  Expect(Send(R"({"do":"selectTab","id":")" + before + "\"}"), "back");
}

void GroupClick() {
  const std::string before = Selected(), page = IdOf("Menu");
  const auto click = [&] { return Send(R"({"do":"linkOpens","id":")" + page + R"(","url":"https://group.test/","title":"window","n":6,"y":0.1})"); };
  const auto turn = [](const char* to) { return Send(R"({"do":"openSettings","title":"newTabs"})") && Send(std::string(R"({"do":"setSetting","title":"optionShiftClickOpensTabInGroup","url":")") + to + "\"}") && Send(R"({"do":"closeSettings"})"); };
  Expect(turn("on"), "switched on");
  orders.clear();
  Expect(click() && In("pinned", "https://group.test/") && Selected() == before && Has("\"peeks\":[]") && orders.find("\"do\":\"load\"") != std::string::npos, "a tab in the page's folder, behind");
  const size_t at = state.find("\"url\":\"https://group.test/\"");
  const std::string added = state.substr(state.rfind("\"id\":\"", at) + 6, 36);
  Expect(Act(added, "archive") && Send(R"({"do":"library","title":"remove","id":")" + added + "\"}") && !In("pinned", "https://group.test/"), "closed");
  Expect(turn("off") && click() && !Has("\"peeks\":[]") && !In("pinned", "url\":\"https://group.test/") && In("pinned", "peek\":\"https://group.test/"), "without it, a Peek as with Shift");
  const size_t peek = state.find("\"peeks\":[{\"id\":\"");
  Expect(Send(R"({"do":"closeTab","id":")" + state.substr(peek + 16, 36) + "\"}") && Has("\"peeks\":[]"), "gone");
}

// Arc's Split View: made, resized, dragged into, and closed with the bar that would fill it. Leaves the tabs it found.
void Split() {
  const std::string before = Selected();
  Expect(Send(R"({"do":"openTab","url":"https://split.test/one","title":"One"})"), "a tab of today's");
  const std::string page = Selected();
  Expect(Send(R"({"do":"paneArea","x":1010,"y":610})") && !Has("\"panes\":{"), "a page alone draws no panes");
  Expect(Key(0xBB, kCtrl | kAlt | kShift, kBefore) + Key(0xBB, kCtrl | kAlt | kShift, kAfter) == 1, "Add Split View's keys");
  Expect(Has("\"panes\":{") && Has("\"empty\":true") && Has("\"bar\":{") && Has("Search or Enter URL"), "an empty pane, and the bar to fill it");
  const std::string empty = Selected();
  Expect(Has("\"pane\":\"" + empty + "\""), "which opens over it");
  Expect(empty != page && Has("\"width\":500,\"x\":0") && Has("\"width\":500,\"x\":510"), "two halves with Arc's gap");
  Expect(Send(R"({"do":"barEscape"})") && !Has("\"panes\":{") && Selected() == page, "Esc takes the pane away");

  Expect(Send(R"({"do":"perform","title":"addRightSplit"})") && Send(R"({"do":"barQuery","title":"https://split.test/two"})") &&
             Send(R"({"do":"barReturn"})"), "a page typed for it");
  const std::string two = Selected();
  Expect(In("today", "2 Tabs") && Has("split.test/two") && !Has("\"empty\":true") && two != page, "fills it");
  Expect(Key(0x09, kCtrl, kBefore) == 1, "the tab switcher");
  for (int i = 0; i < 20 && !Has("\"switcher\":{"); ++i) Settle();
  Expect(Has("\"panes\":[{\"id\":\"" + page + "\",\"url\":\"https://split.test/one\",\"width\":73,\"x\":4},{\"id\":\"" + two) && Has("\"width\":73,\"x\":81"), "has a split's pages side by side on one card");
  Key(0x1B, kCtrl, kBefore);
  Key(0x11, 0, 3);
  Expect(Has("\"navigationInBar\":true") && !Has("\"addressInBar\""), "a split's panes have the arrows, the sidebar keeps the address");
  Expect(Send(R"({"do":"perform","title":"newTab"})") && Has("\"bar\":{") && !Has("\"pane\":\"") && Send(R"({"do":"barEscape"})"), "a new tab's bar is the window's");
  Expect(Send(R"({"do":"pageNav","id":")" + two + R"(","back":true,"forward":false,"on":true,"colour":"#101010"})") &&
             Has("\"back\":true") && Has("\"loading\":true") && Has("\"fill\":\"#101010\""), "its bar knows its page");
  Expect(!Has("rgb(16 16 16)") && Send(R"({"do":"openSettings","title":"sidebar"})") && Send(R"({"do":"setSetting","title":"sidebarFollowsPage","url":"on"})") && Has("rgb(16 16 16)") && Send(R"({"do":"setSetting","title":"sidebarFollowsPage","url":"off"})") && !Has("rgb(16 16 16)") && Send(R"({"do":"closeSettings"})"), "the sidebar takes the page's colour, when asked");

  Expect(Send(R"({"do":"divider","title":"drag","n":0,"x":100})") && Has("\"width\":600,\"x\":0"), "a divider follows the pointer");
  Expect(Send(R"({"do":"divider","title":"drag","n":0,"x":150})") && Has("\"width\":650,\"x\":0"), "from where it was pressed");
  Expect(Send(R"({"do":"divider","title":"end"})") && Has("\"width\":650,\"x\":0"), "and stays");
  Expect(Send(R"({"do":"divider","title":"even","n":0})") && Has("\"width\":500,\"x\":0"), "a double click evens them");
  Expect(!Send(R"({"do":"divider","title":"drag","n":1,"x":1})"), "there is one");

  Expect(Send(R"({"do":"perform","title":"focusPaneLeft"})") && Selected() == page, "the pane on the left");
  Expect(Send(R"({"do":"perform","title":"nextSplitPane"})") && Selected() == two, "the next one");
  Expect(Send(R"({"do":"perform","title":"splitPane1"})") && Selected() == page, "the first");
  Expect(Send(R"({"do":"paneAct","id":")" + two + R"(","title":"focus"})") && Selected() == two, "the one clicked");
  Expect(Send(R"({"do":"setSetting","title":"splitStacks","url":"on"})") && Has("\"title\":\"Layout\"") && Has("\"layout\":{\"across\":true,\"lines\":[1,1]}") && Has("\"layout\":{\"across\":false,\"lines\":[1,1]}"), "Split View Options has a picture of each layout");
  Expect(Send(R"({"do":"paneAct","id":")" + two + R"(","title":"layout:rows"})") && Has("\"height\":300,\"width\":1010") && Has("\"vertical\":true"), "stacked");
  Expect(Send(R"({"do":"paneAct","id":")" + two + R"(","title":"flip"})") && Has("\"vertical\":false"), "and back");
  Expect(Send(R"({"do":"paneMove","id":")" + two + R"(","x":20,"y":300})") && state.find("\"id\":\"" + two) < state.find("\"id\":\"" + page), "dragged onto the other they swap");
  // [PaneMoveDrag] On the way there the window shows the split as it would be, and its place empty.
  const auto pane = [&](const char* title, const std::string& at) { return Send(R"({"do":"paneMove","id":")" + two + R"(","title":")" + title + "\"" + at + "}"); };
  Expect(pane("lift", R"(,"x":100,"y":10)") && Has("\"lifted\":true") && Has("\"region\":{") && Has("\"dividers\":[]"), "lifted by its bar its place is empty");
  Expect(pane("drag", R"(,"x":900,"y":300)") && state.find("\"id\":\"" + page) < state.find("\"id\":\"" + two), "the panes make room");
  Expect(pane("cancel", "") && state.find("\"id\":\"" + two) < state.find("\"id\":\"" + page) && !Has("\"lifted\":true") && !Has("\"region\":{"), "Esc puts it back");
  Expect(pane("lift", R"(,"x":100,"y":10)") && pane("drag", R"(,"x":900,"y":300)") && pane("drop", "") && state.find("\"id\":\"" + page) < state.find("\"id\":\"" + two), "let go it stays");
  Expect(!pane("drop", "") && Send(R"({"do":"paneMove","id":")" + two + R"(","x":20,"y":300})"), "once; and as it was");

  orders.clear();
  Expect(Send(R"({"do":"paneAct","id":")" + page + R"(","title":"reload"})") && orders == R"({"run":{"do":"reload","id":")" + page + "\"}}", "a bar acts on its own page");

  // A middle click on a link, with its switch.
  const auto middle = [&](int held) { return Send(R"({"do":"linkOpens","id":")" + page + R"(","url":"https://split.test/middle","title":"behind","n":)" + std::to_string(held) + R"(,"y":0.1})"); };
  const auto adds = [](const char* on) { return Send(R"({"do":"openSettings","title":"views"})") && Send(std::string(R"({"do":"setSetting","title":"splitMiddleClickAddsPane","url":")") + on + "\"}") && Send(R"({"do":"closeSettings"})"); };
  Expect(!middle(8) && adds("on") && !middle(1) && In("today", "2 Tabs"), "opens a tab behind, as Ctrl-click still does");
  Expect(middle(8) && In("today", "3 Tabs") && Has("split.test/middle"), "or a new pane");
  Expect(Send(R"({"do":"perform","title":"closeSplitPane"})") && In("today", "2 Tabs") && adds("off"), "closed");

  // Another tab let go on the right of the panes, then a pane's middle.
  Expect(Send(R"({"do":"openTab","url":"https://split.test/three","title":"Three"})"), "a tab to drag");
  const std::string three = Selected();
  Expect(Send(R"({"do":"selectTab","id":")" + page + R"("})") && Send(R"({"do":"paneDrag","id":")" + three + R"(","x":1000,"y":300})") &&
             Has("\"region\":{") && Has("Add Right Split"), "over an edge a room opens");
  Expect(Send(R"({"do":"paneDrag","id":")" + three + R"(","x":750,"y":300})") && Has("\"region\":{"), "the pointer in it keeps it");
  Expect(Send(R"({"do":"paneDrag","id":")" + three + R"("})") && !Has("\"region\":{"), "it goes with the pointer");
  Expect(!Send(R"({"do":"paneDrop","id":")" + three + R"("})"), "nothing lands outside");
  Expect(Send(R"({"do":"paneDrag","id":")" + three + R"(","x":1000,"y":300})") && Send(R"({"do":"paneDrop","id":")" + three + R"("})") &&
             In("today", "3 Tabs") && Selected() == three && !Has("\"region\":{"), "dropped, it is a pane");
  Expect(!Has("\"splitFull\":true") && Send(R"({"do":"openLinkInSplit","url":"https://split.test/full","id":")" + three + R"("})") && In("today", "4 Tabs") && Has("\"splitFull\":true"),
         "with four it is full, for the + menu's New Split");
  Expect(Send(R"({"do":"perform","title":"closeSplitPane"})") && In("today", "3 Tabs") && !Has("\"splitFull\":true") && Send(R"({"do":"selectTab","id":")" + three + R"("})"), "and with three again not");
  Expect(Send(R"({"do":"perform","title":"separateFromSplit"})") && In("today", "2 Tabs") && In("today", "Three"), "and a tab again");

  // On a row's middle, and out through its menu.
  const std::string split = IdOf("2 Tabs");
  Expect(Send(R"({"do":"combine","id":")" + three + R"(","url":")" + split + R"("})") && In("today", "3 Tabs"), "a split's row takes it");
  Expect(Send(R"({"do":"act","id":")" + split + R"(","title":"rename"})") && Send(R"({"do":"renameItem","id":")" + split + R"(","title":"Both"})") &&
             Has("\"named\":true") && In("today", "Both"), "it can have a name");
  Expect(Send(R"({"do":"act","id":")" + split + R"(","title":"resetName"})") && In("today", "3 Tabs"), "and lose it");
  Expect(Send(R"({"do":"act","id":")" + split + R"(","title":"separateAll"})") && !Has("3 Tabs") && !Has("\"panes\":{"), "Separate All Tabs");
  Expect(Send(R"({"do":"combine","id":")" + three + R"(","url":")" + two + R"(","on":true})") && In("today", "2 Tabs") && Selected() == three, "two rows make one");
  Expect(Send(R"({"do":"closeTab","id":")" + three + R"("})") && !Has("2 Tabs"), "closing one leaves the other a tab");
  // [PageSplitDrop.swapped] The press opened the dragged tab: over the page the one from before it is back, and they split.
  Expect(Send(R"({"do":"selectTab","id":")" + page + R"("})") && Send(R"({"do":"selectTab","id":")" + two + R"(","title":"press"})") && Selected() == two, "a press opens a tab");
  const auto over = [&](const char* at) { return Send(R"({"do":"paneDrag","id":")" + two + "\"" + at + "}"); };
  Expect(over(R"(,"x":1000,"y":300)") && Selected() == page && Has("\"region\":{") && Has("\"sideways\":true"), "over the page the one before it is shown again");
  Expect(over("") && Selected() == two && !Has("\"region\":{") && Has("\"panes\":{"), "it leaves: it is open, and its page has a place to slide from");
  Expect(over(R"(,"x":1000,"y":300)") && Send(R"({"do":"paneDrop","id":")" + two + R"("})") && Selected() == two && In("today", "2 Tabs"), "let go, the two are a split");
  Expect(Send(R"({"do":"perform","title":"separateFromSplit"})") && !Has("2 Tabs"), "a tab again");
  // A page's link: the page has it but at its edges [SplitDropProposal.linkEdgeBand].
  const auto link = [&](const char* verb, const char* more) { return Send(std::string(R"({"do":")") + verb + R"(","url":"https://split.test/dropped")" + more + "}"); };
  Expect(Send(R"({"do":"selectTab","id":")" + page + R"("})") && link("paneDrag", R"(,"x":600,"y":300)") && !Has("\"region\":{") && !link("paneDrop", ""), "a link is the page's");
  Expect(link("paneDrag", R"(,"x":1000,"y":300)") && Has("\"region\":{"), "but not at its edge");
  Expect(link("paneDrop", R"(,"name":"Dropped")") && In("today", "2 Tabs") && Has("split.test/dropped") && !Has("\"region\":{"), "let go there it is a pane");
  Expect(Send(R"({"do":"perform","title":"closeSplitPane"})") && !Has("2 Tabs") && Selected() == page, "closed");
  Expect(Send(R"({"do":"selectTab","id":")" + page + R"("})") && Send(R"({"do":"openLinkInSplit","url":"https://split.test/four","id":")" + page + R"("})") &&
             Has("split.test/four") && Has("\"panes\":{"), "a link's Open Link in Split View");
  Expect(Send(R"({"do":"perform","title":"closeSplitPane"})") && !Has("\"panes\":{") && Selected() == page, "Close this Split Pane");
  Expect(Send(R"({"do":"perform","title":"toggleToolbar"})") && Count("\"focused\":") == 1 && Has("\"kind\":\"addSplit\""), "a page alone has its bar when asked");
  Expect(Has("\"copyURL\":\"") && Has("\"toggleToolbar\":\""), "with the keys of its commands");
  Expect(Has("\"navigationInBar\":true") && Has("\"addressInBar\":true"), "which has the address and the arrows in the sidebar's place");
  Expect(Send(R"({"do":"perform","title":"toggleToolbar"})") && !Has("\"panes\":{") && !Has("\"navigationInBar\"") && !Has("\"addressInBar\""), "and none by default");
  {
    char blocked[37] = "";
    const std::string opener = Selected();
    Expect(Open("about:blank#blocked", opener.c_str(), 1, blocked) && Selected() == blocked && Has("\"title\":\"about:blank#blocked\"") && !Has("\"panes\":{"),
           "a window a page opens on an address it may not is a tab with its own name, not a New Tab");
    Expect(Send(std::string(R"({"do":"closeTab","id":")") + blocked + R"("})") && Selected() == opener, "closed, its page is back");
  }
  Expect(Send(R"({"do":"closeTab","id":")" + two + R"("})"), "the test's own tabs go");
  Expect(Send(R"({"do":"closeTab","id":")" + page + R"("})"), "both");
  if (!before.empty()) Expect(Send(R"({"do":"selectTab","id":")" + before + R"("})"), "back where it was");
}

// The windows share the tabs; each has its own bar, space and shown tab (Shared.swift).
bool Pointer(int x, int bits = 6, int y = 300) {
  return Send("{\"do\":\"pointer\",\"x\":" + std::to_string(x) + ",\"y\":" + std::to_string(y) + ",\"width\":1200,\"height\":800,\"n\":" + std::to_string(bits) + "}");
}

void Floating() {
  const auto floats = [] { return Has("\"floating\":{"); };
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + IdOf("Second") + "\"}") && Has("\"tracks\":false") && !floats(), "docked, the pointer isn't followed");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"tracks\":true") && !floats(), "hidden, it is");
  Expect(Pointer(600) && Pointer(3) && !floats(), "at the edge it waits");
  usleep(130 * 1000);
  Expect(Pointer(3), "still there");
  Until([&] { return floats(); }, "the sidebar comes out");
  Expect(Has("\"placed\":false"), "sliding");
  Expect(Send("{\"do\":\"sidebarHold\",\"on\":true}") && Pointer(900) && Send("{\"do\":\"sidebarHold\",\"on\":false}") && floats(), "a menu holds it");
  Expect(Pointer(901), "the pointer leaves");
  Until([&] { return !floats(); }, "it goes back");

  Expect(Key(' ', kCtrl, kAfter) == 1 && floats(), "Ctrl+Space reveals the tab");
  Expect(Pointer(900), "the pointer elsewhere");
  Settle();
  Expect(floats(), "keeps it");
  Expect(Key(27, 0, kBefore) == 1 && !floats() && Key(27, 0, kBefore) == 0, "Esc sends it back, and is the page's again");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sidebar\":true"), "docked again");

  const auto resize = [](const char* what, int by = 0) { return Send(std::string("{\"do\":\"sidebarResize\",\"title\":\"") + what + "\",\"x\":" + std::to_string(by) + ",\"y\":200}"); };
  Expect(resize("begin") && resize("drag", -28) && Has("\"sidebarWidth\":300"), "its edge follows the pointer");
  Expect(resize("drag", -300) && Has("\"sidebar\":false") && Has("\"sidebarWidth\":328"), "it hides, and keeps its width");
  Expect(resize("drag", -200) && Has("\"sidebar\":true") && Has("\"sidebarWidth\":164"), "and comes back");
  Expect(resize("end") && resize("reset") && Has("\"sidebarWidth\":228"), "two clicks: 228");
  Expect(resize("begin") && resize("drag", 72) && resize("end") && Has("\"sidebarWidth\":300"), "wider");

  Expect(Key(' ', kCtrl, kAfter) == 1 && Has("\"ring\":\"" + IdOf("Second")), "docked, the keyboard is on the open tab");
  Expect(Send("{\"do\":\"ring\",\"title\":\"ArrowUp\"}") && !Has("\"ring\":\"" + IdOf("Second")), "and walks");
  Expect(Send("{\"do\":\"ring\",\"title\":\"ArrowDown\"}") && Send("{\"do\":\"ring\",\"title\":\"Enter\"}") && !Has("\"ring\":"), "Return opens the row");
  Expect(Key(' ', kCtrl, kAfter) == 1 && Send("{\"do\":\"ring\",\"title\":\"c\"}") && Has("\"bar\":{") && Has("\"query\":\"c"), "a letter goes to the command bar");
  Expect(Send("{\"do\":\"barClose\"}"), "which closes");
}

void Windows() {
  const std::string first = window, second = IdOf("Second");
  Expect(Send("{\"do\":\"windowFrame\",\"x\":40,\"y\":50,\"width\":900,\"height\":600,\"screen\":[0,0,1920,1080]}"), "takes its place");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + second + "\"}"), "a tab is shown");
  orders.clear();
  Expect(Key('N', kCtrl, kBefore) == 1 && orders.find("\"do\":\"newWindow\"") != std::string::npos, "Ctrl+N asks for a window");
  double frame[4] = {};
  Expect(NewWindow(false, frame) == 1 && window != first && Has("\"bar\":{"), "which opens with its bar up");
  Expect(frame[0] == 62 && frame[1] == 72 && frame[2] == 900, "22 px down and right of the one in use");
  Expect(states[first].find("\"bar\":{") == std::string::npos, "and only there");
  Expect(Send("{\"do\":\"barClose\"}") && In("today", "Second"), "it lists the same tabs");

  // One page, one window: the one in use has it.
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + second + "\"}") && Has("\"elsewhere\":[]"), "the window in use has the page");
  const std::string away = "\"elsewhere\":[\"" + second + "\"]";
  Expect(states[first].find(away) != std::string::npos, "the other shows it is elsewhere");
  const std::string other = window;
  Turn(first);
  Expect(Send("{\"do\":\"activateWindow\"}") && Has("\"elsewhere\":[]") && states[other].find(away) != std::string::npos, "until it is used");
  Turn(other);
  Expect(Send("{\"do\":\"activateWindow\"}"), "the other is used again");
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/w\",\"title\":\"InOther\"}") && states[first].find("InOther") != std::string::npos &&
             states[first].find("\"selectedTab\":\"" + second) != std::string::npos,
         "a tab opened in one shows in the other's list, not on its screen");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf("InOther") + "\"}"), "and goes");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}") && Has("\"sidebar\":false") && states[first].find("\"sidebar\":true") != std::string::npos,
         "each has its own sidebar");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleSidebar\"}"), "shown again");

  orders.clear();
  Expect(Key('N', kCtrl | kShift, kBefore) == 1 && orders.find("newIncognitoWindow") != std::string::npos, "Ctrl+Shift+N asks for an incognito one");
  Expect(NewWindow(true) == 1 && Has("\"incognito\":true") && Has("\"standalone\":true") && !Has("Second") && !Has("Travail"), "with nothing of the others'");
  const std::string incognito = window;
  const std::string light = states[first];
  Expect(Send("{\"do\":\"systemDark\",\"on\":true}") && states[first] == light, "and its own dark, which says nothing of the system");
  Expect(Send("{\"do\":\"barClose\"}") && Send("{\"do\":\"openTab\",\"url\":\"https://example.com/secret\",\"title\":\"Secret\"}"), "a tab there");
  Expect(In("today", "Secret") && states[first].find("Secret") == std::string::npos, "is its own");
  Expect(Send("{\"do\":\"download\",\"n\":90,\"state\":\"running\",\"title\":\"hidden.zip\",\"path\":\"/tmp/hidden.zip\",\"x\":1,\"y\":2}") && Has("\"progress\":0.5"),
         "and so is a download");
  Expect(states[first].find("\"progress\":0.5") == std::string::npos, "which the others don't show");
  orders.clear();
  Expect(Send("{\"do\":\"openTab\",\"url\":\"chrome://settings/\"}") && !Has("chrome://settings") && states[other].find("chrome://settings") != std::string::npos &&
             orders.find("activateWindow") != std::string::npos,
         "Chrome's settings open in the normal window last used, which comes to the front");
  cra_shell_window_closed(incognito.c_str());

  Turn(other);
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + state.substr(state.find("\"selectedTab\":\"") + 15, 36) + "\"}"), "which closes");
  orders.clear();
  Expect(Send("{\"do\":\"perform\",\"title\":\"newBlankWindow\"}") && NewWindow(false) == 1 && Has("\"standalone\":true") && Has("\"incognito\":false") && !Has("Second"),
         "a Blank Window has a sidebar of its own");
  Expect(Has("\"moveTo\":[{") && states[other].find("\"moveTo\"") == std::string::npos, "whose tabs can move to a space");
  const std::string blank = window, own = state.substr(state.find("\"focusedSpace\":\"") + 16, 36), to = state.substr(state.find("\"moveTo\":["), 200);
  const std::string target = to.substr(to.find("\"id\":\"") + 6, 36);
  Expect(Send("{\"do\":\"barClose\"}") && Send("{\"do\":\"openTab\",\"url\":\"https://example.com/one\",\"title\":\"Blank one\"}") &&
             Send("{\"do\":\"openTab\",\"url\":\"https://example.com/two\",\"title\":\"Blank two\"}"), "two tabs in it");
  const std::string shown = state.substr(state.find("\"selectedTab\":\"") + 15, 36);
  orders.clear();
  Expect(!Act(own, "moveTo") && !Act(own, "moveTo", ",\"url\":\"" + own + "\"") && Act(own, "moveTo", ",\"url\":\"" + target + "\""), "Move to… a space");
  Expect(orders.find("closeWindowOnceGiven") != std::string::npos && orders.find("activateWindow") != std::string::npos && !In("today", "Blank one"), "lets them go, and closes once the page is given");
  Expect(state.find("\"peeks\":[{\"id\":\"" + shown) != std::string::npos, "keeping it until then");
  std::string normal;
  for (const auto& [id, told] : states) {
    if (id != blank && told.find("\"selectedTab\":\"" + shown) != std::string::npos) normal = id;
  }
  Expect(!normal.empty(), "the open one shows in a normal window");
  cra_shell_window_closed(blank.c_str());
  Turn(normal);
  Expect(In("today", "Blank one") && In("today", "Blank two") && !Has("This Window"), "with the others, on top of Today");
  Expect(Send("{\"do\":\"act\",\"id\":\"" + IdOf("Blank one") + "\",\"title\":\"archive\"}") && Send("{\"do\":\"act\",\"id\":\"" + IdOf("Blank two") + "\",\"title\":\"archive\"}"), "gone again");
  Turn(first);
  Expect(NewWindow(false) == 2 && !Has("\"selectedTab\":\"") && Has("\"alone\":true"), "a window of the engine's own has no tab, and the search in its middle");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Has("\"searching\":true") && Has("\"bar\":{") && !Has("\"tip\":{"), "which Ctrl+T types in, with nothing else");
  cra_shell_window_closed(window.c_str());
  Turn(first);
}

bool Ordered(const std::string& text) { return orders.find(text) != std::string::npos; }

// Little Windows: Ctrl+Alt+N's card, one on a link, its page sent to a space, and what goes by itself.
void Little() {
  const std::string first = window;
  orders.clear();
  Expect(Key('N', kCtrl | kAlt, kBefore) == 1 && Ordered("\"do\":\"newWindow\""), "Ctrl+Alt+N asks for a window");
  double frame[4] = {};
  Expect(NewWindow(false, frame) == 1 && Has("\"card\":true") && Has("\"bar\":{") && Has("\"standalone\":true"), "which is a card with its bar up");
  Expect(frame[0] == 1920 - 20 - 490 && frame[1] == 20 && frame[2] == 490 && frame[3] == 329, "at the top right of the screen");
  Expect(!Has("Second") && states[first].find("\"card\"") == std::string::npos, "with no list of tabs, and the others know nothing of it");
  std::string card = window;
  // It opens in the browser's appearance, its bar with it, and keeps it (#1178).
  const size_t bar = state.find("\"bar\":{"), look = state.find("\"card\":{\"bar\":\"rgb(", bar);
  Expect(look != std::string::npos && Has("\"light\":true"), "in Light it is light");
  Expect(Send("{\"do\":\"systemDark\",\"on\":true}") && Has("\"card\":{\"bar\":\"rgb("), "and stays so");
  Expect(Send("{\"do\":\"systemDark\",\"on\":false}"), "as before");
  Expect(Send("{\"do\":\"activateWindow\"}") &&
             Send("{\"do\":\"windowFrame\",\"x\":1410,\"y\":20,\"width\":490,\"height\":329,\"screen\":[0,0,1920,1080]}"), "it is there");
  orders.clear();
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"example.com/little\",\"on\":true}") && Send("{\"do\":\"barReturn\",\"on\":false}"), "an address in it");
  Until([] { return Has("example.com/little") && Has("\"card\":false"); }, "makes it a whole Little Window");
  Expect(Ordered("\"do\":\"placeWindow\"") && Ordered("\"text\":\"500 20 1400 900\""), "its top right corner where the card's was");
  Expect(Has("\"host\":\"example.com\"") && !Has("\"bar\":{"), "with the site in its strip");
  const size_t at = state.find("\"little\":{");
  const std::string page = state.substr(state.find("\"selectedTab\":\"") + 15, 36);
  Expect(at != std::string::npos && state.find("\"peeks\":[{\"id\":\"" + page) != std::string::npos, "and its page the engine's to load");
  Expect(Send("{\"do\":\"pageChanged\",\"id\":\"" + page + "\",\"url\":\"https://example.com/little\",\"title\":\"Small\"}"), "it loads");
  orders.clear();
  Expect(Send("{\"do\":\"little\",\"title\":\"copyURL\"}") && Ordered("\"do\":\"copy\"") && Has("Copied Current URL"), "copies its address");

  // Clicks in its page: Ctrl loads there, Ctrl+Alt opens another, Alt too loads there.
  const auto link = [&](const char* how, int held) {
    return Send("{\"do\":\"linkOpens\",\"id\":\"" + page + "\",\"url\":\"https://example.com/next\",\"title\":\"" + how + "\",\"n\":" + std::to_string(held) + ",\"y\":0.05,\"on\":false}");
  };
  orders.clear();
  Expect(link("behind", kCtrl) && Ordered("\"do\":\"navigate\"") && !Ordered("newWindow"), "a Ctrl-click loads in it");
  orders.clear();
  Expect(link("download", kAlt) && Ordered("\"do\":\"navigate\""), "an Alt-click too, not a download");
  Expect(!link("download", 0) && !link("link", 0), "a download and a plain click are the page's");
  orders.clear();
  Expect(link("behind", kCtrl | kAlt) && !Ordered("\"do\":\"find\""), "a Ctrl+Alt-click is Cra's");
  Expect(Send("{\"do\":\"download\",\"id\":\"" + page + "\",\"n\":91,\"state\":\"running\",\"title\":\"small.zip\",\"path\":\"/tmp/small.zip\",\"x\":1,\"y\":4}") &&
             state.find("small.zip", state.find("\"little\":{")) != std::string::npos, "its page's download is in its card");
  Expect(Send("{\"do\":\"download\",\"id\":\"" + page + "\",\"n\":91,\"state\":\"cancelled\",\"title\":\"small.zip\",\"path\":\"/tmp/small.zip\",\"x\":1,\"y\":4}"), "until it ends");

  // Two fingers across its strip [LittleBarSwipe].
  const auto strip = [&](const char* x) {
    return Send(R"({"do":"little","title":"swipeBegan"})") && Send(std::string(R"({"do":"little","title":"swipe","y":0,"x":)") + x + "}") && Send(R"({"do":"little","title":"swipeEnded"})");
  };
  Expect(Send("{\"do\":\"pageNav\",\"id\":\"" + page + "\",\"back\":true,\"forward\":true,\"on\":false}"), "it went on");
  orders.clear();
  Expect(strip("50") && !Ordered("goBack") && strip("70") && Ordered("goBack") && !Ordered("goForward") && strip("-70") && Ordered("goForward"), "a swipe goes back, or forward");

  // Its profile, once there are several: it asks, loads the page there, and its site keeps it.
  Expect(!Has("\"profiles\":[{\"name\":") && Send("{\"do\":\"newProfile\",\"title\":\"Tide\"}") && Has("\"profile\":\"Default\",\"profiles\":[{\"name\":\"Default\",\"on\":true}"), "the profile shows");
  const size_t tide = state.find("\"name\":\"Tide\"", state.find("\"little\":{"));
  const std::string other = state.substr(state.rfind("\"id\":\"", tide) + 6, 36);
  const std::string to = "{\"do\":\"little\",\"title\":\"profile\",\"url\":\"" + other + "\"}";
  Expect(Send(to) && Has("Open this page in Tide?") && Send("{\"do\":\"dialog\",\"n\":1}") && Has("\"profile\":\"Default\""), "asks first");
  Expect(Send(to) && Send("{\"do\":\"dialog\",\"n\":0,\"on\":true}") && Has("\"profile\":\"Tide\"") && Has("\"peeks\":[{\"id\":\"" + page + "\",\"profile\":\"Profile "), "the page is that profile's");
  Expect(Send("{\"do\":\"little\",\"title\":\"profile\"}") && !Has("Open this page in") && Has("\"profile\":\"Default\"") && !Send("{\"do\":\"little\",\"title\":\"profile\",\"url\":\"" + page + "\"}"), "and asks no more");

  // To a space: the very page becomes a tab of the browser window's.
  orders.clear();
  Expect(Send("{\"do\":\"little\",\"title\":\"open\"}") && Ordered("\"do\":\"rename\"") && Ordered("closeWindowOnceGiven") && Ordered("activateWindow"), "Open sends it to the space");
  Expect(states[first].find("\"Small\"") != std::string::npos, "where it is a tab");
  cra_shell_window_closed(card.c_str());
  Turn(first);
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf("Small") + "\"}"), "which closes");

  // Ctrl+Y: an empty one grows into History (#2320).
  Expect(Send("{\"do\":\"perform\",\"title\":\"newLittleWindow\"}") && NewWindow(false) == 1 && Send("{\"do\":\"activateWindow\"}"), "a card for History");
  Expect(Send("{\"do\":\"perform\",\"title\":\"viewArchive\"}") && Has("chrome://history") && Has("\"card\":false") && !Has("\"bar\":{"), "it opens in the card, now a whole window");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  Expect(!Has("chrome://history"), "and not in the browser window");

  // A card left goes; a link from outside has its own window, archived as it closes.
  Expect(Send("{\"do\":\"perform\",\"title\":\"newLittleWindow\"}") && NewWindow(false) == 1 && Send("{\"do\":\"activateWindow\"}"), "another card");
  orders.clear();
  Expect(Send("{\"do\":\"pointerAway\"}") && Ordered("\"do\":\"fadeWindow\"") && Ordered("\"n\":190"), "fades out once it isn't in use");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  orders.clear();
  Expect(Send("{\"do\":\"outsideLink\",\"url\":\"https://example.com/outside\"}") && Ordered("newWindow"), "another program's link asks for a window");
  Expect(NewWindow(false, frame) == 1 && Has("\"host\":\"example.com\"") && Has("\"card\":false") && frame[2] == 1400 && frame[3] == 900, "a Little one");
  cra_shell_window_closed(window.c_str());
  Turn(first);
  Expect(!Has("example.com/outside\""), "in no list once closed");
}

// Ad blocking: what the engine is told, the site's own switch, pop-ups, a page's styles and the lists' sheet.
void Blocking() {
  const auto wait = [](const char* what, const char* told) { Until([&] { return Ordered(told); }, what); };
  const std::string page = "0E7A7C0E-0000-4000-8000-000000000001";
  const auto popup = [](const char* opener) {
    return Send("{\"do\":\"popupOpens\",\"url\":\"https://pop.example/x\",\"path\":\"" + std::string(opener) + "\"}");
  };
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"privacy\"}") && Has("\"id\":\"adBlockingLevel\"") && !Has("\"blockLists\":{"), "Privacy's page");
  Until([] { return Has("In use: "); }, "the built-in lists are in use");
  Expect(!popup("https://news.example/"), "no pop-up is stopped yet");

  // Edit Ad Block Filters… opens them ready to type in.
  Expect(Send("{\"do\":\"perform\",\"title\":\"editAdBlockFilters\"}") && Has("\"blockLists\":{") && Has("\"edits\":1") && Send("{\"do\":\"perform\",\"title\":\"editAdBlockFilters\"}") && Has("\"edits\":2"), "asked for again");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"close\"}") && Send("{\"do\":\"blockLists\",\"title\":\"open\"}") && Has("\"blockLists\":{") && !Has("\"edits\":"), "but not by its button");
  // My filters: a domain, a hidden element, a pop-up and a scriptlet.
  orders.clear();
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"blockLists\",\"url\":\"\"}") && Has("\"name\":\"AdAway\"") && Has("\"title\":\"Ad blocking\""), "Advanced… opens the lists");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"personal\",\"url\":\"||mine.example^\\nnews.example##.craPromoBox\\n||pop.example^$popup\\nnews.example##+js(set, adsOff, true)\"}"), "My filters");
  wait("the engine gets new rules", "\"do\":\"networkRules\"");
  wait("and the scriptlets", "adsOff");
  const size_t rules = orders.rfind("\"do\":\"networkRules\",\"id\":\"");
  Expect(rules != std::string::npos, "with their revision");
  const std::string revision = orders.substr(rules + 26, 36);
  Until([&] { return popup("https://news.example/"); }, "a pop-up the lists name is stopped");
  orders.clear();
  Expect(Send("{\"do\":\"rulesTaken\",\"id\":\"" + revision + "\",\"on\":true}"), "the engine has the rules");
  wait("so it needs no domains of its own", "\"do\":\"blockedDomains\",\"text\":\"\"");

  // A page's styles.
  orders.clear();
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + page + "\",\"url\":\"https://news.example/a\"}"), "a page commits");
  wait("its ads are hidden", ".craPromoBox");
  Expect(Ordered("\"do\":\"evaluate\"") && Ordered(page), "in that page");
  orders.clear();
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + page + "\",\"url\":\"https://other.example/\"}"), "it goes elsewhere");
  Settle();
  Expect(!Ordered(".craPromoBox"), "where that rule isn't");

  // The site's own switch.
  Expect(Send("{\"do\":\"closeSettings\"}") && Send("{\"do\":\"openTab\",\"url\":\"https://news.example/a\",\"title\":\"News\"}") &&
             Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"detail\":\"On\",\"id\":\"blocking\""), "Ad Blocking is on for the site");
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + page + "\",\"url\":\"https://news.example/a\"}"), "a page of it");
  Settle();
  orders.clear();
  Expect(Send("{\"do\":\"siteAct\",\"title\":\"blocking\"}") && Has("Off \xC2\xB7 Reload page"), "and goes off, with the panel open");
  wait("the engine leaves the site alone", "\"do\":\"pausedHosts\",\"text\":\"news.example\"");
  wait("the page gets its elements back", "\"do\":\"evaluate\"");
  Expect(!Ordered(".craPromoBox"), "and hides none");
  Expect(!popup("https://news.example/"), "its pop-ups open");
  Expect(popup("https://other.example/"), "another site's don't");
  Expect(Send("{\"do\":\"siteAct\",\"title\":\"blocking\"}") && Has("\"detail\":\"On\",\"id\":\"blocking\"") && Send("{\"do\":\"siteControls\",\"on\":false}"), "on again");
  // Dark websites: the engine's plan, the site's own switch, and the sites kept light.
  const auto plan = [&](const char* what, const std::string& json) {
    std::string text;
    for (char c : json) { if (c == '"') text += '\\'; text += c; }
    text = "\"do\":\"darkWebsites\",\"text\":\"" + text + "\"";
    wait(what, text.c_str());
  };
  Expect(!Ordered("darkWebsites") && Send("{\"do\":\"openSettings\",\"title\":\"pages\"}") && !Has("Sites kept light") && Send("{\"do\":\"setSetting\",\"title\":\"darkenWebsites\",\"url\":\"on\"}") && Has("Sites kept light"), "Dark websites is off until asked for");
  plan("the engine is told", "{\"dark\":false,\"everywhere\":true,\"light\":[],\"sites\":{}}");
  Expect(Send("{\"do\":\"systemDark\",\"on\":true}"), "in the dark");
  plan("pages are drawn dark", "{\"dark\":true,\"everywhere\":true,\"light\":[],\"sites\":{}}");
  Expect(Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"detail\":\"On\",\"id\":\"darkWebsite\"") && Send("{\"do\":\"siteAct\",\"title\":\"darkWebsite\"}") && Has("\"detail\":\"Off\",\"id\":\"darkWebsite\"") && Send("{\"do\":\"siteControls\",\"on\":false}"), "the site's own switch");
  plan("but this site", "{\"dark\":true,\"everywhere\":true,\"light\":[\"news.example\"],\"sites\":{}}");
  Expect(Has("These sites stay light. 1 site listed.") && Send("{\"do\":\"setSetting\",\"title\":\"lightWebsites\"}") && Has("\"host\":\"news.example\"") && Has("\"title\":\"Sites kept light\"") && Send("{\"do\":\"keepActive\",\"title\":\"close\"}"), "which Settings lists");
  Expect(Send("{\"do\":\"perform\",\"title\":\"toggleDarkWebsiteForSite\"}") && !Has("1 site listed.") && Send("{\"do\":\"perform\",\"title\":\"toggleDarkWebsites\"}") && !Has("Sites kept light"), "the menu's commands do the same");
  plan("nothing is darkened", "{\"dark\":false,\"everywhere\":false,\"light\":[],\"sites\":{}}");
  Expect(Send("{\"do\":\"systemDark\",\"on\":false}") && Send("{\"do\":\"closeSettings\"}"), "as before");
  Expect(Send("{\"do\":\"pageGone\",\"id\":\"" + page + "\"}"), "the page is gone");
  orders.clear();
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf("News") + "\"}"), "so is the tab");

  // The lists' sheet.
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"privacy\"}") && Send("{\"do\":\"blockLists\",\"title\":\"open\"}"), "the lists again");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"add\",\"url\":\"nonsense\"}") && Has("\"problem\":\"Enter the list"), "refuses what is no address");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"add\",\"url\":\"https://lists.example/mine.txt\"}") && Has("\"id\":\"https://lists.example/mine.txt\"") && Has("\"taken\":1"), "takes one");
  Until([] { return Has("Couldn\xE2\x80\x99t reach the list."); }, "says when it can't be reached");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"remove\",\"url\":\"https://lists.example/mine.txt\"}") && !Has("mine.txt"), "and forgets it");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"turn\",\"url\":\"adaway\",\"on\":false}") && !Send("{\"do\":\"blockLists\",\"title\":\"nonsense\"}"), "turns one off");
  orders.clear();
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"close\"}") && Send("{\"do\":\"setSetting\",\"title\":\"blocksAdsAndTrackers\",\"url\":\"off\"}") && !Has("adBlockingLevel"), "off altogether");
  Expect(Send("{\"do\":\"blockLists\",\"title\":\"personal\",\"url\":\"\"}"), "with no filters of mine");
  wait("the engine blocks nothing", "\"do\":\"blocking\",\"n\":0");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"httpsOnly\",\"url\":\"on\"}"), "secure connections only");
  wait("is the engine's to do", "\"do\":\"httpsOnly\",\"n\":1");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"clearData\",\"url\":\"\"}") && !Has("\"settings\":{") && Has("chrome://settings/clearBrowserData"), "Clear… is Chrome's page");
  Expect(Send("{\"do\":\"perform\",\"title\":\"closeTab\"}"), "which closes");
}

#include "sidebar_checks.inc"
#include "command_checks.inc"
#include "capture_checks.inc"
#include "easel_checks.inc"
#include "panel_checks.inc"
// The orders after `from` hold `what`, once they do.
void Ordered(const std::string& what, size_t& from, const char* why) {
  Until([&] { return orders.find(what, from) != std::string::npos; }, why);
  from = orders.find(what, from) + what.size();
}
bool Ask(const std::string& title, const std::string& more = "") { return Send("{\"do\":\"translate\",\"title\":\"" + title + "\"" + more + "}"); }

// The page `id` tells what each of its frames gave, once it is asked.
void Frames(const std::string& id, const std::string& frames, size_t& from) {
  Ordered("\"do\":\"evaluateFrames\",\"id\":\"" + id + "\",\"text\":\"(globalThis.__craTranslate?.take(", from, "the page is asked for its texts");
  const size_t at = orders.find("\"title\":\"", from) + 9;
  Expect(Send("{\"do\":\"evaluated\",\"id\":\"" + id + "\",\"title\":\"" + orders.substr(at, orders.find('"', at) - at) + "\",\"text\":\"" + frames + "\"}"), "its answer is taken");
}
void Translator(const std::string& text) { Send("{\"do\":\"translator\",\"title\":\"said\",\"text\":\"" + text + "\"}"); }

std::string GermanPage(const char* url) {
  char id[37] = "";
  Expect(Open(url, "", 1, id) == 1, "a tab");
  Send("{\"do\":\"pageCommitted\",\"id\":\"" + std::string(id) + "\",\"url\":\"" + url + "\"}");
  Expect(Send("{\"do\":\"pageLanguage\",\"id\":\"" + std::string(id) + "\",\"url\":\"" + url + "\",\"title\":\"de\"}"), "its language");
  Settle();
  return id;
}

// Page translation, the engine's part and the translator's played here (Shell+Translate.swift).
void Translate() {
  size_t from = 0;
  const std::string page = GermanPage("https://zeitung.example/a");
  Ordered("\"do\":\"translateMenu\",\"id\":\"" + page + "\",\"text\":\"Translate to English\"", from, "its menu has the row");
  Expect(Has("\"line\":\"Translation Available\",\"narrow\":\"Translate\",\"page\":\"" + page + "\""), "the sidebar's line");
  Expect(Ask("open", ",\"on\":true") && Has("\"prompt\":\"Translate this page to English?\"") && Has("\"button\":\"Translate\"") && Has("\"title\":\"Choose Another Language\"") &&
             Has("\"title\":\"Always Translate German\"") && Has("\"title\":\"Never Translate This Site\"") && Has("\"field\":true"), "the popover, in the Mac's words");
  Expect(Ask("press") && Has("\"prompt\":\"Download German, English?\"") && Has("1 MB from Mozilla, once.") && Has("\"asks\":true"), "nothing comes before the person knows what");
  Expect(!std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/Translation/de-en"), "and nothing did");
  Expect(Ask("press") && Has("\"progress\":0"), "then it comes");
  Until([] { return !Has("\"asks\":true"); }, "the languages are here");
  Expect(std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/Translation/de-en/model.json") && !std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/Translation/en-de"), "one way, the one asked for");

  // Two frames: neither has the script yet, then both have words.
  Frames(page, R"({\"1\":\"new\",\"7\":\"new\"})", from);
  Ordered("__craTranslate = {", from, "a frame gets the script");
  Ordered("globalThis.__craTranslate.start(1,'en',false)", from, "and starts");
  Expect(Has("\"line\":\"Translation Available\""), "not translated yet");
  Frames(page, R"({\"1\":\"{\\\"u\\\":[[1,\\\"Guten Tag\\\"],[2,\\\"Ein <b i=\\\\\\\"0\\\\\\\">Haus</b>\\\"]],\\\"more\\\":false,\\\"out\\\":2}\",\"7\":\"{\\\"u\\\":[],\\\"more\\\":false,\\\"out\\\":0}\"})", from);
  Ordered("\"do\":\"translatorOpen\",\"text\":", from, "the translator's page opens");
  Expect(orders.find("translatorSay") == std::string::npos, "and is told nothing before it is there");
  Translator(R"({\"ready\":true})");
  Ordered("\"do\":\"translatorSay\"", from, "the texts go to it");
  const std::string say = orders.substr(from, orders.find("{\"run\"", from) - from);
  Expect(say.find("Guten Tag") != std::string::npos && say.find("de-en") != std::string::npos && say.find("model.deen.bin.zst") != std::string::npos, "with the models to use");
  Translator(R"({\"n\":1,\"from\":0,\"texts\":[\"Good day\"],\"done\":false})");
  Ordered("__craTranslate?.put(1,[[1,\\\"Good day\\\"]])", from, "the first is in the page at once");
  Expect(Has("\"line\":\"Translated\"") && Has("\"text\":\"Translated to English\"") && Has("\"translated\":true"), "which reads translated");
  Translator(R"({\"n\":1,\"from\":1,\"texts\":[\"A <b i=\\\"0\\\">house</b>\"],\"done\":true})");
  Ordered("__craTranslate?.put(1,[[2,", from, "then the second");
  Ordered("\"do\":\"translatorClose\"", from, "a while later the translator's page is gone, with its memory");

  // Chromium reads the document again once it has loaded.
  Expect(Send("{\"do\":\"pageLanguage\",\"id\":\"" + page + "\",\"url\":\"https://zeitung.example/a\",\"title\":\"de\"}") && Has("\"line\":\"Translated\""), "which ends nothing");
  // The same document goes on at another address; another has nothing.
  Send("{\"do\":\"pageChanged\",\"id\":\"" + page + "\",\"url\":\"https://zeitung.example/b\"}");
  Expect(Has("\"line\":\"Translated\""), "the same document stays translated");
  Expect(Ask("open") && Has("\"prompt\":\"Translated from German.\"") && Has("\"button\":\"Use Original\""), "its popover");
  Expect(Ask("press") && Has("\"text\":\"Translated back to German\"") && Has("\"line\":\"Translation Available\""), "the original again");
  Ordered("__craTranslate?.stop()", from, "the page's own words");

  // The translator dies on the first words: the page says so.
  Expect(Send("{\"do\":\"translatePage\",\"id\":\"" + page + "\"}"), "from the page's menu, with the languages here");
  Frames(page, R"({\"1\":\"{\\\"u\\\":[[1,\\\"Guten Tag\\\"]],\\\"more\\\":false,\\\"out\\\":1}\"})", from);
  Ordered("\"do\":\"translatorOpen\"", from, "it opens again");
  Send(R"({"do":"translator","title":"gone"})");
  Expect(Has("\"text\":\"Translation error (translation)\"") && Has("\"line\":\"Translation Available\""), "an error, and the page as it was");

  // A file that isn't the one listed.
  Expect(Send("{\"do\":\"pageLanguage\",\"id\":\"" + page + "\",\"url\":\"https://zeitung.example/b\",\"title\":\"fr\"}") && Ask("open") && Ask("press") && Ask("press"), "French is asked for");
  Until([] { return Has("The languages couldn’t be downloaded. Try again later."); }, "a damaged file is refused");
  Expect(!std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/Translation/fr-en"), "and not kept");

  // Another language of the menu: German through English, half of it here already.
  Expect(Send("{\"do\":\"pageLanguage\",\"id\":\"" + page + "\",\"url\":\"https://zeitung.example/b\",\"title\":\"de\"}") && Ask("open") && Ask("to:fr") && Has("Download English, French?") && Ask("cancel") && !Has("\"popover\""), "only what is missing, and Cancel");

  // Selected text.
  const std::string selection = "{\"do\":\"translateText\",\"id\":\"" + page + "\",\"text\":\" Guten Tag \",\"x\":100,\"y\":50,\"width\":80,\"height\":20,\"screen\":[900,600]";
  Expect(Send(selection + ",\"title\":\"de\"}") && Has("\"note\":\"Translating…\"") && Has("\"side\":\"right\",\"x\":180,\"y\":60"), "beside the selection, where the page has most room");
  Ordered("\"do\":\"translatorOpen\"", from, "it opens for it");
  Translator(R"({\"ready\":true})");
  Ordered("\\\"n\\\":3", from, "its text goes");
  Translator(R"({\"n\":3,\"from\":0,\"texts\":[\"Good day &amp; night\"],\"done\":true})");
  Expect(Has("\"text\":\"Good day & night\"") && Ask("selection:copy") && !Has("\"selection\":{\"page\""), "the translation, which Copy takes");
  Ordered("\"do\":\"copy\",\"text\":\"Good day & night\"", from, "to the clipboard");
  Expect(Send(selection + ",\"title\":\"en\"}") && Has("This text is already in English.") && Ask("selection:close"), "one already in the language");

  // The choices.
  Expect(Ask("always") && Ask("open") && Has("\"on\":true,\"title\":\"Always Translate German\""), "always German");
  Expect(Ask("close"), "closed");
  Frames(page, R"({\"1\":\"{\\\"u\\\":[[1,\\\"Tag\\\"]],\\\"more\\\":false,\\\"out\\\":1}\"})", from);
  Ordered("\\\"n\\\":4", from, "which translates the page at once");
  Translator(R"({\"n\":4,\"from\":0,\"texts\":[\"Day\"],\"done\":true})");
  Expect(Has("\"line\":\"Translated\"") && Ask("open") && Ask("press"), "and back");
  Expect(Ask("neverSite") && !Has("\"line\":\"Translation Available\""), "this site no more");
  Expect(Send(R"({"do":"openSettings","title":"privacy"})") && Send(R"({"do":"setSetting","title":"translation","url":""})"), "the settings' list");
  Expect(Has("\"installed\":[{\"detail\":\"1 MB\",\"id\":\"de\",\"title\":\"German\"}]") && Has("\"always\":[{\"id\":\"de\"") && Has("\"sites\":[{\"id\":\"zeitung.example\""), "has them all");
  Expect(Ask("list:never", ",\"text\":\"fr\",\"on\":true") && Has("\"never\":[{\"id\":\"fr\"") && !Ask("list:always", ",\"text\":\"xx\",\"on\":true"), "and takes more");
  Expect(Ask("list:site", ",\"text\":\"zeitung.example\",\"on\":false") && Has("\"sites\":[]"), "or fewer");
  Expect(Ask("list:close") && Send(R"({"do":"closeSettings"})"), "closed");
}

void TranslateAgain() {
  size_t from = 0;
  const std::string page = GermanPage("https://zeitung.example/c");
  Ordered("\"do\":\"evaluateFrames\",\"id\":\"" + page + "\"", from, "German is translated as it opens, with the languages of the last run");
  Frames(page, R"({\"1\":\"{\\\"u\\\":[[1,\\\"Tag\\\"]],\\\"more\\\":false,\\\"out\\\":1}\"})", from);
  Ordered("\"do\":\"translatorOpen\"", from, "the translator opens");
  // The page goes elsewhere meanwhile: what comes late is nothing's.
  Send("{\"do\":\"pageCommitted\",\"id\":\"" + page + "\",\"url\":\"https://other.example/\"}");
  Translator(R"({\"ready\":true})");
  from = orders.size();
  Translator(R"({\"n\":1,\"from\":0,\"texts\":[\"Day\"],\"done\":true})");
  Settle();
  Expect(orders.find("put(", from) == std::string::npos && !Has("\"line\":"), "nothing is left of it");
  Expect(Send(R"({"do":"openSettings","title":"about"})") && Has("Reset Translated-site Prompts") && Send(R"({"do":"setSetting","title":"resetTranslation","url":""})") && !Has("Reset Translated-site Prompts"), "the choices go, and the button says Done");
  Expect(Send(R"({"do":"openSettings","title":"privacy"})") && Send(R"({"do":"setSetting","title":"translation","url":""})") && Has("\"always\":[]") && Has("\"never\":[]"), "all of them");
  Expect(Ask("list:remove", ",\"text\":\"de\"") && Has("\"installed\":[]") && !std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/Translation/de-en"), "and a language");
}

}  // namespace

// New tab opens > Web Page.
void NewTabPage() {
  const auto opens = [](const char* what) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"newTabOpens\",\"url\":\"") + what + "\"}"); };
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Has("Ctrl+Shift+D switches it too.") && opens("webPage") && Send("{\"do\":\"setSetting\",\"title\":\"newTabPageAddress\",\"url\":\"start.example/new\"}"), "Settings has what a new tab opens");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Has("https://start.example/new") && !Has("\"bar\":{"), "a page of one's own, without the bar");
  Expect(Send("{\"do\":\"perform\",\"title\":\"closeTab\"}") && Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && opens("commandBar") && !Has("newTabPageAddress") && Send("{\"do\":\"closeSettings\"}"), "or the bar, as ever");
}

// New tab opens > Home Page (Shell+Home.swift).
void HomePage() {
  const auto home = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"home\",\"title\":\"" + title + "\"" + more + "}"); };
  const auto act = [&](const std::string& what) { return home("act", ",\"url\":\"" + what + "\""); };
  const auto newTab = [] { return Send("{\"do\":\"perform\",\"title\":\"newTab\"}"); };
  const auto dialog = [](const std::string& name, const std::string& url) { return Send("{\"do\":\"dialog\",\"n\":0,\"title\":\"" + name + "\",\"url\":\"" + url + "\"}"); };
  const std::string mark = "\"mark\":true";
  // The tab showing the site, in the sidebar.
  const auto shown = [] {
    const size_t at = state.find("\"unread\":false,\"url\":\"https://github.com/\"");
    return at == std::string::npos ? std::string() : state.substr(state.rfind("\"id\":\"", at) + 6, 36);
  };
  Expect(!home("search") && !Has("\"home\":{"), "no home page with the command bar");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Send("{\"do\":\"setSetting\",\"title\":\"newTabOpens\",\"url\":\"homePage\"}") && Send("{\"do\":\"closeSettings\"}") && !Has("\"home\":{"), "nor over a page");
  Expect(Send("{\"do\":\"paneArea\",\"x\":1000,\"y\":800}") && newTab() && Has("\"home\":{") && Has(mark) && Has("\"searching\":true") && Has("\"bar\":{") && Has("\"bar\":[175,281,652,117]"), "a New Tab with its search open");
  Expect(Has("\"rows\":[]") && Has("\"go\":{\"on\":false,\"title\":\"Go\"}") && !Has("\"greeting\":"), "nothing listed before a word");
  Expect(Has("\"tabs\":[{"), "the other tabs are under its button");
  Expect(Send("{\"do\":\"barEscape\"}") && !Has("\"home\":{") && !Has(mark), "Escape leaves things as they were");
  Expect(newTab() && Send("{\"do\":\"barClose\"}") && Has("\"home\":{") && Has("\"searching\":false") && !Has("\"bar\":{"), "a click away leaves the page at rest");
  Expect(home("type", ",\"name\":\"q\"") && Has("\"query\":\"q\"") && Has("\"searching\":true") && Has("\"on\":true,\"title\":\"") && !Has("\"rows\":[]"), "a key starts the search");
  Expect(Send("{\"do\":\"barEscape\"}") && Has("\"home\":{"), "Escape with a word typed keeps the tab");
  // Its foot, and its menu.
  Expect(Send("{\"do\":\"defaultBrowser\",\"on\":false}") && Has("Yor works best as your default browser") && Has("Try It for a Week") && !Has("\"tip\":"), "it asks to be the default browser");
  orders.clear();
  Expect(home("dismissDefault") && !Has("Yor works best") && Has("\"tip\":{\"keys\":["), "for a week not, and a tip comes back");
#ifndef _WIN32
  // A week's try (OtherBrowser.swift): from once Cra has the links, and back to the browser before.
  Expect(home("tryDefault"), "a week's try");
  Until([] { return orders.find("\"do\":\"defaultBrowser\",\"n\":1") != std::string::npos; }, "asks for the links");
  orders.clear();
  Expect(Send("{\"do\":\"defaultBrowser\",\"on\":true}") && home("switchBack"), "it has them, and goes back");
  Until([] { return orders.find("\"do\":\"defaultBrowser\",\"n\":0") != std::string::npos; }, "to the browser before");
  Expect(Send("{\"do\":\"defaultBrowser\",\"on\":false}") && !Has("Cra works best"), "then asks nothing for a week");
#endif
  Expect(act("toggle.greeting") && Has("\"greeting\":\"Good ") && act("toggle.greeting") && !Has("\"greeting\":\""), "the greeting");
  Expect(!act("toggle.nonsense") && !home("nonsense"), "nothing else");
  // Sites.
  Expect(act("addWebsite") && Has("Add a Website") && Has("\"hints\":[\"Optional\",\"example.com\"]") && dialog("", "github.com") && Has("\"host\":\"github.com\"") && Has("\"at\":[458,432,84,86]"), "a site added shows in the middle");
  Expect(act("addWebsite") && dialog("Docs", "docs.example/start") && Has("\"at\":[412,432,84,86],\"host\":\"github.com\"") && Has("\"at\":[504,432,84,86],\"host\":\"docs.example\",\"title\":\"Docs\",\"url\":\"https://docs.example/start\""), "another beside it");
  Expect(act("addWebsite") && dialog("", "not a site") && !Has("not a site"), "what isn't one adds nothing");
  Expect(home("moveSite", ",\"url\":\"docs.example\",\"n\":-1") && Has("\"at\":[412,432,84,86],\"host\":\"docs.example\"") && !home("moveSite", ",\"url\":\"docs.example\",\"n\":-1"), "moved left, as far as it goes");
  Expect(home("reorder", ",\"url\":\"github.com,docs.example\"") && Has("\"at\":[412,432,84,86],\"host\":\"github.com\"") && !home("reorder", ",\"url\":\"github.com\""), "dragged back");
  Expect(home("editSite", ",\"url\":\"docs.example\"") && Has("Edit “Docs”") && dialog("Manual", "docs.example/all") && Has("\"title\":\"Manual\",\"url\":\"https://docs.example/all\""), "edited in its place");
  Expect(act("ownSites") && Has("\"on\":true,\"title\":\"Sites for This Space Only\"") && home("removeSite", ",\"url\":\"docs.example\"") && !Has("docs.example/all"), "this space's own row");
  Expect(act("ownSites") && Has("docs.example/all"), "the shared one kept its own");
  Expect(home("removeSite", ",\"url\":\"docs.example\"") && !Has("docs.example/all") && !home("site", ",\"url\":\"docs.example\""), "and taken off");
  // Backgrounds.
  Expect(act("background.dusk") && Has("\"background\":{\"colors\":[],\"kind\":\"dusk\"}") && !Has("\"veil\""), "a background");
  Expect(home("mean", ",\"x\":0.2,\"y\":0.15,\"width\":0.3") && Has("\"light\":false") && Has("\"veil\":\"rgb(0 0 0 / "), "and its veil once measured");
  Expect(!home("picture", ",\"path\":\"bm90IGEgcGljdHVyZQ==\"") && home("picture", ",\"path\":\"/9j/4AAQSkZJRg==\"") && Has("\"kind\":\"picture\"") && Has("Your Picture") && !Has("\"data\":"), "a picture of one's own");
  Expect(home("wantPicture") && Has("\"data\":\"/9j/4AAQSkZJRg==\"") && home("havePicture") && !Has("\"data\":"), "told when asked for");
#ifndef _WIN32
  Until([] { return Has("Desktop Wallpaper"); }, "the desktop's own picture is offered where it can be read");
  Expect(act("background.wallpaper") && Has("\"kind\":\"wallpaper\"") && !Has("\"data\":") && home("wantPicture") && Has("\"data\":\"/9j/") && home("havePicture"), "and shown");
  Expect(act("background.picture"), "the other is kept");
#endif
  Expect(act("background.none") && !Has("\"background\":{") && Has("Your Picture"), "none, and it is kept");
  // What it opens fills the tab; one left empty goes.
  orders.clear();
  Expect(home("site", ",\"url\":\"github.com\"") && !Has("\"home\":{") && Ordered("\"do\":\"navigate\"") && Ordered("https://github.com/") && !Has(mark), "a card opens in the tab");
  Expect(newTab() && Has(mark) && Send("{\"do\":\"barClose\"}"), "another New Tab");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + shown() + "\"}") && !Has(mark), "closes once left");
  // Open File…
  Expect(newTab(), "a New Tab");
  orders.clear();
  Expect(home("openFile") && Ordered("\"do\":\"pickFile\"") && Has("\"home\":{") && !Has("\"bar\":{"), "asks for a file");
  const auto picked = [](const std::string& path) { return Send("{\"do\":\"filePicked\",\"path\":\"" + path + "\"}"); };
  Expect(!picked("a page.html") && !Send("{\"do\":\"filePicked\"}") && picked("/home/me/a page#1.html") && !Has("\"home\":{") && Ordered("\"do\":\"navigate\"") && Ordered("file:///home/me/a%20page%231.html"),
         "which opens in the tab");
  Expect(Send(R"({"do":"openSettings","title":"privacy"})") && Send(R"({"do":"setSetting","title":"blockLists","url":""})") && Send(R"({"do":"blockLists","title":"file"})") && picked("/nowhere/my list.txt") && Has("\"id\":\"file:///nowhere/my%20list.txt\""),
         "Choose File\xE2\x80\xA6 in the block lists takes one for them");
  Expect(Send(R"({"do":"blockLists","title":"remove","url":"file:///nowhere/my%20list.txt"})") && Send(R"({"do":"blockLists","title":"close"})") && Send(R"({"do":"closeSettings"})") && !Has("my%20list.txt"), "and once");
  Expect(picked("/home/me/other.html") && Has("file:///home/me/other.html") && Has("file:///home/me/a%20page%231.html"), "or in a new one, with no New Tab left");
  for (const char* each : {"file:///home/me/other.html", "file:///home/me/a%20page%231.html"}) {
    const size_t at = state.find("\"url\":\"" + std::string(each));
    Expect(at != std::string::npos && Send("{\"do\":\"closeTab\",\"id\":\"" + state.substr(state.rfind("\"id\":\"", at) + 6, 36) + "\"}"), "closed");
  }
  Expect(newTab() && home("site", ",\"url\":\"github.com\",\"on\":true") && Has("\"home\":{") && Send("{\"do\":\"barEscape\"}"), "or opens behind it");
  while (!shown().empty()) Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + shown() + "\"}"), "closed");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Send("{\"do\":\"setSetting\",\"title\":\"newTabOpens\",\"url\":\"commandBar\"}") && Send("{\"do\":\"closeSettings\"}") && !Has("\"home\":{"), "the bar again");
}

// Another browser's data (desktop/tests/make_home.py), each by the window's own buttons.
void Import() {
  const auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"importing\",\"title\":\"" + title + "\"" + more + "}"); };
  const auto open = [] { Expect(Send("{\"do\":\"perform\",\"title\":\"importData\"}") && Has("\"importing\":{") && Has("\"step\":\"source\""), "the window opens"); };
  Expect(!act("next") && !Has("\"importing\":{"), "no window, nothing to do");
  open();
  Expect(Has("{\"here\":true,\"id\":\"zen\",\"name\":\"Zen\"},{\"here\":true,\"id\":\"chrome\",\"name\":\"Chrome\"},{\"here\":true,\"id\":\"firefox\""), "the browsers here come first");
  Expect(Has("{\"here\":false,\"id\":\"brave\"") && Has("\"id\":\"bookmarks-file\""), "then the others, and a file");
  Expect(!act("pick", ",\"url\":\"brave\"") && Has("\"ready\":false"), "one that isn't here can't be picked");
  Expect(!Has("\"id\":\"safari\"") && !Has("\"id\":\"dia\""), "nor one that is only on the Mac");

  // Chrome.
  Expect(act("pick", ",\"url\":\"chrome\"") && Has("\"browser\":\"chrome\""), "Chrome");
  Until([] { return Has("\"ready\":true"); }, "is read");
  Expect(act("next") && Has("\"step\":\"unlock\"") && Has("{\"id\":\"Default\",\"name\":\"Ada\",\"on\":true}"), "its passwords come first");
  Expect(act("back") && Has("\"step\":\"source\"") && act("next"), "back and on");
  Expect(act("next"), "unlocks");
  Until([] { return Has("\"step\":\"spaces\""); }, "then the spaces");
  Expect(Has("\"title\":\"Chrome\"") && Has("\"preview\":{") && Has("\"title\":\"Docs\"") && Has("\"icon\":\"data:image/png;base64,iVBOR"), "with a look inside, icons too");
  // Its folders open there, as the Mac's do.
  const size_t reading = state.find("\"open\":false", state.find("\"pinned\":", state.find("\"preview\":{")));
  const size_t place = state.rfind("\"at\":\"", reading) + 6;
  const std::string spot = state.substr(place, state.find('"', place) - place);
  Expect(reading != std::string::npos && act("folder", ",\"url\":\"" + spot + "\"") && Has("\"open\":true") && Has("\"depth\":1"), "a folder opens on what is in it");
  Expect(act("folder", ",\"url\":\"" + spot + "\"") && !Has("\"open\":true") && !Has("\"depth\":1") && !act("folder", ",\"url\":\"0.x\""), "and shuts");
  Expect(act("space", ",\"n\":0,\"on\":false") && Has("\"ready\":false") && act("space", ",\"n\":0,\"on\":true") && Has("\"ready\":true"), "a space off and on");
  Expect(!act("space", ",\"n\":7,\"on\":true"), "one it has");
  orders.clear();
  Expect(act("next") && Has("\"step\":\"progress\""), "goes");
  Expect(!act("next"), "not before it is done");
  act("close");
  Expect(Has("\"importing\":{"), "nor shut in the middle");
  Until([] { return Ordered("\"do\":\"importCredentials\""); }, "the engine gets them");
  const size_t at = orders.find("\"do\":\"importCredentials\"");
  const std::string given = orders.substr(at, orders.find('\n', at) - at);
  const auto gave = [&](const char* text) { return given.find(text) != std::string::npos; };
  Expect(gave("correct horse") && gave("b\xC3\xA4tterie staple, of more than one block") && !gave("lost.example") && !gave("never.example"), "the passwords that open");
  Expect(gave("\\\"scheme\\\":1") && gave("\\\"scheme\\\":0"), "each for its kind of sign-in, a page's form or the browser's own box");
  Expect(gave("\\\"name\\\":\\\"session\\\"") && gave("\\\"value\\\":\\\"in\\\"") && gave("\\\"value\\\":\\\"here\\\"") && !gave("past") && !gave("partitioned"), "and the cookies still good");
  Expect(Ordered("\"do\":\"importIcons\"") && Ordered("https://example.com/docs"), "the icons");
  const size_t id = given.find("\"id\":\"") + 6;
  Expect(!Send("{\"do\":\"credentialsTaken\",\"id\":\"0E7A7C0E-0000-4000-8000-000000000009\",\"on\":true}"), "an answer to nothing");
  Expect(Send("{\"do\":\"credentialsTaken\",\"id\":\"" + given.substr(id, 36) + "\",\"on\":true}"), "it has them");
  Until([] { return Has("\"finished\":true"); }, "done");
  Expect(Has("\"detail\":\"2 passwords\"") && Has("\"detail\":\"2 cookies\"") && !Has("\"state\":\"failed\""), "and says how many");
  Until([] { return Ordered("\"do\":\"importHistory\""); }, "the whole history goes to Chromium's");
  Expect(Send("{\"do\":\"historyTaken\",\"n\":2}"), "which takes it");
  Expect(act("next") && Has("\"step\":\"result\"") && Has("\"succeeded\":true"), "all set");
  Expect(act("next") && !Has("\"importing\":{"), "shuts");
  Expect(In("pinned", "Docs") && In("pinned", "Reading"), "on the new space, its bookmarks pinned");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Send("{\"do\":\"barQuery\",\"title\":\"typed\"}"), "the bar");
  Until([] { return Has("typed.example"); }, "knows what was typed there");
  Expect(Send("{\"do\":\"barClose\"}"), "closes");

  // Settings > Your data.
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"sync\"}") && Has("Bring tabs and passwords from Chrome, Firefox and more."), "Settings says which are here");
  orders.clear();
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"exportSpaces\",\"url\":\"\"}") && Ordered("\"do\":\"saveFile\"") && Ordered("NETSCAPE-Bookmark-file-1") && Ordered("Docs</A>") && Ordered("\"title\":\"Yor Spaces 20"), "saves the pinned tabs");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"exportData\",\"url\":\"\"}") && Ordered("\"title\":\"Yor Data Export.md\""), "and everything as text");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"importData\",\"url\":\"\"}") && Has("\"step\":\"source\"") && !Has("\"settings\":{") && act("close"), "or imports");

  // Firefox: a file for its passwords.
  open();
  Expect(act("pick", ",\"url\":\"firefox\""), "Firefox");
  Until([] { return Has("\"ready\":true"); }, "is read");
  Expect(act("next") && Has("\"step\":\"file\"") && Has("\"takes\":\"csv\"") && Has("\"ready\":false"), "asks for a file");
  Expect(act("file", ",\"name\":\"logins.csv\",\"url\":\"nothing\""), "one without passwords");
  Until([] { return Has("The selected file is invalid"); }, "isn't taken");
  Expect(act("skip") && Has("\"step\":\"spaces\"") && Has("Fox's den") && Has("Open in Firefox"), "without it: bookmarks and open tabs");
  orders.clear();
  Expect(act("next"), "goes");
  Until([] { return Has("\"finished\":true"); }, "done");
  Expect(!Ordered("importCredentials") && act("next") && !Has("\"importing\":{") && In("today", "Open in Firefox"), "with nothing to say about passwords");

  // Zen: spaces of its own.
  open();
  Expect(act("pick", ",\"url\":\"zen\""), "Zen");
  Until([] { return Has("\"ready\":true"); }, "is read");
  Expect(act("next") && act("skip") && Has("\"step\":\"spaces\"") && Has("\"id\":1,"), "its spaces");
  Expect(Has("data:image/svg+xml;base64,"), "and their icons, which Firefox keeps as SVG");
  Expect(act("preview", ",\"n\":1") && Has("data:image/x-icon;base64,"), "and ICO too");
  Expect(act("back") && act("close") && !Has("\"importing\":{"), "left alone");

  // A bookmarks file, and one that isn't.
  open();
  Expect(act("pick", ",\"url\":\"bookmarks-file\"") && act("next") && Has("\"takes\":\"html\""), "a file of any browser");
  Expect(act("file", ",\"name\":\"a.txt\",\"url\":\"x\""), "of another kind");
  Until([] { return Has("Please select a bookmarks .html file."); }, "isn't one");
  Expect(act("file", ",\"name\":\"b.html\",\"url\":\"<!DOCTYPE NETSCAPE-Bookmark-file-1><DL><p><DT><A HREF=\\\"https://kept.example/\\\">Kept</A></DL>\""), "one that is");
  Until([] { return Has("\"file\":\"b.html\"") && Has("\"ready\":true"); }, "is read");
  Expect(act("forgetFile") && Has("\"ready\":false") && act("skip") && !Has("\"importing\":{"), "forgotten, and out");

  // The file Arc's Export Data made: its spaces come beside those there are, twice under another name.
  const std::string arcs = "# Harbour\\r\\n\\r\\n## Favorites\\r\\n- https://mail.example.com/\\r\\n- blob:https://example.com/1\\r\\n\\r\\n## Boats\\r\\n- https://boats.example.com/\\r\\n\\r\\n### Sails\\r\\n- https://sails.example.com/\\r\\n\\r\\n# Quay\\r\\n\\r\\n## Favorites\\r\\n- https://quay.example.com/\\r\\n";
  for (int time = 0; time < 2; ++time) {
    open();
    Expect(Has("\"browsers\":[{\"here\":true,\"id\":\"arc-file\",\"name\":\"Arc Data Export\"}"), "first of all, where Arc is not");
    Expect(Has("\"id\":\"bookmarks-file\",\"name\":\"Bookmarks File\"}]"), "and the bookmarks file last");
    Expect(act("pick", ",\"url\":\"arc-file\"") && act("next") && Has("\"takes\":\"md\"") && Has("\"ready\":false"), "asks for it");
    Expect(act("file", ",\"name\":\"README.md\",\"url\":\"# Read me\\n\\nWords.\\n\""), "another Markdown file");
    Until([] { return Has("This isn't the file Arc exports."); }, "is refused");
    Expect(act("file", ",\"name\":\"b.html\",\"url\":\"" + arcs + "\""), "so is another kind");
    Until([] { return !Has("\"busy\":true"); }, "");
    Expect(Has("This isn't the file Arc exports.") && Has("\"ready\":false"), "of file");
    Expect(act("file", ",\"name\":\"Arc Data Export.md\",\"url\":\"" + arcs + "\""), "Arc's");
    Until([] { return Has("\"file\":\"Arc Data Export.md\"") && Has("\"ready\":true"); }, "is read");
    Expect(act("next") && Has("\"step\":\"spaces\"") && Has("\"title\":\"Harbour\"") && Has("\"title\":\"Quay\"") && Has("\"title\":\"Boats\"") && Has("\"title\":\"mail.example.com\"") && !Has("\"title\":\"https://mail"), "its spaces, each tab by its site");
    Expect(act("next"), "goes");
    Until([] { return Has("\"finished\":true"); }, "done");
    Expect(Has("\"detail\":\"2 spaces\"") && Has("\"detail\":\"4 of 5 tabs\"") && Has("Only works in the browser it came from"), "and says what stayed behind");
    Expect(act("next") && !Has("\"importing\":{"), "shuts");
    Expect(In("pinned", "mail.example.com") && In("pinned", "Boats") && !In("favorites", "mail.example.com") && !In("today", "mail.example.com"), "its list is pinned");
    Expect(Has(time ? "\"Harbour 2\"" : "\"Harbour\"") && Has("\"Quay\"") && Has("Fox's den"), "beside the spaces already there");
  }
}

// Every browser of a home folder (desktop/tests/make_browsers.py), each where its system has it, all of it brought over.
void Places(const std::vector<std::string>& ids, const std::string& home) {
  const auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"importing\",\"title\":\"" + title + "\"" + more + "}"); };
  const auto told = [](const std::string& of) {
    const size_t at = orders.find("\"do\":\"" + of + "\"");
    return at == std::string::npos ? "" : orders.substr(at, orders.find('\n', at) - at);
  };
#ifdef _WIN32
  // The browsers are open: Chromium writes its session, and SQLite its databases, with what others may still read.
  std::vector<HANDLE> open;
  for (const auto& entry : std::filesystem::recursive_directory_iterator(home)) {
    const std::string name = entry.path().filename().string();
    if (!name.starts_with("Session_") && name != "History" && name != "places.sqlite" && name != "Login Data" && name != "StorableSidebar.json") continue;
    open.push_back(CreateFileW(entry.path().c_str(), GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr));
    Expect(open.back() != INVALID_HANDLE_VALUE, "held open");
  }
  Expect(open.size() > 3, "as while the browsers run");
#endif
  int here = 0;
  for (const std::string& id : ids) {
    std::printf("  %s\n", id.c_str());
    const bool mozilla = id == "firefox" || id == "zen", store = !mozilla && id != "arc";
    Expect(Send("{\"do\":\"perform\",\"title\":\"importData\"}") && Has("{\"here\":true,\"id\":\"" + id + "\""), "is found");
    if (here++ == 0) {
      size_t found = 0;
      for (size_t at = state.find("{\"here\":true,"); at != std::string::npos; at = state.find("{\"here\":true,", at + 1)) ++found;
      Expect(found == ids.size() + 2, "with the others there, two files, and no more");
      const bool arc = std::find(ids.begin(), ids.end(), "arc") != ids.end();
      const std::string file = "{\"here\":true,\"id\":\"arc-file\"";
      Expect(Has(arc ? "\"browsers\":[{\"here\":true,\"id\":\"arc\",\"name\":\"Arc\"}," + file : "\"browsers\":[" + file), "Arc's file right after Arc, or first");
    }
    orders.clear();
    Expect(act("pick", ",\"url\":\"" + id + "\""), "picked");
    Until([] { return Has("\"ready\":true"); }, "read");
    Expect(act("next"), "on");
    if (mozilla) {
      Expect(Has("\"step\":\"file\"") && act("skip"), "its passwords are in a file");
    } else {
      Expect(Has("\"step\":\"unlock\"") && act("next"), "its passwords");
    }
    Until([] { return Has("\"step\":\"spaces\""); }, "its spaces");
    if (id == "arc") Expect(Has("\"title\":\"Home\"") && Has("\"title\":\"Work\"") && Has("\"id\":\"archive\""), "Arc's own spaces");
    if (id == "zen") Expect(Has("\"title\":\"Personal\"") && Has("\"title\":\"Reconstruct\"") && Has("\"title\":\"Gilles\""), "Zen's own spaces");
    if (store) {
      // Read beside the rest, and picked one by one on a step of their own.
      const std::string one = "abcdefghijklmnopabcdefghijklmnop";
      Expect(act("next") && Has("\"step\":\"extensions\"") && Has("\"id\":\"" + one + "\",\"name\":\"" + id + " extension\",\"on\":true") && Has("\"version\":\""), "then its extension");
      Expect(act("extension", ",\"url\":\"" + one + "\",\"on\":false") && Has(" extension\",\"on\":false") && act("extension", ",\"url\":\"" + one + "\",\"on\":true") && !act("extension", ",\"url\":\"none\",\"on\":true"), "off and on");
      Expect(act("back") && Has("\"step\":\"spaces\"") && act("next") && Has("\"step\":\"extensions\""), "back and on");
    }
    Expect(act("next") && Has("\"step\":\"progress\""), "goes");
    if (!mozilla) {
      Until([&] { return !told("importCredentials").empty(); }, "the engine gets the password");
      const std::string given = told("importCredentials");
      Expect(given.find("https://" + id + ".example/") != std::string::npos && (given.find("correct horse") != std::string::npos || given.find("staple") != std::string::npos), "opened");
      Expect(Send("{\"do\":\"credentialsTaken\",\"id\":\"" + given.substr(given.find("\"id\":\"") + 6, 36) + "\",\"on\":true}"), "and has it");
    }
    Until([] { return Has("\"finished\":true"); }, "done");
    Expect(!Has("\"state\":\"failed\""), "all of it");
    // Zen's fixture has no history.
    if (id != "zen") {
      Until([&] { return !told("importHistory").empty(); }, "the history too");
      Expect(Send("{\"do\":\"historyTaken\",\"n\":1}"), "taken");
    }
    Expect(act("next"), "past the tiles");
    if (!mozilla) Expect(Has("\"succeeded\":true") && act("next"), "all set");
    Expect(!Has("\"importing\":{"), "shut");
    if (id == "arc") {
      Expect(In("favorites", "Mail") && In("pinned", "Reading") && In("today", "Today 1"), "favorites, a folder and tabs");
      // Its Boosts too, read from a copy of what Arc keeps of its account (#1858).
      Expect(Send("{\"do\":\"library\",\"title\":\"show\",\"url\":\"boosts\"}") && Has("\"name\":\"Matte Example\""), "and its Boosts");
      Expect(Send("{\"do\":\"library\",\"title\":\"leave\"}") && !Has("\"name\":\"Matte Example\""), "in the Library");
    } else if (id == "zen") {
      Expect(In("favorites", "Mail") && In("pinned", "Notes") && In("today", "News"), "Essentials, pinned tabs and tabs");
    } else if (id == "firefox") {
      Expect(In("pinned", "firefox bookmark") && In("today", "Open in Firefox"), "bookmarks and tabs");
    } else {
      Expect(In("pinned", id + " bookmark") && In("pinned", "Reading") && In("pinned", "Extensions to Add"), "bookmarks, a folder and the extensions'");
      Expect(Send("{\"do\":\"toggleFolder\",\"id\":\"" + IdOf("Extensions to Add") + "\"}"), "which opens");
      Expect(In("pinned", id + " extension") && Has("https://chromewebstore.google.com/detail/abcdefghijklmnopabcdefghijklmnop"), "on its page in the store");
      Expect(Has("https://example.com/one") && !Has("https://example.com/closed"), "and the open tabs");
    }
    if (id != "arc" && id != "zen") {
      Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Send("{\"do\":\"barQuery\",\"title\":\"typed-" + id + "\"}"), "the bar");
      Until([&] { return Has("https://typed-" + id + ".example"); }, "knows what was typed there");
      Expect(Send("{\"do\":\"barClose\"}"), "closes");
    }
  }
#ifdef _WIN32
  for (const HANDLE one : open) CloseHandle(one);
#endif
}

// A browser that keeps some of it to itself (desktop/tests/make_kept_home.py): counted, said, and its export asked for instead.
void Kept() {
  const auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"importing\",\"title\":\"" + title + "\"" + more + "}"); };
  const auto unlock = [&] {
    Expect(act("pick", ",\"url\":\"chrome\""), "Chrome");
    Until([] { return Has("\"ready\":true"); }, "is read");
    Expect(act("next") && Has("\"step\":\"unlock\"") && !Has("\"kept\""), "its passwords");
  };
  Expect(Send("{\"do\":\"perform\",\"title\":\"importData\"}") && Has("\"step\":\"source\""), "the window opens");
  unlock();
#ifdef _WIN32
  const std::string cookies = std::string(getenv("CRA_IMPORT_HOME")) + "/AppData/Local/Google/Chrome/User Data/Default/Network/Cookies";
  const HANDLE open = CreateFileA(cookies.c_str(), GENERIC_READ, 0, nullptr, OPEN_EXISTING, 0, nullptr);
  Expect(open != INVALID_HANDLE_VALUE && act("next"), "while Chrome is open");
  Until([] { return Has("Chrome is open and has its cookies locked. Close it, then try again."); }, "it is said so");
  Expect(Has("\"step\":\"unlock\"") && Has("\"ready\":true"), "on the same step");
  CloseHandle(open);
#endif
  Expect(act("next"), "unlocks");
  const std::string both = "\"kept\":\"Chrome keeps 1 password and 1 cookie to itself: no other app can open them.\"";
  Until([] { return Has("\"step\":\"file\""); }, "then asks for its export");
  Expect(Has(both) && Has("\"takes\":\"csv\"") && Has("\"ready\":false") && !Has("\"problem\""), "saying why");
  Expect(act("skip") && Has("\"step\":\"spaces\""), "which can be left");
  Expect(act("back") && Has("\"step\":\"source\""), "back");
  unlock();
  Expect(act("next"), "unlocks again");
  Until([] { return Has("\"step\":\"file\""); }, "asks again");
  Expect(act("file", ",\"name\":\"p.csv\",\"url\":\"url,username,password\\nhttps://kept.example/,ada,from the file\\nhttps://open.example/,ada,newer in the file\\n\""), "with the file");
  Until([] { return Has("\"file\":\"p.csv\"") && Has("\"ready\":true"); }, "read");
  Expect(!Has("1 password and") && Has("Chrome keeps 1 cookie to itself: no other app can open them."), "the passwords are no longer missing");
  Expect(act("forgetFile") && Has(both), "until it is taken back");
  Expect(act("file", ",\"name\":\"p.csv\",\"url\":\"url,username,password\\nhttps://kept.example/,ada,from the file\\nhttps://open.example/,ada,newer in the file\\n\""), "the file again");
  Until([] { return Has("\"ready\":true"); }, "read again");
  orders.clear();
  Expect(act("next") && Has("\"step\":\"spaces\"") && act("next") && Has("\"step\":\"progress\""), "goes");
  Until([] { return Ordered("\"do\":\"importCredentials\""); }, "the engine gets them");
  const size_t at = orders.find("\"do\":\"importCredentials\"");
  const std::string given = orders.substr(at, orders.find('\n', at) - at);
  const auto times = [&](const std::string& text) { int n = 0; for (size_t i = given.find(text); i != std::string::npos; i = given.find(text, i + 1)) ++n; return n; };
  Expect(times("from the file") == 1 && times("newer in the file") == 1 && times("\\\"password\\\":") ==
#ifdef _WIN32
         3 && times("older horse") == 1 && times("\\\"value\\\":\\\"in\\\"") == 1,
#else
         2 && times("\\\"value\\\":\\\"here\\\"") == 1,
#endif
         "the file's passwords, those only the browser's key had, and its cookies");
  Expect(times("\\\"host\\\":") == 1 && times("never.example") == 0, "nothing of what it keeps");
  Expect(Send("{\"do\":\"credentialsTaken\",\"id\":\"" + given.substr(given.find("\"id\":\"") + 6, 36) + "\",\"on\":true}"), "it has them");
  Until([] { return Has("\"finished\":true"); }, "done");
  Expect(act("next") && Has("\"step\":\"result\"") && Has("\"succeeded\":true") && Has("\"kept\":\"Chrome keeps 1 cookie to itself: no other app can open them.\""), "and says what stayed");
  Expect(act("next") && !Has("\"importing\":{"), "shuts");
}

#ifdef _WIN32
// `text` (hex) as Windows protects it for this person, in hex.
int Protect(const std::string& text) {
  std::string bytes;
  for (size_t i = 0; i + 1 < text.size(); i += 2) bytes += static_cast<char>(std::stoi(text.substr(i, 2), nullptr, 16));
  DATA_BLOB in = {static_cast<DWORD>(bytes.size()), reinterpret_cast<BYTE*>(bytes.data())}, out = {};
  if (!CryptProtectData(&in, nullptr, nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &out)) return 1;
  for (DWORD i = 0; i < out.cbData; ++i) std::printf("%02x", out.pbData[i]);
  return 0;
}

// The certificate in a file (DER) is one this Windows trusts: the tests' own server, in a Wine made for them.
int Trust(const std::string& path) {
  std::ifstream file(path, std::ios::binary);
  const std::string bytes((std::istreambuf_iterator<char>(file)), {});
  const HCERTSTORE store = CertOpenSystemStoreW(0, L"ROOT");
  const bool added = store && CertAddEncodedCertificateToStore(store, X509_ASN_ENCODING, reinterpret_cast<const BYTE*>(bytes.data()), static_cast<DWORD>(bytes.size()), CERT_STORE_ADD_REPLACE_EXISTING, nullptr);
  if (store) CertCloseStore(store, 0);
  return added ? 0 : 1;
}
#endif

// The sheets: what asks first, and what each button does.
void Pictures() {
  const auto told = [](const std::string& what) { return orders.find(what) != std::string::npos; };
  const auto page = [](const std::string& verb, const std::string& id, const std::string& more) { return Send("{\"do\":\"" + verb + "\",\"id\":\"" + id + "\"," + more + "}"); };
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://film.example/one\",\"title\":\"Film\"}"), "a page with a film");
  const std::string film = IdOf("Film");
  orders.clear();
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/notes\",\"title\":\"Notes\"}") && told("\"do\":\"pictureLook\"") && told(film), "left, it is asked for its video");
  const std::string notes = IdOf("Notes");
  Expect(page("pictureFound", film, "\"title\":\"video\"") && told("\"do\":\"pictureRequest\"") && told("requestPictureInPicture"), "which goes out");
  orders.clear();
  Expect(page("pictureInPicture", film, "\"on\":true") && !told("pictureExit"), "into its window");
  Expect(told("\"do\":\"pictureLines\""), "whose subtitles the engine watches");
  Expect(page("pictureLines", film, R"("title":"[\"\",\" Bonjour \"]")") && told(R"("do":"pictureCaption")") && told(R"("text":"Bonjour")"), "and shows");
  Expect(page("pictureLines", film, R"("title":"")") && told(R"("do":"pictureCaption")") && told(R"("text":"")"), "until there are none");
  Expect(page("selectTab", film, "\"on\":true") && told("\"do\":\"pictureExit\"") && page("pictureInPicture", film, "\"on\":false"), "and home with its tab");
  orders.clear();
  Expect(Send("{\"do\":\"siteControls\",\"on\":true}") && Has("\"Automatic Picture-In-Picture\"") && Has("\"Allowed\""), "the site's own switch");
  Expect(Send("{\"do\":\"siteAct\",\"title\":\"autoPictureInPicture\"}") && Has("\"Blocked\"") && Send("{\"do\":\"siteControls\",\"on\":false}"), "turned off");
  Expect(page("selectTab", notes, "\"on\":true") && !told("pictureLook"), "leaves it in its page");
  Expect(page("selectTab", film, "\"on\":true") && Send("{\"do\":\"perform\",\"title\":\"pictureInPicture\"}") && told("\"do\":\"pictureLook\""), "the command asks all the same");
  Expect(page("pictureInPicture", film, "\"on\":true") && page("selectTab", notes, "\"on\":true"), "and its window");
  orders.clear();
  Expect(page("selectTab", film, "\"on\":true") && !told("pictureExit"), "stays with the tab shown");
  Expect(Send("{\"do\":\"perform\",\"title\":\"pictureInPicture\"}") && told("\"do\":\"pictureExit\""), "until the command again");
  Expect(page("pictureInPicture", film, "\"on\":false") && Act(film, "archive") && Act(notes, "archive"), "all put away");
}

// The number the last order `verb` for `id` is to be answered with.
std::string Token(const std::string& verb, const std::string& id) {
  const size_t at = orders.rfind("\"do\":\"" + verb + "\"" + (id.empty() ? "" : ",\"id\":\"" + id + "\""));
  if (at == std::string::npos) return "";
  const size_t token = orders.find("\"title\":\"", at);
  return token == std::string::npos ? "" : orders.substr(token + 9, orders.find('"', token + 9) - token - 9);
}
bool AnswerTo(const std::string& verb, const std::string& id, const std::string& text) {
  return Send("{\"do\":\"evaluated\"" + (id.empty() ? "" : ",\"id\":\"" + id + "\"") + ",\"title\":\"" + Token(verb, id) + "\",\"text\":\"" + text + "\"}");
}

void Player() {
  const auto told = [](const std::string& what) { return orders.find(what) != std::string::npos; };
  const auto page = [](const std::string& verb, const std::string& id, const std::string& more) { return Send("{\"do\":\"" + verb + "\",\"id\":\"" + id + "\"" + more + "}"); };
  const auto press = [&](const std::string& id, const std::string& what, const std::string& more = "") { return page("player", id, ",\"title\":\"" + what + "\"" + more); };
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://song.example/\",\"title\":\"Song\"}"), "a page with music");
  const std::string song = IdOf("Song");
  Expect(page("pageCommitted", song, ",\"url\":\"https://song.example/\"") && page("pageAudible", song, ",\"on\":true") && Has("\"audible\":true"), "plays");
  orders.clear();
  Expect(page("pageMedia", song, ",\"state\":\"active\",\"on\":true") && told("\"do\":\"mediaControls\"") && !Has("\"player\":{"), "with no card while it is on screen");
  Expect(AnswerTo("evaluate", song, "video") && page("pageControls", song, ",\"text\":\"play pause nexttrack\""), "the page says what it takes");
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/quiet\",\"title\":\"Quiet\"}"), "left");
  const std::string quiet = IdOf("Quiet");
  Expect(!Has("\"player\":{") && page("pictureFound", song, ",\"title\":\"none\""), "it waits for its Picture in Picture (#1818)");
  Until([] { return Has("\"player\":{\"cards\":["); }, "and then has a card");
  Expect(Has("\"next\":true,\"playing\":true,\"previous\":false,\"title\":\"Song\"") && Has("\"video\":true,\"volume\":1}"), "with its buttons");
  orders.clear();
  Expect(press(song, "toggle") && AnswerTo("evaluate", song, "none none") && told("\"text\":\"pause\"") && AnswerTo("mediaAction", song, "true"), "pause is the page's own");
  Until([] { return Has("\"playing\":false"); }, "and the card says so");
  orders.clear();
  Expect(press(song, "toggle") && AnswerTo("evaluate", song, "none paused") && told("\"text\":\"play\"") && AnswerTo("mediaAction", song, "false") && told(".play()"), "a page with none has its element played");
  Expect(AnswerTo("evaluate", song, "playing"), "which says so");
  Until([] { return Has("\"playing\":true"); }, "too");
  orders.clear();
  Expect(press(song, "nexttrack") && told("\"text\":\"nexttrack\"") && press(song, "volume", ",\"x\":0.25") && Has("\"volume\":0.25") && told("})(0.25)"), "next, and its volume");
  Expect(!press(song, "togglecamera") && !press(quiet, "toggle") && !press(song, "volume"), "nothing it hasn't");
  Expect(press(song, "pictureInPicture") && told("\"do\":\"pictureLook\"") && page("pictureInPicture", song, ",\"on\":true") && !Has("\"player\":{"), "its video goes out, and the card with it");
  Expect(page("pictureInPicture", song, ",\"on\":false") && page("pictureMinimized", song, "") && Has("\"player\":{"), "Minimize brings it back");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"sidebarPlayer\",\"url\":\"off\"}") && !Has("\"player\":{") && Send("{\"do\":\"setSetting\",\"title\":\"sidebarPlayer\",\"url\":\"on\"}"), "the setting");
  orders.clear();
  Expect(press(song, "dismiss") && !Has("\"player\":{") && told("\"text\":\"pause\""), "the cross pauses it");
  Expect(page("pageAudible", song, ",\"on\":false") && Has("\"audible\":true"), "its speaker stays a moment");
  Until([] { return !Has("\"audible\":true"); }, "two seconds");

  Expect(page("pageCapturing", song, ",\"on\":true") && Has("\"recording\":true") && page("pageControls", song, ",\"text\":\"togglemicrophone\",\"title\":\"off\"") && Has("\"symbol\":\"mic.slash\"") && Has("\"symbol\":\"video.fill\""), "a call has a card");
  orders.clear();
  Expect(press(song, "togglemicrophone") && told("\"text\":\"togglemicrophone\"") && !press(song, "togglecamera"), "with the button its page takes");
  Expect(page("pageCapturing", song, ",\"on\":false") && !Has("\"player\":{") && !Has("\"recording\":true"), "until it ends");

  Expect(page("pageAudible", song, ",\"on\":true"), "it plays again");
  orders.clear();
  Expect(Send("{\"do\":\"perform\",\"title\":\"pauseAllMedia\"}"), "Pause All Media");
  Until([&] { return !Token("pauseMedia", song).empty(); }, "asks each page");
  Expect(AnswerTo("pauseMedia", song, "{\\\"session\\\":true,\\\"paused\\\":1,\\\"resisted\\\":0}") && page("pageAudible", song, ",\"on\":false"), "which pauses");
  Until([] { return Has("Paused 1 Tab"); }, "and a toast says how many");
  Expect(Send("{\"do\":\"toastHeld\",\"on\":true}") && Has("Paused 1 Tab"), "which the pointer on it keeps");
  std::this_thread::sleep_for(std::chrono::milliseconds(5200));
  Expect(Send("{\"do\":\"toastHeld\",\"on\":false}") && Has("Paused 1 Tab"), "past its time");
  // Player with artwork: what the page plays is read, and only then.
  const auto set = [](const char* row, const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"") + row + "\",\"url\":\"" + to + "\"}"); };
  Expect(page("pageAudible", song, ",\"on\":true") && page("pageMedia", song, ",\"state\":\"suspended\",\"on\":true") && page("pageMedia", song, ",\"state\":\"active\",\"on\":true") && Has("\"player\":{") && !Has("\"island\"") && !told("mediaSession.metadata"), "Arc's card reads nothing");
  orders.clear();
  Expect(set("nowPlayingStyle", "on") && Has("\"island\":true"), "Player with artwork");
  Until([&] { return told("mediaSession.metadata"); }, "asks the page what plays");
  const std::string aria = R"({\"title\":\"Aria\",\"artist\":\"Someone\",\"artwork\":[{\"src\":\"https://song.example/cover.png\",\"sizes\":\"128x128\"}],\"position\":30,\"duration\":120,\"rate\":1,\"paused\":false})";
  Expect(AnswerTo("evaluate", song, aria) && Has("\"name\":\"Aria\"") && Has("\"artist\":\"Someone\"") && Has("\"duration\":120") && Has("\"action\":\"skipBack\"") && Has("\"action\":\"skipAhead\""), "its words, its time, and skips where it has no track");
  Expect(told("\"do\":\"mediaArtwork\"") && told("https://song.example/cover.png") && AnswerTo("mediaArtwork", song, "data:image/png;base64,AA==") && Has("\"artwork\":\"data:image"), "and its picture");
  orders.clear();
  Expect(press(song, "skipBack") && told("(-15.0, null)") && AnswerTo("evaluate", song, "none") && told("\"text\":\"seekbackward\""), "15 seconds back, by the page's own handler when it has no element");
  Expect(press(song, "seek", ",\"x\":60") && told("(0.0, 60.0)") && !press(song, "seek"), "and to a place");
  Expect(set("nowPlayingStyle", "off") && !Has("\"island\""), "Arc's again");

  // A window out of sight sends its video out; a call has its page's own window.
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + song + "\"}"), "the song in front");
  orders.clear();
  Expect(Send(R"({"do":"windowCovered","on":true})") && told("\"do\":\"pictureLook\""), "covered, its video is asked for");
  Expect(page("pictureFound", song, ",\"title\":\"none\"") && Send(R"({"do":"windowCovered","on":false})"), "and back");
  Expect(page("pageCapturing", song, ",\"on\":true"), "a call");
  orders.clear();
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + quiet + "\"}") && told("\"do\":\"callHidden\"") && !told("\"do\":\"pictureLook\""), "left, is asked for its own window");
  Expect(page("pictureFound", song, ",\"title\":\"asked\"") && Send("{\"do\":\"selectTab\",\"id\":\"" + song + "\"}") && told("\"do\":\"callShown\""), "which closes as it shows again");

  // The marks of a tab a call shares.
  Expect(Send(R"({"do":"paneArea","x":1010,"y":610})"), "the page's room");
  Expect(page("pageSharing", song, ",\"on\":true") && Has("\"shared\":true") && Has("\"ringed\":\"" + song + "\"") && (Has("\"ring\":\"#FFCC00\"") || Has("\"ring\":\"#FFD60A\"")), "a shared tab is yellow, and so is its page");
  Expect(!page("shareInstead", quiet, "") && page("pageSharing", quiet, ",\"on\":false,\"n\":1") && Has("\"instead\":true"), "another can take over");
  orders.clear();
  Expect(page("shareInstead", quiet, "") && told("\"do\":\"shareInstead\"") && AnswerTo("shareInstead", quiet, "true") && told("\"title\":"), "the call switches to it");
  Expect(page("pageSharing", song, ",\"on\":false") && page("pageSharing", quiet, ",\"on\":false") && !Has("\"shared\":true") && !Has("\"instead\":true"), "the call ends");
  Expect(page("pageCapturing", song, ",\"on\":false") && page("pageAudible", song, ",\"on\":false"), "all quiet");
  Expect(page("pageGone", song, "") && Act(song, "archive") && Act(quiet, "archive"), "all put away");
}

// Days go by in seconds (CRA_SLEEP_SPEED).
void TabSleep() {
  const auto told = [](const std::string& what) { return orders.find(what) != std::string::npos; };
  const auto page = [](const std::string& verb, const std::string& id, const std::string& more) { return Send("{\"do\":\"" + verb + "\",\"id\":\"" + id + "\"" + more + "}"); };
  const auto open = [&](const std::string& name) {
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://" + name + ".example/\",\"title\":\"" + name + "\"}"), "a tab");
    const std::string id = IdOf(name);
    Expect(page("pageCommitted", id, ",\"url\":\"https://" + name + ".example/\""), "with its page");
    return id;
  };
  const std::string clear = "{\\\"typed\\\":\\\"\\\",\\\"beforeUnload\\\":\\\"\\\",\\\"reasons\\\":[],\\\"devTools\\\":false}";
  const std::string typed = "{\\\"typed\\\":\\\"typed\\\",\\\"beforeUnload\\\":\\\"\\\",\\\"reasons\\\":[]}";
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"environment\"}") && Has("Free memory from unused tabs") && Send("{\"do\":\"setSetting\",\"title\":\"tabSleepAfter\",\"url\":\"fifteenMinutes\"}"), "Settings has the time");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"keepActiveSites\"}") && Send("{\"do\":\"keepActive\",\"title\":\"add\",\"url\":\"kept.example\"}") && Has("\"keepActive\":{") && Has("\"host\":\"kept.example\""), "and the sites kept active");
  Expect(Send("{\"do\":\"keepActive\",\"title\":\"close\"}") && !Has("\"keepActive\":{") && Has("1 site listed.") && Send("{\"do\":\"closeSettings\"}"), "listed");
  Until([&] { return told("{\"do\":\"keepActive\"}"); }, "Chrome's own list is asked for");
  Expect(Send("{\"do\":\"keepsActive\",\"profile\":\"Default\",\"text\":\"{}\"}") && told("\"profile\":\"Default\"") && told("kept.example"), "and written");
  const std::string idle = open("idle"), kept = open("kept"), form = open("form"), front = open("front");
  Until([&] { return !Token("sleepAsk", idle).empty() && !Token("sleepAsk", form).empty(); }, "pages out of sight are asked what they would lose");
  Expect(Token("sleepAsk", kept).empty() && Token("sleepAsk", front).empty(), "but one kept active, and the one in front");
  Expect(AnswerTo("sleepAsk", form, typed) && !told("\"do\":\"sleepPage\",\"id\":\"" + form), "typed text stays");
  Expect(AnswerTo("sleepAsk", idle, clear) && AnswerTo("sleepPage", idle, "true"), "the other sleeps");
  Until([&] { return told("\"do\":\"freezeVote\""); }, "and those that stay may be frozen");
  orders.clear();
  Expect(page("selectTab", idle, "") && told("\"do\":\"wakePage\",\"id\":\"" + idle), "shown again, it wakes");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"environment\"}") && Send("{\"do\":\"setSetting\",\"title\":\"tabSleepTimerEnabled\",\"url\":\"off\"}") && !Has("\"tabSleepAfter\"") && Send("{\"do\":\"closeSettings\"}"), "turned off");
  for (int i = 0; i < 6; ++i) Settle();
  orders.clear();
  Expect(!Send("{\"do\":\"memory\",\"title\":\"low\"}") && Send("{\"do\":\"memory\",\"title\":\"warning\"}") && told("\"do\":\"reclaimMemory\"") && !told("\"do\":\"sleepAsk\""), "a first warning takes no page");
  Until([] { Send("{\"do\":\"memory\",\"title\":\"critical\"}"); return orders.find("\"do\":\"sleepAsk\"") != std::string::npos; }, "a critical shortage does");
  Expect(!Token("sleepAsk", kept).empty(), "a site kept active too, last");
}

// History deleted in Chromium, by an extension too, leaves the archive as well.
void DeletedInChromium() {
  const auto closed = [](const std::string& name) {
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://" + name + ".example/\",\"title\":\"" + name + "\"}"), "a tab");
    Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf(name) + "\"}"), "is closed");
  };
  const auto archived = [](const std::string& name) {
    Expect(Send(R"({"do":"library","title":"show","url":"archive"})"), "the archive");
    const bool has = Has(name + ".example");
    Expect(Send(R"({"do":"library","title":"leave"})"), "left");
    return has;
  };
  closed("walrus");
  closed("narwhal");
  Expect(archived("walrus") && archived("narwhal"), "both are kept there");
  Expect(!Send(R"({"do":"historyDeleted","profile":"Default","title":"pages"})") && !Send(R"({"do":"historyDeleted","title":"all"})"), "nothing said, nothing deleted");
  Expect(Send(R"({"do":"historyDeleted","profile":"Default","title":"before","x":60})") && archived("walrus"), "what was before them is none of theirs");
  Expect(Send(R"({"do":"historyDeleted","profile":"Default","title":"since","x":60})") && !archived("walrus") && !archived("narwhal"), "their time is");
}

// Extensions see the tabs in the sidebar's order (#2862).
void ExtensionTabs() {
  const auto page = [](const std::string& verb, const std::string& id, const std::string& more) { return Send("{\"do\":\"" + verb + "\",\"id\":\"" + id + "\"" + more + "}"); };
  std::vector<std::string> ids;
  for (const std::string name : {"first", "second", "third"}) {
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://" + name + ".example/\",\"title\":\"" + name + "\"}"), "a tab");
    ids.push_back(IdOf(name));
    Expect(page("pageCommitted", ids.back(), ",\"url\":\"https://" + name + ".example/\""), "with its page");
  }
  // Whether the engine was last told these three with nothing of theirs between.
  const auto told = [&](int a, int b, int c) {
    const size_t at = orders.rfind("\"do\":\"orderPages\"");
    if (at == std::string::npos) return false;
    const std::string last = orders.substr(at);
    return last.find(ids[a]) < last.find(ids[b]) && last.find(ids[b]) < last.find(ids[c]) && last.find(ids[c]) != std::string::npos;
  };
  Until([&] { return told(2, 1, 0); }, "the newest tab is the first of Today, and so it is to extensions");
  orders.clear();
  Expect(page("pinTab", ids[0], ""), "one is pinned");
  Until([&] { return told(0, 2, 1); }, "which puts it before them");
  for (int i = 0; i < 6; ++i) Settle();
  orders.clear();
  Expect(page("pageCommitted", ids[1], ",\"url\":\"https://second.example/other\""), "a page goes elsewhere");
  for (int i = 0; i < 6; ++i) Settle();
  Expect(orders.find("orderPages") == std::string::npos, "which moves no tab");
  for (const std::string& id : ids) Expect(page("pageGone", id, "") && Send("{\"do\":\"closeTab\",\"id\":\"" + id + "\"}"), "put away");
}

void Dialogs() {
  const auto press = [](int n, const std::string& more = "") { return Send("{\"do\":\"dialog\",\"n\":" + std::to_string(n) + more + "}"); };
  const std::string ask = "{\"do\":\"installAsked\",\"n\":7,\"install\":{\"type\":\"install\",\"name\":\"Buoy\",\"permissions\":[{\"line\":\"Float\",\"details\":[]}],\"extras\":[]}}";
  orders.clear();
  Expect(!press(0) && Send(ask) && Has("Add the \u201cBuoy\u201d extension to Yor?") && Has("\"held\":true"), "an install is asked in Cra's sheet");
  Expect(!press(0) && !press(5) && Has("\"dialog\":{"), "which takes no yes at first");
  Expect(!Send(ask), "one at a time: Chromium shows its own for a second");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && !Has("\"bar\":{"), "and no command runs under it");
  Until([] { return Has("\"held\":false"); }, "half a second later");
  Expect(press(0) && !Has("\"dialog\":{") && orders.find("\"do\":\"answerInstall\"") != std::string::npos && orders.find("\"text\":\"add\"") != std::string::npos, "it adds it");
  orders.clear();
  Expect(Send(ask) && press(1) && orders.find("\"text\":\"cancel\"") != std::string::npos, "Cancel doesn't");
  orders.clear();
  Expect(Send(ask) && !Send("{\"do\":\"installWithdrawn\",\"n\":6}") && Send("{\"do\":\"installWithdrawn\",\"n\":7}") && !Has("\"dialog\":{") && orders.find("answerInstall") == std::string::npos, "the engine takes it back");
  Expect(!Send("{\"do\":\"installAsked\",\"n\":8,\"install\":{\"type\":\"repair\",\"name\":\"Buoy\",\"permissions\":[],\"extras\":[]}}"), "a repair stays Chromium's");

  // The GPU gave up (#2637): asked after what is up already, never by a Return, and Relaunch restarts Yor.
  Expect(Send(ask) && Send("{\"do\":\"graphicsFellBack\"}") && !Has("Graphics are running slowly"), "another question is up: it waits");
  Expect(press(1), "which goes");
  Until([] { return Has("Graphics are running slowly") && Has("Relaunch Yor to fix it."); }, "then it is asked");
  orders.clear();
  Expect(press(1) && !Has("Graphics are running slowly") && orders.find("\"do\":\"quit\"") == std::string::npos, "Not Now does nothing");
  Expect(Send("{\"do\":\"graphicsFellBack\"}") && Has("Graphics are running slowly") && press(0), "Relaunch");
  Expect(orders.find("\"do\":\"quit\"") != std::string::npos || orders.find("\"do\":\"restart\"") != std::string::npos, "leaves, to come back");

  Expect(Send("{\"do\":\"createSpace\",\"title\":\"Brief\"}"), "a space");
  const auto here = [] { return state.substr(state.find("\"focusedSpace\":\"") + 16, 36); };
  Expect(Act(here(), "delete") && !Has("\"dialog\":{") && !Has("\"Brief\""), "an empty one goes at once");
  Expect(Send("{\"do\":\"createSpace\",\"title\":\"Brief\"}") && Send("{\"do\":\"openTab\",\"url\":\"https://example.com/brief\",\"title\":\"In Brief\"}"), "one with a tab");
  Expect(Act(here(), "delete") && Has("Delete your \u201cBrief\u201d Space?") && press(1) && Has("\"In Brief\""), "asks, and Cancel keeps it");
  Expect(Act(here(), "delete") && press(0) && !Has("\"In Brief\""), "Delete doesn't");

  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/mail\",\"title\":\"Mail\"}"), "a tab");
  const std::string mail = IdOf("Mail");
  Expect(Send("{\"do\":\"perform\",\"title\":\"favoriteTab\"}") && Act(mail, "rename") && Has("\"input\":\"Mail\""), "a favorite is renamed in a sheet");
  Expect(press(0, ",\"title\":\" Post \"") && In("favorites", "Post"), "with its new name");
  Expect(Send("{\"do\":\"perform\",\"title\":\"favoriteTab\"}") && Act(mail, "archive"), "and put away");

  Expect(Has(R"({"action":"settings","keys":"Ctrl+,","title":"Settings…"})") && Has(R"({"action":"quit","keys":"Ctrl+Q","title":"Quit Yor"})") && Has(R"("title":"Extensions")"), "the app's menu, with its keys");
  Expect(Send("{\"do\":\"quit\"}") && Has("\"Quit Yor?\"") && press(1), "Quit Cra asks too");
  orders.clear();
  Expect(Key('Q', kCtrl, kBefore) == 1 && Has("\"Quit Yor?\"") && press(1) && orders.find("\"do\":\"quit\"") == std::string::npos, "Ctrl+Q asks");
  Expect(Key('Q', kCtrl, kBefore) == 1 && Key('Q', kCtrl | kRepeat, kInterface) == 1 && Has("\"dialog\":{"), "held down it goes on asking");
  Expect(Key('Q', kCtrl, kInterface) == 1 && !Has("\"dialog\":{") && orders.find("\"do\":\"quit\"") != std::string::npos, "and again it quits");
  orders.clear();
  Expect(Key('Q', kCtrl, kBefore) == 1 && press(2) && orders.find("\"do\":\"quit\"") != std::string::npos, "it quits, not to ask again");
  orders.clear();
  Expect(Key('Q', kCtrl, kBefore) == 1 && !Has("\"dialog\":{") && orders.find("\"do\":\"quit\"") != std::string::npos, "nor does it");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Send("{\"do\":\"setSetting\",\"title\":\"warnBeforeQuitting\",\"url\":\"on\"}"), "but for Settings");
  Expect(Send("{\"do\":\"closeSettings\"}") && Key('Q', kCtrl, kBefore) == 1 && Has("\"Quit Yor?\"") && press(1), "which has it back");
}

// The first launch, step by step.
void Onboard() {
  const auto act = [](const std::string& title, const std::string& more = "") { return Send("{\"do\":\"importing\",\"title\":\"" + title + "\"" + more + "}"); };
  Expect(Has("\"step\":\"cover\"") && Has("\"intro\":true") && Ordered("\"do\":\"defaultBrowser\""), "the cover, after its show");
  Expect(!act("close") && Has("\"step\":\"cover\""), "isn't shut");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && !Has("\"bar\":{"), "and nothing else runs meanwhile");
  Expect(act("introOver") && Has("\"intro\":false") && act("next") && Has("\"step\":\"defaultBrowser\"") && Has("\"neighbours\":[\"firefox\",\"chrome\"]"), "then the default browser");
  orders.clear();
  Expect(act("atLogin", ",\"on\":true") && act("next") && Has("\"step\":\"privacy\"") && Ordered("\"do\":\"defaultBrowser\",\"n\":1"), "asked for");
  Expect(OpensAtLogin(), "and an entry for the login");
  Expect(Send("{\"do\":\"defaultBrowser\",\"on\":true}") && Has("\"isDefault\":true"), "the engine says it is");
  Expect(Has("\"blocking\":\"standard\"") && act("strict", ",\"on\":true") && Has("\"blocking\":\"strict\"") && act("standard", ",\"on\":true") && Has("\"blocking\":\"standard\""), "Standard or Strict ad blocking, one at a time");
  Expect(act("standard", ",\"on\":false") && !Has("\"blocking\":") && act("strict", ",\"on\":true") && Has("\"blocking\":\"strict\""), "or neither");
  Expect(act("next") && Has("\"step\":\"source\"") && act("pick", ",\"url\":\"chrome\""), "the import");
  Until([] { return Has("\"ready\":true"); }, "Chrome is read");
  Expect(act("next") && act("skip") && Has("\"step\":\"spaces\"") && act("next"), "without its passwords");
  Until([] { return Has("\"finished\":true"); }, "comes over");
  Expect(act("next") && Has("\"step\":\"pins\"") && Has("\"name\":\"Gmail\""), "then sites to pin");
  Until([] { return Has("\"host\":\"typed.example\",\"name\":\"Typed Often\",\"on\":true"); }, "those visited there first, ticked");
  Expect(!act("pin", ",\"url\":\"nowhere.example\",\"on\":true") && act("pin", ",\"url\":\"github.com\",\"on\":true") && act("next"), "and one more");
  Expect(Has("\"step\":\"personalize\"") && In("favorites", "GitHub") && In("favorites", "Typed Often"), "they are favorites");
  Expect(!act("swatch", ",\"n\":99") && act("swatch", ",\"n\":2") && Has("\"swatch\":2"), "a colour");
  Expect(act("layout", ",\"url\":\"toolbar\"") && Has("\"layout\":\"toolbar\"") && act("layout", ",\"url\":\"sidebar\""), "a place for the address");
  Expect(act("next") && Has("\"step\":\"outro\"") && act("next") && !Has("\"importing\":{"), "and out");
  Expect(In("pinned", "Docs"), "on the space that came over");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Has("\"bar\":{"), "where commands run again");
}

// Settings ▸ Sync over one folder: "Desk" makes it, "Laptop" takes it and adds to it, then Desk has both.
std::string Read(const std::string& path) {
  std::ifstream file(path);
  return {std::istreambuf_iterator<char>(file), {}};
}

void Sync(const std::string& step, const std::string& folder) {
  const std::string manifest = folder + "/Cra/manifest.json", picked = "{\"do\":\"folderPicked\",\"title\":\"syncFolder\",\"path\":\"" + folder + "\"}";
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"sync\"}"), "Settings opens");
  if (step == "sync-desk") {
    Expect(Has("Use a Folder\xE2\x80\xA6") && !Has("Stop Syncing"), "off, Sync offers a folder");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://desk.example/\",\"title\":\"From the desk\"}"), "a tab here");
    orders.clear();
    Expect(Send("{\"do\":\"setSetting\",\"title\":\"syncFolder\",\"url\":\"\"}") && Ordered("\"do\":\"pickFolder\"") && Ordered("\"title\":\"syncFolder\""), "the engine is asked for one");
    Expect(!Send("{\"do\":\"folderPicked\",\"title\":\"syncFolder\",\"path\":\"not/whole\"}") && !Send("{\"do\":\"folderPicked\",\"title\":\"other\",\"path\":\"/tmp\"}"), "only a whole path, for something asked");
    Expect(Send(picked) && Has("Stop Syncing") && Has("Synced ") && !Has("\"dialog\":{"), "an empty one is taken with no question");
    Expect(Read(manifest).find("Desk") != std::string::npos && Read(folder + "/Cra/sidebar.json").find("desk.example") != std::string::npos, "and has this sidebar");
  } else if (step == "sync-laptop") {
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://laptop.example/old\",\"title\":\"Thrown away\"}"), "a tab of its own");
    Expect(Send(picked) && Has("Use the sidebar from your other computer?") && Has("Desk saved ") && Has("Waiting for your choice"), "another's sidebar is asked about");
    Expect(!In("today", "From the desk") && Read(manifest).find("Laptop") == std::string::npos, "with nothing changed on either side");
    Expect(Send("{\"do\":\"dialog\",\"n\":0}") && Has("desk.example") && !Has("laptop.example/old") && Has("Also on Desk"), "that sidebar replaces this one");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://laptop.example/\",\"title\":\"From the laptop\"}"), "a new tab");
    Until([&] { return Read(manifest).find("Laptop") != std::string::npos && Read(folder + "/Cra/sidebar.json").find("laptop.example") != std::string::npos; }, "goes up soon after");
  } else {
    Until([] { return Has("laptop.example") && Has("Also on Laptop"); }, "the other's tab is here after a start");
    Expect(Has("desk.example"), "beside its own");
    Expect(Send("{\"do\":\"setSetting\",\"title\":\"syncStop\",\"url\":\"\"}") && Has("Use a Folder\xE2\x80\xA6") && Has("laptop.example"), "stopped, what is here stays");
    Expect(!Read(manifest).empty(), "and so does the folder");
    Expect(Send("{\"do\":\"folderPicked\",\"title\":\"syncExport\",\"path\":\"" + folder + "\"}"), "an export");
    Until([] { return Has("Exported to "); }, "says where it went");
    Expect(Send("{\"do\":\"folderPicked\",\"title\":\"syncImport\",\"path\":\"/nowhere\"}"), "an import of nothing");
    Until([] { return Has("The folder holds no Yor settings."); }, "says so");
    Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf("From the laptop") + "\"}") && !Has("laptop.example"), "a tab closed since");
    Expect(Send("{\"do\":\"folderPicked\",\"title\":\"syncImport\",\"path\":\"" + folder + "\"}"), "an import of the export");
    Until([] { return Has("Import these settings?"); }, "asks first");
    Expect(Send("{\"do\":\"dialog\",\"n\":0}"), "and is told to");
    Until([] { return Has("Settings imported.") && Has("laptop.example"); }, "and has it back");
  }
}

// The computer's language: French, which Cra has, or one it doesn't, which leaves it in English.
void Texts(bool french, bool chosen) {
  Expect(Has("\"language\":\"fr\"") == french, "the interface is told the language, and none for English");
  Expect(Has("\"Nouvel onglet\"") == french && Has("\"New Tab\"") != french, "the menus are in it");
  Expect(!Has("\"texts\":"), "the translations aren't sent unasked");
  Expect(cra_shell_text("Open Link in Split View") == std::string(french ? "Ouvrir le lien en écran partagé" : "Open Link in Split View") &&
             cra_shell_text("nobody's") == std::string("nobody's"), "and what the engine draws itself is in it too");
  if (!french) {
    // Settings ▸ General ▸ Language (#2539): picked now, spoken from the next start.
    Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Has("\"title\":\"Same as computer\"") && Has("\"title\":\"Français\"") && !Has("\"restartCra\""), "the languages Cra has");
    const auto pick = [](const std::string& code) { return Send("{\"do\":\"setSetting\",\"title\":\"language\",\"url\":\"" + code + "\"}"); };
    Expect(!pick("nl") && pick("en") && !Has("\"restartCra\""), "one it speaks already needs nothing");
    Expect(pick("fr") && Has("\"restartCra\"") && pick("") && !Has("\"restartCra\"") && pick("fr") && Has("\"New Tab\""), "another waits for a restart");
    Expect(Send("{\"do\":\"setSetting\",\"title\":\"restartCra\"}") && Ordered("\"do\":\"quit\""), "which quits");
    return;
  }
  if (chosen) {
    Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}") && Has("\"id\":\"language\"") && Has("Comme sur l’ordinateur") && !Has("\"restartCra\""), "the setting is as it was left");
    return;
  }
  Settle();
  Expect(Send("{\"do\":\"texts\"}") && Has("\"texts\":{"), "the interface asks for them, and has them though nothing else changed");
  Expect(Has("\"Show Sidebar\":\"Afficher la barre latérale\"") && Has("\"%lld tabs|one\":\"%lld onglet\""), "its own and the counted ones");
  Expect(Has("\"Clear\":\"Purger\"") && Has("\"Archive action\":\"Archiver\""), "a word with two meanings has the one of its place");
  Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/a\",\"title\":\"First\"}") && !Has("\"texts\":"), "once");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"general\"}"), "Settings opens");
  Settle();
  Expect(Has("Onglets et liens") && !Has("Tabs & Links"), "in French too");
}

// Updates (docs/desktop-updates.md), on releases of the test's own server signed with keys made for the run (make_update.py).
void Update(const std::string& what) {
  if (what == "after") {
    Expect(Has("\"title\":\"Yor updated!\""), "the new version says so");
    // Its rows open their pages, and it stays for the others.
    const auto row = [](const std::string& id) { return Send("{\"do\":\"update\",\"title\":\"row\",\"url\":\"" + id + "\"}"); };
    Expect(Has("{\"id\":\"whatsNew\",\"title\":\"What\u2019s new\"},{\"id\":\"sponsor\",\"title\":\"Sponsor Yor\"},{\"id\":\"star\""), "with what there is to do");
    Expect(row("sponsor") && Has("yorbrowser.com/support") && row("star") && Has("\"https://github.com/yorbrowser/yor\"") && !row("none"), "each opens its page");
    Expect(Has("\"title\":\"Yor updated!\"") && Has("\"id\":\"star\""), "and it is still there");
    Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}") && Has("/tag/desktop-v0.1.0-alpha.3"), "and its card opens its page");
    Expect(!Has("Yor updated!"), "once");
    Expect(Send("{\"do\":\"perform\",\"title\":\"checkForUpdates\"}") && Has("Checking for updates"), "Check for Updates… shows its window at once");
    Until([] { return Has("Your browser is up to date"); }, "nothing newer");
    Expect(Send("{\"do\":\"update\",\"title\":\"later\"}") && !Has("Your browser is up to date"), "closed");
    Expect(Send("{\"do\":\"openSettings\",\"title\":\"about\"}") && Has("Yor 0.1.0-alpha.3") && Has("Last checked today at"), "Settings says which version and when it looked");
    Expect(Send("{\"do\":\"setSetting\",\"title\":\"updates\",\"url\":\"off\"}") && Has("Yor looks for a version only when"), "and turns it off");
    Expect(!Send("{\"do\":\"setSetting\",\"title\":\"updates\",\"url\":\"never\"}"), "to what there is");
    return;
  }
  if (what == "off") {
    for (int i = 0; i < 5; ++i) Settle();
    Expect(!Has("updateCard"), "turned off, nothing is looked for");
    return;
  }
  if (what == "package") {
    Until([] { return Has("New Yor Version Available"); }, "a package is told");
    Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}") && Has("update Yor the way you installed it"), "how to update");
    Expect(!Send("{\"do\":\"update\",\"title\":\"download\"}"), "and downloads nothing");
    Expect(Send("{\"do\":\"update\",\"title\":\"page\"}") && Has("/tag/desktop-v0.1.0-alpha.3") && !Has("update Yor the way"), "its page opens");
    return;
  }
  if (what == "offered") {
    Until([] { return Has("New Yor Version Available"); }, "our package with no repository is told");
    Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}") && Has("Would you like to download v0.1.0-alpha.3 now?"), "and offered, for nothing else updates it");
    return;
  }
  if (what == "deb") {
    Until([] { return Has("New Yor Version Available"); }, "a package of ours is told");
    Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}") && Has("Would you like to download v0.1.0-alpha.3 now?"), "and offered");
    for (int i = 0; i < 5; ++i) Settle();
    Expect(!Has("An update is ready!"), "never downloaded by itself");
    Expect(Send("{\"do\":\"update\",\"title\":\"download\"}"), "a click downloads it");
    Until([] { return Has("Your computer asks for your password"); }, "checked, it says what comes");
    orders.clear();
    Expect(Send("{\"do\":\"update\",\"title\":\"restart\"}") && Has("Installing update…"), "the system asks for the password");
    Until([] { return Has("Your computer asks for your password"); }, "its question closed, the update is still there");
    Expect(orders.find("\"do\":\"quit\"") == std::string::npos, "and Cra too");
    Expect(Send("{\"do\":\"update\",\"title\":\"restart\"}"), "again");
    Until([] { return orders.find("\"do\":\"quit\"") != std::string::npos; }, "installed, Cra restarts");
    return;
  }
  if (what == "away") {
    // Its download breaks twice: 2 and 10 seconds are waited.
    for (const time_t end = time(nullptr) + 30; !Has("An update is ready!") && time(nullptr) < end;) Settle();
    Until([] { return Has("An update is ready!"); }, "an update waits");
    Until([] { return orders.find("\"do\":\"idle\"") != std::string::npos; }, "the engine is asked how long nothing was touched");
    orders.clear();
    const auto quits = [] { return orders.find("\"do\":\"quit\"") != std::string::npos; };
    Expect(Send("{\"do\":\"system\",\"title\":\"idle\",\"n\":0}") && !quits(), "someone is there");
    Expect(Send("{\"do\":\"system\",\"title\":\"idle\",\"n\":60,\"on\":true}") && !quits(), "an installed site's window is open");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/plays\",\"title\":\"Plays\"}"), "a tab");
    const std::string plays = IdOf("Plays");
    Expect(Send("{\"do\":\"pageAudible\",\"id\":\"" + plays + "\",\"on\":true}") && Send("{\"do\":\"system\",\"title\":\"idle\",\"n\":60}") && !quits(), "a page plays");
    Expect(Send("{\"do\":\"pageAudible\",\"id\":\"" + plays + "\",\"on\":false}"), "it stops");
    Until([&] { return Send("{\"do\":\"system\",\"title\":\"idle\",\"n\":60}") && quits(); }, "nobody there, Cra restarts by itself");
    return;
  }
  if (what != "good") {
    Until([] { return Has("The update wasn’t installed"); }, "a refused update is told");
    Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}"), "and why");
    Expect(Has(what == "unsigned" ? "This update isn’t signed" : what == "forged" ? "signature isn’t Yor’s" : what == "old" ? "signature is another version’s" : "isn’t the file that was signed"), "the reason");
    Expect(!Send("{\"do\":\"update\",\"title\":\"restart\"}"), "it can't be installed");
    return;
  }
  Until([] { return Has("An update is ready!"); }, "downloaded and checked by itself");
  Expect(Send("{\"do\":\"perform\",\"title\":\"checkForUpdates\"}") && Has("Would you like to install v0.1.0-alpha.3 now?") && Has("\"notes\":[\"What is new\"]"), "its window, with what is new");
  Expect(Send("{\"do\":\"update\",\"title\":\"later\"}") && !Has("Would you like to install") && Has("An update is ready!"), "Remind me Later leaves the card");
  orders.clear();
  Expect(Send("{\"do\":\"update\",\"title\":\"banner\"}") && orders.find("\"do\":\"quit\"") != std::string::npos, "a click quits Cra");
}

#include "reading_checks.inc"
#include "extension_checks.inc"
#include "developer_checks.inc"
#include "agents_checks.inc"
#include "container_checks.inc"
#include "follow_checks.inc"
#include "address_checks.inc"
#include "system_checks.inc"
#include "library_checks.inc"
#include "bar_checks.inc"
#include "follow_more_checks.inc"
#include "privacy_checks.inc"

int main(int argc, char** argv) {
  const std::string mode = argc > 1 ? argv[1] : "";
#ifdef _WIN32
  if (mode == "protect" && argc > 2) return Protect(argv[2]);
  if (mode == "trust" && argc > 2) return Trust(argv[2]);
  // An agent: a program of Windows' that starts yor-mcp, with its own input and output.
  if (mode == "start" && argc > 2) return static_cast<int>(_spawnv(_P_WAIT, argv[2], argv + 2));
#endif
#ifndef _WIN32
  if (mode == "moved" && argc > 2) {
    const int left = Moved(argv[2]);
    std::printf("shell_test moved %s: ok\n", argv[2]);
    return left;
  }
#endif
  const bool syncs = mode.starts_with("sync-") && argc > 2;
  Expect(syncs || mode == "update" || (mode == "plugins" && argc > 2) || mode == "sidebar" || mode == "privacy" || mode == "locked" || mode == "behind" || mode == "released" || mode == "library" || mode == "easels" || mode.starts_with("translate") || mode == "reading" || mode == "extensions" || mode == "developer" || mode == "containers" || (mode == "agents" && argc > 2) || mode == "system" || mode == "make" || mode == "check" || mode == "fresh" || mode == "live" || mode == "live-again" || mode == "archive" || mode == "import" || mode == "kept" || mode == "sleep" || (mode == "places" && argc > 2) || mode == "onboarding" || mode == "panels" || mode == "french" || mode == "other" || mode == "chosen",
         "usage: shell_test make|check|fresh|live|live-again|archive|import|kept|sleep|sidebar|library|privacy|locked|behind|released|easels|translate|translate-again|reading|places <ids>|onboarding|french|other|chosen");
  if (mode == "sidebar") std::ofstream(std::string(getenv("CRA_DATA_DIR")) + "/settings.json") << R"({"hasSeenImportPrompt": true, "nowPlayingArtworkGradient": true})";
  if (mode == "sidebar") std::ofstream(std::string(getenv("CRA_DATA_DIR")) + "/quick-action-scripts.json") << R"({"hop": "return 'https://example.org/hop/' + args[0];"})";
  Expect(!Send("{\"do\":\"reopenTab\"}"), "no command before the start");
  if (mode == "french" || mode == "other" || mode == "chosen") {
    // Before the start, as the engine asks. The locales are beside the shell's folder, as in a package.
    char locale[32] = "", tight[2] = "";
    Expect(cra_shell_locale(locale, sizeof(locale)) == 1 && locale == std::string(mode == "french" ? "fr" : "nl"), "Chromium speaks the computer's language, whichever was chosen for Cra");
    Expect(cra_shell_locale(tight, sizeof(tight)) == 0 && !tight[0], "which has to fit");
  }
  Expect(cra_shell_start(&Listen, nullptr) == 1 && calls == 0, "starts, with no window yet");
  Expect(orders.find("\"do\":\"quietScript\"") != std::string::npos, "the engine has what Cra sees in pages (the text typed in them) from the start");
  Expect(orders.find("__craCaptions") != std::string::npos, "and a video's subtitles (#2485)");
  Expect(cra_shell_start(&Listen, nullptr) == 0, "starts once");
  Expect(Send("{\"do\":\"fetches\",\"on\":true}") && Send("{\"do\":\"fetches\",\"on\":false}"), "the engine says before any window that it makes the requests");
  double frame[4] = {};
  Expect(NewWindow(false, frame) == 1 && calls == 1 && Has("\"window\":\"" + window + "\""), "the first window is the last run's, and told");
#ifdef _WIN32
  Expect(Has("\"caption\":true"), "Windows' own buttons");
#else
  Expect(Has("\"caption\":true") == (getenv("CRA_WINDOW_BUTTONS") == nullptr), "Windows' buttons, or the Mac's circles when asked");
#endif
  if (mode == "update" && argc > 2) {
    Update(argv[2]);
    cra_shell_stop();
    std::printf("shell_test update %s: ok\n", argv[2]);
    return 0;
  }
  if (mode == "fresh") {
    // The sidebar was damaged: Start Fresh, once the one before it is back.
    Expect(Has("\"title\":\"Restore your sidebar?\"") && Has("\"Travail\""), "the sidebar is back, and the question over it");
    Answer(1);
    Expect(!Has("\"dialog\":{") && !Has("\"Travail\"") && !Has("\"Papers\""), "a new one");
    cra_shell_stop();
    std::printf("shell_test fresh: ok\n");
    return 0;
  }
  if (mode == "archive") {
    Expect(!In("today", "Second") && In("pinned", "First"), "a tab unused for long is archived, a pinned one isn't");
    Expect(Send("{\"do\":\"systemDark\",\"on\":true}") && Has("Auto archived "), "and a toast says so");
    cra_shell_stop();
    std::printf("shell_test archive: ok\n");
    return 0;
  }
  if (mode == "plugins") {
    Plugins(argv[2]);
    cra_shell_stop();
    std::printf("shell_test plugins: ok\n");
    return 0;
  }
  if (syncs || mode == "sidebar" || mode == "privacy" || mode == "locked" || mode == "behind" || mode == "released" || mode == "library" || mode == "easels" || mode.starts_with("translate") || mode == "reading" || mode == "extensions" || mode == "developer" || mode == "containers" || mode == "agents" || mode == "system" || mode == "import" || mode == "kept" || mode == "sleep" || mode == "places" || mode == "onboarding" || mode == "panels") {
    if (syncs) {
      Sync(mode, argv[2]);
    } else if (mode == "sidebar") {
      Sidebar();
      Addresses();
      Commands();
      OwnAddresses();
      KagiLink();
    } else if (mode == "library") {
      Previews();
      RestoresByRoute();
      ClearsArchive();
      SpaceComesBack();
      DownloadedPictures();
      SwitcherCloses();
      PinnedInToday();
      PinShortcuts();
      BarOverTabs();
      PastSearches();
      SpaceSearches();
      FolderOfPicks();
      ReloadTwice();
      SwitcherFollows();
      ControlsOfATab();
      ReopensATab();
      EveryAction();
      MediaIntroduction();
      TypedToLittle();
      FadedSplits();
      HistoryFromIncognito();
      PicksByRoute();
      PicksCloseLibrary();
      ClosesGroup();
      ReordersPins();
    } else if (mode == "privacy") {
      DeletedHistory();
      Secrets();
    } else if (mode == "locked") {
      LockedSpace();
    } else if (mode == "behind") {
      BehindTheLock();
    } else if (mode == "released") {
      ReleasedLock();
    } else if (mode == "reading") {
      Reading();
      Follow();
    } else if (mode == "developer") {
      DeveloperMode();
    } else if (mode == "system") {
      System();
    } else if (mode == "containers") {
      Containers();
    } else if (mode == "agents") {
      Agents(argv[2]);
    } else if (mode == "extensions") {
      Extensions();
    } else if (mode == "easels") {
      Easels();
    } else if (mode == "translate") {
      Translate();
    } else if (mode == "translate-again") {
      TranslateAgain();
    } else if (mode == "import") {
      Import();
    } else if (mode == "kept") {
      Kept();
    } else if (mode == "sleep") {
      TabSleep();
      ExtensionTabs();
      DeletedInChromium();
    } else if (mode == "panels") {
      PanelWindows();
    } else if (mode == "places") {
      Places({argv + 2, argv + argc}, getenv("CRA_IMPORT_HOME"));
    } else {
      Onboard();
      Expect(Send("{\"do\":\"barClose\"}"), "the bar is shut");
      Dialogs();
      Pictures();
      Player();
    }
    cra_shell_stop();
    std::printf("shell_test %s: ok\n", mode.c_str());
    return 0;
  }
  if (mode == "live" || mode == "live-again") {
    if (mode == "live") {
      LiveFolders();
    } else {
      Until([] { return Has("\"icon\":\"cra.rss\""); }, "the folder is known in the next run");
      Expect(In("pinned", "The News") && Has("Story 1 & more") && Has("\"on\":true,\"title\":\"5 items\""), "with its tabs and what was chosen");
    }
    cra_shell_stop();
    std::printf("shell_test %s: ok\n", mode.c_str());
    return 0;
  }
  if (mode == "french" || mode == "other" || mode == "chosen") {
    Texts(mode != "other", mode == "chosen");
    cra_shell_stop();
    std::printf("shell_test %s: ok\n", mode.c_str());
    return 0;
  }
  if (mode == "check") {
    Expect(Has("\"title\":\"Restore your sidebar?\"") == (getenv("CRA_TEST_DAMAGED") != nullptr), "asked about the sidebar only when it was damaged");
    if (getenv("CRA_TEST_DAMAGED")) Answer(0);
    Expect(!Has("\"dialog\":{"), "once");
  }
  if (mode == "make") {
    // The live folders' plugins are read once the window is there, and told then.
    Until([] { return Has("\"liveFolders\":["); }, "the plugins are read");
    const int before = calls;
    Expect(!Send("not json") && !Send("{\"do\":\"openTab\"}"), "refuses what it can't run");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/a\",\"title\":\"First\"}"), "opens a tab");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/b\",\"title\":\"Second\"}"), "opens another");
    Expect(Send("{\"do\":\"openTab\",\"url\":\"https://example.com/c\",\"title\":\"Third\"}"), "and a third");
    // Told before the call returned, with nothing pumped, and once.
    Expect(calls == before + 3 && In("today", "First") && In("today", "Third"), "tells each change at once");
    Settle();
    Expect(calls == before + 3, "and doesn't tell the same state again");
    char adopted[37] = "";
    const std::string opener = IdOf("Second"), third = IdOf("Third");
    Expect(Open("https://example.com/new", opener.c_str(), 0, adopted) == 1 && std::string(adopted).size() == 36,
           "a page of the engine's gets a tab");
    Expect(Has(adopted) && Has("\"selectedTab\":\"" + third + "\""), "in the background when asked");
    Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + std::string(adopted) + "\"}"), "which closes");
    Expect(Open("", nullptr, 1, adopted) == 0, "no tab for no address");
    Expect(calls > 1 && In("today", "First") && In("today", "Second"), "tells the interface about them");
    Expect(Send("{\"do\":\"pinTab\",\"id\":\"" + IdOf("First") + "\"}"), "pins one");
    Split();
    Peek();
    Pages();
    Floating();
    Windows();
    Little();
    Blocking();
    NewTabPage();
    HomePage();
    Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + IdOf("Third") + "\"}"), "closes one");
    Settle();
    const std::string only = state.substr(state.find("\"focusedSpace\":\"") + 16, 36);
    Expect(Act(only, "header.hideSpaceHeader") && Has("\"headerHidden\":true") && Has("\"hidesDock\":true") && Has("\"header\":[[\"rename\""), "one space's name and icon can be hidden");
    Expect(Act(only, "list.showSpaceHeader") && !Has("\"headerHidden\"") && !Has("\"hidesDock\"") && !Act(only, "header.delete"), "and shown again; it can't be deleted");
    Expect(Send("{\"do\":\"createSpace\",\"title\":\"Travail\",\"emoji\":\"\xF0\x9F\x92\xBC\"}"), "makes a space");
    Settle();
  }
  if (mode == "make") {
    Menus();
    GroupClick();
    CommandBar();
    History();
    Switcher();
    Theme();
    Permissions();
    Downloads();
    Library();
    Media();
    Boosts();
    SiteControls();
    Settings();
  }
  Expect(In("pinned", "Papers") && In("pinned", "Menu"), "the folder has its tab");
  Expect(In("pinned", "First") && !In("today", "First"), "the pinned tab is pinned");
  Expect(In("today", "Second") && !Has("\"Third\""), "the open tab is there and the closed one isn't");
  Expect(Has("\"Travail\"") && Has("\xF0\x9F\x92\xBC"), "the space is there");
  if (mode == "check") {
    Expect(frame[0] == 40 && frame[1] == 50 && frame[2] == 900 && frame[3] == 600, "the window opens where it was");
    Expect(orders.find("\"do\":\"newWindow\"") != std::string::npos, "the other window of the last run is asked for");
    const std::string first = window;
    Expect(NewWindow(false) == 1 && window != first && !Has("\"bar\":{") && !Has("\"incognito\":true"), "and comes back as it was");
    cra_shell_window_closed(window.c_str());
    Turn(first);
    Expect(Send("{\"do\":\"openSettings\",\"title\":\"profiles\"}") && Has("\"value\":\"duckduckgo.com\""), "the engine chosen is kept");
    Expect(Send("{\"do\":\"openSettings\",\"title\":\"shortcuts\"}") && Has("\"Ctrl+Alt+Q\""), "and the shortcut");
    Expect(Send("{\"do\":\"resetShortcuts\"}") && !Has("\"Ctrl+Alt+Q\"") && Send("{\"do\":\"closeSettings\"}"), "until reset");
    const std::string load = "{\"run\":{\"do\":\"load\",\"id\":\"" + IdOf("Menu") + "\"}}";
    Until([&] { return orders.find(load) != std::string::npos; }, "the pinned tabs load on their own");
    Expect(Send("{\"do\":\"reopenTab\"}"), "reopens the closed tab");
    Expect(Has("example.org/other") && !Has("\"Third\""), "the last closed first");
    Expect(Key('T', 5, 0) == 1, "Ctrl+Shift+T reopens the one before");
    Settle();
    Expect(Has("\"Third\""), "the closed tab is back");
  }
  cra_shell_stop();
  std::printf("shell_test %s: ok\n", mode.c_str());
}

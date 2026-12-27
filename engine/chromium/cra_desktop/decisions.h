// What the bridge decides without a window: plain C++, tested on its own by scripts/test-desktop-shell.sh
// (desktop/tests/bridge_test.cc).
#ifndef CRA_DESKTOP_DECISIONS_H_
#define CRA_DESKTOP_DECISIONS_H_

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <map>
#include <optional>
#include <set>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace cra_desktop {

// The shell's tabs, and the one the window shows (empty: none).
struct Tabs {
  std::map<std::string, std::string> urls;  // by tab id, in every space
  std::set<std::string> muted = {};
  std::map<std::string, std::string> profiles = {};  // the Chromium folder a tab's page loads in, when not Default's
  std::string shown = {};
  std::vector<std::string> panes = {};  // the split's on screen, `shown` too; none for a page alone
  std::string peek = {};  // the Peek on screen over them; every Peek's address is in `urls`
  std::optional<bool> forced_dark = {};  // View > Appearance's Light or Dark; nothing on Automatic
};

// The switches that open the browser to other programs, which the everyday profile never takes (ChromiumArguments on the Mac, #2658).
inline constexpr const char* kDebuggingSwitches[] = {"remote-debugging-port", "remote-debugging-pipe", "remote-debugging-address"};

// Where the shell keeps its files when `--user-data-dir` is `chromium`, a whole path with "/" (HeadlessLaunch.dataFolder on the Mac): in
// that folder, or the one whose Chromium folder it is.
inline std::string OwnDataFolder(std::string chromium) {
  while (chromium.size() > 1 && chromium.ends_with('/')) {
    chromium.pop_back();
  }
  const size_t slash = chromium.rfind('/');
  const std::string parent = slash == std::string::npos ? "" : chromium.substr(0, slash);
  if (!parent.empty() && !parent.ends_with(':') && chromium.substr(slash + 1) == "Chromium") {
    return parent;
  }
  return (chromium == "/" ? "" : chromium) + "/.yor";
}

struct Plan {
  std::vector<std::string> close;  // pages whose tab is gone
  std::vector<std::string> load;   // on screen with no page yet
};

// A row of Chrome's in a page's menu, written as Cra's rows and the Mac's Chrome's are: "Open link in new tab" is "Open Link in
// New Tab". Small words stay small but at either end, `&` stands before a row's letter, and from a quote on it is the page's text.
inline std::string MenuTitle(std::string_view label) {
  std::string said(label);
  const auto small = [](std::string word) {
    std::erase(word, '&');
    for (const char* one : {"a", "an", "and", "as", "at", "by", "for", "from", "in", "of", "on", "or", "the", "to", "with"}) {
      if (word == one) {
        return true;
      }
    }
    return false;
  };
  for (size_t at = 0; at < said.size();) {
    const size_t end = std::min(said.find(' ', at), said.size());
    const std::string word = said.substr(at, end - at);
    if (word.find('"') != std::string::npos || word.find("\u201C") != std::string::npos) {
      break;
    }
    const size_t first = word.starts_with("&") ? at + 1 : at;
    // An address, as an engine's name can be, stays as it is.
    const size_t dot = word.find('.');
    const bool address = dot != std::string::npos && dot + 1 < word.size() && word[dot + 1] != '.';
    if (first < end && said[first] >= 'a' && said[first] <= 'z' && !address && (at == 0 || end == said.size() || !small(word))) {
      said[first] = static_cast<char>(said[first] - 'a' + 'A');
    }
    at = end + 1;
  }
  return said;
}

// One wheel event over the interface, and what the interface is told of it (Wheels); "" for nothing new. `down`: two fingers
// are on the pad. The system goes on scrolling by itself once they have left it (`glides`).
struct WheelStep {
  bool touch = false, began = false, ended = false, glides = false;
};
inline std::string WheelSays(const WheelStep& step, bool& down) {
  const bool leaves = step.ended || step.glides;
  if (down && leaves) {
    down = false;
    return R"({"phase":"ended","touch":true})";
  }
  if (!step.began || step.glides) {
    return {};
  }
  down = step.touch;
  return step.touch ? R"({"phase":"began","touch":true})" : R"({"phase":"began","touch":false})";
}

// What the ad blocking has of the shell as Cra starts. The lists take a moment to read, and the pages of the last session, or a
// link another program opens, come sooner: such a page's answer waits to be shown, so that what it asks for in turn finds
// the lists in. Its own request is on its way meanwhile.
struct ListsIn {
  std::optional<bool> on;  // whether anything is blocked at all, once the shell has said
  bool domains = false;    // the listed domains
  bool rules = false;      // the network rules, in this page's profile, or refused
};
// At most this long after the profile opened: no page is held back by a list that doesn't come.
inline constexpr int kListsWaitMs = 2500;
// How long a page still waits, 0 for not at all.
inline int WaitForLists(const ListsIn& in, int since_profile_ms) {
  const bool ready = in.on && (!*in.on || (in.domains && in.rules));
  return ready || since_profile_ms >= kListsWaitMs ? 0 : kListsWaitMs - (since_profile_ms < 0 ? 0 : since_profile_ms);
}

// Leaves out the tabs on screen whose page another window has: the interface draws their picture.
inline void LeaveElsewhere(Tabs& tabs, const std::set<std::string>& elsewhere) {
  if (elsewhere.contains(tabs.shown)) {
    tabs.shown.clear();
  }
  std::erase_if(tabs.panes, [&](const std::string& id) { return elsewhere.contains(id); });
}

// Whether `name` is a profile's folder: none that could lead out of Chrome's data folder.
inline bool IsProfileFolder(const std::string& name) {
  return !name.empty() && !name.starts_with('.') && name.find_first_of("/\\:") == std::string::npos;
}

// The folder of `id`'s page. One that could lead out of the data folder is none of Cra's: Default's instead.
inline std::string ProfileOf(const Tabs& tabs, const std::string& id) {
  constexpr std::string_view kDefault = "Default";
  const auto found = tabs.profiles.find(id);
  return found != tabs.profiles.end() && IsProfileFolder(found->second) ? found->second : std::string(kDefault);
}

// The pages, by tab with the folder each is in, whose tab is another profile's now: a page can't change profile, so it
// loads again there.
inline std::vector<std::string> Reprofiled(const Tabs& tabs, const std::map<std::string, std::string>& open) {
  std::vector<std::string> moved;
  for (const auto& [id, folder] : open) {
    if (tabs.urls.contains(id) && ProfileOf(tabs, id) != folder) {
      moved.push_back(id);
    }
  }
  return moved;
}

// What to do to the pages that are `open`. A tab gets its page when it is first shown, as on the Mac: a sidebar of a
// hundred tabs starts one page.
inline Plan PlanPages(const Tabs& tabs, const std::set<std::string>& open) {
  Plan plan;
  for (const std::string& id : open) {
    if (!tabs.urls.contains(id)) {
      plan.close.push_back(id);
    }
  }
  std::vector<std::string> seen = tabs.panes.empty() ? std::vector<std::string>{tabs.shown} : tabs.panes;
  if (!tabs.peek.empty()) {
    seen.push_back(tabs.peek);
  }
  for (const std::string& id : seen) {
    // A tab with no address is Add Split View's empty pane.
    if (const auto tab = tabs.urls.find(id); tab != tabs.urls.end() && !tab->second.empty() && !open.contains(id)) {
      plan.load.push_back(id);
    }
  }
  return plan;
}

// The window's buttons as `buttons` below has them, from those the interface drew: the desktop's order is its own, and it may
// have fewer. The place of one that isn't there is empty.
template <typename Rect>
std::vector<Rect> ButtonsByName(const std::vector<Rect>& places, const std::vector<std::string>& names) {
  std::vector<Rect> all;
  if (places.empty() || places.size() != names.size()) {
    return all;
  }
  for (const std::string_view name : {"minimize", "maximize", "close"}) {
    const auto found = std::ranges::find(names, name);
    all.push_back(found == names.end() ? Rect() : places[static_cast<size_t>(found - names.begin())]);
  }
  return all;
}

// Whether the desktop has a title bar's buttons of its own to look like, by its XDG_CURRENT_DESKTOP. One that only tiles
// windows, or none at all, has not: GTK would answer with its own for any.
inline bool HasOwnButtons(std::string_view desktops) {
  static constexpr std::array<std::string_view, 17> kKnown = {"gnome", "gnome-classic", "unity", "x-cinnamon", "cinnamon", "pantheon", "xfce", "mate", "budgie",
                                                              "lxde", "lxqt", "kde", "cosmic", "deepin", "dde", "ukui", "zorin"};
  while (!desktops.empty()) {
    const size_t end = desktops.find(':');
    std::string one(desktops.substr(0, end));
    std::ranges::transform(one, one.begin(), [](char c) { return c >= 'A' && c <= 'Z' ? static_cast<char>(c + 32) : c; });
    if (std::ranges::find(kKnown, one) != kKnown.end()) {
      return true;
    }
    desktops = end == std::string_view::npos ? std::string_view() : desktops.substr(end + 1);
  }
  return false;
}

// What a button's glyph is drawn in, "dark" or "light", by its picture (0xAARRGGBB, not multiplied); "" when it is a colour,
// which is good over any ground.
inline std::string_view InkOf(const std::vector<uint32_t>& pixels) {
  double seen = 0, coloured = 0, bright = 0;
  for (const uint32_t pixel : pixels) {
    const double alpha = (pixel >> 24) / 255.0;
    if (alpha < 0.3) {
      continue;
    }
    const int r = pixel >> 16 & 0xFF, g = pixel >> 8 & 0xFF, b = pixel & 0xFF;
    seen += alpha;
    coloured += std::max({r, g, b}) - std::min({r, g, b}) > 64 ? alpha : 0;
    bright += alpha * (0.299 * r + 0.587 * g + 0.114 * b);
  }
  if (seen == 0 || coloured * 2 > seen) {
    return "";
  }
  return bright / seen < 128 ? "dark" : "light";
}

// What part of the window `point` is in: a button (`buttons`: minimise, maximise, close, or none at all), the title bar, or
// nothing of the frame. `covered`: something of the interface's is over all, which the buttons alone are in front of.
enum class FramePart { kNone, kTitle, kMinimize, kMaximize, kClose };
template <typename Point, typename Rect>
FramePart FrameAt(const Point& point, const std::vector<Rect>& title, const std::vector<Rect>& controls, const std::vector<Rect>& buttons,
                  bool covered, bool fullscreen) {
  const auto in = [&](const std::vector<Rect>& rects) {
    for (const Rect& rect : rects) {
      if (rect.Contains(point)) {
        return true;
      }
    }
    return false;
  };
  if (fullscreen) {
    return FramePart::kNone;
  }
  constexpr std::array<FramePart, 3> kParts = {FramePart::kMinimize, FramePart::kMaximize, FramePart::kClose};
  for (size_t i = 0; i < kParts.size() && buttons.size() == kParts.size(); ++i) {
    if (buttons[i].Contains(point)) {
      return kParts[i];
    }
  }
  return !covered && in(title) && !in(controls) ? FramePart::kTitle : FramePart::kNone;
}

// How far down from its top a window that isn't maximised is resized: a thin edge, for the rest of the top moves it, and one
// pixel over its buttons.
constexpr int TopEdge(bool on_button) {
  return on_button ? 1 : 4;
}

// An address no tab is made for: a page that hasn't gone anywhere, and Chrome's new tab page.
inline bool IsNowhere(std::string_view url) {
  return url.empty() || url == "about:blank" || url.starts_with("chrome://newtab") ||
         url.starts_with("chrome://new-tab-page");
}

// "#RRGGBB", the mean of `pixels` (0xRRGGBB), as ToolbarColor.hex; "" for none.
inline std::string MeanColour(const std::vector<uint32_t>& pixels) {
  if (pixels.empty()) {
    return "";
  }
  uint64_t sum[3] = {};
  for (const uint32_t pixel : pixels) {
    for (int i = 0; i < 3; ++i) {
      sum[i] += (pixel >> (16 - 8 * i)) & 0xFF;
    }
  }
  const auto mean = [&](int i) { return static_cast<unsigned>((sum[i] + pixels.size() / 2) / pixels.size()); };
  char hex[8];
  std::snprintf(hex, sizeof(hex), "#%02X%02X%02X", mean(0), mean(1), mean(2));
  return hex;
}

// Whether a key (a Windows virtual key code) may move a page: Tab, Space, Page Up and Down, End, Home and the arrows.
inline bool KeyScrolls(int code) {
  return code == 9 || (code >= 32 && code <= 40);
}

struct Key {
  int code = 0;  // Windows virtual key code: the letter or digit of the layout in use
  bool ctrl = false;
  bool shift = false;
  bool alt = false;
  bool meta = false;
  bool alt_graph = false;
  bool repeat = false;
};

// A window's place as the shell gives it: "x y width height", with a size.
inline std::optional<std::array<int, 4>> ReadPlace(const std::string& text) {
  std::array<int, 4> at = {};
  char rest = 0;
  if (std::sscanf(text.c_str(), "%d %d %d %d%c", &at[0], &at[1], &at[2], &at[3], &rest) != 4 || at[2] <= 0 || at[3] <= 0) {
    return std::nullopt;
  }
  return at;
}

// Shift, Ctrl or Alt itself: letting one go ends the tab switcher.
inline bool IsModifier(int code) {
  return code >= 0x10 && code <= 0x12;
}

// The key's modifiers as cra_shell_key takes them, or nothing for a press that types: AltGr, and the desktop's own key.
inline std::optional<int> ShellModifiers(const Key& key) {
  if (key.meta || key.alt_graph) {
    return std::nullopt;
  }
  return (key.ctrl ? 1 : 0) | (key.alt ? 2 : 0) | (key.shift ? 4 : 0) | (key.repeat ? 8 : 0);
}

// The modifiers left down as one is let go, as cra_shell_key takes them, or nothing for another key's.
inline std::optional<int> LeftHeld(const Key& up) {
  if (!IsModifier(up.code)) {
    return std::nullopt;
  }
  return (up.ctrl && up.code != 0x11 ? 1 : 0) | (up.alt && up.code != 0x12 ? 2 : 0) | (up.shift && up.code != 0x10 ? 4 : 0);
}

// Whether the keyboard goes back to the page a click on the interface took it from: as on the Mac, where no button, row or
// ground of the window has it. What opens over the page keeps it, and so does a text field.
struct Lent {
  bool lent = false;       // the page had it as the button went down
  bool interface = false;  // the interface has it now
  bool active = false;     // the window is the active one
  bool overlay = false;    // something of the interface's is over the page
  bool field = false;      // the interface's own field is being typed in
  bool blank = false;      // there is no page
};
inline bool GivesKeysBack(const Lent& at) {
  return at.lent && at.interface && at.active && !at.overlay && !at.field && !at.blank;
}

// The tab whose picture an address of the interface names: page/<id>.jpg; "" for any other.
// `folder` "away/": what a window showed of a page another has now, as <window>/<id>.
// "capture/", ".png": the number of a page's picture (capture.h).
inline std::string PictureTab(std::string_view path, std::string_view folder = "page/", std::string_view end = ".jpg") {
  path = path.substr(0, path.find_first_of("?#"));
  if (!path.starts_with(folder) || !path.ends_with(end) || path.size() <= folder.size() + end.size()) {
    return "";
  }
  return std::string(path.substr(folder.size(), path.size() - folder.size() - end.size()));
}

// A PNG's width and height, which its first chunk says; zeros for anything else.
inline std::pair<int, int> PngSize(std::string_view bytes) {
  if (bytes.size() < 24 || !bytes.starts_with("\x89PNG\r\n\x1a\n")) {
    return {0, 0};
  }
  const auto number = [&](size_t at) {
    uint32_t value = 0;
    for (size_t i = at; i < at + 4; ++i) {
      value = value << 8 | static_cast<uint8_t>(bytes[i]);
    }
    return value > 0x7fffffff ? 0 : static_cast<int>(value);
  };
  return {number(16), number(20)};
}

// What a picture is drawn as: only an SVG, which is text, has to say what it is.
inline std::string PictureType(std::string_view bytes) {
  if (bytes.starts_with("\xEF\xBB\xBF")) {
    bytes.remove_prefix(3);
  }
  const size_t first = bytes.find_first_not_of(" \t\r\n");
  return first != std::string_view::npos && bytes[first] == '<' ? "image/svg+xml" : "image/png";
}

// The file of the interface an address names ("" for one outside it), without its query.
inline std::string InterfaceFile(std::string_view path) {
  path = path.substr(0, path.find_first_of("?#"));
  while (path.starts_with('/')) {
    path.remove_prefix(1);
  }
  if (path.empty()) {
    return "index.html";
  }
  for (size_t from = 0; from <= path.size();) {
    size_t end = path.find('/', from);
    end = end == std::string_view::npos ? path.size() : end;
    const std::string_view part = path.substr(from, end - from);
    if (part.empty() || part == "." || part == "..") {
      return "";
    }
    from = end + 1;
  }
  return path.find_first_of("\\:%") == std::string_view::npos ? std::string(path) : "";
}

// The file of a language an address of the translator names: models/fr-en/model.bin.zst is "fr-en/model.bin.zst" in the languages'
// folder; "" for any other.
inline std::string TranslatorModel(std::string_view path) {
  const std::string file = InterfaceFile(path);
  constexpr std::string_view kFolder = "models/";
  const auto plain = [](char c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_'; };
  if (!file.starts_with(kFolder)) {
    return "";
  }
  const std::string model = file.substr(kFolder.size());
  const size_t slash = model.find('/');
  if (slash == std::string::npos || model.find('/', slash + 1) != std::string::npos || model.starts_with('.') || model[slash + 1] == '.') {
    return "";
  }
  for (const char c : model) {
    if (c != '/' && !plain(c)) {
      return "";
    }
  }
  return model;
}

// What Library ▸ Media shows (CraCore's MediaLibrary.extensions), as the web names it; "" for any other file.
inline std::string MediaType(std::string_view path) {
  const size_t name = path.find_last_of("/\\"), dot = path.rfind('.');
  if (dot == std::string_view::npos || (name != std::string_view::npos && dot < name)) {
    return "";
  }
  std::string end(path.substr(dot + 1));
  for (char& c : end) {
    c = c >= 'A' && c <= 'Z' ? static_cast<char>(c - 'A' + 'a') : c;
  }
  constexpr std::array<std::pair<std::string_view, const char*>, 16> kTypes = {{
      {"png", "image/png"}, {"jpg", "image/jpeg"}, {"jpeg", "image/jpeg"}, {"gif", "image/gif"}, {"heic", "image/heic"}, {"heif", "image/heif"},
      {"webp", "image/webp"}, {"tiff", "image/tiff"}, {"tif", "image/tiff"}, {"bmp", "image/bmp"}, {"avif", "image/avif"},
      {"mov", "video/mp4"}, {"mp4", "video/mp4"}, {"m4v", "video/mp4"},
      // An easel's card: its page's picture as it came, and its icon.
      {"img", "image/png"}, {"ico", "image/x-icon"}}};
  for (const auto& [name_end, type] : kTypes) {
    if (end == name_end) {
      return type;
    }
  }
  return "";
}

struct MediaAddress {
  std::string path;  // the shell's
  int size = 0;      // the least a small picture's sides are, about
};

// What an address of the interface asks of Media: `what`?size=276&t=1000&path=%2Fhome%2F…, any order; nothing when it isn't one.
inline std::optional<MediaAddress> ReadMedia(std::string_view address, std::string_view what) {
  address = address.substr(0, address.find('#'));
  if (!address.starts_with(what) || address.size() <= what.size() || address[what.size()] != '?') {
    return std::nullopt;
  }
  address.remove_prefix(what.size() + 1);
  const auto digit = [](char c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; };
  MediaAddress asked;
  while (!address.empty()) {
    const std::string_view part = address.substr(0, address.find('&'));
    address.remove_prefix(part.size() < address.size() ? part.size() + 1 : part.size());
    if (part.starts_with("size=")) {
      for (const char c : part.substr(5)) {
        if (c < '0' || c > '9' || asked.size > 1000) {
          return std::nullopt;
        }
        asked.size = 10 * asked.size + (c - '0');
      }
    } else if (part.starts_with("path=")) {
      asked.path.clear();
      const std::string_view text = part.substr(5);
      for (size_t i = 0; i < text.size(); ++i) {
        if (text[i] != '%') {
          asked.path += text[i];
          continue;
        }
        const int high = i + 2 < text.size() ? digit(text[i + 1]) : -1, low = high < 0 ? -1 : digit(text[i + 2]);
        if (low < 0 || (high == 0 && low == 0)) {
          return std::nullopt;
        }
        asked.path += static_cast<char>(16 * high + low);
        i += 2;
      }
    }
  }
  asked.size = asked.size < 16 ? 16 : asked.size > 2048 ? 2048 : asked.size;
  return asked.path.empty() ? std::nullopt : std::optional(asked);
}

// How soon to look at the pointer again while the sidebar is hidden. 30 times a second is enough far from the window's left
// edge. By it, or thrown past it (onto the next screen, say), a look each frame of a fast screen: none is late for the wait there.
inline constexpr int kPointerMs = 33, kPointerNearMs = 8;
// The sidebar may be at either side.
inline int PointerMs(int x, int width, bool resting) {
  const int in = x < width - x ? x : width - x;
  return !resting && in > -400 && in < 200 ? kPointerNearMs : kPointerMs;
}
// Looks at a pointer that rests before it is left alone: about 0.3 s, longer than any wait at the edge.
inline int PointerLooks(int ms) {
  return 330 / ms;
}

// The interface loads again when its process ended by itself, as short of memory: without it the window has no sidebar, no bar and
// no keys. Not without end, if it ends each time.
class InterfaceReturns {
 public:
  // `now` in seconds. Whether to load it again.
  bool Again(double now) {
    std::erase_if(at_, [&](double then) { return now - then > 60; });
    if (at_.size() >= 3) {
      return false;
    }
    at_.push_back(now);
    return true;
  }

 private:
  std::vector<double> at_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DECISIONS_H_

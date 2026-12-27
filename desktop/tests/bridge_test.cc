// The bridge's decisions (engine/chromium/cra_desktop/decisions.h), without Chromium.
#include "../../engine/chromium/cra_desktop/decisions.h"
#include "../../engine/chromium/cra_desktop/picture_layout.h"
#include "../../engine/chromium/cra_desktop/picture_throw.h"
#include "../../engine/chromium/cra_desktop/picture_tuck.h"
#include "../../engine/chromium/cra_desktop/tab_order.h"

#include <cmath>
#include <cstdio>
#include <cstdlib>

using namespace cra_desktop;

namespace {
void Expect(bool ok, const char* what) {
  if (!ok) {
    std::fprintf(stderr, "FAILED: %s\n", what);
    std::exit(1);
  }
}
struct At { int x, y; };
struct Frame {
  int x, y, width, height;
  bool Contains(const At& at) const { return at.x >= x && at.x < x + width && at.y >= y && at.y < y + height; }
};
}  // namespace

int main() {
  const Tabs tabs{.urls = {{"a", "https://a.test"}, {"b", "https://b.test"}}, .shown = "a"};
  using Ids = std::vector<std::string>;
  Plan plan = PlanPages(tabs, {});
  Expect(plan.load == Ids{"a"} && plan.close.empty(), "the shown tab loads, the others wait");
  plan = PlanPages(tabs, {"a", "b"});
  Expect(plan.load.empty() && plan.close.empty(), "a loaded tab isn't loaded again and one in the background stays");
  plan = PlanPages(tabs, {"a", "gone"});
  Expect(plan.load.empty() && plan.close == Ids{"gone"}, "a closed tab's page closes");
  plan = PlanPages({.urls = tabs.urls, .shown = ""}, {"a"});
  Expect(plan.load.empty() && plan.close.empty(), "a space with no tab shown loads and closes nothing");
  Expect(PlanPages({.urls = tabs.urls, .shown = "missing"}, {}).load.empty(), "a tab that isn't there doesn't load");
  const Tabs split{.urls = {{"a", "https://a.test"}, {"b", "https://b.test"}, {"empty", ""}}, .shown = "a", .panes = {"a", "empty", "b"}};
  Expect(PlanPages(split, {"a"}).load == Ids{"b"}, "every pane of a split loads, but the empty one");

  Expect(OwnDataFolder("/tmp/tool") == "/tmp/tool/.yor" && OwnDataFolder("C:/Tools/a/") == "C:/Tools/a/.yor" && OwnDataFolder("/") == "/.yor", "a folder of its own holds the shell's files too");
  Expect(OwnDataFolder("/home/a/other/Chromium") == "/home/a/other" && OwnDataFolder("/Chromium") == "/Chromium/.yor" && OwnDataFolder("C:/Chromium") == "C:/Chromium/.yor", "a data folder's own Chromium folder has them beside it");

  using Moves = std::vector<TabMove>;
  Expect(TabMoves({{1, 0, 1}, {2, 0, 1}, {2, 1, 1}}, 0).empty() && TabMoves({}, 0).empty(), "tabs in the sidebar's order aren't moved");
  Expect(TabMoves({{1, 0, 1}, {2, 3, 1}, {2, 0, 1}, {2, 1, 1}, {2, 2, 1}}, 0) == Moves{{1, 1, 4}}, "one out of place is the one that moves");
  Expect(TabMoves({{1, 0, 1}, {3, 0, 1}, {2, 1, 2}, {0, 0, 1}, {2, 0, 1}}, 0) == Moves({{3, 4, 0}, {4, 5, 2}, {2, 4, 3}}), "pinned by an extension first, the blank page, the sidebar's, a group whole, then the unnamed");
  Expect(TabMoves({{2, 1, 1}, {2, 0, 1}}, 4) == Moves{{1, 5, 4}}, "inside a group, from where it starts");

  Tabs peeking = tabs;
  peeking.peek = "p";
  peeking.urls["p"] = "https://p.test";
  peeking.urls["waiting"] = "https://waiting.test";
  Expect(PlanPages(peeking, {"a"}).load == Ids{"p"} && PlanPages(peeking, {"a", "p", "waiting"}).close.empty(), "a Peek loads over its tab, and one of another tab waits");

  const Tabs profiles{.urls = tabs.urls, .profiles = {{"a", "Profile 7"}, {"b", "../../secret"}, {"c", ".."}}};
  Expect(ProfileOf(profiles, "a") == "Profile 7" && ProfileOf(profiles, "z") == "Default", "a tab's profile, and Default without one");
  Expect(ProfileOf(profiles, "b") == "Default" && ProfileOf(profiles, "c") == "Default", "never a folder out of Cra's");
  Expect(Reprofiled(profiles, {{"a", "Default"}, {"b", "Default"}}) == Ids{"a"}, "a page whose space changed profile loads again");
  Expect(Reprofiled(profiles, {{"a", "Profile 7"}, {"gone", "Profile 7"}}).empty(), "one in its profile stays, a closed tab's is none of this");

  Tabs away = split;
  LeaveElsewhere(away, {"b", "other"});
  Expect(away.shown == "a" && away.panes == Ids{"a", "empty"}, "a pane whose page another window has isn't loaded");
  LeaveElsewhere(away, {"a"});
  Expect(away.shown.empty() && PlanPages(away, {}).load.empty() && away.urls.contains("a"), "nor the tab shown, which stays a tab");

  Expect(MeanColour({0xFF0000, 0x0000FF}) == "#800080" && MeanColour({0x102030}) == "#102030" && MeanColour({}).empty(), "a bar's colour");
  Expect(KeyScrolls(32) && KeyScrolls(40) && KeyScrolls(9) && !KeyScrolls('D') && !KeyScrolls(13), "keys that move a page");

  Expect(IsNowhere("") && IsNowhere("about:blank") && IsNowhere("chrome://newtab/") && IsNowhere("chrome://new-tab-page/"),
         "nowhere yet");
  Expect(!IsNowhere("https://example.com/") && !IsNowhere("chrome://settings/"), "somewhere");
  Expect(!IsNowhere("about:blank#blocked"), "an address a page may not open is a tab all the same, as on the Mac");

  using Frames = std::vector<Frame>;
  const Frames title{{328, 0, 872, 32}, {0, 0, 328, 44}}, controls{{6, 6, 32, 32}}, buttons{{1062, 0, 46, 32}, {1108, 0, 46, 32}, {1154, 0, 46, 32}};
  const auto at = [&](int x, int y, bool covered = false, bool fullscreen = false) { return FrameAt(At{x, y}, title, controls, buttons, covered, fullscreen); };
  Expect(at(1070, 5) == FramePart::kMinimize && at(1108, 31) == FramePart::kMaximize && at(1199, 0) == FramePart::kClose, "Windows' three buttons");
  Expect(at(700, 10) == FramePart::kTitle && at(200, 40) == FramePart::kTitle && at(1199, 32) == FramePart::kNone, "the strip drags, the page doesn't");
  Expect(at(10, 10) == FramePart::kNone, "a control of the sidebar's row is its own");
  Expect(at(700, 10, true) == FramePart::kNone && at(1160, 10, true) == FramePart::kClose, "under a menu nothing drags, but the window still closes");
  Expect(at(1160, 10, false, true) == FramePart::kNone && at(700, 10, false, true) == FramePart::kNone, "in full screen the page has it all");
  Expect(FrameAt(At{1160, 10}, title, controls, Frames{}, false, false) == FramePart::kTitle, "with the Mac's circles there are none");
  const Frames left = ButtonsByName(Frames{{0, 0, 34, 32}, {34, 0, 30, 32}}, {"close", "minimize"});
  Expect(left.size() == 3 && FrameAt(At{10, 5}, title, controls, left, false, false) == FramePart::kClose && FrameAt(At{40, 5}, title, controls, left, false, false) == FramePart::kMinimize &&
             FrameAt(At{70, 5}, title, controls, left, false, false) == FramePart::kTitle, "a desktop's own order, without the one it hasn't");
  Expect(ButtonsByName(Frames{}, {}).empty() && ButtonsByName(Frames{{0, 0, 46, 32}}, {}).empty(), "none, or none named");
  Expect(HasOwnButtons("GNOME") && HasOwnButtons("ubuntu:GNOME") && HasOwnButtons("KDE") && HasOwnButtons("X-Cinnamon") && HasOwnButtons("MATE"), "desktops with title bars");
  Expect(!HasOwnButtons("") && !HasOwnButtons("sway") && !HasOwnButtons("Hyprland") && !HasOwnButtons("i3:wlroots"), "and those that have none");
  Expect(InkOf({0xFF2E3436, 0x0A000000, 0xFF2E3436}) == "dark" && InkOf({0xFFFFFFFF, 0x20FFFFFF}) == "light", "a theme's glyphs");
  Expect(InkOf({0xFFED6A5E, 0xFFED6A5E, 0xFF460804}).empty() && InkOf({0x10000000}).empty() && InkOf({}).empty(), "painted buttons are left as they are");
  Expect(TopEdge(false) == 4 && TopEdge(true) == 1, "the top moves the window but for its outermost pixels");

  Expect(ShellModifiers({.code = 'T', .ctrl = true}) == 1 && ShellModifiers({.code = 'T', .ctrl = true, .shift = true}) == 5, "Ctrl, Shift");
  Expect(ShellModifiers({.code = '2', .alt = true, .repeat = true}) == 10 && ShellModifiers({.code = 'T'}) == 0, "Alt held, and none");
  Expect(!ShellModifiers({.code = '2', .alt = true, .alt_graph = true}), "AltGr types");
  Expect(!ShellModifiers({.code = 'L', .ctrl = true, .meta = true}), "the desktop's own shortcuts");

  Expect(LeftHeld({.code = 0x11, .ctrl = true}) == 0 && LeftHeld({.code = 0x11}) == 0, "Ctrl let go, said to be down still or not");
  Expect(LeftHeld({.code = 0x10, .ctrl = true, .shift = true}) == 1 && LeftHeld({.code = 0x12, .ctrl = true, .alt = true}) == 1, "Shift or Alt let go with Ctrl down");
  Expect(!LeftHeld({.code = 'T', .ctrl = true}), "another key's end is no one's");
  constexpr Lent kClicked{.lent = true, .interface = true, .active = true};
  Expect(GivesKeysBack(kClicked), "a click on the interface gives the page its keyboard back");
  Expect(!GivesKeysBack({.interface = true, .active = true}), "not one the interface had already");
  Expect(!GivesKeysBack({.lent = true, .active = true}), "nor one the page has kept");
  Expect(!GivesKeysBack({.lent = true, .interface = true}), "nor in a window behind");
  Expect(!GivesKeysBack({.lent = true, .interface = true, .active = true, .overlay = true}), "what opened over the page keeps it");
  Expect(!GivesKeysBack({.lent = true, .interface = true, .active = true, .field = true}), "and so does a field");
  Expect(!GivesKeysBack({.lent = true, .interface = true, .active = true, .blank = true}), "with no page it stays");

  Expect(InterfaceFile("") == "index.html" && InterfaceFile("/?x=1") == "index.html", "the interface's first file");
  Expect(InterfaceFile("assets/index-a1.js?v=2") == "assets/index-a1.js", "one of its files");
  for (const char* bad : {"../secret", "assets/../../secret", "assets//x", "C:/x", "a\\..\\b", "%2e%2e/x", "assets/", "."}) {
    Expect(InterfaceFile(bad).empty(), bad);
  }
  Expect(TranslatorModel("models/zh-Hans-en/model.bin.zst?1") == "zh-Hans-en/model.bin.zst", "a language's file");
  for (const char* bad : {"worker.js", "models/", "models/a", "models/a/b/c", "models/../b", "models/.a/b", "models/a/.b", "models/a b/c", "other/a/b"}) {
    Expect(TranslatorModel(bad).empty(), bad);
  }
  Expect(PngSize(std::string("\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0\0\x20\0\0\1\0", 24)) == std::pair(32, 256), "a PNG says its size");
  Expect(PngSize("<svg/>") == std::pair(0, 0) && PngSize(std::string("\x89PNG\r\n\x1a\n\0\0\0\rIHDR", 16)) == std::pair(0, 0), "another picture, or half of one, has none");
  Expect(PictureType("\xEF\xBB\xBF \n<svg/>") == "image/svg+xml" && PictureType(std::string("\0\0\1\0", 4)) == "image/png" && PictureType("") == "image/png", "an SVG is drawn as one");
  Expect(PictureTab("page/ABC.jpg?3") == "ABC" && PictureTab("page/.jpg").empty() && PictureTab("assets/a.jpg").empty(), "a tab's picture");
  Expect(PictureTab("capture/12.png?3", "capture/", ".png") == "12" && PictureTab("capture/12.jpg", "capture/", ".png").empty(), "a page's picture");
  Expect(PictureTab("away/W/ABC.jpg?3", "away/") == "W/ABC" && PictureTab("away/W/ABC.jpg").empty(), "what a window showed of a page another has");
  // Library > Media's files.
  for (const char* each : {"png", "jpg", "jpeg", "gif", "heic", "heif", "webp", "tiff", "tif", "bmp", "avif", "mov", "mp4", "m4v"}) {
    Expect(!MediaType(std::string("/home/me/a.") + each).empty(), each);
  }
  Expect(MediaType("C:/Users/me/A B.PNG") == "image/png" && MediaType("/a/film.mov") == "video/mp4", "a picture and a film");
  Expect(MediaType("/a/card.img") == "image/png" && MediaType("/a/card.ico") == "image/x-icon", "what an easel's card shows of its page");
  Expect(PictureTab("easel/ABC.jpg?n=3", "easel/") == "ABC", "a live capture's picture");
  Expect(MediaType("/a/notes.txt").empty() && MediaType("/a.png/passwd").empty() && MediaType("/a/png").empty() && MediaType("").empty(), "nothing else");
  const auto media = ReadMedia("media/thumb.png?size=276&t=1000&path=%2Fhome%2Fme%2Fd%C3%A9j%C3%A0%20vu%26%2B.png", "media/thumb.png");
  Expect(media && media->path == "/home/me/d\xC3\xA9j\xC3\xA0 vu&+.png" && media->size == 276, "which small picture");
  const auto film = ReadMedia("cra-media:file?t=9&path=C%3A%2Ffilm.mp4#t=0.001", "cra-media:file");
  Expect(film && film->path == "C:/film.mp4" && ReadMedia("cra-media:file?path=%2Fa&size=99", "cra-media:file")->size == 99, "which file");
  for (const char* bad : {"", "cra-media:file", "cra-media:file?t=1", "cra-media:file?path=", "cra-media:files?path=%2Fa", "cra-media:file?path=%2", "cra-media:file?path=%zz",
                          "cra-media:file?path=%2Fa%00.png", "cra-media:file?size=-1&path=%2Fa", "cra-media:file?size=99999999999&path=%2Fa"}) {
    Expect(!ReadMedia(bad, "cra-media:file"), bad);
  }
  Expect(ReadPlace("10 -20 490 329") == std::array<int, 4>{10, -20, 490, 329}, "a window's place");
  for (const char* bad : {"", "1 2 3", "1 2 0 4", "1 2 3 4 5", "a b c d"}) {
    Expect(!ReadPlace(bad), bad);
  }
  Expect(IsModifier(0x11) && IsModifier(0x12) && !IsModifier('T'), "the modifiers themselves");
  // The pointer by the window's left edge, or thrown past it, is looked at each frame; elsewhere, or once it rests, 30 times a second.
  Expect(PointerMs(3, 1400, false) == 8 && PointerMs(-300, 1400, false) == 8 && PointerMs(1397, 1400, false) == 8, "fast by either edge");
  Expect(PointerMs(700, 1400, false) == 33 && PointerMs(-900, 1400, false) == 33 && PointerMs(3, 1400, true) == 33, "slow elsewhere and at rest");
  Expect(PointerLooks(8) * 8 > 300 && PointerLooks(33) * 33 > 300, "a pointer at rest is watched for longer than the edge's wait");
  // Picture in Picture's window, as CraCore lays it out.
  const auto near = [](const Box& a, const Box& b) {
    return std::abs(a.x - b.x) < 1e-6 && std::abs(a.y - b.y) < 1e-6 && std::abs(a.width - b.width) < 1e-6 && std::abs(a.height - b.height) < 1e-6;
  };
#define LAYOUT(w, h, back_width, centre, back_, minimize_, close_, address_, track, area)                                   \
  {                                                                                                                        \
    const PictureCentre c = CentreOf(w, h), is = centre;                                                                   \
    Expect(c.play_size == is.play_size && c.play == is.play && c.skip_size == is.skip_size && c.skip == is.skip && c.gap == is.gap && c.skips == is.skips, "the centre at " #w); \
    const PictureTopBar bar = TopBarOf(w, back_width, 90);                                                                 \
    Expect(near(bar.back, back_) && near(bar.minimize, minimize_) && near(bar.close, close_) && near(bar.address.value_or(Box{}), address_), "the top bar at " #w); \
    Expect(near(ScrubberTrack(w, h), track) && (area.height == 0 ? ScrubberArea(w, h).height == 0 : near(ScrubberArea(w, h), area)), "the scrubber at " #w); \
    Expect(LabelsBackToTab(w) == (back_width > 26), "Back to Tab's words at " #w);                                          \
  }
#define CAPTION(w, h, font, rest, shown) Expect(CaptionFont(w) == font && near({0, CaptionBottom(w, h, false), 0, 0}, {0, rest, 0, 0}) && near({0, CaptionBottom(w, h, true), 0, 0}, {0, shown, 0, 0}), "the subtitles at " #w);
#define CAPTIONBOX(alpha, radius) Expect(kCaptionAlpha == alpha && kCaptionRadius == radius, "their box");
#define RATE(up, rate) Expect(ScrubberRate(up) == rate, "the seek rate at " #up);
#define FRAME(aspect, free, left, frame) Expect(near(PictureFrame(aspect, free, left), frame), "where it opens: " #aspect " " #left);
#define THROWN(frame, speed, free, to) Expect(near(ThrownTo(frame, speed, free), to), "thrown: " #speed);
#define REST(frame, free, to) Expect(near(RestAt(frame, free), to), "let go: " #frame);
#define RELEASE(moves, speed)                                                                 \
  {                                                                                          \
    PictureFingers fingers;                                                                  \
    int n = 0;                                                                               \
    for (const double dx : moves) {                                                          \
      fingers.Move(dx, 0, ++n * 0.01);                                                       \
    }                                                                                        \
    Expect(std::abs(fingers.Release(0.03).value_or(Speed{}).x - (speed)) < 1e-6, "lifted: " #moves); \
  }
#define FLIGHT(n, to_x, to_y) \
  flight.Step(0.05);          \
  Expect(std::abs(flight.x() - (to_x)) < 1e-6 && std::abs(flight.y() - (to_y)) < 1e-6, "it flies: " #n);
#define PINCH(frame, ax, ay, by, min_width, min_height, max_width, max_height, free, to) \
  {                                                                                      \
    /* Halves round the other way with y going down: its place is a point off at most. */   \
    const Box is = PicturePinch(frame, ax, ay).Magnify(by, min_width, min_height, max_width, max_height, free), at = to; \
    Expect(is.x == at.x && std::abs(is.y - at.y) <= 1 && is.width == at.width && is.height == at.height, "pinched: " #frame " " #by); \
  }
  const PictureScreen first{{0, 0, 1728, 1117}, {0, 33, 1660, 1044}}, second{{-1200, 0, 1200, 1117}, {-1200, 0, 1200, 1117}};
  const auto screens = [&](int n) { return n == 1 ? Screens{first} : Screens{first, second}; };
  const auto same = [&](const std::optional<PictureTuck>& a, const std::optional<PictureTuck>& b) {
    return a.has_value() == b.has_value() && (!a || (a->right == b->right && near(a->frame, b->frame) && near(a->home, b->home)));
  };
#define TUCK(n, frame, start, pointer, to) Expect(same(PictureTuck::Dropping(frame, start, pointer, screens(n)), to), "tucked away: " #n " " #frame " " #pointer);
#define LIFTED(n, frame, start, pointer, speed, to) Expect(same(PictureTuck::Lifting(frame, start, pointer, speed, screens(n)), to), "by two fingers: " #n " " #frame " " #speed);
#define PULLED(from, at, end, to)                                                                            \
  {                                                                                                         \
    const std::pair is = std::optional(from)->Dropped(at, std::nullopt, screens(1));                        \
    Expect(is.first == end && same(is.second, to), "its strip is dragged: " #at);                           \
  }
  auto more = *PictureTuck::Dropping({1500, 592, 400, 225}, {700, 492, 400, 225}, std::nullopt, screens(1));
  more.Held({1586, 592, 400, 225});
  more.Held({1596, 592, 400, 225});
  Expect(std::abs(more.shown - 64) < 0.01 && near(more.home, {700, 492, 400, 225}), "a window manager that keeps more of it in sight has a wider strip");
  Expect(more.Dropped({1590, 592, 400, 225}, std::nullopt, screens(1)).first == PictureTuck::End::kTucked, "which a pull is measured from");
  PictureFlight flight(100, 100, {1500, 0}, 900, 400);
#include "picture_samples.inc"
  // Two fingers over the sidebar: down once, off once, however the pad says it; a mouse's wheel is told apart.
  bool down = false;
  const std::string on = R"({"phase":"began","touch":true})", off = R"({"phase":"ended","touch":true})";
  Expect(WheelSays({.touch = true, .began = true}, down) == on && WheelSays({.touch = true}, down).empty(), "fingers come down");
  Expect(WheelSays({.touch = true, .glides = true}, down) == off && WheelSays({.touch = true, .ended = true, .glides = true}, down).empty(), "they leave it gliding");
  Expect(WheelSays({.touch = true, .began = true}, down) == on && WheelSays({.touch = true, .ended = true}, down) == off, "or at rest");
  Expect(WheelSays({.began = true}, down) == R"({"phase":"began","touch":false})" && WheelSays({.ended = true}, down).empty() && !down, "a mouse's wheel");
  // A page that comes before the block lists waits for them, for a while.
  Expect(WaitForLists({}, 0) == kListsWaitMs && WaitForLists({}, 1000) == kListsWaitMs - 1000 && WaitForLists({}, kListsWaitMs) == 0, "until the shell has said, but no longer than that");
  Expect(WaitForLists({.on = false}, 0) == 0 && WaitForLists({.on = true}, 0) > 0, "not with blocking off");
  Expect(WaitForLists({.on = true, .domains = true}, 0) > 0 && WaitForLists({.on = true, .rules = true}, 0) > 0 && WaitForLists({.on = true, .domains = true, .rules = true}, 0) == 0, "for the domains and the rules");
  // The interface loads again when its process ends, but not without end.
  // Skip back's and ahead's rings: under the arrow head, and open past its tip only.
  for (const bool ahead : {false, true}) {
    const SkipRing ring = SkipRingFor(ahead);
    const double way = ahead ? 1 : -1, tip = SkipRing::kTip / SkipRing::kRadius * 180 / 3.14159265;
    Expect(ring.start == -90 && ring.sweep * way < 0, "a ring starts at its head and goes the other way round");
    const double open = 360 - std::abs(ring.sweep);
    Expect(open > tip + 15 && open < 90, "its gap is after the tip");
  }

  InterfaceReturns returns;
  Expect(returns.Again(0) && returns.Again(1) && returns.Again(2) && !returns.Again(3), "three times in a minute");
  Expect(returns.Again(100), "and again later");
  // Chrome's rows of the page's menu beside Cra's.
  for (const auto& [chrome, mac] : std::map<std::string, std::string>{
           {"Open link in new &tab", "Open Link in New &Tab"}, {"Save lin&k as\u2026", "Save Lin&k As\u2026"}, {"Copy link addr&ess", "Copy Link Addr&ess"},
           {"Open link in Split View", "Open Link in Split View"}, {"&back", "&Back"}, {"Copy link to highlight", "Copy Link to Highlight"}, {"View page source", "View Page Source"},
           {"&Search Google for \u201Cthe open sea\u201D", "&Search Google for \u201Cthe open sea\u201D"}, {"&Search ecosia.org for \"a b\"", "&Search ecosia.org for \"a b\""}, {"", ""}, {"Log in", "Log In"}}) {
    Expect(MenuTitle(chrome) == mac, ("written the Mac's way: " + chrome).c_str());
  }
  std::printf("bridge_test: ok\n");
}

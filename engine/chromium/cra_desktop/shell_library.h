// The Swift shell (desktop/include/cra_shell.h), loaded from the "yor" folder next to the program (on Windows: next to chrome.dll).
#ifndef CRA_DESKTOP_SHELL_LIBRARY_H_
#define CRA_DESKTOP_SHELL_LIBRARY_H_

#include <map>
#include <string>
#include <utility>
#include <vector>

#include "base/files/file_path.h"
#include "base/functional/callback.h"
#include "base/no_destructor.h"
#include "base/timer/timer.h"
#include "ui/gfx/geometry/rect.h"

namespace cra_desktop {

base::FilePath CraFolder();

// A path as the shell has it: "/" between its names, on Windows too. And back.
std::string PathToShell(const base::FilePath& path);
base::FilePath PathFromShell(const std::string& path);

// A text of Cra's own drawn by the engine, in Cra's language. scripts/l10n.py finds each `Text("…")`, so it takes a literal.
std::u16string Text(const char* english);

// On the browser's main thread only.
class ShellLibrary {
 public:
  static ShellLibrary& Get();

  // The locale Chromium is to speak, "" for its own choice. Before Start, and before Chromium reads its texts.
  std::string Locale();
  // The folder for profiles on Linux; empty: unknown (cra_shell_profile).
  base::FilePath Profile();
  std::u16string TextOf(const char* english);

  // False when the library isn't there or doesn't start; Chrome's own window opens then.
  bool Start();
  void Stop();
  bool running() const { return running_; }

  // A new window's id, where it goes (empty: anywhere), and whether nobody asked the shell for it.
  struct Window {
    std::string id;
    gfx::Rect frame;
    bool fresh = false;
  };
  Window NewWindow(bool incognito);
  // Gone for good, not because the process ends.
  void WindowClosed(const std::string& window);

  // `window`: where it happened, "" for no one's.
  bool Send(const std::string& window, const std::string& json);
  // The new tab's id, or "".
  std::string Open(const std::string& window, const std::string& url, const std::string& opener, bool select);

  // Whether the key was Cra's (cra_shell.h's cra_shell_key).
  // 1: it was Cra's, and ran; 2: it is once the page has left it (cra_shell_key).
  int Key(const std::string& window, int code, int modifiers, int phase);

  // The window's whole state, as last told.
  const std::string& state(const std::string& window) { return states_[window]; }
  // Runs after each change, never inside the call that made it.
  void SetListener(base::RepeatingClosure listener) { listener_ = std::move(listener); }
  // The shell's {"run":…}, one at a time, before the listener hears of the state that came with it.
  using Runner = base::RepeatingCallback<void(const std::string& window, const std::string& json)>;
  void SetRunner(Runner runner) { runner_ = std::move(runner); }

 private:
  friend class base::NoDestructor<ShellLibrary>;
  ShellLibrary();
  ~ShellLibrary();

  // Whether the library is there, with all it is called for.
  bool Load();
  static void OnTold(void* context, const char* window, const char* json);
  void Tell();
  void Pump();

  using Listener = void (*)(void*, const char*, const char*);
  bool loaded_ = false;
  int (*profile_)(char*, int) = nullptr;
  int (*locale_)(char*, int) = nullptr;
  const char* (*text_)(const char*) = nullptr;
  int (*start_)(Listener, void*) = nullptr;
  int (*window_)(int, char*, double*) = nullptr;
  void (*window_closed_)(const char*) = nullptr;
  int (*send_)(const char*, const char*) = nullptr;
  int (*open_)(const char*, const char*, const char*, int, char*) = nullptr;
  int (*key_)(const char*, int, int, int) = nullptr;
  double (*pump_)() = nullptr;
  void (*stop_)() = nullptr;

  bool running_ = false;
  bool telling_ = false;
  std::map<std::string, std::string> states_;
  std::vector<std::pair<std::string, std::string>> orders_;
  base::RepeatingClosure listener_;
  Runner runner_;
  base::OneShotTimer timer_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SHELL_LIBRARY_H_

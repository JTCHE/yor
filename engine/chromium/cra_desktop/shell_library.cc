#include "cra_desktop/shell_library.h"

#include <string_view>

#include "base/environment.h"
#include "base/functional/bind.h"
#include "base/logging.h"
#include "base/native_library.h"
#include "base/path_service.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "build/build_config.h"
#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/gfx/geometry/rect_f.h"

namespace cra_desktop {

base::FilePath CraFolder() {
  base::FilePath folder;
#if BUILDFLAG(IS_WIN)
  // chrome.dll's: installed, it is in the version's folder and yor.exe above it.
  base::PathService::Get(base::DIR_MODULE, &folder);
#else
  base::PathService::Get(base::DIR_EXE, &folder);
#endif
  return folder.AppendASCII("yor");
}

std::string PathToShell(const base::FilePath& path) {
  return path.NormalizePathSeparatorsTo('/').AsUTF8Unsafe();
}

base::FilePath PathFromShell(const std::string& path) {
  return base::FilePath::FromUTF8Unsafe(path).NormalizePathSeparators();
}

ShellLibrary::ShellLibrary() = default;
ShellLibrary::~ShellLibrary() = default;

ShellLibrary& ShellLibrary::Get() {
  static base::NoDestructor<ShellLibrary> library;
  return *library;
}

std::u16string Text(const char* english) {
  return ShellLibrary::Get().TextOf(english);
}

std::string ShellLibrary::Locale() {
  char locale[32] = "";
  return Load() && locale_(locale, sizeof(locale)) == 1 ? locale : "";
}

base::FilePath ShellLibrary::Profile() {
  char folder[4096] = "";
  return Load() && profile_(folder, sizeof(folder)) == 1 ? base::FilePath::FromUTF8Unsafe(folder) : base::FilePath();
}

std::u16string ShellLibrary::TextOf(const char* english) {
  return base::UTF8ToUTF16(running_ ? text_(english) : english);
}

bool ShellLibrary::Load() {
  if (loaded_) {
    return true;
  }
#if BUILDFLAG(IS_WIN)
  const base::FilePath path = CraFolder().AppendASCII("YorShell.dll");
#else
  const base::FilePath path = CraFolder().AppendASCII("libYorShell.so");
#endif
  base::NativeLibraryLoadError error;
  // Never unloaded: Swift's runtime can't be.
  base::NativeLibrary library = base::LoadNativeLibrary(path, &error);
  if (!library) {
    LOG(ERROR) << "Cra: " << path << " doesn't load: " << error.ToString();
    return false;
  }
  const auto find = [library](auto& function, const char* name) {
    function = reinterpret_cast<std::remove_reference_t<decltype(function)>>(
        base::GetFunctionPointerFromNativeLibrary(library, name));
    return function != nullptr;
  };
  if (!find(profile_, "cra_shell_profile") || !find(locale_, "cra_shell_locale") || !find(text_, "cra_shell_text") || !find(start_, "cra_shell_start") || !find(window_, "cra_shell_window") ||
      !find(window_closed_, "cra_shell_window_closed") || !find(send_, "cra_shell_send") || !find(open_, "cra_shell_open") ||
      !find(key_, "cra_shell_key") || !find(pump_, "cra_shell_pump") || !find(stop_, "cra_shell_stop")) {
    LOG(ERROR) << "Cra: " << path << " is from another version";
    return false;
  }
  loaded_ = true;
  return true;
}

bool ShellLibrary::Start() {
  if (running_) {
    return true;
  }
  if (!Load()) {
    return false;
  }
  // It makes Settings and the import windows of their own (CraView's `fixed_`). A test that sets 0 has them over the page.
  auto environment = base::Environment::Create();
  if (!environment->HasVar("CRA_PANELS")) {
    environment->SetVar("CRA_PANELS", "1");
  }
  running_ = start_(&OnTold, this) == 1;
  if (running_) {
    Pump();
  }
  return running_;
}

void ShellLibrary::Stop() {
  if (running_) {
    timer_.Stop();
    listener_.Reset();
    runner_.Reset();
    stop_();
    running_ = false;
  }
}

ShellLibrary::Window ShellLibrary::NewWindow(bool incognito) {
  char id[37] = "";
  double at[4] = {};
  const int made = running_ ? window_(incognito ? 1 : 0, id, at) : 0;
  return {id, gfx::ToEnclosingRect(gfx::RectF(at[0], at[1], at[2], at[3])), made == 2};
}

void ShellLibrary::WindowClosed(const std::string& window) {
  if (running_) {
    window_closed_(window.c_str());
    states_.erase(window);
  }
}

bool ShellLibrary::Send(const std::string& window, const std::string& json) {
  return running_ && send_(window.empty() ? nullptr : window.c_str(), json.c_str()) == 1;
}

bool ShellLibrary::Key(const std::string& window, int code, int modifiers, int phase) {
  return running_ && key_(window.c_str(), code, modifiers, phase) == 1;
}

std::string ShellLibrary::Open(const std::string& window, const std::string& url, const std::string& opener, bool select) {
  char id[37] = "";
  if (!running_ || open_(window.c_str(), url.c_str(), opener.empty() ? nullptr : opener.c_str(), select ? 1 : 0, id) != 1) {
    return "";
  }
  return id;
}

// static
void ShellLibrary::OnTold(void* context, const char* window, const char* json) {
  auto* self = static_cast<ShellLibrary*>(context);
  if (std::string_view(json).starts_with("{\"run\":")) {
    self->orders_.emplace_back(window, json);
  } else {
    self->states_[window] = json;
  }
  if (!self->telling_) {
    self->telling_ = true;
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&ShellLibrary::Tell, base::Unretained(self)));
  }
}

void ShellLibrary::Tell() {
  telling_ = false;
  for (const auto& [window, order] : std::exchange(orders_, {})) {
    if (runner_) {
      runner_.Run(window, order);
    }
  }
  if (listener_) {
    listener_.Run();
  }
}

void ShellLibrary::Pump() {
  const double next = pump_();
  timer_.Start(FROM_HERE, base::Seconds(next > 0.001 ? next : 0.001),
               base::BindOnce(&ShellLibrary::Pump, base::Unretained(this)));
}

}  // namespace cra_desktop

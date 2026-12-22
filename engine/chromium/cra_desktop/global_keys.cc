#include "cra_desktop/global_keys.h"

#include <memory>
#include <optional>
#include <string>
#include <utility>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "build/build_config.h"
#include "cra_desktop/shell_library.h"
#include "ui/base/accelerators/accelerator.h"
#include "ui/base/accelerators/command.h"
#include "ui/base/accelerators/global_accelerator_listener/global_accelerator_listener.h"
#include "ui/events/event_constants.h"
#include "ui/events/keycodes/keyboard_codes.h"
#include "ui/gfx/native_ui_types.h"

#if BUILDFLAG(IS_WIN)
#include <windows.h>

#include <vector>
#endif

#if BUILDFLAG(IS_LINUX)
#include "chrome/browser/browser_process.h"
#include "components/dbus/thread_linux/dbus_thread_linux.h"
#include "components/dbus/xdg/portal.h"
#include "components/prefs/pref_service.h"
#include "dbus/bus.h"
#include "extensions/browser/pref_names.h"
#endif

namespace cra_desktop {
namespace {

// Never changes, nor the group below: on Wayland the desktop keeps the person's own keys under them.
constexpr char kCommand[] = "newLittleWindow";

void Answer(const char* how) {
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "system").Set("title", "globalKey").Set("text", how)).value_or("{}"));
}

void Press() {
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "perform").Set("title", kCommand)).value_or("{}"));
}

#if BUILDFLAG(IS_WIN)
// Whether a keyboard layout of the person's writes something with these keys: Ctrl+Alt is AltGr, and taken by Cra it would
// stop a Polish ń in every application.
bool Types(const ui::Accelerator& keys) {
  if (!keys.IsCtrlDown() || !keys.IsAltDown()) {
    return false;
  }
  std::vector<HKL> layouts(::GetKeyboardLayoutList(0, nullptr));
  layouts.resize(::GetKeyboardLayoutList(static_cast<int>(layouts.size()), layouts.data()));
  for (HKL layout : layouts) {
    BYTE held[256] = {};
    held[VK_CONTROL] = held[VK_LCONTROL] = held[VK_MENU] = held[VK_RMENU] = 0x80;
    if (keys.IsShiftDown()) {
      held[VK_SHIFT] = held[VK_LSHIFT] = 0x80;
    }
    const UINT code = keys.key_code();
    wchar_t typed[8] = {};
    // 4: the keyboard's own state stays as it is (Windows 10 1607 and later).
    const int count = ::ToUnicodeEx(code, ::MapVirtualKeyExW(code, MAPVK_VK_TO_VSC, layout), held, typed, 8, 4, layout);
    if (count < 0 || (count > 0 && typed[0] >= L' ')) {
      return true;
    }
  }
  return false;
}
#endif

#if BUILDFLAG(IS_LINUX)
constexpr char kGroup[] = "cra";

// What the desktop was offered, kept between runs: without it, it would ask the person again each time. The same place as
// the extensions' (chrome/browser/extensions/extension_commands_global_registry.cc), for the listener takes one store.
class OfferStore : public ui::GlobalAcceleratorListener::StateStore {
 public:
  base::DictValue Load() override {
    PrefService* state = State();
    return state ? state->GetDict(extensions::pref_names::kGlobalShortcutsPortalState).Clone() : base::DictValue();
  }
  void Save(base::DictValue offers) override {
    if (PrefService* state = State()) {
      state->SetDict(extensions::pref_names::kGlobalShortcutsPortalState, std::move(offers));
    }
  }

 private:
  static PrefService* State() {
    PrefService* state = g_browser_process ? g_browser_process->local_state() : nullptr;
    return state && state->FindPreference(extensions::pref_names::kGlobalShortcutsPortalState) ? state : nullptr;
  }
};
#endif

class GlobalKeys : public ui::GlobalAcceleratorListener::Observer {
 public:
  static GlobalKeys& Get() {
    static base::NoDestructor<GlobalKeys> keys;
    return *keys;
  }

  void Take(int number, const std::string& name) {
    ui::GlobalAcceleratorListener* listener = number || taken_ || offered_ ? ui::GlobalAcceleratorListener::GetInstance() : nullptr;
    if (!listener) {
      if (number) {
        Answer("missing");
      }
      return;
    }
    const int held = number >> 8;
    const ui::Accelerator keys(static_cast<ui::KeyboardCode>(number & 0xFF),
                               (held & 1 ? ui::EF_CONTROL_DOWN : 0) | (held & 2 ? ui::EF_ALT_DOWN : 0) | (held & 4 ? ui::EF_SHIFT_DOWN : 0));
    if (listener->IsRegistrationHandledExternally()) {
      Offer(listener, number ? std::optional(keys) : std::nullopt, name);
      return;
    }
    if (taken_) {
      listener->UnregisterAccelerator(*std::exchange(taken_, std::nullopt), this);
    }
    if (!number) {
      return;
    }
#if BUILDFLAG(IS_WIN)
    if (Types(keys)) {
      Answer("typed");
      return;
    }
#endif
    if (listener->RegisterAccelerator(keys, this)) {
      taken_ = keys;
    }
    Answer(taken_ ? "on" : "taken");
  }

  // ui::GlobalAcceleratorListener::Observer:
  void OnKeyPressed(const ui::Accelerator& accelerator) override { Press(); }
  void ExecuteCommand(const std::string& group, const std::string& command) override { Press(); }

 private:
  // The desktop has the last word, and Chromium says nothing of it: only whether there is a desktop to ask.
  void Offer(ui::GlobalAcceleratorListener* listener, const std::optional<ui::Accelerator>& keys, const std::string& name) {
#if BUILDFLAG(IS_LINUX)
    if (!offered_) {
      listener->SetStateStore(std::make_unique<OfferStore>());
    }
    offered_ = true;
    ui::CommandMap commands;
    if (keys) {
      ui::Command command(kCommand, base::UTF8ToUTF16(name), /*global=*/true);
      command.set_accelerator(*keys);
      commands[kCommand] = command;
    }
    listener->OnCommandsChanged(kGroup, kGroup, commands, gfx::kNullAcceleratedWidget,
                                base::BindRepeating([](const std::string& group, const std::string& command) { Press(); }));
    if (keys) {
      dbus_xdg::RequestXdgDesktopPortal(dbus_thread_linux::GetSharedSessionBus().get(), "org.freedesktop.portal.GlobalShortcuts",
                                        base::BindOnce([](uint32_t version) { Answer(version ? "desktop" : "missing"); }));
    }
#endif
  }

  std::optional<ui::Accelerator> taken_;
  bool offered_ = false;
};

}  // namespace

bool RunGlobalKey(const base::DictValue& run) {
  if (*run.FindString("do") != "globalKey") {
    return false;
  }
  const std::string* name = run.FindString("title");
  GlobalKeys::Get().Take(run.FindInt("n").value_or(0), name ? *name : std::string());
  return true;
}

}  // namespace cra_desktop

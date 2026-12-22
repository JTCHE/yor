#include "cra_desktop/taskbar.h"

#include <string>
#include <utility>

#include "base/command_line.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/strings/string_number_conversions.h"
#include "build/build_config.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "cra_desktop/shell_library.h"

#if BUILDFLAG(IS_LINUX)
#include "base/environment.h"
#include "base/functional/callback_helpers.h"
#include "base/task/sequenced_task_runner.h"
#include "components/dbus/thread_linux/dbus_thread_linux.h"
#include "dbus/bus.h"
#include "dbus/exported_object.h"
#include "dbus/message.h"
#include "dbus/object_path.h"
#elif BUILDFLAG(IS_WIN)
#include <vector>

#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/synchronization/lock.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/taskbar/taskbar_decorator_win.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/browser_window/public/global_browser_collection.h"
#include "chrome/browser/win/jumplist.h"
#include "chrome/browser/win/jumplist_factory.h"
#include "ui/base/base_window.h"
#endif

namespace cra_desktop {
namespace {

#if BUILDFLAG(IS_LINUX)
// com.canonical.Unity.LauncherEntry, which KDE's task bar, Ubuntu's dock, Dash to Dock, Plank and others listen to. Chromium
// tells it through libunity, which few systems have, and to Unity and KDE only (download_status_updater_linux.cc).
void Badge(int count, double progress, const std::string&) {
  static bool told = false;
  if (!count && !told) {
    return;
  }
  told = true;
  scoped_refptr<dbus::Bus> bus = dbus_thread_linux::GetSharedSessionBus();
  bus->GetDBusTaskRunner()->PostTask(FROM_HERE, base::BindOnce(base::IgnoreResult(&dbus::Bus::Connect), bus));
  dbus::Signal signal("com.canonical.Unity.LauncherEntry", "Update");
  dbus::MessageWriter writer(&signal);
  writer.AppendString("application://" + base::Environment::Create()->GetVar("CHROME_DESKTOP").value_or("yor.desktop"));
  dbus::MessageWriter all(nullptr);
  writer.OpenArray("{sv}", &all);
  const auto add = [&all](const char* name, auto append) {
    dbus::MessageWriter entry(nullptr);
    all.OpenDictEntry(&entry);
    entry.AppendString(name);
    append(entry);
    all.CloseContainer(&entry);
  };
  add("count", [count](dbus::MessageWriter& it) { it.AppendVariantOfInt64(count); });
  add("count-visible", [count](dbus::MessageWriter& it) { it.AppendVariantOfBool(count > 0); });
  add("progress", [progress](dbus::MessageWriter& it) { it.AppendVariantOfDouble(progress); });
  add("progress-visible", [count](dbus::MessageWriter& it) { it.AppendVariantOfBool(count > 0); });
  writer.CloseContainer(&all);
  bus->GetExportedObject(dbus::ObjectPath("/com/canonical/unity/launcherentry/1"))->SendSignal(&signal);
}
#elif BUILDFLAG(IS_WIN)
// Chromium shows how far they are (download_status_updater_win.cc), not how many.
void Badge(int count, double, const std::string& aloud) {
  static int shown = 0;
  if (count == std::exchange(shown, count)) {
    return;
  }
  GlobalBrowserCollection::GetInstance()->ForEach([count, &aloud](BrowserWindowInterface* browser) {
    if (g_is_cra && g_is_cra(browser) && browser->GetWindow()) {
      const gfx::NativeWindow window = browser->GetWindow()->GetNativeWindow();
      if (count) {
        taskbar::DrawTaskbarDecorationString(window, base::NumberToString(count), aloud);
      } else {
        taskbar::UpdateTaskbarDecoration(browser->GetProfile(), window);
      }
    }
    return true;
  });
}

// The jump list is made on a thread of its own.
struct JumpItems {
  base::Lock lock;
  std::vector<JumpItem> items GUARDED_BY(lock);
};
JumpItems& Items() {
  static base::NoDestructor<JumpItems> items;
  return *items;
}

std::vector<JumpItem> CopyItems() {
  base::AutoLock hold(Items().lock);
  return Items().items;
}
#endif

}  // namespace

void InstallTaskbar() {
  g_launch = &Launch;
#if BUILDFLAG(IS_WIN)
  g_jump_items = &CopyItems;
#endif
}

bool RunTaskbar(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  if (verb == "downloads") {
    double progress = 0;
    if (text) {
      base::StringToDouble(*text, &progress);
    }
    const std::string* title = run.FindString("title");
    Badge(run.FindInt("n").value_or(0), progress, title ? *title : std::string());
    return true;
  }
  if (verb == "jumpList") {
#if BUILDFLAG(IS_WIN)
    std::vector<JumpItem> items;
    if (const std::optional<base::ListValue> list = text ? base::JSONReader::ReadList(*text, base::JSON_PARSE_RFC) : std::nullopt) {
      for (const base::Value& each : *list) {
        const base::DictValue* row = each.GetIfDict();
        const std::string* title = row ? row->FindString("title") : nullptr;
        const std::string* name = row ? row->FindString("name") : nullptr;
        const std::string* value = row ? row->FindString("value") : nullptr;
        if (title && name) {
          items.push_back({base::UTF8ToUTF16(*title), *name, value ? *value : std::string()});
        }
      }
    }
    {
      base::AutoLock hold(Items().lock);
      Items().items = std::move(items);
    }
    if (Profile* profile = JumpList::Enabled() ? ProfileManager::GetLastUsedProfileIfLoaded() : nullptr) {
      if (JumpList* list = JumpListFactory::GetForProfile(profile)) {
        list->CraItemsChanged();
      }
    }
#endif
    return true;
  }
  return false;
}

bool Launch(const base::CommandLine& line) {
  base::DictValue told;
  told.Set("do", "launcher");
  if (line.HasSwitch("new-little-window")) {
    told.Set("title", "little");
  } else if (const std::string space = line.GetSwitchValueUTF8("space"); !space.empty()) {
    told.Set("title", "space");
    told.Set("text", space);
  } else {
    return false;
  }
  return ShellLibrary::Get().Send("", base::WriteJson(told).value_or("{}"));
}

}  // namespace cra_desktop

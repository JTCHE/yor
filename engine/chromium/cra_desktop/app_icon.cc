#include "cra_desktop/app_icon.h"

#include <optional>
#include <string>
#include <vector>

#include "base/containers/span.h"
#include "base/files/file_enumerator.h"
#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/no_destructor.h"
#include "base/task/single_thread_task_runner.h"
#include "base/task/thread_pool.h"
#include "build/build_config.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/shell_library.h"
#include "skia/ext/image_operations.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/views/widget/native_widget_private.h"
#include "ui/views/widget/widget.h"

#if BUILDFLAG(IS_WIN)
#include <shlobj.h>

#include "base/base_paths.h"
#include "base/base_paths_win.h"
#include "base/path_service.h"
#include "base/win/shortcut.h"
#endif

namespace cra_desktop {
namespace {

// Null: the program's own.
gfx::ImageSkia& Picked() {
  static base::NoDestructor<gfx::ImageSkia> picked;
  return *picked;
}

SkBitmap Read(const base::FilePath& path) {
  const std::optional<std::vector<uint8_t>> bytes = path.empty() ? std::nullopt : base::ReadFileToBytes(path);
  return bytes ? gfx::PNGCodec::Decode(*bytes) : SkBitmap();
}

void Put(const SkBitmap& icon) {
  Picked() = icon.drawsNothing() ? gfx::ImageSkia() : gfx::ImageSkia::CreateFrom1xBitmap(icon);
  CraView::EachWidget([](views::Widget* widget) {
    if (Picked().isNull()) {
      widget->UpdateWindowIcon();
    } else {
      PutAppIcon(widget);
    }
  });
}

#if BUILDFLAG(IS_WIN)
// The installer's shortcuts (desktop/windows/cra.nsi) and the task bar's pin, those that start this program alone.
void PutOnShortcuts(const base::FilePath& icon) {
  base::FilePath program;
  if (!base::PathService::Get(base::FILE_EXE, &program)) {
    return;
  }
  bool changed = false;
  for (const int where : {static_cast<int>(base::DIR_START_MENU), static_cast<int>(base::DIR_USER_DESKTOP), static_cast<int>(base::DIR_TASKBAR_PINS)}) {
    base::FilePath folder;
    if (!base::PathService::Get(where, &folder)) {
      continue;
    }
    base::FileEnumerator links(folder, /*recursive=*/false, base::FileEnumerator::FILES, FILE_PATH_LITERAL("*.lnk"));
    for (base::FilePath link = links.Next(); !link.empty(); link = links.Next()) {
      base::win::ShortcutProperties now;
      if (!base::win::ResolveShortcutProperties(link, base::win::ShortcutProperties::PROPERTIES_TARGET | base::win::ShortcutProperties::PROPERTIES_ICON, &now) ||
          !base::FilePath::CompareEqualIgnoreCase(now.target.value(), program.value())) {
        continue;
      }
      const base::FilePath& to = icon.empty() ? program : icon;
      if (base::FilePath::CompareEqualIgnoreCase(now.icon.value(), to.value())) {
        continue;
      }
      base::win::ShortcutProperties change;
      change.set_icon(to, 0);
      changed |= base::win::CreateOrUpdateShortcutLink(link, change, base::win::ShortcutOperation::kUpdateExisting);
    }
  }
  if (changed) {
    SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
  }
}
#endif

}  // namespace

bool RunAppIcon(const base::DictValue& run) {
  if (*run.FindString("do") != "appIcon") {
    return false;
  }
  const std::string* text = run.FindString("text");
  const base::FilePath picture = text && !text->empty() ? PathFromShell(*text) : base::FilePath();
  base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::MayBlock(), base::TaskPriority::USER_VISIBLE}, base::BindOnce(&Read, picture), base::BindOnce(&Put));
#if BUILDFLAG(IS_WIN)
  const std::string* title = run.FindString("title");
  base::ThreadPool::CreateCOMSTATaskRunner({base::MayBlock(), base::TaskPriority::BEST_EFFORT})
      ->PostTask(FROM_HERE, base::BindOnce(&PutOnShortcuts, title && !title->empty() ? PathFromShell(*title) : base::FilePath()));
#endif
  return true;
}

void PutAppIcon(views::Widget* widget) {
  if (Picked().isNull()) {
    return;
  }
  const SkBitmap& large = *Picked().bitmap();
  const SkBitmap little = skia::ImageOperations::Resize(large, skia::ImageOperations::RESIZE_LANCZOS3, 32, 32);
  widget->native_widget_private()->SetWindowIcons(gfx::ImageSkia::CreateFromBitmap(little, 2), Picked());
}

}  // namespace cra_desktop

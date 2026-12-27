#include "cra_desktop/drag_file.h"

#include <memory>
#include <utility>
#include <vector>

#include "base/files/file_path.h"
#include "base/task/current_thread.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/icon_loader.h"
#include "chrome/browser/icon_manager.h"
#include "ui/aura/client/drag_drop_client.h"
#include "ui/aura/window.h"
#include "ui/base/clipboard/file_info.h"
#include "ui/base/dragdrop/drag_drop_types.h"
#include "ui/base/dragdrop/mojom/drag_drop_types.mojom-shared.h"
#include "ui/base/dragdrop/os_exchange_data.h"
#include "ui/display/screen.h"
#include "ui/gfx/geometry/point.h"
#include "ui/gfx/image/image.h"
#include "ui/gfx/geometry/vector2d.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/views/button_drag_utils.h"
#include "url/gurl.h"

namespace cra_desktop {

// Chrome's own for a download (drag_download_item_aura.cc), for a file it may know nothing of.
void DragFile(gfx::NativeView view, const base::FilePath& file, const gfx::ImageSkia& picture, const gfx::Vector2d& offset) {
  aura::Window* root = view ? view->GetRootWindow() : nullptr;
  aura::client::DragDropClient* client = root ? aura::client::GetDragDropClient(root) : nullptr;
  if (!client || client->IsDragDropInProgress()) {
    return;
  }
  auto data = std::make_unique<ui::OSExchangeData>();
  if (picture.isNull()) {
    gfx::Image* icon = g_browser_process->icon_manager()->LookupIconFromFilepath(
        file, IconLoader::NORMAL, display::Screen::Get()->GetPreferredScaleFactorForView(view).value_or(1.0f));
    button_drag_utils::SetDragImage(GURL(), file.BaseName().LossyDisplayName(), icon ? icon->AsImageSkia() : gfx::ImageSkia(), nullptr, data.get());
  } else {
    data->provider().SetDragImage(picture, offset);
  }
  data->SetFilenames(std::vector<ui::FileInfo>{ui::FileInfo(file, base::FilePath())});
  base::CurrentThread::ScopedAllowApplicationTasksInNativeNestedLoop allow;
  client->StartDragAndDrop(std::move(data), root, view, display::Screen::Get()->GetCursorScreenPoint(),
                           ui::DragDropTypes::DRAG_COPY | ui::DragDropTypes::DRAG_LINK, ui::mojom::DragEventSource::kMouse);
}

}  // namespace cra_desktop

#include "cra_desktop/drag_picture.h"

#include <string_view>
#include <vector>

#include "base/environment.h"
#include "base/json/json_writer.h"
#include "base/pickle.h"
#include "base/strings/string_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/values.h"
#include "build/build_config.h"
#include "cra_desktop/cra_view.h"
#include "ui/base/clipboard/clipboard_format_type.h"
#include "ui/base/clipboard/custom_data_helper.h"
#include "ui/base/dragdrop/os_exchange_data.h"

#if BUILDFLAG(IS_LINUX)
#include "ui/aura/client/drag_drop_client.h"
#include "ui/aura/env.h"
#include "ui/aura/window.h"
#include "ui/aura/window_tree_host.h"
#include "ui/views/widget/desktop_aura/desktop_drag_drop_client_ozone.h"
#elif BUILDFLAG(IS_WIN)
#include "ui/base/dragdrop/drop_target_win.h"
#endif

namespace cra_desktop {
namespace {

// rowType in desktop/ui/src/drop.ts: only the types' names are told while a drag is on its way.
constexpr std::string_view kRow = "application/x-cra-row.";

}  // namespace

bool CanHideDragPicture() {
  static const bool can = [] {
    const std::optional<std::string> said = base::Environment::Create()->GetVar("CRA_DRAG_PICTURE");
    return said ? *said == "1" : !!BUILDFLAG(IS_LINUX);
  }();
  return can;
}

bool ShowDragPicture(bool shown) {
#if BUILDFLAG(IS_LINUX)
  // The one that started it has the picture, whichever window the pointer is over.
  for (aura::WindowTreeHost* host : aura::Env::GetInstance()->window_tree_hosts()) {
    if (aura::client::DragDropClient* client = aura::client::GetDragDropClient(host->window()); client && client->IsDragDropInProgress()) {
      return static_cast<views::DesktopDragDropClientOzone*>(client)->CraShowDragImage(shown);
    }
  }
  return false;
#elif BUILDFLAG(IS_WIN)
  return ui::DropTargetWin::CraShowDragImage(shown);
#else
  return false;
#endif
}

std::optional<std::string> DragForInterface(const ui::OSExchangeData& data) {
  if (const std::optional<base::Pickle> pickle = data.GetPickledData(ui::ClipboardFormatType::DataTransferCustomType())) {
    std::vector<std::u16string> types;
    ui::ReadCustomDataTypes(*pickle, &types);
    for (const std::u16string& type : types) {
      if (const std::string name = base::UTF16ToUTF8(type); name.starts_with(kRow)) {
        return base::WriteJson(base::DictValue().Set("row", base::ToUpperASCII(name.substr(kRow.size()))));
      }
    }
  }
  // Only what opens in a tab: a site's address.
  for (const ui::ClipboardUrlInfo& link : data.GetURLs(ui::FilenameToURLPolicy::DO_NOT_CONVERT_FILENAMES)) {
    if (link.url.SchemeIsHTTPOrHTTPS()) {
      return base::WriteJson(base::DictValue().Set("link", base::DictValue().Set("url", link.url.spec()).Set("title", base::UTF16ToUTF8(link.title))));
    }
  }
  return std::nullopt;
}

void PageDraggedOver(content::WebContents* page, const ui::OSExchangeData* data) {
  if (CraView* view = CraView::Showing(page)) {
    if (const std::optional<std::string> what = data ? DragForInterface(*data) : R"({"gone":true})") {
      view->TellDrag(*what);
    }
  }
}

}  // namespace cra_desktop

"""Chrome's lines for a drag whose picture the interface draws itself (cra_desktop/drag_picture.cc, desktop/ui/src/Ghost.svelte): the
system's is taken away over Yor's windows and given back outside, and a page says when a row or a link comes over it. For
apply-desktop.py: (file, Chrome's text, Cra's). Chrome's text must be there exactly once."""

CLIENT = "ui/views/widget/desktop_aura/desktop_drag_drop_client_ozone"
TARGET = "ui/base/dragdrop/drop_target_win"
PAGE = "chrome/browser/ui/aura/tab_contents/web_drag_bookmark_handler_aura.cc"

EDITS = [
    # Linux. Under X11 Chromium draws the picture, in a window it moves; under Wayland the compositor does, from a surface.
    (CLIENT + ".h", "  static bool IsDragInProgressOrSuppressedForTesting();\n",
     "  static bool IsDragInProgressOrSuppressedForTesting();\n\n"
     "#if BUILDFLAG(IS_LINUX)\n"
     "  // Cra: takes the picture of the drag this client started away, and gives it back. False: it stays as it is.\n"
     "  bool CraShowDragImage(bool shown);\n"
     "#endif\n"),
    (CLIENT + ".h", '#include "ui/gfx/geometry/size.h"\n', '#include "ui/gfx/geometry/size.h"\n#include "ui/gfx/geometry/vector2d.h"\n#include "ui/gfx/image/image_skia.h"\n'),
    (CLIENT + ".h", "    // The offset of |drag_widget_| relative to the mouse position.\n    gfx::Vector2d offset;\n",
     "    // The offset of |drag_widget_| relative to the mouse position.\n    gfx::Vector2d offset;\n\n"
     "    // Cra: the picture as it was given, for the compositor to have again.\n    gfx::ImageSkia cra_image;\n    gfx::Vector2d cra_offset;\n"),
    (CLIENT + ".cc", "  if (!ui::OzonePlatform::GetInstance()\n           ->GetPlatformProperties()\n           .platform_shows_drag_image) {\n",
     "  drag_context_->cra_image = data->provider().GetDragImage();\n  drag_context_->cra_offset = data->provider().GetDragImageOffset();\n"
     "  if (!ui::OzonePlatform::GetInstance()\n           ->GetPlatformProperties()\n           .platform_shows_drag_image) {\n"),
    (CLIENT + ".cc", "void DesktopDragDropClientOzone::UpdateDragImage(const gfx::ImageSkia& image,\n",
     "bool DesktopDragDropClientOzone::CraShowDragImage(bool shown) {\n"
     "  if (!drag_context_ || drag_context_->cra_image.isNull()) {\n    return false;\n  }\n"
     "  if (Widget* widget = drag_context_->widget.get()) {\n"
     "    if (shown) {\n      widget->ShowInactive();\n      widget->StackAtTop();\n    } else {\n      widget->Hide();\n    }\n"
     "    return true;\n  }\n"
     "  if (!drag_handler_ || !ui::OzonePlatform::GetInstance()->GetPlatformProperties().platform_shows_drag_image) {\n    return false;\n  }\n"
     "  drag_handler_->UpdateDragImage(shown ? drag_context_->cra_image : gfx::ImageSkia(), drag_context_->cra_offset);\n"
     "  return true;\n}\n\n"
     "void DesktopDragDropClientOzone::UpdateDragImage(const gfx::ImageSkia& image,\n"),
    # Windows. The shell draws it in a window of its own, which its helper hides for whoever draws under it.
    (TARGET + ".h", "  // Initialize the drop target by associating it with the given HWND.\n",
     "  // Cra: takes the picture of the drag over one of this program's windows away, and gives it back. False: it stays as it is.\n"
     "  static bool CraShowDragImage(bool shown);\n\n"
     "  // Initialize the drop target by associating it with the given HWND.\n"),
    (TARGET + ".cc", "///////////////////////////////////////////////////////////////////////////////\n// DropTargetWin, IDropTarget implementation:\n",
     "namespace {\nbool g_cra_hidden = false;\n}  // namespace\n\n"
     "// static\nbool DropTargetWin::CraShowDragImage(bool shown) {\n"
     "  if (g_cra_hidden == !shown) {\n    return true;\n  }\n"
     "  IDropTargetHelper* drop_helper = DropHelper();\n"
     "  if (!drop_helper || FAILED(drop_helper->Show(shown))) {\n    return false;\n  }\n"
     "  g_cra_hidden = !shown;\n  return true;\n}\n\n"
     "///////////////////////////////////////////////////////////////////////////////\n// DropTargetWin, IDropTarget implementation:\n"),
    # The next window, another program's perhaps, has it as it should be.
    (TARGET + ".cc", "  // Tell the helper that we moved out of it so it can update the drag image.\n",
     "  CraShowDragImage(true);\n  // Tell the helper that we moved out of it so it can update the drag image.\n"),
    (TARGET + ".cc", "  // Tell the helper that we dropped onto it so it can update the drag image.\n",
     "  CraShowDragImage(true);\n  // Tell the helper that we dropped onto it so it can update the drag image.\n"),
    # A row of another window, or a link, over a page, which has the drag before the interface does.
    (PAGE, '#include "chrome/browser/ui/aura/tab_contents/web_drag_bookmark_handler_aura.h"\n',
     '#include "chrome/browser/ui/aura/tab_contents/web_drag_bookmark_handler_aura.h"\n#include "chrome/browser/cra_desktop_hooks.h"  // nogncheck: Cra\'s layer\n'),
    (PAGE, "    const ui::OSExchangeData& data) {\n",
     "    const ui::OSExchangeData& data) {\n  if (cra_desktop::g_page_dragged_over && web_contents_) {\n    cra_desktop::g_page_dragged_over(web_contents_, &data);\n  }\n"),
    (PAGE, "void WebDragBookmarkHandlerAura::OnDragLeave() {\n",
     "void WebDragBookmarkHandlerAura::OnDragLeave() {\n  if (cra_desktop::g_page_dragged_over && web_contents_) {\n    cra_desktop::g_page_dragged_over(web_contents_, nullptr);\n  }\n"),
    (PAGE, "void WebDragBookmarkHandlerAura::OnDrop() {\n",
     "void WebDragBookmarkHandlerAura::OnDrop() {\n  if (cra_desktop::g_page_dragged_over && web_contents_) {\n    cra_desktop::g_page_dragged_over(web_contents_, nullptr);\n  }\n"),
]

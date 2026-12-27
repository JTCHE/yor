#ifndef CRA_DESKTOP_DRAG_PICTURE_H_
#define CRA_DESKTOP_DRAG_PICTURE_H_

#include <optional>
#include <string>

namespace content {
class WebContents;
}
namespace ui {
class OSExchangeData;
}

namespace cra_desktop {

// Whether the system's picture of a drag can be taken away while it is over Yor's windows, where the interface then draws what
// is dragged itself. On Windows nobody has tried it on a real computer: only with CRA_DRAG_PICTURE=1, and 0 turns it off on Linux.
bool CanHideDragPicture();

// Of the drag over this program's windows. False: nothing changed, and the system's picture is there.
bool ShowDragPicture(bool shown);

// What of a drag the interface takes over a page: {"row": its id}, {"link": {"url", "title"}}, or nothing (DragTold in host.ts).
std::optional<std::string> DragForInterface(const ui::OSExchangeData& data);

// g_page_dragged_over: the interface of the page's window is told, and puts itself in front where it takes it. Null: the page has it
// no longer.
void PageDraggedOver(content::WebContents* page, const ui::OSExchangeData* data);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DRAG_PICTURE_H_

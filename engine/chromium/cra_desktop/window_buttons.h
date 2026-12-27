// Minimise, maximise and close on Windows: the interface draws them, and these lie over its drawings. Chrome's window asks
// Windows' questions of a point (which part of the frame is it?), and what isn't the page's gets no events there.
#ifndef CRA_DESKTOP_WINDOW_BUTTONS_H_
#define CRA_DESKTOP_WINDOW_BUTTONS_H_

#include <string>
#include <vector>

#include "base/functional/callback.h"
#include "base/memory/raw_ptr.h"
#include "ui/gfx/geometry/rect.h"

namespace views {
class Button;
class View;
}  // namespace views

namespace cra_desktop {

class WindowButtons {
 public:
  // `press`: the verb of the one clicked. `changed`: another is under the pointer, or held.
  WindowButtons(views::View& parent, base::RepeatingCallback<void(const std::string&)> press, base::RepeatingClosure changed);
  ~WindowButtons();

  // Where the ones of these names are, in the parent; none anywhere else.
  void Place(const std::vector<gfx::Rect>& places, const std::vector<std::string>& names);
  const std::vector<gfx::Rect>& places() const { return places_; }

  // "minimize", "maximize" or "close"; "" for none.
  std::string Hovered() const;
  std::string Pressed() const;

 private:
  std::string In(int state) const;

  // The parent's.
  std::vector<raw_ptr<views::Button>> buttons_;
  std::vector<gfx::Rect> places_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_WINDOW_BUTTONS_H_

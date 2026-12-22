#include "cra_desktop/window_buttons.h"

#include <array>
#include <memory>
#include <string>
#include <utility>

#include "base/functional/bind.h"
#include "cra_desktop/shell_library.h"
#include "ui/accessibility/ax_enums.mojom.h"
#include "ui/base/metadata/metadata_header_macros.h"
#include "ui/base/metadata/metadata_impl_macros.h"
#include "ui/views/accessibility/view_accessibility.h"
#include "ui/views/controls/button/button.h"
#include "ui/views/view.h"

namespace cra_desktop {
namespace {

struct Named {
  const char* name;
  const char* verb;
};
constexpr std::array<Named, 3> kButtons = {{{"minimize", "minimizeWindow"},
                                            {"maximize", "zoomWindow"},
                                            {"close", "closeWindow"}}};

// Draws nothing.
class Unseen : public views::Button {
  METADATA_HEADER(Unseen, views::Button)

 public:
  Unseen(PressedCallback pressed, base::RepeatingClosure changed) : views::Button(std::move(pressed)), changed_(std::move(changed)) {}

  void StateChanged(ButtonState old_state) override {
    views::Button::StateChanged(old_state);
    changed_.Run();
  }

 private:
  const base::RepeatingClosure changed_;
};

BEGIN_METADATA(Unseen)
END_METADATA

}  // namespace

WindowButtons::WindowButtons(views::View& parent, base::RepeatingCallback<void(const std::string&)> press, base::RepeatingClosure changed) {
  const std::array<std::u16string, 3> titles = {Text("Minimize"), Text("Maximize"), Text("Close")};
  for (const Named& each : kButtons) {
    auto made = std::make_unique<Unseen>(views::Button::PressedCallback(), changed);
    views::Button* button = made.get();
    button->SetCallback(base::BindRepeating(
        [](views::Button* button, const base::RepeatingCallback<void(const std::string&)>& press, const std::string& verb) {
          // The window goes from under the pointer, which nothing says.
          button->SetState(views::Button::STATE_NORMAL);
          press.Run(verb);
        },
        base::Unretained(button), press, std::string(each.verb)));
    button->SetFocusBehavior(views::View::FocusBehavior::NEVER);
    button->SetRequestFocusOnPress(false);
    // The interface's own are read out.
    button->GetViewAccessibility().SetName(titles[buttons_.size()]);
    button->GetViewAccessibility().SetIsIgnored(true);
    button->SetVisible(false);
    buttons_.push_back(parent.AddChildView(std::move(made)));
  }
}

WindowButtons::~WindowButtons() = default;

void WindowButtons::Place(const std::vector<gfx::Rect>& places) {
  places_ = places.size() == buttons_.size() ? places : std::vector<gfx::Rect>();
  // Settings and the import have the last alone.
  if (places.size() == 1) {
    places_.resize(buttons_.size());
    places_.back() = places.front();
  }
  for (size_t i = 0; i < buttons_.size(); ++i) {
    const gfx::Rect place = places_.empty() ? gfx::Rect() : places_[i];
    buttons_[i]->SetVisible(!place.IsEmpty());
    buttons_[i]->SetBoundsRect(place);
  }
}

std::string WindowButtons::Hovered() const {
  return In(views::Button::STATE_HOVERED);
}

std::string WindowButtons::Pressed() const {
  return In(views::Button::STATE_PRESSED);
}

std::string WindowButtons::In(int state) const {
  for (size_t i = 0; i < buttons_.size(); ++i) {
    if (buttons_[i]->GetState() == state) {
      return kButtons[i].name;
    }
  }
  return "";
}

}  // namespace cra_desktop

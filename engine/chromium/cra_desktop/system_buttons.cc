#include "cra_desktop/system_buttons.h"

#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include <optional>
#include <utility>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/task/single_thread_task_runner.h"
#include "base/values.h"
#include "content/public/browser/browser_task_traits.h"
#include "content/public/browser/browser_thread.h"
#include "cra_desktop/decisions.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "third_party/skia/include/core/SkColor.h"
#include "ui/base/ui_base_types.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/insets.h"
#include "ui/gfx/image/image_skia_rep.h"
#include "ui/linux/linux_ui.h"
#include "ui/linux/linux_ui_factory.h"
#include "ui/linux/nav_button_provider.h"
#include "ui/native_theme/native_theme.h"
#include "ui/views/window/window_button_order_provider.h"

namespace cra_desktop {
namespace {

// The strip's (CraCore's DesktopWindowButtons.height).
constexpr int kHeight = 32;
// Between two of them where the theme has no more, and at their ends.
constexpr int kApart = 6;

using Shape = ui::NavButtonProvider::FrameButtonDisplayType;
using State = ui::NavButtonProvider::ButtonState;
constexpr std::array<State, 3> kStates = {State::kNormal, State::kHovered, State::kPressed};
constexpr std::array<const char*, 3> kStateNames = {"normal", "hovered", "pressed"};

Shape ShapeOf(views::FrameButton button, bool maximized) {
  switch (button) {
    case views::FrameButton::kMinimize:
      return Shape::kMinimize;
    case views::FrameButton::kMaximize:
      return maximized ? Shape::kRestore : Shape::kMaximize;
    case views::FrameButton::kClose:
      return Shape::kClose;
  }
}

const char* NameOf(views::FrameButton button) {
  switch (button) {
    case views::FrameButton::kMinimize:
      return "minimize";
    case views::FrameButton::kMaximize:
      return "maximize";
    case views::FrameButton::kClose:
      return "close";
  }
}

// The desktop's toolkit, or GTK's where that one draws none: KDE gives GTK a theme that looks like its own.
std::unique_ptr<ui::NavButtonProvider> Provider() {
  ui::LinuxUiTheme* theme = ui::GetDefaultLinuxUiTheme();
  std::unique_ptr<ui::NavButtonProvider> provider = theme ? theme->CreateNavButtonProvider(ui::FrameType::kBrowser) : nullptr;
  if (!provider && (theme = ui::GetLinuxUiTheme(ui::SystemTheme::kGtk))) {
    provider = theme->CreateNavButtonProvider(ui::FrameType::kBrowser);
  }
  return provider;
}

}  // namespace

// static
SystemButtons& SystemButtons::Get() {
  static base::NoDestructor<SystemButtons> buttons;
  return *buttons;
}

SystemButtons::SystemButtons() : wanted_([] {
  const char* desktop = std::getenv("XDG_CURRENT_DESKTOP");
  return desktop && HasOwnButtons(desktop);
}()) {
  if (!wanted_) {
    return;
  }
  provider_ = Provider();
  if (provider_) {
    ui::NativeTheme::GetInstanceForNativeUi()->AddObserver(this);
    if (ui::LinuxUi* linux_ui = ui::LinuxUi::instance()) {
      linux_ui->AddWindowButtonOrderObserver(this);
    }
  }
}

SystemButtons::~SystemButtons() = default;

base::CallbackListSubscription SystemButtons::Follow(Told told) {
  if (!told_.empty()) {
    told.Run(told_);
  }
  return followers_.Add(std::move(told));
}

void SystemButtons::Draw(float scale) {
  if (provider_ && scale > scale_) {
    scale_ = scale;
    Measure();
  }
}

void SystemButtons::OnNativeThemeUpdated(ui::NativeTheme* theme) {
  Again();
}

void SystemButtons::OnWindowButtonOrderingChange() {
  Again();
}

void SystemButtons::Again() {
  if (waits_ || scale_ == 0) {
    return;
  }
  waits_ = true;
  base::SingleThreadTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
      [](SystemButtons* self) {
        self->waits_ = false;
        self->Measure();
      },
      base::Unretained(this)));
}

void SystemButtons::Measure() {
  drawing_.InvalidateWeakPtrs();
  const views::WindowButtonOrderProvider* order = views::WindowButtonOrderProvider::GetInstance();
  std::vector<views::FrameButton> shown = order->leading_buttons();
  shown.insert(shown.end(), order->trailing_buttons().begin(), order->trailing_buttons().end());
  ink_.clear();
  for (size_t look = 0; look < looks_.size(); ++look) {
    const bool maximized = look >= 2, active = look % 2 == 0;
    looks_[look].clear();
    if (shown.empty()) {
      continue;
    }
    provider_->RedrawImages(kHeight, maximized, active);
    const int apart = std::max(provider_->GetInterNavButtonSpacing(), kApart);
    for (const views::FrameButton button : shown) {
      const Shape shape = ShapeOf(button, maximized);
      const gfx::Insets margin = provider_->GetNavButtonMargin(shape);
      Drawn drawn{.button = button};
      for (size_t state = 0; state < kStates.size(); ++state) {
        drawn.images[state] = provider_->GetImage(shape, kStates[state]);
      }
      drawn.size = drawn.images[0].size();
      drawn.width = drawn.size.width() + std::max(0, margin.width()) + apart;
      looks_[look].push_back(std::move(drawn));
    }
  }
  // What a window in use shows first.
  for (Drawn& drawn : looks_[0]) {
    // Close may be the one that is red.
    Paint(drawn, 0, ink_.empty() && (drawn.button != views::FrameButton::kClose || looks_[0].size() == 1));
  }
  Tell();
  DrawNext();
}

void SystemButtons::DrawNext() {
  for (std::vector<Drawn>& look : looks_) {
    for (Drawn& drawn : look) {
      for (size_t state = 0; state < kStates.size(); ++state) {
        if (!drawn.images[state].isNull()) {
          Paint(drawn, state);
          content::GetUIThreadTaskRunner({base::TaskPriority::BEST_EFFORT})->PostTask(FROM_HERE, base::BindOnce(&SystemButtons::DrawNext, drawing_.GetWeakPtr()));
          return;
        }
      }
    }
  }
  Tell();
}

void SystemButtons::Paint(Drawn& drawn, size_t state, bool inks) {
  const SkBitmap bitmap = std::exchange(drawn.images[state], gfx::ImageSkia()).GetRepresentation(scale_).GetBitmap();
  if (bitmap.drawsNothing()) {
    return;
  }
  if (const std::optional<std::vector<uint8_t>> png = gfx::PNGCodec::EncodeBGRASkBitmap(bitmap, /*discard_transparency=*/false)) {
    drawn.pictures[state] = "data:image/png;base64," + base::Base64Encode(*png);
  }
  if (inks) {
    std::vector<uint32_t> pixels;
    pixels.reserve(static_cast<size_t>(bitmap.width()) * static_cast<size_t>(bitmap.height()));
    for (int y = 0; y < bitmap.height(); ++y) {
      for (int x = 0; x < bitmap.width(); ++x) {
        pixels.push_back(bitmap.getColor(x, y));
      }
    }
    ink_ = InkOf(pixels);
  }
}

void SystemButtons::Tell() {
  base::DictValue all;
  for (size_t maximized = 0; maximized < 2; ++maximized) {
    const std::vector<Drawn>&active = looks_[maximized * 2], &away = looks_[maximized * 2 + 1];
    base::ListValue list;
    for (size_t i = 0; i < active.size(); ++i) {
      const auto pictures = [](const Drawn& drawn) {
        base::DictValue found;
        for (size_t state = 0; state < kStates.size(); ++state) {
          if (!drawn.pictures[state].empty()) {
            found.Set(kStateNames[state], drawn.pictures[state]);
          }
        }
        return found;
      };
      list.Append(base::DictValue()
                      .Set("name", NameOf(active[i].button))
                      .Set("width", active[i].width)
                      .Set("size", base::ListValue().Append(active[i].size.width()).Append(active[i].size.height()))
                      .Set("active", pictures(active[i]))
                      .Set("away", pictures(away[i])));
    }
    // Nothing to see of these yet, or at all.
    if (!list.empty() && !active.front().pictures[0].empty()) {
      all.Set(maximized ? "maximized" : "restored", std::move(list));
    }
  }
  if (!ink_.empty()) {
    all.Set("ink", ink_);
  }
  told_ = base::WriteJson(all).value_or("{}");
  followers_.Notify(told_);
}

}  // namespace cra_desktop

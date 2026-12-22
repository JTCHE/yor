#include "cra_desktop/wheels.h"

#include <utility>

#include "cra_desktop/decisions.h"
#include "third_party/blink/public/common/input/web_input_event.h"
#include "third_party/blink/public/common/input/web_mouse_wheel_event.h"
#include "ui/events/types/scroll_types.h"

namespace cra_desktop {

Wheels::Wheels(content::RenderWidgetHost* host, base::RepeatingCallback<void(const std::string& json)> tell) : tell_(std::move(tell)) {
  events_.Observe(host);
  host_.Observe(host);
}

Wheels::~Wheels() = default;

void Wheels::OnInputEvent(const content::RenderWidgetHost& host, const blink::WebInputEvent& event, InputEventSource source) {
  using Type = blink::WebInputEvent::Type;
  using Phase = blink::WebMouseWheelEvent;
  WheelStep step;
  if (event.GetType() == Type::kGestureFlingStart) {
    step.glides = true;
  } else if (event.GetType() == Type::kMouseWheel) {
    const auto& wheel = static_cast<const blink::WebMouseWheelEvent&>(event);
    step.touch = wheel.delta_units == ui::ScrollGranularity::kScrollByPrecisePixel;
    step.began = wheel.phase == Phase::kPhaseBegan;
    step.ended = wheel.phase == Phase::kPhaseEnded || wheel.phase == Phase::kPhaseCancelled;
    step.glides = wheel.momentum_phase != Phase::kPhaseNone;
  } else {
    return;
  }
  if (const std::string said = WheelSays(step, down_); !said.empty()) {
    tell_.Run(said);
  }
}

void Wheels::RenderWidgetHostDestroyed(content::RenderWidgetHost* host) {
  events_.Reset();
  host_.Reset();
}

}  // namespace cra_desktop

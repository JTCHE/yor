// When two fingers come down on the touch pad over the interface and when they leave it, which a page can't hear: its
// swipe between spaces ends as they lift, and what the system lets glide on afterwards is not theirs.
#ifndef CRA_DESKTOP_WHEELS_H_
#define CRA_DESKTOP_WHEELS_H_

#include <string>

#include "base/functional/callback.h"
#include "base/scoped_observation.h"
#include "content/public/browser/render_widget_host.h"
#include "content/public/browser/render_widget_host_observer.h"

namespace cra_desktop {

class Wheels : public content::RenderWidgetHost::InputEventObserver, public content::RenderWidgetHostObserver {
 public:
  // `tell`: {"phase":"began"|"ended","touch":a touch pad, not a mouse's wheel}
  Wheels(content::RenderWidgetHost* host, base::RepeatingCallback<void(const std::string& json)> tell);
  Wheels(const Wheels&) = delete;
  Wheels& operator=(const Wheels&) = delete;
  ~Wheels() override;

  // content::RenderWidgetHost::InputEventObserver:
  void OnInputEvent(const content::RenderWidgetHost& host, const blink::WebInputEvent& event, InputEventSource source) override;

  // content::RenderWidgetHostObserver:
  void RenderWidgetHostDestroyed(content::RenderWidgetHost* host) override;

 private:
  const base::RepeatingCallback<void(const std::string& json)> tell_;
  bool down_ = false;
  base::ScopedObservation<content::RenderWidgetHost, content::RenderWidgetHost::InputEventObserver> events_{this};
  base::ScopedObservation<content::RenderWidgetHost, content::RenderWidgetHostObserver> host_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_WHEELS_H_

// chrome://yor: Yor's interface (desktop/ui, built), served from the "yor/ui" folder next to the program.
#ifndef CRA_DESKTOP_INTERFACE_UI_H_
#define CRA_DESKTOP_INTERFACE_UI_H_

#include "content/public/browser/web_ui_controller.h"
#include "content/public/browser/webui_config.h"
#include "content/public/common/url_constants.h"

namespace cra_desktop {

inline constexpr char kInterfaceHost[] = "yor";
inline constexpr char kInterfaceURL[] = "chrome://yor/";

class InterfaceUI : public content::WebUIController {
 public:
  explicit InterfaceUI(content::WebUI* web_ui);
  ~InterfaceUI() override;
};

class InterfaceUIConfig : public content::DefaultWebUIConfig<InterfaceUI> {
 public:
  InterfaceUIConfig() : DefaultWebUIConfig(content::kChromeUIScheme, kInterfaceHost) {}
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_INTERFACE_UI_H_

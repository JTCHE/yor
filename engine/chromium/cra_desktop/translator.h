// Page translation on this computer: the hidden page that translates (chrome://cra-translator, desktop/ui/public/translator), a
// page's language, scripts in all of a page's frames, and the rows of its menu.
#ifndef CRA_DESKTOP_TRANSLATOR_H_
#define CRA_DESKTOP_TRANSLATOR_H_

#include <string>

#include "base/values.h"
#include "content/public/browser/web_ui_controller.h"
#include "content/public/browser/webui_config.h"
#include "content/public/common/url_constants.h"

namespace content {
class WebContents;
struct ContextMenuParams;
}
namespace ui {
class SimpleMenuModel;
}

namespace cra_desktop {

inline constexpr char kTranslatorHost[] = "cra-translator";

// It has its own files and the languages on this computer, and nothing else: no network, no other page.
class TranslatorUI : public content::WebUIController {
 public:
  explicit TranslatorUI(content::WebUI* web_ui);
  ~TranslatorUI() override;
};

class TranslatorUIConfig : public content::DefaultWebUIConfig<TranslatorUI> {
 public:
  TranslatorUIConfig() : DefaultWebUIConfig(content::kChromeUIScheme, kTranslatorHost) {}
  // No page a person goes to: only the hidden one has it.
  bool IsWebUIEnabled(content::BrowserContext* browser_context) override;
};

// The shell's {"do":…} for the engine; false for another order. What the page says goes back as {"do":"translator","title":"said"}
// with its `text`, or "gone" once its process has ended.
//   translatorOpen   the page opens; `text`: the folder of the languages
//   translatorSay    `text` to it
//   translatorClose
bool RunTranslator(const base::DictValue& run);

// And for the page of the tab `id`; false for another order.
//   evaluateFrames   `text` in Cra's own world of every frame. With a `title`, their answers go back together, as page_orders.h's
//                    "evaluate" gives one: {"<frame's number>": its words}
//   evaluateFrame    in the frame `n` alone
//   translateMenu    `text`: the row its menu has, "" for none
bool RunTranslation(content::WebContents* contents, const std::string& id, const base::DictValue& run);

// The shell hears each document's language from here on ({"do":"pageLanguage"}), which Chromium reads on this computer.
void WatchLanguage(content::WebContents* contents);

// "Translate to <language>", and "Translate “…”" on selected text. True: the command was one of them.
void AddTranslateRows(content::WebContents* contents, const content::ContextMenuParams& params, ui::SimpleMenuModel* model);
bool RunTranslateRow(content::WebContents* contents, const content::ContextMenuParams& params, int command);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TRANSLATOR_H_

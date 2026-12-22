#include "cra_desktop/page_orders.h"

#include <utility>

#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_writer.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "content/public/common/isolated_world_ids.h"
#include "cra_desktop/capture_wheel.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

// Kept with the page, which may change windows.
class Tint : public content::WebContentsUserData<Tint> {
 public:
  ~Tint() override = default;

  void Set(const std::string& tint) {
    if (tint != tint_) {
      tint_ = tint;
      // Chrome asks again (OverrideWebPreferences → g_boost_tint) and the page repaints.
      GetWebContents().OnWebPreferencesChanged();
    }
  }
  const std::string& tint() const { return tint_; }

 private:
  explicit Tint(content::WebContents* contents) : content::WebContentsUserData<Tint>(*contents) {}

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  std::string tint_;
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(Tint);

}  // namespace

void Answer(const std::string& id, const std::string& token, base::Value value) {
  base::DictValue told;
  told.Set("do", "evaluated");
  if (!id.empty()) {
    told.Set("id", id);
  }
  told.Set("title", token);
  if (value.is_string()) {
    told.Set("text", value.GetString());
  } else if (std::optional<std::string> json = value.is_none() ? std::nullopt : base::WriteJson(value)) {
    told.Set("text", *json);
  }
  ShellLibrary::Get().Send("", base::WriteJson(told).value_or(""));
}

bool RunOnPage(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  if (!text) {
    return false;
  }
  if (verb == "boostTint") {
    if (!text->empty() || Tint::FromWebContents(contents)) {
      Tint::CreateForWebContents(contents);
      Tint::FromWebContents(contents)->Set(*text);
    }
    return true;
  }
  if (verb == "captureWheel") {
    const std::string* token = run.FindString("title");
    WheelOnPage(contents, *text, token ? base::BindOnce(&Answer, id, *token, base::Value("true")) : base::DoNothing());
    return true;
  }
  content::RenderFrameHost* frame = contents->GetPrimaryMainFrame();
  if (verb == "evaluate") {
    const std::string* token = run.FindString("title");
    if (!frame->IsRenderFrameLive()) {
      if (token) {
        Answer(id, *token, base::Value());
      }
      return true;
    }
    // Cra's own world: the page sees what it does, not how.
    frame->ExecuteJavaScriptInIsolatedWorld(base::UTF8ToUTF16(*text), token ? base::BindOnce(&Answer, id, *token) : base::NullCallback(),
                                            ISOLATED_WORLD_ID_CHROME_INTERNAL);
    return true;
  }
  if (verb == "evaluateInPage") {
    if (frame->IsRenderFrameLive()) {
      // ExecuteJavaScript is for chrome:// alone; this one, whatever its name says, has no such limit (as on the Mac).
      frame->ExecuteJavaScriptForTests(base::UTF8ToUTF16(*text), base::NullCallback(), content::ISOLATED_WORLD_ID_GLOBAL);
    }
    return true;
  }
  return false;
}

std::string BoostTint(content::WebContents* contents) {
  const Tint* tint = Tint::FromWebContents(contents);
  return tint ? tint->tint() : "";
}

}  // namespace cra_desktop

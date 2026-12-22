#include "cra_desktop/picture_in_picture.h"

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/content_settings/host_content_settings_map_factory.h"
#include "chrome/browser/picture_in_picture/auto_picture_in_picture_tab_helper.h"
#include "chrome/browser/picture_in_picture/picture_in_picture_window_manager.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "components/content_settings/core/browser/host_content_settings_map.h"
#include "components/content_settings/core/common/content_settings.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/shell_library.h"
#include "third_party/blink/public/mojom/frame/user_activation_notification_type.mojom.h"

namespace cra_desktop {
namespace {

// In Cra's own world: the page sees what it does, not how.
void Run(content::RenderFrameHost* frame, const std::string& script, bool gesture, content::RenderFrameHost::JavaScriptResultCallback done) {
  if (!frame->IsRenderFrameLive()) {
    return;
  }
  if (gesture) {
    frame->NotifyUserActivation(blink::mojom::UserActivationNotificationType::kInteraction);
  }
  frame->ExecuteJavaScriptInIsolatedWorld(base::UTF8ToUTF16(script), std::move(done), ISOLATED_WORLD_ID_CHROME_INTERNAL);
}

void Found(const std::string& id, const std::string& words) {
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "pictureFound").Set("id", id).Set("title", words)).value_or(""));
}

// A call left, or shown again (cra/page_protocol.mm): its page's own enterpictureinpicture handler runs, in the window Chrome opens for it.
// Yor has asked its own switch: Chrome's question over that window would ask again (#943). A site turned down there stays so.
void CallLeaves(content::WebContents* contents, const std::string& id, bool hidden) {
  AutoPictureInPictureTabHelper* helper = AutoPictureInPictureTabHelper::FromWebContents(contents);
  if (!hidden) {
    if (helper) {
      helper->OnTabBecameActive();
    }
    return;
  }
  const GURL& url = contents->GetLastCommittedURL();
  HostContentSettingsMap* settings = HostContentSettingsMapFactory::GetForProfile(contents->GetBrowserContext());
  if (settings && url.is_valid() && settings->GetContentSetting(url, url, ContentSettingsType::AUTO_PICTURE_IN_PICTURE) == CONTENT_SETTING_ASK) {
    settings->SetContentSettingDefaultScope(url, url, ContentSettingsType::AUTO_PICTURE_IN_PICTURE, CONTENT_SETTING_ALLOW);
  }
  Found(id, helper && helper->CraOnTabHidden() ? "asked" : "uncalled");
}

}  // namespace

bool RunPicture(content::WebContents* contents, const std::string& id, const base::DictValue& order) {
  const std::string& verb = *order.FindString("do");
  const std::string* script = order.FindString("text");
  if (verb == "pictureLook" && script) {
    Run(contents->GetPrimaryMainFrame(), *script, false, base::BindOnce([](const std::string& id, base::Value words) {
          base::DictValue told;
          told.Set("do", "pictureFound");
          told.Set("id", id);
          if (words.is_string()) {
            told.Set("title", words.GetString());
          }
          ShellLibrary::Get().Send("", base::WriteJson(told).value_or(""));
        }, id));
  } else if (verb == "pictureRequest" && script) {
    if (order.FindInt("n").value_or(0) == 1) {
      contents->GetPrimaryMainFrame()->ForEachRenderFrameHost([&](content::RenderFrameHost* frame) {
        if (frame != contents->GetPrimaryMainFrame()) {
          Run(frame, *script, true, base::NullCallback());
        }
      });
    } else {
      Run(contents->GetPrimaryMainFrame(), *script, true, base::NullCallback());
    }
  } else if (verb == "callHidden" || verb == "callShown") {
    CallLeaves(contents, id, verb == "callHidden");
  } else if (verb == "pictureExit") {
    PictureInPictureWindowManager* const manager = PictureInPictureWindowManager::GetInstance();
    if (manager->GetWebContents() == contents) {
      manager->ExitPictureInPicture();
    }
  } else {
    return false;
  }
  return true;
}

}  // namespace cra_desktop

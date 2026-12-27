#include "cra_desktop/picture_in_picture.h"

#include <memory>
#include <string>
#include <utility>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "chrome/browser/content_settings/host_content_settings_map_factory.h"
#include "chrome/browser/picture_in_picture/auto_picture_in_picture_tab_helper.h"
#include "chrome/browser/picture_in_picture/picture_in_picture_window_manager.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "components/content_settings/core/browser/host_content_settings_map.h"
#include "components/content_settings/core/common/content_settings.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/picture_controls.h"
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

// The subtitles of the video that is out: its page is asked for them until it is out no more, or another is.
class Lines {
 public:
  Lines(content::WebContents* contents, const std::string& id, const std::string& script, base::TimeDelta every)
      : contents_(contents->GetWeakPtr()), id_(id), script_(script) {
    ShowPictureCaption(std::u16string());
    clock_.Start(FROM_HERE, every, this, &Lines::Ask);
  }

 private:
  void Ask() {
    if (!contents_ || PictureInPictureWindowManager::GetInstance()->GetWebContents() != contents_.get()) {
      clock_.Stop();
      return;
    }
    // A page between two documents never answers; the next look asks again.
    Run(contents_->GetPrimaryMainFrame(), script_, false, base::BindOnce(&Lines::Said, weak_.GetWeakPtr()));
  }
  void Said(base::Value said) {
    const std::string now = said.is_string() ? said.GetString() : "";
    if (now != last_) {
      last_ = now;
      ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "pictureLines").Set("id", id_).Set("title", now)).value_or(""));
    }
  }

  const base::WeakPtr<content::WebContents> contents_;
  const std::string id_, script_;
  std::string last_;
  base::RepeatingTimer clock_;
  base::WeakPtrFactory<Lines> weak_{this};
};

std::unique_ptr<Lines>& TheLines() {
  static base::NoDestructor<std::unique_ptr<Lines>> lines;
  return *lines;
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
  } else if (verb == "pictureLines" && script) {
    TheLines() = std::make_unique<Lines>(contents, id, *script, base::Milliseconds(order.FindInt("n").value_or(200)));
  } else if (verb == "pictureCaption" && script) {
    if (PictureInPictureWindowManager::GetInstance()->GetWebContents() == contents) {
      ShowPictureCaption(base::UTF8ToUTF16(*script));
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

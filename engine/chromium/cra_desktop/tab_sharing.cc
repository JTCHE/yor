#include "cra_desktop/tab_sharing.h"

#include <cstdint>
#include <string>

#include "base/callback_list.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/scoped_observation.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "chrome/browser/ui/tab_sharing/tab_sharing_infobar_delegate.h"
#include "chrome/browser/ui/views/tab_sharing/tab_capture_contents_border_helper.h"
#include "components/infobars/content/content_infobar_manager.h"
#include "components/infobars/core/infobar.h"
#include "components/infobars/core/infobar_delegate.h"
#include "components/infobars/core/infobar_manager.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

// The page's bar with that button there and enabled: Chrome puts one on every tab a call could switch to.
TabSharingInfoBarDelegate* InsteadBar(content::WebContents* contents) {
  auto* manager = contents ? infobars::ContentInfoBarManager::FromWebContents(contents) : nullptr;
  if (!manager) {
    return nullptr;
  }
  for (infobars::InfoBar* bar : manager->infobars()) {
    infobars::InfoBarDelegate* delegate = bar->delegate();
    if (!delegate || delegate->GetIdentifier() != infobars::InfoBarDelegate::TAB_SHARING_INFOBAR_DELEGATE) {
      continue;
    }
    auto* sharing = static_cast<TabSharingInfoBarDelegate*>(delegate);
    if ((sharing->GetButtons() & TabSharingInfoBarDelegate::kShareThisTabInstead) &&
        sharing->IsButtonEnabled(TabSharingInfoBarDelegate::kShareThisTabInstead)) {
      return sharing;
    }
  }
  return nullptr;
}

class Sharing : public content::WebContentsUserData<Sharing>, public infobars::InfoBarManager::Observer {
 public:
  // The helper is the tab's in its window: a page that goes to another gets a new one.
  void Follow() {
    auto* helper = TabCaptureContentsBorderHelper::FromWebContents(&GetWebContents());
    const uintptr_t which = reinterpret_cast<uintptr_t>(helper);
    if (helper && which != helper_) {
      helper_ = which;
      captured_ = helper->AddOnTabCaptureChangeCallback(base::BindRepeating([](Sharing* self, bool) { self->Changed(); }, base::Unretained(this)));
    }
    if (auto* manager = infobars::ContentInfoBarManager::FromWebContents(&GetWebContents()); manager && !bars_.IsObserving()) {
      bars_.Observe(manager);
    }
    Changed();
  }

  // Once Chrome is done changing: it swaps every tab's bar while it switches the shared one.
  void Changed() {
    if (!telling_) {
      telling_ = true;
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&Sharing::Tell, weak_factory_.GetWeakPtr()));
    }
  }

 private:
  friend class content::WebContentsUserData<Sharing>;
  explicit Sharing(content::WebContents* contents) : content::WebContentsUserData<Sharing>(*contents) {}

  void Tell() {
    telling_ = false;
    content::WebContents* contents = &GetWebContents();
    const std::string id = CraView::TabAnywhere(contents);
    if (id.empty()) {
      return;
    }
    auto* helper = TabCaptureContentsBorderHelper::FromWebContents(contents);
    const bool shared = helper && helper->IsTabCapturing(), instead = InsteadBar(contents) != nullptr;
    if (shared == shared_ && instead == instead_ && id == told_) {
      return;
    }
    // Nothing to say of a page no call has to do with.
    const bool first = told_ != id && !shared && !instead;
    shared_ = shared;
    instead_ = instead;
    told_ = id;
    if (!first) {
      ShellLibrary::Get().Send(CraView::WindowOf(contents),
                               base::WriteJson(base::DictValue().Set("do", "pageShared").Set("id", id).Set("on", shared).Set("forward", instead)).value_or("{}"));
    }
  }

  // infobars::InfoBarManager::Observer:
  void OnInfoBarAdded(infobars::InfoBar* bar) override { Changed(); }
  void OnInfoBarRemoved(infobars::InfoBar* bar, bool animate) override { Changed(); }
  void OnInfoBarReplaced(infobars::InfoBar* old_bar, infobars::InfoBar* new_bar) override { Changed(); }
  void OnManagerWillBeDestroyed(infobars::InfoBarManager* manager) override { bars_.Reset(); }

  // By its address alone: it may go first.
  uintptr_t helper_ = 0;
  base::CallbackListSubscription captured_;
  base::ScopedObservation<infobars::InfoBarManager, infobars::InfoBarManager::Observer> bars_{this};
  bool shared_ = false, instead_ = false, telling_ = false;
  std::string told_;
  base::WeakPtrFactory<Sharing> weak_factory_{this};
  WEB_CONTENTS_USER_DATA_KEY_DECL();
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(Sharing);

}  // namespace

void WatchTabSharing(content::WebContents* contents) {
  Sharing::CreateForWebContents(contents);
  Sharing::FromWebContents(contents)->Follow();
}

void TellTabSharing(content::WebContents* contents) {
  if (auto* sharing = Sharing::FromWebContents(contents)) {
    sharing->Changed();
  }
}

bool ShareTabInstead(content::WebContents* contents) {
  TabSharingInfoBarDelegate* bar = InsteadBar(contents);
  if (!bar) {
    return false;
  }
  bar->ShareThisTabInstead();
  return true;
}

}  // namespace cra_desktop

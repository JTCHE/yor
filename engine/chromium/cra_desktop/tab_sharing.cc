#include "cra_desktop/tab_sharing.h"

#include <utility>

#include "base/callback_list.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/scoped_observation.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/ui/tab_sharing/tab_sharing_infobar_delegate.h"
#include "chrome/browser/ui/views/tab_sharing/tab_capture_contents_border_helper.h"
#include "components/infobars/content/content_infobar_manager.h"
#include "components/infobars/core/infobar.h"
#include "components/infobars/core/infobar_manager.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

// Chrome puts a bar with this button on every tab a call could switch to.
TabSharingInfoBarDelegate* InsteadBar(content::WebContents* contents) {
  infobars::ContentInfoBarManager* bars = infobars::ContentInfoBarManager::FromWebContents(contents);
  if (!bars) {
    return nullptr;
  }
  for (infobars::InfoBar* bar : bars->infobars()) {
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

class SharingWatch : public content::WebContentsUserData<SharingWatch>, public content::WebContentsObserver, public infobars::InfoBarManager::Observer {
 public:
  ~SharingWatch() override = default;

  void Tell(bool again) {
    // Its place in the tab strip gives a page its helper, and another one gives it a new one.
    auto* helper = TabCaptureContentsBorderHelper::FromWebContents(web_contents());
    if (helper != helper_) {
      helper_ = helper;
      // Unretained: the subscription is this one's.
      captured_ = helper ? helper->AddOnTabCaptureChangeCallback(base::BindRepeating([](SharingWatch* watch, bool) { watch->Soon(); }, base::Unretained(this)))
                         : base::CallbackListSubscription();
    }
    if (infobars::ContentInfoBarManager* bars = infobars::ContentInfoBarManager::FromWebContents(web_contents()); bars && !bars_.IsObserving()) {
      bars_.Observe(bars);
    }
    const std::pair<bool, bool> now(helper && helper->IsTabCapturing(), InsteadBar(web_contents()) != nullptr);
    const std::string id = CraView::TabAnywhere(web_contents());
    if (id.empty() || (now == told_ && !(again && (now.first || now.second)))) {
      return;
    }
    told_ = now;
    ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "pageSharing").Set("id", id).Set("on", now.first).Set("n", now.second ? 1 : 0)).value_or(""));
  }

  // content::WebContentsObserver:
  void DidStartLoading() override { Soon(); }
  void OnVisibilityChanged(content::Visibility) override { Soon(); }
  void WebContentsDestroyed() override {
    helper_ = nullptr;
    captured_ = {};
    bars_.Reset();
  }

  // infobars::InfoBarManager::Observer:
  void OnInfoBarAdded(infobars::InfoBar*) override { Soon(); }
  void OnInfoBarRemoved(infobars::InfoBar*, bool) override { Soon(); }
  void OnInfoBarReplaced(infobars::InfoBar*, infobars::InfoBar*) override { Soon(); }
  void OnManagerWillBeDestroyed(infobars::InfoBarManager*) override { bars_.Reset(); }

 private:
  explicit SharingWatch(content::WebContents* contents) : content::WebContentsUserData<SharingWatch>(*contents), content::WebContentsObserver(contents) { Soon(); }

  // Once Chrome is done: it swaps every tab's bar while it switches the shared one.
  void Soon() {
    if (!std::exchange(soon_, true)) {
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&SharingWatch::Now, weak_factory_.GetWeakPtr()));
    }
  }
  void Now() {
    soon_ = false;
    if (web_contents()) {
      Tell(false);
    }
  }

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  // To compare only: it is the tab's, and may go first.
  raw_ptr<TabCaptureContentsBorderHelper, DisableDanglingPtrDetection> helper_ = nullptr;
  base::CallbackListSubscription captured_;
  base::ScopedObservation<infobars::InfoBarManager, infobars::InfoBarManager::Observer> bars_{this};
  std::pair<bool, bool> told_;
  bool soon_ = false;
  base::WeakPtrFactory<SharingWatch> weak_factory_{this};
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(SharingWatch);

}  // namespace

void WatchSharing(content::WebContents* contents) {
  SharingWatch::CreateForWebContents(contents);
}

void TellSharing(content::WebContents* contents) {
  if (SharingWatch* watch = SharingWatch::FromWebContents(contents)) {
    watch->Tell(true);
  }
}

bool RunSharing(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string* token = run.FindString("title");
  if (*run.FindString("do") != "shareInstead" || !token) {
    return false;
  }
  TabSharingInfoBarDelegate* bar = InsteadBar(contents);
  if (bar) {
    bar->ShareThisTabInstead();
  }
  Answer(id, *token, base::Value(bar != nullptr));
  return true;
}

}  // namespace cra_desktop

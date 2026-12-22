#include "cra_desktop/page_place.h"

#include <algorithm>
#include <memory>
#include <utility>

#include "base/memory/weak_ptr.h"
#include "base/observer_list.h"
#include "base/supports_user_data.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/cra_engine_hooks.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/views/frame/browser_view.h"
#include "components/web_modal/modal_dialog_host.h"
#include "components/web_modal/web_contents_modal_dialog_host.h"
#include "content/public/browser/visibility.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "cra_desktop/cra_view.h"
#include "ui/gfx/geometry/point.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/size.h"
#include "ui/views/widget/widget.h"

namespace cra_desktop {
namespace {

// The Mac's CraPageDialogHost (patches/cra-page-dialogs.patch): the tab-modal dialogs of a page (HTTP sign-in, a client
// certificate, a payment, a passkey, sharing the screen) are centred on it with their top at its top, whichever pane it is
// in. Chrome's own host is the window's page, which for another pane, or another profile's page, is not that one.
class PageDialogHost : public web_modal::WebContentsModalDialogHost,
                       public content::WebContentsObserver,
                       public base::SupportsUserData::Data {
 public:
  static PageDialogHost* For(content::WebContents* contents, views::Widget* widget) {
    static const char kKey = 0;
    auto* host = static_cast<PageDialogHost*>(contents->GetUserData(&kKey));
    if (!host) {
      auto made = std::make_unique<PageDialogHost>(contents);
      host = made.get();
      contents->SetUserData(&kKey, std::move(made));
    }
    if (host->widget_.get() != widget) {
      host->widget_ = widget->GetWeakPtr();
      host->NotifyPositionRequiresUpdate();
    }
    return host;
  }

  explicit PageDialogHost(content::WebContents* contents) : content::WebContentsObserver(contents) {}
  PageDialogHost(const PageDialogHost&) = delete;
  PageDialogHost& operator=(const PageDialogHost&) = delete;
  ~PageDialogHost() override { observers_.Notify(&web_modal::ModalDialogHostObserver::OnHostDestroying); }

  // web_modal::WebContentsModalDialogHost:
  gfx::NativeView GetHostView() const override { return widget_ ? widget_->GetNativeView() : gfx::NativeView(); }
  gfx::Point GetDialogPosition(const gfx::Size& size) override {
    const gfx::Rect page = Page();
    return gfx::Point(page.x() + std::max(0, (page.width() - size.width()) / 2), page.y());
  }
  gfx::Size GetMaximumDialogSize() override {
    const gfx::Rect page = Page();
    return page.IsEmpty() ? gfx::Size(640, 480) : page.size();
  }
  // Only a page in sight takes the keys for its dialog.
  bool ShouldActivateDialog() const override {
    return web_contents() && web_contents()->GetVisibility() == content::Visibility::VISIBLE;
  }
  void AddObserver(web_modal::ModalDialogHostObserver* observer) override { observers_.AddObserver(observer); }
  void RemoveObserver(web_modal::ModalDialogHostObserver* observer) override { observers_.RemoveObserver(observer); }
  void NotifyPositionRequiresUpdate() override {
    observers_.Notify(&web_modal::ModalDialogHostObserver::OnPositionRequiresUpdate);
  }

  // content::WebContentsObserver:
  void OnVisibilityChanged(content::Visibility visibility) override {
    if (visibility != content::Visibility::HIDDEN) {
      NotifyPositionRequiresUpdate();
    }
  }
  void PrimaryMainFrameWasResized(bool width_changed) override { NotifyPositionRequiresUpdate(); }
  // Its dialogs go while the page's parts are all still there: this host is the page's own data, destroyed after them.
  void WebContentsDestroyed() override { observers_.Notify(&web_modal::ModalDialogHostObserver::OnHostDestroying); }

 private:
  // The page in the window it is seen in.
  gfx::Rect Page() const {
    gfx::Rect page = web_contents() ? web_contents()->GetContainerBounds() : gfx::Rect();
    if (widget_) {
      page.Offset(-widget_->GetClientAreaBoundsInScreen().OffsetFromOrigin());
    }
    return page;
  }

  base::WeakPtr<views::Widget> widget_;
  base::ObserverList<web_modal::ModalDialogHostObserver> observers_;
};

// Of the window `contents`' tab is in, null for a page that is no tab of the shell's.
CraView* ViewOf(content::WebContents* contents) {
  return contents ? CraView::Showing(contents) : nullptr;
}

}  // namespace

void InstallPagePlaces() {
  g_dialog_host = [](content::WebContents* contents) -> web_modal::WebContentsModalDialogHost* {
    CraView* view = ViewOf(contents);
    return view && view->GetWidget() ? PageDialogHost::For(contents, view->GetWidget()) : nullptr;
  };
  g_window_in_sight = [](gfx::NativeWindow window) {
    BrowserView* own = window ? BrowserView::GetBrowserViewForNativeWindow(window) : nullptr;
    CraView* view = own && !CraView::ForBrowser(own->browser()) ? CraView::ShowingFor(own->browser()) : nullptr;
    return view && view->GetWidget() ? view->GetWidget()->GetNativeWindow() : window;
  };
  cra::g_page_window_active = [](content::WebContents* contents) {
    CraView* view = ViewOf(contents);
    if (!view || !view->GetWidget()) {
      return -1;
    }
    return view->GetWidget()->IsActive() && contents->GetVisibility() == content::Visibility::VISIBLE ? 1 : 0;
  };
  cra::g_page_activation = [](content::WebContents* contents, bool by_page) {
    CraView* view = ViewOf(contents);
    if (!view) {
      return false;
    }
    view->Reveal(contents);
    // An extension's doesn't bring the window forward (GitHub #503); a page's own does, by Chrome.
    return !by_page;
  };
}

}  // namespace cra_desktop

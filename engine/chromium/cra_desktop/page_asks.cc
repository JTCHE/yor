#include "cra_desktop/page_asks.h"

#include <map>
#include <memory>
#include <string>
#include <utility>

#include "base/functional/callback.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/ui/passwords/bubble_controllers/save_update_bubble_controller.h"
#include "chrome/browser/ui/passwords/passwords_model_delegate.h"
#include "components/javascript_dialogs/tab_modal_dialog_view.h"
#include "components/password_manager/core/browser/password_form.h"
#include "components/password_manager/core/common/password_manager_ui.h"
#include "components/tabs/public/tab_interface.h"
#include "content/public/browser/visibility.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/page_ask_hook.h"
#include "cra_desktop/share_hook.h"
#include "cra_desktop/shell_library.h"
#include "url/origin.h"

namespace cra_desktop {
namespace {

using DialogReply = content::JavaScriptDialogManager::DialogClosedCallback;

// The shell's orders run on a later turn, so no answer comes before what it is for is kept.
int NextAsk() {
  static int last = 0;
  return ++last;
}

bool Tell(content::WebContents* contents, const char* what, base::DictValue told) {
  const std::string id = contents ? CraView::TabAnywhere(contents) : "";
  if (id.empty()) {
    return false;
  }
  told.Set("do", what);
  told.Set("id", id);
  return ShellLibrary::Get().Send(CraView::WindowOf(contents), base::WriteJson(told).value_or("{}"));
}

// MARK: alert(), confirm(), prompt()

// What Chrome's dialog view holds while the sheet is up. Chrome's manager keeps a weak view of it, and still takes it down for a
// navigation, DevTools and a page that closes.
class PageAsk : public javascript_dialogs::TabModalDialogView {
 public:
  PageAsk(int n, content::WebContents* contents, std::unique_ptr<tabs::ScopedTabModalUI> modal, const std::u16string& prompt, DialogReply reply)
      : n_(n), contents_(contents->GetWeakPtr()), modal_(std::move(modal)), prompt_(prompt), reply_(std::move(reply)) {}

  void Answer(bool accepted, const std::u16string& typed) {
    // Alive until it has replied: Chrome's manager answers the page only while it can see its view.
    const std::unique_ptr<PageAsk> me = Take();
    // Gone before the page runs on: it may ask again at once.
    modal_.reset();
    std::move(reply_).Run(accepted, accepted ? typed : std::u16string());
  }

  // javascript_dialogs::TabModalDialogView:
  void CloseDialogWithoutCallback() override {
    Tell(contents_.get(), "pageAskGone", base::DictValue().Set("n", n_));
    Take();
  }
  // Only DevTools asks, answering in the person's place: what the field opened with.
  std::u16string GetUserInput() override { return prompt_; }

  base::WeakPtr<TabModalDialogView> GetWeakPtr() { return weak_factory_.GetWeakPtr(); }

 private:
  std::unique_ptr<PageAsk> Take();

  const int n_;
  const base::WeakPtr<content::WebContents> contents_;
  std::unique_ptr<tabs::ScopedTabModalUI> modal_;
  const std::u16string prompt_;
  DialogReply reply_;
  base::WeakPtrFactory<TabModalDialogView> weak_factory_{this};
};

std::map<int, std::unique_ptr<PageAsk>>& PageAsks() {
  static base::NoDestructor<std::map<int, std::unique_ptr<PageAsk>>> asks;
  return *asks;
}

std::unique_ptr<PageAsk> PageAsk::Take() {
  const auto found = PageAsks().find(n_);
  std::unique_ptr<PageAsk> me = std::move(found->second);
  PageAsks().erase(found);
  return me;
}

// g_page_dialog. Null, and nothing taken: Chrome shows its own.
base::WeakPtr<javascript_dialogs::TabModalDialogView> AskForPage(content::WebContents* contents,
                                                                 const std::u16string& title,
                                                                 content::JavaScriptDialogType type,
                                                                 const std::u16string& message,
                                                                 const std::u16string& prompt,
                                                                 DialogReply& reply) {
  tabs::TabInterface* tab = contents ? tabs::TabInterface::MaybeGetFromContents(contents) : nullptr;
  if (!tab || !tab->CanShowModalUI()) {
    return nullptr;
  }
  const int n = NextAsk();
  if (!Tell(contents, "pageAsked",
            base::DictValue()
                .Set("n", n)
                .Set("x", static_cast<int>(type))
                .Set("title", base::UTF16ToUTF8(title))
                .Set("text", base::UTF16ToUTF8(message))
                .Set("url", base::UTF16ToUTF8(prompt)))) {
    return nullptr;
  }
  auto ask = std::make_unique<PageAsk>(n, contents, tab->ShowModalUI(), prompt, std::move(reply));
  base::WeakPtr<javascript_dialogs::TabModalDialogView> view = ask->GetWeakPtr();
  PageAsks()[n] = std::move(ask);
  return view;
}

// MARK: navigator.share

// Its panel is up over the page (Linux: Windows has its own).
class ShareAsk : public content::WebContentsObserver {
 public:
  ShareAsk(int n, content::WebContents* contents, base::OnceCallback<void(bool)> done) : content::WebContentsObserver(contents), n_(n), done_(std::move(done)) {}
  ~ShareAsk() override { Answer(false); }

  void Answer(bool shared) {
    if (done_) {
      std::move(done_).Run(shared);
    }
  }

 private:
  void PrimaryPageChanged(content::Page& page) override { Goes(); }
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus status) override { Goes(); }
  void WebContentsDestroyed() override { Goes(); }
  void Goes();

  const int n_;
  base::OnceCallback<void(bool)> done_;
};

std::map<int, std::unique_ptr<ShareAsk>>& ShareAsks() {
  static base::NoDestructor<std::map<int, std::unique_ptr<ShareAsk>>> asks;
  return *asks;
}

void ShareAsk::Goes() {
  Tell(web_contents(), "pageAskGone", base::DictValue().Set("n", n_));
  // This one ends here.
  ShareAsks().erase(n_);
}

// g_page_share.
void AskToShare(content::WebContents* contents, const std::string& title, const std::string& text, const GURL& url, base::OnceCallback<void(bool)> done) {
  std::string shared = text;
  if (url.is_valid()) {
    shared += (shared.empty() ? "" : "\n") + url.spec();
  }
  const url::Origin origin = contents->GetPrimaryMainFrame()->GetLastCommittedOrigin();
  const int n = NextAsk();
  // DesktopPageAsk.Kind.share: who asks, what is shared, and its title.
  if (!Tell(contents, "pageAsked",
            base::DictValue()
                .Set("n", n)
                .Set("x", 3)
                .Set("title", origin.opaque() ? std::string() : origin.host())
                .Set("text", shared.empty() ? title : shared)
                .Set("url", title))) {
    std::move(done).Run(false);
    return;
  }
  ShareAsks()[n] = std::make_unique<ShareAsk>(n, contents, std::move(done));
}

// MARK: "Save password?"

// The prompt Cra's sheet asks now: the controller Chrome's bubble would hold, made as the bubble shows and gone as it closes, which
// is how Chrome counts it.
class PasswordAsk : public content::WebContentsObserver {
 public:
  PasswordAsk(int n, content::WebContents* contents, base::WeakPtr<PasswordsModelDelegate> delegate, PasswordBubbleControllerBase::DisplayReason reason)
      : content::WebContentsObserver(contents), n(n), controller_(std::make_unique<SaveUpdateBubbleController>(std::move(delegate), reason)) {}

  void Answer(const std::string& answer) {
    if (answer == "save") {
      controller_->OnSaveClicked();
    } else if (answer == "notNow") {
      controller_->OnNotNowClicked();
    } else if (answer == "never") {
      controller_->OnNeverForThisSiteClicked();
    }
  }

  const int n;

 private:
  // The page went, and its prompt with it.
  void WebContentsDestroyed() override;

  std::unique_ptr<SaveUpdateBubbleController> controller_;
};

// The one prompt up, as Chrome has one bubble.
std::unique_ptr<PasswordAsk>& Asking() {
  static base::NoDestructor<std::unique_ptr<PasswordAsk>> asking;
  return *asking;
}

// g_password_prompt_closes: for one page, or whichever has one.
void ClosePasswordAsk(content::WebContents* contents) {
  if (!Asking() || (contents && Asking()->web_contents() != contents)) {
    return;
  }
  // Taken first: what its going makes Chrome do finds none up.
  std::unique_ptr<PasswordAsk> ask = std::move(Asking());
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "passwordAskGone").Set("n", ask->n)).value_or("{}"));
}

void PasswordAsk::WebContentsDestroyed() {
  ClosePasswordAsk(web_contents());
}

// g_password_prompt. Only a password that isn't saved yet: every other bubble stays Chrome's.
bool AskForPassword(content::WebContents* contents, bool user_action) {
  base::WeakPtr<PasswordsModelDelegate> delegate = PasswordsModelDelegateFromWebContents(contents);
  if (!delegate || delegate->GetState() != password_manager::ui::PENDING_PASSWORD_STATE) {
    return false;
  }
  ClosePasswordAsk(nullptr);
  const password_manager::PasswordForm& form = delegate->GetPendingPassword();
  const url::Origin origin = url::Origin::Create(form.url);
  const int n = NextAsk();
  if (!Tell(contents, "passwordAsked",
            base::DictValue()
                .Set("n", n)
                .Set("title", origin.opaque() ? std::string() : origin.host())
                .Set("text", base::UTF16ToUTF8(form.username_value)))) {
    return false;
  }
  Asking() = std::make_unique<PasswordAsk>(n, contents, std::move(delegate),
                                           user_action ? PasswordBubbleControllerBase::DisplayReason::kUserAction
                                                       : PasswordBubbleControllerBase::DisplayReason::kAutomatic);
  return true;
}

}  // namespace

void InstallPageAsks() {
  g_page_share = &AskToShare;
  g_page_dialog = &AskForPage;
  // Chrome lets only the front window's selected tab ask: here a page may show beside another, or in a window of another profile's.
  g_page_in_sight = [](content::WebContents* contents) {
    return contents->GetVisibility() == content::Visibility::VISIBLE && !CraView::TabAnywhere(contents).empty();
  };
  g_password_prompt = &AskForPassword;
  g_password_prompt_closes = &ClosePasswordAsk;
}

bool RunPageAnswer(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || (*verb != "answerPage" && *verb != "answerPassword")) {
    return false;
  }
  const int n = run.FindInt("n").value_or(0);
  const std::string* answer = run.FindString("text");
  if (*verb == "answerPassword") {
    if (Asking() && Asking()->n == n) {
      std::unique_ptr<PasswordAsk> ask = std::move(Asking());
      ask->Answer(answer ? *answer : "");
    }
    return true;
  }
  if (const auto found = ShareAsks().find(n); found != ShareAsks().end()) {
    const std::unique_ptr<ShareAsk> ask = std::move(found->second);
    ShareAsks().erase(found);
    ask->Answer(answer && *answer == "ok");
  } else if (const auto asked = PageAsks().find(n); asked != PageAsks().end()) {
    const std::string* typed = run.FindString("title");
    asked->second->Answer(answer && *answer == "ok", typed ? base::UTF8ToUTF16(*typed) : std::u16string());
  }
  return true;
}

}  // namespace cra_desktop

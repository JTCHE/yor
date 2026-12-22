#include "cra_desktop/page_tells.h"

#include <map>
#include <optional>
#include <utility>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/content_settings/host_content_settings_map_factory.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/external_protocol/external_protocol_handler.h"
#include "chrome/browser/profiles/profile.h"
#include "components/blocked_content/popup_blocker_tab_helper.h"
#include "components/content_settings/core/browser/host_content_settings_map.h"
#include "components/find_in_page/find_notification_details.h"
#include "components/find_in_page/find_result_observer.h"
#include "components/find_in_page/find_tab_helper.h"
#include "components/find_in_page/find_types.h"
#include "components/zoom/zoom_controller.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/weak_document_ptr.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/page_state.h"
#include "cra_desktop/privacy.h"
#include "cra_desktop/shell_library.h"
#include "url/gurl.h"
#include "url/origin.h"

namespace cra_desktop {
namespace {

bool Tell(content::WebContents* contents, const char* what, base::DictValue told) {
  const std::string id = contents ? CraView::TabAnywhere(contents) : "";
  if (id.empty()) {
    return false;
  }
  told.Set("do", what);
  told.Set("id", id);
  return ShellLibrary::Get().Send(CraView::WindowOf(contents), base::WriteJson(told).value_or("{}"));
}

// The pop-ups Chrome's blocker holds back on a page, the oldest first (patches/blocked-popups.patch).
void PopupsChanged(content::WebContents* contents) {
  auto* blocker = blocked_content::PopupBlockerTabHelper::FromWebContents(contents);
  if (!blocker) {
    return;
  }
  base::ListValue ids, urls;
  for (const auto& [id, url] : blocker->GetBlockedPopupRequests()) {
    ids.Append(id);
    urls.Append(url.spec());
  }
  const GURL& page = contents->GetLastCommittedURL();
  HostContentSettingsMap* settings = HostContentSettingsMapFactory::GetForProfile(contents->GetBrowserContext());
  const bool allowed = settings && settings->GetContentSetting(page, page, ContentSettingsType::POPUPS) == CONTENT_SETTING_ALLOW;
  Tell(contents, "pagePopups",
       base::DictValue().Set("on", allowed).Set("text", base::WriteJson(base::DictValue().Set("ids", std::move(ids)).Set("urls", std::move(urls))).value_or("{}")));
}

// The page that has the screen, the pointer or the keyboard: once none has, it is the one that let go.
bool TellTaken(content::WebContents* contents, int type, bool force, bool full) {
  static base::NoDestructor<base::WeakPtr<content::WebContents>> last;
  if (!contents) {
    if (*last && type == 0) {
      Tell(last->get(), "pageTook", base::DictValue().Set("n", 0));
      last->reset();
    }
    return false;
  }
  if (!Tell(contents, "pageTook", base::DictValue().Set("n", type).Set("on", force).Set("x", full ? 1 : 0))) {
    return false;
  }
  *last = contents->GetWeakPtr();
  return true;
}

// What the page's searches find, for as long as the page is there.
class Finds : public content::WebContentsUserData<Finds>, public find_in_page::FindResultObserver {
 public:
  ~Finds() override = default;

  void OnFindResultAvailable(content::WebContents* contents) override {
    const auto& found = find_in_page::FindTabHelper::FromWebContents(contents)->find_result();
    if (found.number_of_matches() < 0) {
      return;
    }
    Tell(contents, "findFound", base::DictValue().Set("n", found.number_of_matches()).Set("x", found.active_match_ordinal()).Set("on", found.final_update()));
  }
  void OnFindTabHelperDestroyed(find_in_page::FindTabHelper* helper) override { observation_.Reset(); }

 private:
  explicit Finds(content::WebContents* contents) : content::WebContentsUserData<Finds>(*contents) {
    observation_.Observe(find_in_page::FindTabHelper::FromWebContents(contents));
  }

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  base::ScopedObservation<find_in_page::FindTabHelper, find_in_page::FindResultObserver> observation_{this};
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(Finds);

std::string History(content::NavigationController& controller) {
  base::ListValue entries;
  for (int i = 0; i < controller.GetEntryCount(); ++i) {
    content::NavigationEntry* entry = controller.GetEntryAtIndex(i);
    entries.Append(base::DictValue()
                       .Set("id", entry->GetUniqueID())
                       .Set("url", entry->GetVirtualURL().spec())
                       .Set("title", base::UTF16ToUTF8(entry->GetTitle())));
  }
  return base::WriteJson(base::DictValue().Set("currentIndex", controller.GetCurrentEntryIndex()).Set("entries", std::move(entries))).value_or("{}");
}

// A program a page wants opened, until the person has said.
struct AppAsk {
  base::WeakPtr<content::WebContents> contents;
  GURL url;
  std::optional<url::Origin> origin;
  content::WeakDocumentPtr document;
};
std::map<int, AppAsk>& AppAsks() {
  static base::NoDestructor<std::map<int, AppAsk>> asks;
  return *asks;
}

// In place of Chrome's "Open <program>?". False: Chrome asks.
bool AskForApp(content::WebContents* contents, const GURL& url, const std::optional<url::Origin>& origin, content::WeakDocumentPtr document,
               const std::u16string& program) {
  static int last = 0;
  const int n = ++last;
  base::DictValue told;
  told.Set("n", n);
  told.Set("title", base::UTF16ToUTF8(program));
  // The scheme alone: the rest may hold a password or a token.
  told.Set("text", url.GetScheme());
  if (origin && !origin->opaque()) {
    told.Set("url", origin->Serialize());
    told.Set("on", ExternalProtocolHandler::MayRememberAllowDecisionsForThisOrigin(&*origin));
  }
  // The shell's orders run on a later turn, so no answer comes before this is kept.
  AppAsks()[n] = {contents->GetWeakPtr(), url, origin, document};
  if (Tell(contents, "appAsked", std::move(told))) {
    return true;
  }
  AppAsks().erase(n);
  return false;
}

}  // namespace

void InstallPageTells() {
  blocked_content::PopupBlockerTabHelper::SetCraListChangedCallback(base::BindRepeating(&PopupsChanged));
  g_is_page = [](content::WebContents* contents) { return !CraView::TabAnywhere(contents).empty(); };
  g_exclusive_access = &TellTaken;
  g_target_url = [](content::WebContents* source, const GURL& url) {
    if (!source || CraView::TabAnywhere(source).empty()) {
      return false;
    }
    Tell(source, "linkHover", base::DictValue().Set("url", url.spec()));
    return true;
  };
  g_open_app = &AskForApp;
  g_zoomed = &TellZoom;
  g_swipes_back = [](content::WebContents* contents, bool goes) { return Tell(contents, "swipesBack", base::DictValue().Set("on", goes)); };
}

bool RunPageOrder(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!contents || !verb) {
    return false;
  }
  const std::string* text = run.FindString("text");
  const int n = run.FindInt("n").value_or(0);
  auto* finder = find_in_page::FindTabHelper::FromWebContents(contents);
  if (*verb == "findText" && text) {
    if (finder) {
      Finds::CreateForWebContents(contents);
      finder->StartFinding(base::UTF8ToUTF16(*text), /*forward_direction=*/n == 1, /*case_sensitive=*/false, /*find_match=*/true);
    }
  } else if (*verb == "findStop") {
    if (finder) {
      finder->StopFinding(n == 1 ? find_in_page::SelectionAction::kKeep : find_in_page::SelectionAction::kClear);
    }
  } else if (*verb == "allowPopups") {
    const GURL& url = contents->GetLastCommittedURL();
    HostContentSettingsMap* settings = HostContentSettingsMapFactory::GetForProfile(contents->GetBrowserContext());
    if (settings && url.is_valid()) {
      settings->SetContentSettingDefaultScope(url, url, ContentSettingsType::POPUPS, n == 1 ? CONTENT_SETTING_ALLOW : CONTENT_SETTING_DEFAULT);
      PopupsChanged(contents);
    }
  } else if (*verb == "tellHistory") {
    Tell(contents, "pageHistory", base::DictValue().Set("text", History(contents->GetController())));
  } else if (*verb == "tellState") {
    // Once the shell is done with what asked.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([](base::WeakPtr<content::WebContents> page) {
      if (page) {
        Tell(page.get(), "pageState", PageState(page.get()));
      }
    }, contents->GetWeakPtr()));
  } else if (*verb == "goToEntry") {
    content::NavigationController& controller = contents->GetController();
    for (int i = 0; i < controller.GetEntryCount(); ++i) {
      if (controller.GetEntryAtIndex(i)->GetUniqueID() == n) {
        controller.GoToIndex(i);
        break;
      }
    }
  } else if (*verb == "showCertificate") {
    ShowCertificate(contents);
  } else if (*verb == "exitFullscreen") {
    contents->ExitFullscreen(/*will_cause_resize=*/true);
  } else if (*verb == "showSelection") {
    contents->CenterSelection();
  } else {
    return false;
  }
  return true;
}

void TellZoom(content::WebContents* contents) {
  if (auto* zoom = contents ? zoom::ZoomController::FromWebContents(contents) : nullptr) {
    Tell(contents, "pageZoomed", base::DictValue().Set("x", zoom->GetZoomLevel()));
  }
}

bool RunAppAnswer(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "answerApp") {
    return false;
  }
  const auto found = AppAsks().find(run.FindInt("n").value_or(0));
  if (found == AppAsks().end()) {
    return true;
  }
  AppAsk ask = std::move(found->second);
  AppAsks().erase(found);
  const std::string* answer = run.FindString("text");
  if (!ask.contents || !answer || *answer == "cancel") {
    return true;
  }
  if (*answer == "always" && ask.origin && ExternalProtocolHandler::MayRememberAllowDecisionsForThisOrigin(&*ask.origin)) {
    ExternalProtocolHandler::SetBlockState(ask.url.GetScheme(), *ask.origin, ExternalProtocolHandler::DONT_BLOCK,
                                           Profile::FromBrowserContext(ask.contents->GetBrowserContext()));
  }
  ExternalProtocolHandler::LaunchUrlWithoutSecurityCheck(ask.url, ask.contents.get(), ask.document);
  return true;
}

}  // namespace cra_desktop

#include "cra_desktop/downloads.h"

#include <array>
#include <map>
#include <string>
#include <utility>
#include <vector>

#include "base/files/file_path.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/string_util.h"
#include "base/values.h"
#include "build/build_config.h"
#include "chrome/browser/download/download_item_model.h"
#include "chrome/browser/platform_util.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/common/pref_names.h"
#include "components/download/public/common/download_item.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/download_item_utils.h"
#include "content/public/browser/download_manager.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/shell_library.h"
#include "net/base/filename_util.h"
#include "ui/base/clipboard/file_info.h"
#include "ui/base/clipboard/scoped_clipboard_writer.h"

#if BUILDFLAG(IS_WIN)
#include <windows.h>

#include <shellapi.h>
#include <shlwapi.h>
#endif

namespace cra_desktop {
namespace {

using download::DownloadItem;

const char* StateOf(const DownloadItem& item) {
  switch (item.GetState()) {
    case DownloadItem::COMPLETE:
      return "complete";
    case DownloadItem::CANCELLED:
      return "cancelled";
    case DownloadItem::INTERRUPTED:
      return "failed";
    default:
      return item.IsDangerous() ? "dangerous" : item.IsPaused() ? "paused" : "running";
  }
}

void Tell(Profile* profile, base::DictValue command) {
  ShellLibrary::Get().Send(CraView::AnyOf(profile), base::WriteJson(command).value_or("{}"));
}

// Windows would open `file` with the program that opens web pages (a picture or a PDF nothing else is set for): it stays here.
bool OpensInDefaultBrowser(const base::FilePath& file) {
#if BUILDFLAG(IS_WIN)
  const auto program = [](const std::wstring& what) {
    std::array<wchar_t, 2048> path = {};
    DWORD size = path.size();
    return SUCCEEDED(::AssocQueryStringW(ASSOCF_NONE, ASSOCSTR_EXECUTABLE, what.c_str(), L"open", path.data(), &size)) ? std::wstring(path.data())
                                                                                                                      : std::wstring();
  };
  const std::wstring kind = file.FinalExtension();
  const std::wstring own = kind.empty() ? kind : program(kind);
  return !own.empty() && base::EqualsCaseInsensitiveASCII(own, program(L"https"));
#else
  return false;
#endif
}

// Room for a profile's downloads between its first number and the next profile's.
constexpr int kNumbers = 10'000'000;

std::map<int, Downloads*>& Numbered() {
  static base::NoDestructor<std::map<int, Downloads*>> all;
  return *all;
}

int NextFirst() {
  static int next = 0;
  return kNumbers * next++;
}

}  // namespace

// static
std::shared_ptr<Downloads> Downloads::For(Profile* profile) {
  static base::NoDestructor<std::map<Profile*, std::weak_ptr<Downloads>>> all;
  std::shared_ptr<Downloads> one = (*all)[profile].lock();
  if (!one) {
    one = std::make_shared<Downloads>(profile);
    (*all)[profile] = one;
  }
  return one;
}

Downloads::Downloads(Profile* profile) : profile_(profile), first_(NextFirst()), notifier_(profile->GetDownloadManager(), this) {
  Numbered()[first_] = this;
  // Chrome's own card for a download hangs from its toolbar, which is hidden.
  profile->GetPrefs()->SetBoolean(prefs::kDownloadBubblePartialViewEnabled, false);
}

Downloads::~Downloads() {
  Numbered().erase(first_);
}

// static
bool Downloads::RunIn(Downloads& own, const std::string& verb, int n, const std::string* text) {
  const auto found = Numbered().find(n / kNumbers * kNumbers);
  return (text || found == Numbered().end() ? own : *found->second).Run(verb, n, text);
}

void Downloads::OnDownloadCreated(content::DownloadManager* manager, DownloadItem* item) {
  if (item->GetState() == DownloadItem::IN_PROGRESS && DownloadItemModel(item).ShouldShowInUi()) {
    running_.insert(item->GetId());
    // Thrown at the Library button of the window it was asked in, from the pointer. One Chrome brings back from before isn't.
    if (content::WebContents* contents = content::DownloadItemUtils::GetWebContents(item)) {
      CraView::TellDownloadStarted(contents);
    }
    OnDownloadUpdated(manager, item);
  }
}

void Downloads::OnDownloadUpdated(content::DownloadManager* manager, DownloadItem* item) {
  if (!running_.contains(item->GetId())) {
    return;
  }
  const std::string state = StateOf(*item);
  // A failed one may be resumed; the other two are over.
  if (state == "complete" || state == "cancelled") {
    running_.erase(item->GetId());
  }
  base::DictValue told;
  // A Little Window shows its own page's.
  if (content::WebContents* contents = content::DownloadItemUtils::GetWebContents(item)) {
    if (std::string page = CraView::TabAnywhere(contents); !page.empty()) {
      told.Set("id", page);
    }
  }
  Tell(profile_, std::move(told)
           .Set("do", "download")
           .Set("n", NumberOf(*item))
           .Set("state", state)
           .Set("title", item->GetFileNameToReportUser().AsUTF8Unsafe())
           .Set("path", PathToShell(item->GetTargetFilePath()))
           .Set("url", item->GetURL().spec())
           .Set("x", static_cast<double>(item->GetReceivedBytes()))
           .Set("y", static_cast<double>(item->GetTotalBytes())));
}

void Downloads::OnDownloadRemoved(content::DownloadManager* manager, DownloadItem* item) {
  running_.erase(item->GetId());
  Tell(profile_, base::DictValue().Set("do", "downloadRemoved").Set("n", NumberOf(*item)));
}

bool Downloads::Run(const std::string& verb, int n, const std::string* text) {
  if (text) {
    const base::FilePath file = PathFromShell(*text);
    if (verb == "openFile" && OpensInDefaultBrowser(file)) {
      Tell(profile_, base::DictValue().Set("do", "openTab").Set("url", net::FilePathToFileURL(file).spec()));
    } else if (verb == "openFile") {
      platform_util::OpenItem(profile_, file, platform_util::OPEN_FILE, base::DoNothing());
    } else if (verb == "showFile") {
      platform_util::ShowItemInFolder(profile_, file);
    } else if (verb == "copyFile") {
      ui::ScopedClipboardWriter(ui::ClipboardBuffer::kCopyPaste)
          .WriteFilenames(ui::FileInfosToURIList({ui::FileInfo(file, base::FilePath())}));
#if BUILDFLAG(IS_WIN)
    } else if (verb == "recycleFile") {
      std::wstring from = file.value() + L'\0';
      SHFILEOPSTRUCTW work = {.wFunc = FO_DELETE,
                              .pFrom = from.c_str(),
                              .fFlags = FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_SILENT | FOF_NOERRORUI};
      SHFileOperationW(&work);
#endif
    } else {
      return false;
    }
    return true;
  }
  if (verb != "pauseDownload" && verb != "resumeDownload" && verb != "cancelDownload" && verb != "keepDownload") {
    return false;
  }
  content::DownloadManager* manager = notifier_.GetManager();
  DownloadItem* item = manager ? manager->GetDownload(static_cast<uint32_t>(n - first_)) : nullptr;
  if (!item) {
    return true;
  }
  if (verb == "pauseDownload") {
    item->Pause();
  } else if (verb == "resumeDownload") {
    item->Resume(/*user_resume=*/true);
  } else if (verb == "cancelDownload") {
    item->Cancel(/*user_cancel=*/true);
  } else if (item->IsDangerous()) {
    item->ValidateDangerousDownload();
  }
  return true;
}

}  // namespace cra_desktop

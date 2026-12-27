#include "cra_desktop/history.h"

#include <algorithm>
#include <atomic>
#include <memory>
#include <utility>

#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/utf_string_conversions.h"
#include "base/supports_user_data.h"
#include "base/task/cancelable_task_tracker.h"
#include "base/time/time.h"
#include "chrome/browser/history/history_service_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "components/history/core/browser/history_backend.h"
#include "components/history/core/browser/history_database.h"
#include "components/history/core/browser/history_db_task.h"
#include "components/history/core/browser/history_service.h"
#include "components/history/core/browser/history_service_observer.h"
#include "components/history/core/browser/history_types.h"
#include "components/history/core/browser/url_row.h"
#include "components/keyed_service/core/service_access_type.h"
#include "components/query_parser/query_parser.h"
#include "cra_desktop/shell_library.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

// Each key starts a search; one that a newer search overtook before the history thread reached it skips the scan.
std::atomic<uint64_t> g_latest_search{0};

base::CancelableTaskTracker& Tracker() {
  static base::NoDestructor<base::CancelableTaskTracker> tracker;
  return *tracker;
}

// The matching addresses only: QueryHistory also reads every visit of every match.
class SearchTask : public history::HistoryDBTask {
 public:
  SearchTask(std::u16string text, size_t max_count, uint64_t search, base::OnceCallback<void(base::ListValue)> done)
      : text_(std::move(text)), max_count_(max_count), search_(search), done_(std::move(done)) {}

  bool RunOnDBThread(history::HistoryBackend* backend, history::HistoryDatabase* db) override {
    if (!db || search_ != g_latest_search.load()) {
      return true;
    }
    rows_ = db->GetTextMatchesWithAlgorithm(text_, query_parser::MatchingAlgorithm::ALWAYS_PREFIX_SEARCH);
    std::ranges::sort(rows_, std::greater(), &history::URLRow::last_visit);
    if (rows_.size() > max_count_) {
      rows_.resize(max_count_);
    }
    return true;
  }

  void DoneRunOnMainThread() override {
    base::ListValue out;
    for (const history::URLRow& row : rows_) {
      out.Append(base::DictValue()
                     .Set("url", row.url().spec())
                     .Set("title", base::UTF16ToUTF8(row.title()))
                     .Set("visitCount", row.visit_count())
                     .Set("typedCount", row.typed_count())
                     .Set("lastVisit", row.last_visit().InSecondsFSinceUnixEpoch()));
    }
    std::move(done_).Run(std::move(out));
  }

 private:
  const std::u16string text_;
  const size_t max_count_;
  const uint64_t search_;
  base::OnceCallback<void(base::ListValue)> done_;
  history::URLRows rows_;
};

constexpr char kDeletionsKey[] = "cra_desktop_history_deletions";

class Deletions : public base::SupportsUserData::Data, public history::HistoryServiceObserver {
 public:
  Deletions(history::HistoryService* service, std::string folder) : folder_(std::move(folder)) { watch_.Observe(service); }

  void OnHistoryDeletions(history::HistoryService*, const history::DeletionInfo& info) override {
    if (info.is_from_expiration()) {
      return;
    }
    auto told = base::DictValue().Set("do", "historyDeleted").Set("profile", folder_);
    const history::DeletionTimeRange& range = info.time_range();
    const bool timed = range.IsValid() && !info.restrict_urls();
    if (info.IsAllHistory()) {
      told.Set("title", "all");
    } else if (timed && !range.begin().is_null() && (range.end().is_null() || range.end() >= base::Time::Now())) {
      told.Set("title", "since");
      told.Set("x", range.begin().InSecondsFSinceUnixEpoch());
    } else if (timed && range.begin().is_null() && !range.end().is_null()) {
      told.Set("title", "before");
      told.Set("x", range.end().InSecondsFSinceUnixEpoch());
    } else {
      std::string pages;
      for (const history::URLRow& row : info.deleted_rows()) {
        pages += row.url().spec() + "\n";
      }
      if (pages.empty()) {
        return;
      }
      told.Set("title", "pages");
      told.Set("text", pages);
    }
    ShellLibrary::Get().Send("", base::WriteJson(told).value_or("{}"));
  }
  void HistoryServiceBeingDeleted(history::HistoryService*) override { watch_.Reset(); }

 private:
  const std::string folder_;
  base::ScopedObservation<history::HistoryService, history::HistoryServiceObserver> watch_{this};
};

}  // namespace

void WatchHistoryDeletions(Profile* profile) {
  history::HistoryService* service = profile->IsRegularProfile() ? HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS) : nullptr;
  if (service && !profile->GetUserData(kDeletionsKey)) {
    profile->SetUserData(kDeletionsKey, std::make_unique<Deletions>(service, profile->GetBaseName().AsUTF8Unsafe()));
  }
}

void SearchHistory(Profile* profile, const std::string& text, int max_count, base::OnceCallback<void(base::ListValue)> done) {
  history::HistoryService* service = HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  std::u16string query = base::UTF8ToUTF16(text);
  if (!service || query.empty() || max_count <= 0) {
    std::move(done).Run({});
    return;
  }
  const uint64_t search = ++g_latest_search;
  service->ScheduleDBTask(FROM_HERE,
                          std::make_unique<SearchTask>(std::move(query), static_cast<size_t>(max_count), search, std::move(done)),
                          &Tracker());
}

void DeleteHistoryURL(Profile* profile, const std::string& url) {
  history::HistoryService* service = HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  if (const GURL page(url); service && page.is_valid()) {
    service->DeleteURLs({page});
  }
}

}  // namespace cra_desktop

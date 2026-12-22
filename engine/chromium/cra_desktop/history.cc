#include "cra_desktop/history.h"

#include <algorithm>
#include <atomic>
#include <memory>
#include <utility>

#include "base/location.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/cancelable_task_tracker.h"
#include "chrome/browser/history/history_service_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "components/history/core/browser/history_backend.h"
#include "components/history/core/browser/history_database.h"
#include "components/history/core/browser/history_db_task.h"
#include "components/history/core/browser/history_service.h"
#include "components/history/core/browser/url_row.h"
#include "components/keyed_service/core/service_access_type.h"
#include "components/query_parser/query_parser.h"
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

}  // namespace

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

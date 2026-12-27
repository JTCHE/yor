#include "cra_desktop/import.h"

#include <algorithm>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include "base/barrier_callback.h"
#include "base/files/file_util.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/ref_counted_memory.h"
#include "base/no_destructor.h"
#include "base/strings/strcat.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/cancelable_task_tracker.h"
#include "base/task/thread_pool.h"
#include "chrome/browser/history/history_service_factory.h"
#include "chrome/browser/password_manager/factories/profile_password_store_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "components/history/core/browser/history_backend.h"
#include "components/history/core/browser/history_database.h"
#include "components/history/core/browser/history_db_task.h"
#include "components/history/core/browser/history_service.h"
#include "components/history/core/browser/url_row.h"
#include "components/keyed_service/core/service_access_type.h"
#include "components/password_manager/core/browser/password_form.h"
#include "components/password_manager/core/browser/password_string.h"
#include "components/password_manager/core/browser/password_store/password_store_interface.h"
#include "components/password_manager/core/browser/password_store/stored_credential.h"
#include "content/public/browser/storage_partition.h"
#include "cra_desktop/page_icons.h"
#include "cra_desktop/shell_library.h"
#include "net/cookies/canonical_cookie.h"
#include "net/cookies/cookie_options.h"
#include "net/cookies/cookie_util.h"
#include "services/network/public/mojom/cookie_manager.mojom.h"
#include "sql/database.h"
#include "sql/statement.h"
#include "ui/base/page_transition_types.h"
#include "ui/gfx/geometry/size.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

void Answer(base::DictValue answer) {
  ShellLibrary::Get().Send("", base::WriteJson(answer).value_or(""));
}

// Chromium's time as the other browser wrote it: microseconds since 1601. The shell's JSON holds it as a number past an int's.
base::Time TimeFrom(const base::DictValue& row, const char* key) {
  const double micros = row.FindDouble(key).value_or(0);
  return micros > 0 ? base::Time::FromDeltaSinceWindowsEpoch(base::Microseconds(micros)) : base::Time();
}

std::string TextFrom(const base::DictValue& row, const char* key) {
  const std::string* found = row.FindString(key);
  return found ? *found : std::string();
}

// MARK: Icons

// Each page's, in whatever format the other browser had it.
std::vector<std::pair<GURL, std::string>> ReadIcons(std::vector<std::pair<std::string, std::string>> files) {
  std::vector<std::pair<GURL, std::string>> out;
  for (const auto& [page, path] : files) {
    std::string bytes;
    if (const GURL url(page); url.is_valid() && base::ReadFileToStringWithMaxSize(PathFromShell(path), &bytes, 1 << 20)) {
      out.emplace_back(url, std::move(bytes));
    }
  }
  return out;
}

void TakeIcons(base::WeakPtr<Profile> profile, std::vector<std::pair<GURL, std::string>> icons) {
  const auto all = base::BarrierCallback<std::string>(icons.size(), base::BindOnce([](std::vector<std::string> pages) {
                                                        std::erase(pages, "");
                                                        if (!pages.empty()) {
                                                          TellTaken(base::JoinString(pages, "\n"));
                                                        }
                                                      }));
  for (auto& [page, bytes] : icons) {
    DrawIcon(std::move(bytes), base::BindOnce(
                                   [](base::WeakPtr<Profile> profile, const GURL& page, base::OnceCallback<void(std::string)> done, std::string png, gfx::Size size) {
                                     const bool drawn = !png.empty();
                                     if (drawn) {
                                       // The page's own icon takes its place on the first visit.
                                       KeepIcon(profile.get(), page, page.Resolve("/favicon.ico"), std::move(png), size);
                                     }
                                     std::move(done).Run(drawn ? page.spec() : "");
                                   },
                                   profile, page, all));
  }
}

// MARK: Passwords and cookies

std::unique_ptr<net::CanonicalCookie> ReadCookie(const base::DictValue& row) {
  const std::string host = TextFrom(row, "host");
  const bool secure = row.FindBool("secure").value_or(false);
  const bool domain = base::StartsWith(host, ".");
  const std::string path = TextFrom(row, "path");
  const GURL url(base::StrCat({secure ? "https://" : "http://", domain ? host.substr(1) : host, "/"}));
  if (!url.is_valid() || host.empty()) {
    return nullptr;
  }
  net::CookieSameSite same_site = net::CookieSameSite::UNSPECIFIED;
  switch (row.FindInt("sameSite").value_or(-1)) {
    case 0:
      same_site = net::CookieSameSite::NO_RESTRICTION;
      break;
    case 1:
      same_site = net::CookieSameSite::LAX_MODE;
      break;
    case 2:
      same_site = net::CookieSameSite::STRICT_MODE;
      break;
  }
  // Made now: Chromium ends a cookie 400 days after its making, and one a site has kept renewing is older than that.
  const base::Time now = base::Time::Now();
  return net::CanonicalCookie::CreateSanitizedCookie(url, TextFrom(row, "name"), TextFrom(row, "value"), domain ? host : std::string(),
                                                     path.empty() ? "/" : path, now, TimeFrom(row, "expires"), now, secure, row.FindBool("httpOnly").value_or(false), same_site, net::COOKIE_PRIORITY_DEFAULT,
                                                     /*partition_key=*/std::nullopt, /*status=*/nullptr);
}

void TakeCredentials(Profile* profile, const std::string& id, const base::DictValue& told) {
  std::vector<std::unique_ptr<net::CanonicalCookie>> cookies;
  if (const base::ListValue* rows = told.FindList("cookies")) {
    for (const base::Value& row : *rows) {
      if (std::unique_ptr<net::CanonicalCookie> cookie = row.is_dict() ? ReadCookie(row.GetDict()) : nullptr) {
        cookies.push_back(std::move(cookie));
      }
    }
  }
  std::vector<password_manager::StoredCredential> logins;
  if (const base::ListValue* rows = told.FindList("logins")) {
    for (const base::Value& value : *rows) {
      const base::DictValue* row = value.GetIfDict();
      const GURL url(row ? TextFrom(*row, "originURL") : "");
      if (!url.is_valid()) {
        continue;
      }
      password_manager::StoredCredential form;
      form.url = url;
      form.action = GURL(TextFrom(*row, "actionURL"));
      form.signon_realm = TextFrom(*row, "signonRealm");
      form.scheme = static_cast<password_manager::PasswordForm::Scheme>(std::clamp(row->FindInt("scheme").value_or(0), 0, 4));
      form.username_element = base::UTF8ToUTF16(TextFrom(*row, "usernameElement"));
      form.username_value = base::UTF8ToUTF16(TextFrom(*row, "username"));
      form.password_element = base::UTF8ToUTF16(TextFrom(*row, "passwordElement"));
      form.password_value = password_manager::PasswordString(base::UTF8ToUTF16(TextFrom(*row, "password")));
      form.date_created = TimeFrom(*row, "created");
      form.type = password_manager::PasswordForm::Type::kImported;
      form.in_store = password_manager::PasswordForm::Store::kProfileStore;
      logins.push_back(std::move(form));
    }
  }
  scoped_refptr<password_manager::PasswordStoreInterface> store =
      ProfilePasswordStoreFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  const bool nowhere = !logins.empty() && !store;
  // One answer for each cookie, and one for the passwords.
  const auto done = base::BarrierCallback<bool>(
      cookies.size() + 1, base::BindOnce(
                              [](std::string id, std::vector<bool> taken) {
                                // A cookie the store refuses is one Chrome refuses too; none at all of them isn't right.
                                const bool any = std::ranges::count(taken, true) > 0;
                                Answer(base::DictValue().Set("do", "credentialsTaken").Set("id", id).Set("on", any));
                              },
                              id));
  network::mojom::CookieManager* manager = profile->GetDefaultStoragePartition()->GetCookieManagerForBrowserProcess();
  net::CookieOptions options;
  options.set_include_httponly();
  options.set_same_site_cookie_context(net::CookieOptions::SameSiteCookieContext::MakeInclusiveForSet());
  for (const auto& cookie : cookies) {
    manager->SetCanonicalCookie(*cookie, net::cookie_util::SimulatedCookieSource(*cookie, cookie->SecureAttribute() ? "https" : "http"), options,
                                base::BindOnce([](base::RepeatingCallback<void(bool)> done, net::CookieAccessResult result) { done.Run(result.status.IsInclude()); }, done));
  }
  // In the file before the next quit.
  manager->FlushCookieStore(base::DoNothing());
  if (logins.empty() || nowhere) {
    done.Run(!nowhere && !cookies.empty());
  } else {
    store->AddLogins(std::move(logins), base::BindOnce(done, true));
  }
}

// MARK: History

// The Mac's (engine/chromium/cra/history.mm). Runs on the history thread: one batch of the other browser's rows per turn, then it
// gives the thread back, so a search typed meanwhile doesn't wait.
class ImportTask : public history::HistoryDBTask {
 public:
  static constexpr int kBatch = 500;

  ImportTask(base::FilePath database, std::string query, base::OnceCallback<void(int)> done)
      : database_(std::move(database)), query_(std::move(query)), done_(std::move(done)) {}

  bool RunOnDBThread(history::HistoryBackend* backend, history::HistoryDatabase* db) override {
    if (!db) {
      added_ = -1;
      return true;
    }
    if (!source_) {
      source_ = std::make_unique<sql::Database>(sql::DatabaseOptions().set_read_only(true).set_exclusive_locking(false), sql::Database::Tag("FirefoxImporter"));
      if (!source_->Open(database_)) {
        added_ = -1;
        return true;
      }
      rows_ = std::make_unique<sql::Statement>(source_->GetUniqueStatement(query_));
      if (!rows_->is_valid()) {
        added_ = -1;
        return true;
      }
    }
    for (int i = 0; i < kBatch; ++i) {
      if (!rows_->Step()) {
        return true;
      }
      const GURL url(rows_->ColumnStringView(0));
      const int64_t last = rows_->ColumnInt64(4);
      history::URLRow known;
      if (!url.is_valid() || !url.SchemeIsHTTPOrHTTPS() || last <= 0 || db->GetRowForURL(url, &known)) {
        continue;
      }
      const base::Time visited = base::Time::FromDeltaSinceWindowsEpoch(base::Microseconds(last));
      history::URLRow row(url);
      row.set_title(rows_->ColumnString16(1));
      row.set_visit_count(std::max(1, rows_->ColumnInt(2)));
      row.set_typed_count(std::max(0, rows_->ColumnInt(3)));
      row.set_last_visit(visited);
      const history::URLID id = db->AddURL(row);
      if (!id) {
        continue;
      }
      // One visit at the last visit, as Chrome's own importers make (HistoryBackend::AddPagesWithDetails).
      history::VisitRow visit(id, visited, /*arg_referring_visit=*/0,
                              ui::PageTransitionFromInt(ui::PAGE_TRANSITION_LINK | ui::PAGE_TRANSITION_CHAIN_START | ui::PAGE_TRANSITION_CHAIN_END),
                              /*arg_segment_id=*/0, /*arg_incremented_omnibox_typed_score=*/false, /*arg_opener_visit=*/0);
      visit.source = history::SOURCE_FIREFOX_IMPORTED;
      db->AddVisit(&visit);
      ++added_;
    }
    return false;
  }

  void DoneRunOnMainThread() override {
    // Not before the file is let go: the shell removes it.
    rows_.reset();
    source_.reset();
    std::move(done_).Run(added_);
  }

 private:
  const base::FilePath database_;
  const std::string query_;
  base::OnceCallback<void(int)> done_;
  std::unique_ptr<sql::Database> source_;
  std::unique_ptr<sql::Statement> rows_;
  int added_ = 0;
};

void TakeHistory(Profile* profile, const base::DictValue& told) {
  const auto answer = [](int added) { Answer(base::DictValue().Set("do", "historyTaken").Set("n", added)); };
  history::HistoryService* service = HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  if (!service) {
    answer(-2);
    return;
  }
  static base::NoDestructor<base::CancelableTaskTracker> tracker;
  service->ScheduleDBTask(FROM_HERE,
                          std::make_unique<ImportTask>(PathFromShell(TextFrom(told, "path")), TextFrom(told, "query"),
                                                       base::BindOnce(
                                                           [](base::WeakPtr<Profile> profile, decltype(answer) answer, int added) {
                                                             history::HistoryService* service =
                                                                 profile && added > 0 ? HistoryServiceFactory::GetForProfile(profile.get(), ServiceAccessType::EXPLICIT_ACCESS) : nullptr;
                                                             if (service) {
                                                               // The rows are in the history's open transaction: this only schedules its commit.
                                                               service->AddPagesWithDetails({}, history::SOURCE_FIREFOX_IMPORTED);
                                                             }
                                                             answer(added);
                                                           },
                                                           profile->GetWeakPtr(), answer)),
                          tracker.get());
}

}  // namespace

bool RunImport(Profile* profile, const base::DictValue& run) {
  const std::string verb = TextFrom(run, "do");
  if (verb != "importIcons" && verb != "importCredentials" && verb != "importHistory") {
    return false;
  }
  const std::optional<base::DictValue> told = base::JSONReader::ReadDict(TextFrom(run, "text"), base::JSON_PARSE_RFC);
  if (!profile || !told) {
    if (verb == "importHistory") {
      Answer(base::DictValue().Set("do", "historyTaken").Set("n", -2));
    } else if (verb == "importCredentials") {
      Answer(base::DictValue().Set("do", "credentialsTaken").Set("id", TextFrom(run, "id")).Set("on", false));
    }
    return true;
  }
  if (verb == "importIcons") {
    std::vector<std::pair<std::string, std::string>> files;
    for (const auto [page, path] : *told) {
      if (path.is_string()) {
        files.emplace_back(page, path.GetString());
      }
    }
    base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::MayBlock()}, base::BindOnce(&ReadIcons, std::move(files)),
                                                 base::BindOnce(&TakeIcons, profile->GetWeakPtr()));
  } else if (verb == "importCredentials") {
    TakeCredentials(profile, TextFrom(run, "id"), *told);
  } else {
    TakeHistory(profile, *told);
  }
  return true;
}

}  // namespace cra_desktop

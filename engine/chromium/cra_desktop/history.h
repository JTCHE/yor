// The profile's Chromium history searched for the command bar, as engine/chromium/cra/history.mm does on the Mac.
#ifndef CRA_DESKTOP_HISTORY_H_
#define CRA_DESKTOP_HISTORY_H_

#include <string>

#include "base/functional/callback.h"
#include "base/values.h"

class Profile;

namespace cra_desktop {

// Every page whose title or address has a word starting with each word of `text`, the last visited first, at most
// `max_count`, as rows of url, title, visitCount, typedCount and lastVisit (seconds since 1970).
void SearchHistory(Profile* profile, const std::string& text, int max_count, base::OnceCallback<void(base::ListValue)> done);

// Deletes the page's every visit.
void DeleteHistoryURL(Profile* profile, const std::string& url);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_HISTORY_H_

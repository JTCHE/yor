#include "cra_desktop/page_state.h"

#include <algorithm>
#include <limits>
#include <memory>
#include <vector>

#include "base/base64.h"
#include "base/containers/span.h"
#include "base/pickle.h"
#include "components/sessions/content/content_serialized_navigation_builder.h"
#include "components/sessions/core/serialized_navigation_entry.h"
#include "components/sessions/core/session_constants.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/restore_type.h"
#include "content/public/browser/web_contents.h"
#include "url/gurl.h"

namespace cra_desktop {

namespace {

// As a session command's (page_protocol.mm).
constexpr size_t kMaxEntrySize = std::numeric_limits<uint16_t>::max() - 1024;

}  // namespace

base::DictValue PageState(content::WebContents* contents) {
  content::NavigationController& controller = contents->GetController();
  const int current = controller.GetLastCommittedEntryIndex();
  content::NavigationEntry* committed = controller.GetLastCommittedEntry();
  std::vector<sessions::SerializedNavigationEntry> navigations;
  int index = 0;
  if (current >= 0 && committed && !committed->IsInitialEntry()) {
    const int first = std::max(current - sessions::gMaxPersistNavigationCount, 0);
    const int last = std::min(current + sessions::gMaxPersistNavigationCount, controller.GetEntryCount() - 1);
    for (int i = first; i <= last; ++i) {
      content::NavigationEntry* entry = controller.GetEntryAtIndex(i);
      if (!entry || entry->IsInitialEntry()) {
        continue;
      }
      if (i == current) {
        index = static_cast<int>(navigations.size());
      }
      navigations.push_back(sessions::ContentSerializedNavigationBuilder::FromNavigationEntry(i, entry));
    }
  }
  if (navigations.empty()) {
    return base::DictValue().Set("text", "").Set("n", 0).Set("url", "");
  }
  base::Pickle pickle;
  pickle.WriteInt(static_cast<int>(navigations.size()));
  for (const sessions::SerializedNavigationEntry& navigation : navigations) {
    navigation.WriteToPickle(static_cast<int>(kMaxEntrySize), &pickle);
  }
  return base::DictValue().Set("text", base::Base64Encode(pickle.AsBytes())).Set("n", index).Set("url", navigations[index].virtual_url().spec());
}

bool RestorePageState(content::WebContents* contents, const std::string& text, int n) {
  std::string bytes;
  if (!base::Base64Decode(text, &bytes)) {
    return false;
  }
  base::Pickle pickle = base::Pickle::WithUnownedBuffer(base::as_byte_span(bytes));
  base::PickleIterator iterator(pickle);
  int count = 0;
  if (!iterator.ReadInt(&count) || count <= 0 || count > 2 * sessions::gMaxPersistNavigationCount + 1 || n < 0 || n >= count) {
    return false;
  }
  std::vector<sessions::SerializedNavigationEntry> navigations(count);
  for (int i = 0; i < count; ++i) {
    if (!navigations[i].ReadFromPickle(&iterator)) {
      return false;
    }
    navigations[i].set_index(i);
  }
  content::NavigationController& controller = contents->GetController();
  content::NavigationEntry* committed = controller.GetLastCommittedEntry();
  if (controller.GetEntryCount() > 1 || controller.GetPendingEntry() || (committed && !committed->IsInitialEntry())) {
    return false;
  }
  std::vector<std::unique_ptr<content::NavigationEntry>> entries =
      sessions::ContentSerializedNavigationBuilder::ToNavigationEntries(navigations, contents->GetBrowserContext());
  controller.Restore(n, content::RestoreType::kRestored, &entries);
  controller.LoadIfNecessary();
  return true;
}

}  // namespace cra_desktop

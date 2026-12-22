// The profile's downloads: each change told to the shell, which lists them (desktop/shell/Shell+Downloads.swift), and what
// the shell wants done to one or to its file.
#ifndef CRA_DESKTOP_DOWNLOADS_H_
#define CRA_DESKTOP_DOWNLOADS_H_

#include <memory>
#include <set>
#include <string>

#include "base/memory/raw_ptr.h"
#include "components/download/content/public/all_download_item_notifier.h"

class Profile;

namespace cra_desktop {

class Downloads : public download::AllDownloadItemNotifier::Observer {
 public:
  // The profile's one, for each of its windows.
  static std::shared_ptr<Downloads> For(Profile* profile);
  explicit Downloads(Profile* profile);
  ~Downloads() override;

  // One of the shell's orders on download `n` or the file `text`. False for any other order.
  bool Run(const std::string& verb, int n, const std::string* text);

  void OnDownloadCreated(content::DownloadManager* manager, download::DownloadItem* item) override;
  void OnDownloadUpdated(content::DownloadManager* manager, download::DownloadItem* item) override;
  void OnDownloadRemoved(content::DownloadManager* manager, download::DownloadItem* item) override;

 private:
  const raw_ptr<Profile> profile_;
  // Those still told: Chrome lists its history's as well, which the shell keeps itself.
  std::set<uint32_t> running_;
  download::AllDownloadItemNotifier notifier_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DOWNLOADS_H_

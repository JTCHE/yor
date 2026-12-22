#include "cra_desktop/default_browser.h"

#include <string>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/scoped_refptr.h"
#include "build/build_config.h"
#include "chrome/browser/platform_util.h"
#include "chrome/browser/shell_integration.h"
#include "cra_desktop/shell_library.h"
#include "url/gurl.h"

namespace cra_desktop {

bool RunDefaultBrowser(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "defaultBrowser") {
    return false;
  }
  const int n = run.FindInt("n").value_or(0);
#if BUILDFLAG(IS_WIN)
  // Only the person can give the links to another browser.
  if (n == 2) {
    platform_util::OpenExternal(GURL("ms-settings:defaultapps"));
    return true;
  }
#endif
  const bool set = n == 1;
  auto answer = base::BindOnce(
      [](bool set, shell_integration::DefaultWebClientState state) {
        const bool is = state == shell_integration::IS_DEFAULT;
        if (set && !is) {
          LOG(WARNING) << "Cra: not made the default browser";
        }
        ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "defaultBrowser").Set("on", is)).value_or(""));
      },
      set);
  auto worker = base::MakeRefCounted<shell_integration::DefaultBrowserWorker>();
  if (set) {
    worker->StartSetAsDefault(std::move(answer));
  } else {
    worker->StartCheckIsDefault(std::move(answer));
  }
  return true;
}

}  // namespace cra_desktop

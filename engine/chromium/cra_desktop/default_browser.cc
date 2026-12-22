#include "cra_desktop/default_browser.h"

#include <string>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/scoped_refptr.h"
#include "chrome/browser/shell_integration.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {

bool RunDefaultBrowser(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "defaultBrowser") {
    return false;
  }
  const bool set = run.FindInt("n").value_or(0) == 1;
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

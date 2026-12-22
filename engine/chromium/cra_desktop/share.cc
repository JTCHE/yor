#include "cra_desktop/share.h"

#include <memory>
#include <utility>

#include "base/functional/bind.h"
#include "base/logging.h"
#include "build/build_config.h"
#include "content/public/browser/web_contents.h"
#include "url/gurl.h"

#if BUILDFLAG(IS_WIN)
#include "chrome/browser/webshare/win/share_operation.h"
#include "third_party/blink/public/mojom/webshare/webshare.mojom.h"
#endif

namespace cra_desktop {

void SharePage(content::WebContents* contents, const std::string& title, const GURL& url) {
#if BUILDFLAG(IS_WIN)
  if (!contents || !url.is_valid()) {
    return;
  }
  // What navigator.share opens. It goes with its answer.
  auto operation = std::make_unique<webshare::ShareOperation>(title, /*text=*/"", url, contents);
  webshare::ShareOperation* runs = operation.get();
  runs->Run({}, base::BindOnce(
                    [](std::unique_ptr<webshare::ShareOperation> operation, blink::mojom::ShareError error) {
                      if (error != blink::mojom::ShareError::OK && error != blink::mojom::ShareError::CANCELED) {
                        LOG(WARNING) << "Cra: Windows could not share the page";
                      }
                    },
                    std::move(operation)));
#else
  LOG(WARNING) << "Cra: no share panel here";
#endif
}

}  // namespace cra_desktop

// Library ▸ Media's pictures and videos, for the interface alone: small ones at chrome://cra/media/thumb.png?…, and the files
// themselves at cra-media:file?… (both as ReadMedia has them, decisions.h). Only what is in the folders the person ticked.
#ifndef CRA_DESKTOP_MEDIA_H_
#define CRA_DESKTOP_MEDIA_H_

#include <map>
#include <optional>
#include <string>

#include "base/functional/callback.h"
#include "base/memory/ref_counted_memory.h"
#include "base/memory/scoped_refptr.h"
#include "base/values.h"
#include "mojo/public/cpp/bindings/pending_remote.h"

namespace network::mojom {
class URLLoaderFactory;
}
namespace url {
class Origin;
}

namespace cra_desktop {

inline constexpr char kMediaScheme[] = "cra-media";

// The shell's {"do":"mediaFolders","text":a JSON array of paths}: those shown, none with Media off. False for another order.
bool RunMedia(const base::DictValue& run);

// The picture small, as a PNG; null when it can't be.
void MediaThumbnail(const std::string& address, base::OnceCallback<void(scoped_refptr<base::RefCountedMemory>)> done);

// Gives a document of the interface, and no other, the way to the files: in pieces, as a video asks for them.
void AddMediaFactory(const std::optional<url::Origin>& document,
                     std::map<std::string, mojo::PendingRemote<network::mojom::URLLoaderFactory>>* factories);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_MEDIA_H_

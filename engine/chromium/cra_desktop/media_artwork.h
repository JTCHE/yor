// The picture of what a page plays, for the player with artwork: the Mac's NowPlayingArtwork.
#ifndef CRA_DESKTOP_MEDIA_ARTWORK_H_
#define CRA_DESKTOP_MEDIA_ARTWORK_H_

#include <string>

#include "base/functional/callback.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// Through the page's own network, without its cookies. `done` has it small, as a data: address; empty when there is none.
void LoadArtwork(content::WebContents* contents, const std::string& address, base::OnceCallback<void(std::string)> done);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_MEDIA_ARTWORK_H_

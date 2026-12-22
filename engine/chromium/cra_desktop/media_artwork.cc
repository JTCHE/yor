#include "cra_desktop/media_artwork.h"

#include <algorithm>
#include <cstdint>
#include <optional>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/strings/strcat.h"
#include "content/public/browser/web_contents.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/gfx/codec/jpeg_codec.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

// It is drawn 48 wide: DesktopIsland.pixels.
constexpr int kPixels = 112;

std::string Address(const SkBitmap& bitmap) {
  const bool opaque = bitmap.isOpaque();
  const std::optional<std::vector<uint8_t>> bytes =
      opaque ? gfx::JPEGCodec::Encode(bitmap, /*quality=*/90) : gfx::PNGCodec::EncodeBGRASkBitmap(bitmap, /*discard_transparency=*/false);
  return bytes ? base::StrCat({opaque ? "data:image/jpeg;base64," : "data:image/png;base64,", base::Base64Encode(*bytes)}) : std::string();
}

}  // namespace

void LoadArtwork(content::WebContents* contents, const std::string& address, base::OnceCallback<void(std::string)> done) {
  const GURL url(address);
  if (!url.is_valid() || !(url.SchemeIsHTTPOrHTTPS() || url.SchemeIs(url::kDataScheme))) {
    std::move(done).Run("");
    return;
  }
  // As a site's icon: no cookies go with it, and none are kept.
  contents->DownloadImage(url, /*is_favicon=*/true, /*preferred_size=*/gfx::Size(kPixels, kPixels), /*max_bitmap_size=*/kPixels, /*bypass_cache=*/false,
                          base::BindOnce(
                              [](decltype(done) done, int, int, const GURL&, const std::vector<SkBitmap>& drawn, const std::vector<gfx::Size>&) {
                                const auto widest = std::ranges::max_element(drawn, {}, &SkBitmap::width);
                                std::move(done).Run(widest == drawn.end() || widest->drawsNothing() ? std::string() : Address(*widest));
                              },
                              std::move(done)));
}

}  // namespace cra_desktop

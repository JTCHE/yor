#ifndef CHROME_BROWSER_CRA_DESKTOP_CAPTURE_H_
#define CHROME_BROWSER_CRA_DESKTOP_CAPTURE_H_

#include <string>

#include "base/memory/ref_counted_memory.h"
#include "base/memory/scoped_refptr.h"
#include "base/values.h"
#include "ui/gfx/native_ui_types.h"

class Profile;
namespace content {
class WebContents;
}

namespace cra_desktop {

// Pictures of pages, as PNGs, each under the number the shell gave it until it is dropped.
//
// Runs the shell's orders on them; false for any other: capturePage (`title` "view", what the page `id` shows, or "full", all of
// it), which the shell is told of as "captured" with the picture's size in pixels; copyCapture and saveCapture (`title` the file's
// name, `text` the panel's), told of as "captureKept"; and dropCapture. `contents`: the page, for the first; `window`: the shell's.
bool RunCapture(content::WebContents* contents, const std::string& window, Profile* profile, gfx::NativeWindow over, const base::DictValue& run);

// The interface drew the picture `n` anew: `png` in base64. False when it is no PNG.
bool ReplaceCapture(int n, const std::string& png);

// For chrome://cra/capture/<n>.png.
scoped_refptr<base::RefCountedMemory> CapturePicture(const std::string& n);

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_CAPTURE_H_

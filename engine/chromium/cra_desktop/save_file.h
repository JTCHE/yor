#ifndef CHROME_BROWSER_CRA_DESKTOP_SAVE_FILE_H_
#define CHROME_BROWSER_CRA_DESKTOP_SAVE_FILE_H_

#include <string>

#include "base/functional/callback.h"

#include "ui/gfx/native_ui_types.h"

class Profile;
namespace base {
class FilePath;
}

namespace cra_desktop {

// Asks where to save `text`, offering `name`, then writes it there. `reveal`: and shows the file in its folder.
void SaveFile(Profile* profile, gfx::NativeWindow over, const std::string& name, std::string text, bool reveal);

// The same for `bytes`, under `title`, starting in `folder`. `done`: whether it was written; it never runs when nothing is chosen.
void SaveBytes(Profile* profile, gfx::NativeWindow over, const std::string& title, const base::FilePath& folder, const std::string& name, std::string bytes,
               base::OnceCallback<void(bool)> done);

// Asks for a folder, under `title`; `picked` never runs when none is.
void PickFolder(Profile* profile, gfx::NativeWindow over, const std::string& title, base::OnceCallback<void(const base::FilePath&)> picked);

// The same for one file.
void PickFile(Profile* profile, gfx::NativeWindow over, base::OnceCallback<void(const base::FilePath&)> picked);

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_SAVE_FILE_H_

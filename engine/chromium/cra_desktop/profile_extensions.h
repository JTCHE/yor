// A profile's extensions outside its windows: Settings ▸ Extensions, and those shared between profiles (the Mac's
// cra/managed_extensions.mm and its bridge's; patches/extension-shared-storage.patch, extension-managed-by-cra.patch).
#ifndef CRA_DESKTOP_PROFILE_EXTENSIONS_H_
#define CRA_DESKTOP_PROFILE_EXTENSIONS_H_

#include "base/values.h"
#include "ui/gfx/native_ui_types.h"

class Profile;

namespace cra_desktop {

// The shell's orders, "profile" a Chromium folder, Default's without, and "title" the number of the one that is answered:
//   listExtensions    answered with [{"id","name","version","description","logo","on","store","folder"}]; "folder": it runs from there
//   addExtension      installs "text" from the Chrome Web Store as another profile has it; answered with what went wrong, or ""
//   addPackage        installs "json", the signed file of extension "text", as another profile has it: for uBlock Origin, which
//                     the store no longer has (the Mac's InstallPackage); answered alike
//   dropExtension     uninstalls "text"; answered with "" once it is gone
//   switchExtension   turns "text" on (n 1) or off
//   shareExtensions   "text": {"managed":{folder:[ids]},"storage":{id:{"home","profiles"}}}, all of them each time: Chrome keeps
//                     the managed installed, and a shared one's storage is its home's
// False for another order.
bool RunProfileExtensions(const base::DictValue& run);

// A window's: the person picks an unpacked extension's folder ("pickExtension", "text" the dialog's title) or a .crx file
// ("pickCrx"), in "profile". Answered with what went wrong, or "".
bool RunExtensionPicks(const base::DictValue& run, gfx::NativeWindow over);

// Each profile as it loads.
void WatchSharedExtensions(Profile* profile);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PROFILE_EXTENSIONS_H_

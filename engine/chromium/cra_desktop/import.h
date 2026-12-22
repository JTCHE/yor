// What an import from another browser brings that Chromium keeps (desktop/shell/Shell+Import.swift).
#ifndef CRA_DESKTOP_IMPORT_H_
#define CRA_DESKTOP_IMPORT_H_

#include "base/values.h"

class Profile;

namespace cra_desktop {

// An order of the shell's for the engine itself, for `profile`: false when it isn't one of these.
//  importIcons: {page address: PNG file}.
//  importCredentials `id`: {cookies, logins} as ImportedCredentials; answered with credentialsTaken.
//  importHistory: {path, query}, a SQLite file and the query for its rows; answered with historyTaken.
bool RunImport(Profile* profile, const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_IMPORT_H_

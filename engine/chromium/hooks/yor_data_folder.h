// The person's folder under %LOCALAPPDATA% on Windows. It was Cra's until the app was called Yor (docs/yor-name.md). Win32 and the
// C++ library alone: chrome_elf.dll asks before anything of Chromium's is there. engine/chromium/yor_name.py puts it in
// chrome/install_static; desktop/shell/DataFolders.swift finds the same folder, once this has chosen.
#ifndef CHROME_INSTALL_STATIC_YOR_DATA_FOLDER_H_
#define CHROME_INSTALL_STATIC_YOR_DATA_FOLDER_H_

#include <windows.h>

#include <string>

namespace install_static {

inline bool IsFolder(const std::wstring& path) {
  const DWORD kind = ::GetFileAttributesW(path.c_str());
  return kind != INVALID_FILE_ATTRIBUTES && (kind & FILE_ATTRIBUTE_DIRECTORY);
}

// `local`: %LOCALAPPDATA%, with or without its last backslash. Yor's folder when there is one; else Cra's, under Yor's name.
// The installer has mostly done it by then (desktop/windows/yor.nsi). The rename is one step for the file system: all of it moves,
// or, while a program has a file open in it, nothing does and Cra's folder is used where it is. Nothing is copied or deleted.
inline std::wstring YorDataFolder(std::wstring local) {
  while (!local.empty() && local.back() == L'\\') {
    local.pop_back();
  }
  const std::wstring now = local + L"\\Yor", before = local + L"\\Cra";
  // Only an empty folder goes, and only when there is one to take its place.
  if (!IsFolder(before) || (IsFolder(now) && !::RemoveDirectoryW(now.c_str()))) {
    return now;
  }
  if (::MoveFileExW(before.c_str(), now.c_str(), 0) || IsFolder(now)) {
    return now;
  }
  return before;
}

}  // namespace install_static

#endif  // CHROME_INSTALL_STATIC_YOR_DATA_FOLDER_H_

// yor-mcp: the program an agent starts to use Yor (`yor-mcp --mcp <socket>`), and the one behind the `yor` command
// (`yor-mcp --cli …`). It does nothing itself: Yor's shell library, beside it, has cra_shell_agent (desktop/shell/AgentsLaunch.swift).
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int (*Agent)(int count, const char *const *words);

#ifdef _WIN32
#define _CRT_SECURE_NO_WARNINGS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>

static const wchar_t *const kNames[] = {L"YorShell.dll", L"CraShell.dll"};

int wmain(int count, wchar_t **wide) {
  static wchar_t path[32768];
  const DWORD length = GetModuleFileNameW(NULL, path, 32768);
  wchar_t *end = length && length < 32700 ? wcsrchr(path, L'\\') : NULL;
  HMODULE library = NULL;
  // Its own folder's alone, never one of the folder an agent runs it in.
  SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32);
  for (int i = 0; end && !library && i < 2; i++) {
    wcscpy(end + 1, kNames[i]);
    library = LoadLibraryExW(path, NULL, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
  }
  Agent agent = library ? (Agent)(void *)GetProcAddress(library, "cra_shell_agent") : NULL;
  const char **words = calloc((size_t)count + 1, sizeof *words);
  if (!agent || !words) {
    fputs("yor-mcp: Yor's library isn't beside it. Install Yor again.\n", stderr);
    return 1;
  }
  for (int i = 0; i < count; i++) {
    const int size = WideCharToMultiByte(CP_UTF8, 0, wide[i], -1, NULL, 0, NULL, NULL);
    char *word = malloc(size > 0 ? (size_t)size : 1);
    if (!word) return 1;
    word[0] = 0;
    WideCharToMultiByte(CP_UTF8, 0, wide[i], -1, word, size, NULL, NULL);
    words[i] = word;
  }
  return agent(count, words);
}
#else
#include <dlfcn.h>
#include <limits.h>
#include <signal.h>
#include <unistd.h>

static const char *const kNames[] = {"libYorShell.so", "libCraShell.so"};

int main(int count, char **words) {
  char path[PATH_MAX + 32];
  const ssize_t length = readlink("/proc/self/exe", path, PATH_MAX);
  path[length > 0 ? length : 0] = 0;
  char *end = strrchr(path, '/');
  void *library = NULL;
  // An agent that is gone is an error of a write, not the end of the program.
  signal(SIGPIPE, SIG_IGN);
  for (int i = 0; end && !library && i < 2; i++) {
    strcpy(end + 1, kNames[i]);
    if (access(path, R_OK) == 0) library = dlopen(path, RTLD_NOW);
  }
  // dlsym's own way to a function.
  union { void *found; Agent run; } agent = {library ? dlsym(library, "cra_shell_agent") : NULL};
  if (!agent.found) {
    const char *why = dlerror();
    fprintf(stderr, "yor-mcp: Yor's library isn't beside it. Install Yor again. %s\n", why ? why : "");
    return 1;
  }
  return agent.run(count, (const char *const *)words);
}
#endif

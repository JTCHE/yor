// Cra's tabs, spaces and settings (Swift, desktop/shell) as the engine and the tests see them. Plain C, since the two
// sides may use different C++ libraries. Every call is made on one thread, the process's main thread.
#ifndef CRA_SHELL_H_
#define CRA_SHELL_H_

#ifdef __cplusplus
extern "C" {
#endif

// `window` is the window's id and `json` (UTF-8) what it is told, both valid only during the call.
typedef void (*CraShellListener)(void* context, const char* window, const char* json);

// Loads the data folder (CRA_DATA_DIR, else the user's own). `listener` gets each open window's whole state, first and
// after each change. A {"run":{"do":…}} is not the state but something for the engine to do once (Shell.order).
// Returns 1, or 0 when already started.
int cra_shell_start(CraShellListener listener, void* context);

// The language Chromium's own text goes in ("fr", "en-US"), one of its locales/*.pak: Cra's, else the computer's first that it
// speaks. Writes at most `size` bytes with the NUL and returns 1, or 0 to leave it to Chromium. May come before cra_shell_start.
int cra_shell_locale(char* out, int size);

// The engine's folder for profiles, "Chromium" in the person's own (Linux: CRA_DATA_DIR isn't looked at). Cra's folders become Yor's
// first when they can (CraCore's DesktopDataFolders), so it comes before every other call. Writes at most `size` bytes with the NUL and
// returns 1, or 0 when it doesn't fit, and on Windows, where yor.exe has chosen by then (yor_data_folder.h).
int cra_shell_profile(char* out, int size);

// `english`, a text of the engine's own (Text("…") in engine/chromium/cra_desktop), in Cra's language; itself when it has none.
// Valid until the next call.
const char* cra_shell_text(const char* english);

// The engine has a new window: writes the id it goes by, 36 characters and a NUL, and where it was or goes (x, y, width,
// height from the screen's top left; no width: anywhere). Returns 1, or 2 when nobody asked the shell for it and it is
// empty, or 0. Its state is told before it returns.
int cra_shell_window(int incognito, char id[37], double frame[4]);

// It is gone for good, and not because the process ends: those open then come back at the next start.
void cra_shell_window_closed(const char* window);

// In the calls below `window` is the window it happened in; null: the one in use.

// One command, such as {"do":"openTab","url":"https://example.com"}; desktop/shell/Shell.swift lists them.
// Returns 1, or 0 when it can't be read or names something that isn't there. A change is told before it returns.
int cra_shell_send(const char* window, const char* json);

// A tab for a page the engine already has (a link's new tab), next to `opener`'s (null: none), selected or not.
// Writes its id, 36 characters and a NUL, and returns 1, or 0. The state with it is told before it returns.
int cra_shell_open(const char* window, const char* url, const char* opener, int select, char id[37]);

// A key pressed: `code` is its Windows virtual key code; `modifiers` 1 Ctrl, 2 Alt, 4 Shift, 8 a repeat, 16 a text field of the page has the keys. `phase`: 0 before
// the page sees it, 1 after the page left it, 2 in Cra's own interface, 3 when a modifier is let go (`modifiers`: those still held). Returns 1 when it was Cra's, and ran; 2 before the
// page when it is Cra's once the page has left it: until then it is no extension's either.
int cra_shell_key(const char* window, int code, int modifiers, int phase);

// Runs the shell's timers and queued work that are due. Returns the seconds until the next call is needed.
double cra_shell_pump(void);

// The whole run of yor-mcp (desktop/mcp/yor_mcp.c), the program agents start, with its own words. It ends the program, or gives the
// status to end it with. Nothing else of this file is called there.
int cra_shell_agent(int count, const char* const* words);

// Writes what is still unsaved. Call before the process ends.
void cra_shell_stop(void);

#ifdef __cplusplus
}
#endif
#endif  // CRA_SHELL_H_

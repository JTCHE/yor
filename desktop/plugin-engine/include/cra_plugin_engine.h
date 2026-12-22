// One call into a live folder plugin's script (docs/live-folder-plugins.md) in QuickJS: what CraPluginHost does with
// JavaScriptCore on the Mac. The script has the language and `cra.session.fetch`, and no way to files, processes or the network.
#ifndef CRA_PLUGIN_ENGINE_H_
#define CRA_PLUGIN_ENGINE_H_

// Answers a session request (JSON) with JSON from malloc, freed here. Null: the plugin asked for what it may not, and is stopped.
typedef char* (*CraPluginFetch)(void* context, const char* request);

typedef enum {
  CraPluginDone,     // `text` is what the method returned, as JSON
  CraPluginFailed,   // `text` is why; `state` what the plugin's error carried, as JSON, or null
  CraPluginStopped,  // by `fetch`, or out of time
} CraPluginEnd;

// Runs `method` of `script` with `input` (JSON), for at most `seconds`. `text` and `state` are the caller's to free(). Any
// thread, which waits; each call has an engine of its own.
CraPluginEnd cra_plugin_run(const char* script, const char* method, const char* input, double seconds, CraPluginFetch fetch, void* context,
                            char** text, char** state);

// The same in a process of its own, the program `host`, that has no files, no network and no other service (Linux). Stopped where
// there is no such process.
CraPluginEnd cra_plugin_run_apart(const char* host, const char* script, const char* method, const char* input, double seconds,
                                  CraPluginFetch fetch, void* context, char** text, char** state);

// That program: reads one call from its standard input, answers there, and ends.
int cra_plugin_host(void);

#endif  // CRA_PLUGIN_ENGINE_H_

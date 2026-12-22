#include "cra_plugin_engine.h"

#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "quickjs.h"

typedef struct {
  double ends;
  CraPluginFetch fetch;
  void* context;
  int stopped;
} Run;

static double Now(void) {
  struct timespec t;
  timespec_get(&t, TIME_UTC);
  return (double)t.tv_sec + (double)t.tv_nsec / 1e9;
}

static char* Copy(const char* text) {
  const size_t size = strlen(text) + 1;
  char* copy = malloc(size);
  if (copy) memcpy(copy, text, size);
  return copy;
}

static int OutOfTime(JSContext* js, void* opaque) {
  (void)js;
  Run* run = opaque;
  if (Now() >= run->ends) run->stopped = 1;
  return run->stopped;
}

static JSValue Fetch(JSContext* js, JSValueConst self, int count, JSValueConst* values) {
  (void)self;
  Run* run = JS_GetContextOpaque(js);
  const char* request = count > 0 ? JS_ToCString(js, values[0]) : NULL;
  if (!request) return JS_EXCEPTION;
  char* answer = run->fetch(run->context, request);
  JS_FreeCString(js, request);
  if (!answer || Now() >= run->ends) {
    free(answer);
    run->stopped = 1;
    // Past any `catch` of the plugin's.
    JS_ThrowInternalError(js, "stopped");
    JSValue error = JS_GetException(js);
    JS_SetUncatchableError(js, error);
    return JS_Throw(js, error);
  }
  JSValue text = JS_NewString(js, answer);
  free(answer);
  return text;
}

// CraPluginHost's (Sources/CraPluginHost/main.swift).
static const char kBefore[] =
    "const cra = Object.freeze({session: Object.freeze({fetch(url, options = {}) {\n"
    "    const response = JSON.parse(__sessionFetch(JSON.stringify({url, ...options})));\n"
    "    if (response.error) throw new Error(response.error);\n"
    "    return response;\n"
    "}})});\n"
    "const plugin = (function () {\n";
static const char kAfter[] = "\n})();\n";
static const char kCall[] =
    "(() => {\n"
    "    if (!Object.prototype.hasOwnProperty.call(plugin, __method) || typeof plugin[__method] !== 'function')\n"
    "        throw new Error('Unknown plugin method');\n"
    "    const result = plugin[__method](__input);\n"
    "    if (result && typeof result.then === 'function') throw new Error('Plugin methods must return synchronously');\n"
    "    const json = JSON.stringify(result);\n"
    "    if (json === undefined) throw new Error('Plugin returned no result');\n"
    "    return json;\n"
    "})()";

// The pending exception, as JavaScriptCore words one: "Error: network".
static void TakeError(JSContext* js, char** text, char** state) {
  JSValue error = JS_GetException(js);
  const char* said = JS_ToCString(js, error);
  *text = Copy(said ? said : "JavaScript exception");
  if (said) JS_FreeCString(js, said);
  if (JS_IsObject(error)) {
    JSValue carried = JS_GetPropertyStr(js, error, "state");
    if (JS_IsObject(carried)) {
      JSValue json = JS_JSONStringify(js, carried, JS_UNDEFINED, JS_UNDEFINED);
      const char* written = JS_IsString(json) ? JS_ToCString(js, json) : NULL;
      if (written) {
        *state = Copy(written);
        JS_FreeCString(js, written);
      }
      JS_FreeValue(js, json);
    }
    JS_FreeValue(js, carried);
  }
  JS_FreeValue(js, error);
}

CraPluginEnd cra_plugin_run(const char* script, const char* method, const char* input, double seconds, CraPluginFetch fetch, void* context,
                            char** text, char** state) {
  *text = *state = NULL;
  Run run = {Now() + seconds, fetch, context, 0};
  CraPluginEnd end = CraPluginFailed;
  JSRuntime* runtime = JS_NewRuntime();
  JSContext* js = runtime ? JS_NewContext(runtime) : NULL;
  const size_t size = strlen(kBefore) + strlen(script) + strlen(kAfter);
  char* whole = js ? malloc(size + 1) : NULL;
  if (whole) {
    // A thread of a queue may have no more than 512 KB of stack.
    JS_SetMaxStackSize(runtime, 256 * 1024);
    JS_SetMemoryLimit(runtime, 256 * 1024 * 1024);
    JS_SetInterruptHandler(runtime, OutOfTime, &run);
    JS_SetContextOpaque(js, &run);
    JSValue global = JS_GetGlobalObject(js);
    JS_SetPropertyStr(js, global, "__sessionFetch", JS_NewCFunction(js, Fetch, "__sessionFetch", 1));
    strcpy(whole, kBefore);
    strcat(whole, script);
    strcat(whole, kAfter);
    JSValue value = JS_Eval(js, whole, size, "main.js", JS_EVAL_TYPE_GLOBAL);
    if (!JS_IsException(value)) {
      JS_SetPropertyStr(js, global, "__method", JS_NewString(js, method));
      value = JS_ParseJSON(js, input, strlen(input), "input");
    }
    if (!JS_IsException(value)) {
      JS_SetPropertyStr(js, global, "__input", value);
      value = JS_Eval(js, kCall, strlen(kCall), "call.js", JS_EVAL_TYPE_GLOBAL);
    }
    const char* json = JS_IsException(value) ? NULL : JS_ToCString(js, value);
    if (json) {
      *text = Copy(json);
      JS_FreeCString(js, json);
      end = CraPluginDone;
    } else {
      TakeError(js, text, state);
    }
    JS_FreeValue(js, value);
    JS_FreeValue(js, global);
  }
  if (run.stopped) end = CraPluginStopped;
  free(whole);
  if (js) JS_FreeContext(js);
  if (runtime) JS_FreeRuntime(runtime);
  return end;
}

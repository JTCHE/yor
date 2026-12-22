// CraPluginHost on Linux (Sources/CraPluginHost on the Mac): one call into a live folder plugin, in a process with nothing.
#include "cra_plugin_engine.h"

int main(void) { return cra_plugin_host(); }

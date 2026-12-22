// alpha4_update <version>: alpha 4's own shell (scripts/test-update-from-alpha4.sh builds it from its commit) looks for an update, downloads
// it, checks it and quits for it, as when a person clicks its card. CRA_UPDATE_TEST says where from.
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>

#include "../include/cra_shell.h"

static std::string state, orders;

static void Listen(void*, const char*, const char* json) {
  const std::string told = json;
  (told.starts_with("{\"run\":") ? orders : state) = told.starts_with("{\"run\":") ? orders + told : told;
}

static void Until(const char* what, const std::string& in, const char* text) {
  for (int i = 0; i < 600; ++i) {
    if (in.find(text) != std::string::npos) return;
    cra_shell_pump();
    std::this_thread::sleep_for(std::chrono::milliseconds(50));
  }
  std::printf("FAILED: %s\n%s\n", what, state.c_str());
  std::exit(1);
}

int main(int, char** argv) {
  char window[37];
  double frame[4];
  cra_shell_start(&Listen, nullptr);
  cra_shell_window(0, window, frame);
  Until("alpha 4 finds the update, downloads it and accepts it", state, "An update is ready!");
  cra_shell_send(window, "{\"do\":\"perform\",\"title\":\"checkForUpdates\"}");
  Until("it is this version", state, ("install v" + std::string(argv[1]) + " now?").c_str());
  cra_shell_send(window, "{\"do\":\"update\",\"title\":\"later\"}");
  cra_shell_send(window, "{\"do\":\"update\",\"title\":\"banner\"}");
  Until("a click quits it", orders, "\"do\":\"quit\"");
  cra_shell_stop();
  std::puts("ok: alpha 4 takes the update");
}

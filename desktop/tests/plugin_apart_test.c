// What a plugin's process has given up before it reads the script (cra_plugin_apart.c), tried from inside as a script that broke
// out of the engine would; and that the host itself still answers.
#include "../plugin-engine/cra_plugin_apart.c"

#include <stdio.h>

static int Refused(long result) { return result == -1 && errno == EPERM; }

static int Tries(void) {
  if (!GiveUpEverything()) return 10;
  if (!Refused(syscall(__NR_openat, AT_FDCWD, "/etc/passwd", O_RDONLY))) return 11;
  if (!Refused(syscall(__NR_socket, AF_INET, SOCK_STREAM, 0))) return 12;
  if (!Refused(syscall(__NR_connect, 0, NULL, 0))) return 13;
  if (!Refused(syscall(__NR_clone, SIGCHLD, 0, 0, 0, 0))) return 14;
  if (!Refused(syscall(__NR_execve, "/bin/true", NULL, NULL))) return 15;
  if (!Refused(syscall(__NR_kill, getppid(), 0))) return 16;
  void* page = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (page == MAP_FAILED) return 17;
  if (!Refused(mprotect(page, 4096, PROT_READ | PROT_EXEC))) return 18;
  if (mmap(NULL, 4096, PROT_READ | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0) != MAP_FAILED) return 19;
  if (mmap(NULL, 4096, PROT_READ, MAP_PRIVATE, 0, 0) != MAP_FAILED) return 20;
  char* more = malloc(4 << 20);
  if (!more) return 21;
  free(more);
  return 0;
}

static char* Answers(void* context, const char* request) {
  ++*(int*)context;
  return strstr(request, "evil") ? NULL : strdup("{\"body\":\"ok\"}");
}

int main(int count, char** given) {
  const pid_t child = fork();
  if (!child) _exit(Tries());
  int status = 0;
  waitpid(child, &status, 0);
  if (!WIFEXITED(status) || WEXITSTATUS(status)) {
    fprintf(stderr, "FAILED: the process isn't shut in: %d\n", status);
    return 1;
  }
  const struct { const char *body, *text; CraPluginEnd end; } calls[] = {
      {"return [input.a, cra.session.fetch('x').body]", "[1,\"ok\"]", CraPluginDone},
      {"try { cra.session.fetch('evil') } catch (e) {} return 1", NULL, CraPluginStopped},
      {"for (;;) { try { for (;;) {} } catch (e) {} }", NULL, CraPluginStopped},
      {"throw Object.assign(new Error('no'), {state: {k: 'v'}})", "Error: no", CraPluginFailed},
      {"return 'x'.repeat(3e6).length", "3000000", CraPluginDone},
  };
  for (size_t i = 0; i < sizeof calls / sizeof *calls; ++i) {
    char script[300], *text, *state;
    int asked = 0;
    snprintf(script, sizeof script, "return {run(input) { %s }};", calls[i].body);
    const CraPluginEnd end = cra_plugin_run_apart(count > 1 ? given[1] : "", script, "run", "{\"a\":1}", 1, Answers, &asked, &text, &state);
    if (end != calls[i].end || (calls[i].text && (!text || strcmp(text, calls[i].text))) || (end == CraPluginFailed) != (state && !strcmp(state, "{\"k\":\"v\"}"))) {
      fprintf(stderr, "FAILED: %s: %d %s %s\n", calls[i].body, end, text ? text : "-", state ? state : "-");
      return 1;
    }
    free(text);
    free(state);
  }
  puts("plugin_apart_test: ok");
  return 0;
}

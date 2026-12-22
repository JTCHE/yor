// The same call as cra_plugin_run in a process of its own, which gives up files, the network and every other service before it
// reads the script: a plugin can come from a ZIP someone downloaded (Sources/CraPluginHost/main.swift). Linux has seccomp for it.
#include "cra_plugin_engine.h"

#include <stdlib.h>

#if defined(__linux__)

#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

// A message is a letter, its length in 4 bytes and that many of text. To the host: the script, the method, the input and the
// seconds, each a 'm'; then an 'a' for each request. From it: 'f' a request; then 'd' the result, 'e' an error and 's' its state,
// or 't' for out of time.
#define MOST (8u * 1024 * 1024)

static double Now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + (double)t.tv_nsec / 1e9;
}

// `ends` 0: as long as it takes.
static int Move(int fd, char* bytes, size_t size, int writes, double ends) {
  while (size) {
    if (ends) {
      const double left = ends - Now();
      struct pollfd ready = {fd, writes ? POLLOUT : POLLIN, 0};
      const int n = left > 0 ? poll(&ready, 1, (int)(left * 1000) + 1) : 0;
      if (n < 0 && errno == EINTR) continue;
      if (n <= 0) return 0;
    }
    const ssize_t n = writes ? send(fd, bytes, size, MSG_NOSIGNAL) : recv(fd, bytes, size, 0);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) return 0;
    bytes += n;
    size -= (size_t)n;
  }
  return 1;
}

static int Send(int fd, char kind, const char* text, double ends) {
  const uint32_t size = (uint32_t)strlen(text);
  char head[5] = {kind};
  memcpy(head + 1, &size, 4);
  return size <= MOST && Move(fd, head, 5, 1, ends) && Move(fd, (char*)text, size, 1, ends);
}

// The text, from malloc; null when the other side is gone, or says too much.
static char* Receive(int fd, char* kind, double ends) {
  char head[5];
  uint32_t size;
  if (!Move(fd, head, 5, 0, ends)) return NULL;
  *kind = head[0];
  memcpy(&size, head + 1, 4);
  char* text = size <= MOST ? malloc((size_t)size + 1) : NULL;
  if (!text) return NULL;
  if (!Move(fd, text, size, 0, ends)) {
    free(text);
    return NULL;
  }
  text[size] = 0;
  return text;
}

#if defined(__x86_64__)
#define ARCHITECTURE AUDIT_ARCH_X86_64
#elif defined(__aarch64__)
#define ARCHITECTURE AUDIT_ARCH_AARCH64
#endif

#ifdef ARCHITECTURE
#define FIELD(name) BPF_STMT(BPF_LD | BPF_W | BPF_ABS, (uint32_t)offsetof(struct seccomp_data, name))
// The low half of an argument: both are little-endian.
#define ALLOW(call) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, (uint32_t)(call), 0, 1), BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW)

// From here on: the one socket, memory that is never run, the clock and the end. Any other call fails.
static int GiveUpEverything(void) {
  struct sock_filter filter[] = {
      FIELD(arch),
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, ARCHITECTURE, 1, 0),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),
      FIELD(nr),
      ALLOW(__NR_recvfrom),
      ALLOW(__NR_sendto),
      ALLOW(__NR_brk),
      ALLOW(__NR_munmap),
      ALLOW(__NR_mremap),
      ALLOW(__NR_madvise),
      ALLOW(__NR_futex),
      ALLOW(__NR_clock_gettime),
      ALLOW(__NR_gettimeofday),
      ALLOW(__NR_rt_sigreturn),
      ALLOW(__NR_exit),
      ALLOW(__NR_exit_group),
      // mmap: of no file, and not to run; mprotect: not to run.
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_mmap, 0, 4),
      FIELD(args[3]),
      BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, MAP_ANONYMOUS, 0, 6),
      FIELD(args[2]),
      BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, PROT_EXEC, 4, 3),
      BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_mprotect, 0, 3),
      FIELD(args[2]),
      BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, PROT_EXEC, 1, 0),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
      BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM),
  };
  const struct sock_fprog program = {sizeof filter / sizeof *filter, filter};
  const struct rlimit memory = {512u * 1024 * 1024, 512u * 1024 * 1024}, none = {0, 0};
  return !setrlimit(RLIMIT_AS, &memory) && !setrlimit(RLIMIT_CORE, &none) && !prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) &&
         !prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program);
}
#else
static int GiveUpEverything(void) { return 0; }
#endif

static char* Ask(void* context, const char* request) {
  (void)context;
  char kind = 0;
  char* answer = Send(0, 'f', request, 0) ? Receive(0, &kind, 0) : NULL;
  if (answer && kind == 'a') return answer;
  free(answer);
  _exit(3);
}

int cra_plugin_host(void) {
  // The time zone's file is read while there are files.
  tzset();
  const time_t now = time(NULL);
  struct tm local;
  localtime_r(&now, &local);
  if (!GiveUpEverything()) return 2;
  char kind;
  char *script = Receive(0, &kind, 0), *method = Receive(0, &kind, 0), *input = Receive(0, &kind, 0), *seconds = Receive(0, &kind, 0);
  if (!script || !method || !input || !seconds) return 2;
  char *text = NULL, *state = NULL;
  const CraPluginEnd end = cra_plugin_run(script, method, input, strtod(seconds, NULL), Ask, NULL, &text, &state);
  int sent = 0;
  if (end == CraPluginDone) {
    sent = Send(0, 'd', text ? text : "", 0);
  } else if (end == CraPluginFailed) {
    sent = (!state || Send(0, 's', state, 0)) && Send(0, 'e', text ? text : "", 0);
  } else {
    sent = Send(0, 't', "", 0);
  }
  _exit(sent ? 0 : 1);
}

CraPluginEnd cra_plugin_run_apart(const char* host, const char* script, const char* method, const char* input, double seconds,
                                  CraPluginFetch fetch, void* context, char** text, char** state) {
  *text = *state = NULL;
  int pair[2];
  if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, pair)) return CraPluginStopped;
  posix_spawn_file_actions_t files;
  posix_spawnattr_t how;
  posix_spawn_file_actions_init(&files);
  posix_spawnattr_init(&how);
  // The socket is all it has: nothing of the browser's goes with it.
  posix_spawn_file_actions_adddup2(&files, pair[1], 0);
  posix_spawn_file_actions_addopen(&files, 1, "/dev/null", O_WRONLY, 0);
  posix_spawn_file_actions_addopen(&files, 2, "/dev/null", O_WRONLY, 0);
  posix_spawn_file_actions_addclosefrom_np(&files, 3);
  sigset_t none;
  sigemptyset(&none);
  posix_spawnattr_setsigmask(&how, &none);
  posix_spawnattr_setflags(&how, POSIX_SPAWN_SETSIGMASK);
  char* const arguments[] = {(char*)host, NULL};
  char* const environment[] = {(char*)"LC_ALL=C.UTF-8", NULL};
  pid_t child = 0;
  const int failed = posix_spawn(&child, host, &files, &how, arguments, environment);
  posix_spawn_file_actions_destroy(&files);
  posix_spawnattr_destroy(&how);
  close(pair[1]);
  CraPluginEnd end = CraPluginStopped;
  if (!failed) {
    const double ends = Now() + seconds;
    char time[32];
    // Not a printf: its decimal point is the locale's.
    const int whole = (int)seconds, part = (int)((seconds - whole) * 1000);
    char digits[] = "0123456789";
    int at = 0;
    for (int scale = 100000; scale; scale /= 10) time[at++] = digits[whole / scale % 10];
    time[at++] = '.';
    for (int scale = 100; scale; scale /= 10) time[at++] = digits[part / scale % 10];
    time[at] = 0;
    int going = Send(pair[0], 'm', script, ends) && Send(pair[0], 'm', method, ends) && Send(pair[0], 'm', input, ends) && Send(pair[0], 'm', time, ends);
    while (going) {
      char kind = 0;
      char* said = Receive(pair[0], &kind, ends);
      going = 0;
      if (said && kind == 'f') {
        char* answer = fetch(context, said);
        going = answer && Send(pair[0], 'a', answer, ends);
        free(answer);
      } else if (said && kind == 's' && !*state) {
        *state = said;
        said = NULL;
        going = 1;
      } else if (said && (kind == 'd' || kind == 'e')) {
        *text = said;
        said = NULL;
        end = kind == 'd' ? CraPluginDone : CraPluginFailed;
      }
      free(said);
    }
    kill(child, SIGKILL);
    while (waitpid(child, NULL, 0) < 0 && errno == EINTR) {
    }
  }
  close(pair[0]);
  return end;
}

#else

int cra_plugin_host(void) { return 2; }

CraPluginEnd cra_plugin_run_apart(const char* host, const char* script, const char* method, const char* input, double seconds,
                                  CraPluginFetch fetch, void* context, char** text, char** state) {
  (void)host, (void)script, (void)method, (void)input, (void)seconds, (void)fetch, (void)context;
  *text = *state = NULL;
  return CraPluginStopped;
}

#endif

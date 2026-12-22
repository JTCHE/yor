#include "cra_desktop/perf_watch.h"

#include <algorithm>
#include <array>
#include <bit>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/process/process.h"
#include "base/process/process_metrics.h"
#include "base/task/current_thread.h"
#include "base/task/task_observer.h"
#include "base/time/time.h"
#include "build/build_config.h"
#include "content/public/browser/browser_child_process_host_iterator.h"
#include "content/public/browser/child_process_data.h"
#include "content/public/browser/render_process_host.h"
#include "content/public/common/process_type.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

void Tell(base::DictValue what) {
  ShellLibrary::Get().Send("", base::WriteJson(std::move(what).Set("do", "system")).value_or("{}"));
}

// MainLoopObserver's part: a task is what the Mac calls a pass.
class Passes : public base::TaskObserver {
 public:
  Passes() { base::CurrentThread::Get()->AddTaskObserver(this); }
  ~Passes() override { base::CurrentThread::Get()->RemoveTaskObserver(this); }

  // base::TaskObserver:
  void WillProcessTask(const base::PendingTask&, bool) override { starts_.push_back(base::TimeTicks::Now()); }
  void DidProcessTask(const base::PendingTask&) override {
    // The one that turned the recording on.
    if (starts_.empty()) {
      return;
    }
    const double ms = (base::TimeTicks::Now() - starts_.back()).InMillisecondsF();
    starts_.pop_back();
    // A menu or a drag runs tasks inside its own: that one is as long as the person takes.
    const bool ran_others = std::exchange(ran_inside_, !starts_.empty());
    if (ran_others) {
      return;
    }
    // LogHistogram.bucket.
    ++buckets_[ms < 1 ? 0 : std::min<size_t>(std::bit_width(static_cast<uint64_t>(ms)), buckets_.size() - 1)];
    ++count_;
    total_ += ms;
    max_ = std::max(max_, ms);
    if (ms >= 250) {
      Tell(base::DictValue().Set("title", "stall").Set("n", static_cast<int>(ms)));
    }
  }

  base::DictValue Take() {
    base::ListValue buckets;
    for (int& each : buckets_) {
      buckets.Append(std::exchange(each, 0));
    }
    return base::DictValue()
        .Set("buckets", std::move(buckets))
        .Set("count", std::exchange(count_, 0))
        .Set("totalMs", std::exchange(total_, 0.0))
        .Set("maxMs", std::exchange(max_, 0.0));
  }

 private:
  std::vector<base::TimeTicks> starts_;
  bool ran_inside_ = false;
  std::array<int, 17> buckets_ = {};
  int count_ = 0;
  double total_ = 0;
  double max_ = 0;
};

std::unique_ptr<Passes>& Running() {
  // Gone with the process: the thread it watches is by then.
  static base::NoDestructor<std::unique_ptr<Passes>> running;
  return *running;
}

// PerfProcessReading: `cpu` in milliseconds since it started, `memory` in bytes, neither when the system won't say.
void Add(base::ListValue& list, const char* kind, const base::Process& process) {
  if (!process.IsValid()) {
    return;
  }
  auto each = base::DictValue().Set("pid", static_cast<int>(process.Pid())).Set("kind", kind);
  const std::unique_ptr<base::ProcessMetrics> metrics = base::ProcessMetrics::CreateProcessMetrics(process.Handle());
  if (const auto cpu = metrics->GetCumulativeCPUUsage(); cpu.has_value()) {
    each.Set("cpu", cpu->InMillisecondsF());
  }
  if (const auto memory = metrics->GetMemoryInfo(); memory.has_value()) {
#if BUILDFLAG(IS_WIN)
    each.Set("memory", static_cast<double>(memory->private_bytes));
#else
    each.Set("memory", static_cast<double>(memory->rss_anon_bytes + memory->vm_swap_bytes));
#endif
  }
  list.Append(std::move(each));
}

base::ListValue Processes() {
  base::ListValue list;
  Add(list, "browser", base::Process::Current());
  for (content::RenderProcessHost::iterator it = content::RenderProcessHost::AllHostsIterator(); !it.IsAtEnd(); it.Advance()) {
    Add(list, "renderer", it.GetCurrentValue()->GetProcess());
  }
  for (content::BrowserChildProcessHostIterator it; !it.Done(); ++it) {
    Add(list, it.GetData().process_type == content::PROCESS_TYPE_GPU ? "gpu" : "utility", it.GetProcess());
  }
  return list;
}

}  // namespace

bool RunPerfWatch(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (verb == "perf") {
    if (!run.FindInt("n").value_or(0)) {
      Running().reset();
    } else if (!Running()) {
      Running() = std::make_unique<Passes>();
    }
    return true;
  }
  if (verb == "perfSample") {
    if (Running()) {
      Tell(base::DictValue().Set("title", "perf").Set(
          "text", base::WriteJson(base::DictValue().Set("passes", Running()->Take()).Set("processes", Processes())).value_or("{}")));
    }
    return true;
  }
  return false;
}

}  // namespace cra_desktop

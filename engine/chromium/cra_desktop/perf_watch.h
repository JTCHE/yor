// Settings > Performance: how long the browser's own thread takes over each thing it does, and what each process costs. Nothing is
// watched while the recording is off, and nothing leaves the computer.
#ifndef CRA_DESKTOP_PERF_WATCH_H_
#define CRA_DESKTOP_PERF_WATCH_H_

#include "base/values.h"

namespace cra_desktop {

// {"do":"perf"}: `n` 1 starts, 0 ends. While on, the shell hears of each task of a quarter second or more ({"do":"system",
// "title":"stall"}, `n` milliseconds). {"do":"perfSample"}: it hears {"title":"perf"}, whose `text` is {passes, processes}: the
// tasks since the last one, as LogHistogram has them, and each process with its processor time and memory. False: another order.
bool RunPerfWatch(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PERF_WATCH_H_

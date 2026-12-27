#include "cra_desktop/graphics_fallback.h"

#include "base/functional/bind.h"
#include "base/no_destructor.h"
#include "base/task/sequenced_task_runner.h"
#include "content/public/browser/gpu_data_manager.h"
#include "content/public/browser/gpu_data_manager_observer.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

class FallbackWatch : public content::GpuDataManagerObserver {
 public:
  FallbackWatch() { content::GpuDataManager::GetInstance()->AddObserver(this); }

  // Told after Chromium has counted the crash and fallen back, if it does. A crash that leaves the GPU in use and a later one that
  // doesn't are a fallback; a computer whose GPU Chromium never uses has only the second kind.
  void OnGpuProcessCrashed() override {
    if (content::GpuDataManager::GetInstance()->HardwareAccelerationEnabled()) {
      crashed_with_gpu_ = true;
    } else if (crashed_with_gpu_ && !told_) {
      told_ = true;
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([] { ShellLibrary::Get().Send("", R"({"do":"graphicsFellBack"})"); }));
    }
  }

 private:
  bool crashed_with_gpu_ = false;
  bool told_ = false;
};

}  // namespace

void WatchGraphicsFallback() {
  static base::NoDestructor<FallbackWatch> watch;
}

}  // namespace cra_desktop

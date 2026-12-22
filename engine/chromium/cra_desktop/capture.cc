#include "cra_desktop/capture.h"

#include <algorithm>
#include <cmath>
#include <map>
#include <optional>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/containers/span.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_view_util.h"
#include "base/task/bind_post_task.h"
#include "base/task/sequenced_task_runner.h"
#include "base/task/thread_pool.h"
#include "base/time/time.h"
#include "chrome/browser/download/download_prefs.h"
#include "chrome/browser/profiles/profile.h"
#include "components/viz/common/frame_sinks/copy_output_result.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/save_file.h"
#include "cra_desktop/shell_library.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/base/clipboard/scoped_clipboard_writer.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/size.h"

namespace cra_desktop {
namespace {

using Png = scoped_refptr<base::RefCountedMemory>;

// The numbers go up, so the first is the oldest.
std::map<int, Png>& Pictures() {
  static base::NoDestructor<std::map<int, Png>> all;
  return *all;
}

void Keep(int n, Png png) {
  // One a shell forgot isn't kept for good.
  constexpr size_t kMost = 8;
  std::map<int, Png>& all = Pictures();
  all[n] = std::move(png);
  while (all.size() > kMost) {
    all.erase(all.begin());
  }
}

void Tell(const std::string& window, base::DictValue told) {
  ShellLibrary::Get().Send(window, base::WriteJson(told).value_or("{}"));
}

void Captured(const std::string& window, int n, Png png) {
  const auto [width, height] = png ? PngSize(base::as_string_view(base::span(*png))) : std::pair(0, 0);
  const bool taken = width > 0 && height > 0;
  if (taken) {
    Keep(n, std::move(png));
  }
  Tell(window, base::DictValue().Set("do", "captured").Set("n", n).Set("on", taken).Set("x", width).Set("y", height));
}

Png Encode(const SkBitmap& bitmap) {
  std::optional<std::vector<uint8_t>> bytes = gfx::PNGCodec::FastEncodeBGRASkBitmap(bitmap, /*discard_transparency=*/true);
  return bytes ? base::MakeRefCounted<base::RefCountedBytes>(std::move(*bytes)) : nullptr;
}

// PageCapture.swift's two DevTools calls: how large the page is, then its picture to the bottom; or only what shows of it. Gone with the last answer.
class Screenshot : public content::DevToolsAgentHostClient {
 public:
  Screenshot(content::WebContents* contents, const std::string& window, int n, bool whole)
      : host_(content::DevToolsAgentHost::GetOrCreateFor(contents)), window_(window), n_(n), whole_(whole) {}

  void Start() {
    if (!host_->AttachClient(this)) {
      closed_ = true;
      End(nullptr);
      return;
    }
    if (whole_) {
      Send(1, "Page.getLayoutMetrics", base::DictValue());
    } else {
      Send(2, "Page.captureScreenshot", base::DictValue().Set("format", "png"));
    }
  }

  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    const std::optional<base::DictValue> answer = base::JSONReader::ReadDict(base::as_string_view(message), base::JSON_PARSE_RFC);
    const std::optional<int> id = answer ? answer->FindInt("id") : std::nullopt;
    if (done_ || !id) {
      return;
    }
    const base::DictValue* result = answer->FindDict("result");
    if (*id == 1) {
      const base::DictValue* size = result ? result->FindDict("cssContentSize") : nullptr;
      const double width = size ? size->FindDouble("width").value_or(0) : 0, height = size ? size->FindDouble("height").value_or(0) : 0;
      if (width <= 0 || height <= 0) {
        End(nullptr);
        return;
      }
      // The most a GPU draws at once.
      constexpr double kTallest = 16384;
      base::DictValue clip;
      clip.Set("x", 0);
      clip.Set("y", 0);
      clip.Set("width", width);
      clip.Set("height", std::min(height, kTallest));
      clip.Set("scale", 1);
      Send(2, "Page.captureScreenshot", base::DictValue().Set("format", "png").Set("captureBeyondViewport", true).Set("clip", std::move(clip)));
    } else if (*id == 2) {
      const std::string* data = result ? result->FindString("data") : nullptr;
      std::optional<std::vector<uint8_t>> bytes = data ? base::Base64Decode(*data) : std::nullopt;
      End(bytes ? base::MakeRefCounted<base::RefCountedBytes>(std::move(*bytes)) : nullptr);
    }
  }

  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    closed_ = true;
    if (!done_) {
      End(nullptr);
    }
  }

 private:
  void Send(int id, const std::string& method, base::DictValue params) {
    const std::string message = base::WriteJson(base::DictValue().Set("id", id).Set("method", method).Set("params", std::move(params))).value_or("");
    host_->DispatchProtocolMessage(this, base::as_byte_span(message));
  }

  void End(Png png) {
    done_ = true;
    // Not while the host is still in its own call.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
        [](Screenshot* self, Png png) {
          if (!self->closed_) {
            self->host_->DetachClient(self);
          }
          Captured(self->window_, self->n_, std::move(png));
          delete self;
        },
        base::Unretained(this), std::move(png)));
  }

  scoped_refptr<content::DevToolsAgentHost> host_;
  const std::string window_;
  const int n_;
  const bool whole_;
  bool done_ = false;
  bool closed_ = false;
};

void CaptureView(content::WebContents* contents, const std::string& window, int n) {
  content::RenderWidgetHostView* view = contents->GetRenderWidgetHostView();
  if (!view || !view->IsSurfaceAvailableForCopy()) {
    Captured(window, n, nullptr);
    return;
  }
  view->CopyFromSurface(gfx::Rect(), gfx::Size(), base::Seconds(1),
                        base::BindPostTaskToCurrentDefault(base::BindOnce(
                            [](base::WeakPtr<content::WebContents> contents, const std::string& window, int n, const content::CopyFromSurfaceResult& result) {
                              if (!result.has_value()) {
                                // A page with no text and no picture yet is on the screen, and still isn't given.
                                if (contents) {
                                  (new Screenshot(contents.get(), window, n, /*whole=*/false))->Start();
                                } else {
                                  Captured(window, n, nullptr);
                                }
                                return;
                              }
                              base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::TaskPriority::USER_BLOCKING},
                                                                           base::BindOnce(&Encode, result->bitmap), base::BindOnce(&Captured, window, n));
                            },
                            contents->GetWeakPtr(), window, n)));
}

void Kept(const std::string& window, int n, const std::string& how, bool kept) {
  Tell(window, base::DictValue().Set("do", "captureKept").Set("n", n).Set("title", how).Set("on", kept));
}

}  // namespace

bool RunCapture(content::WebContents* contents, const std::string& window, Profile* profile, gfx::NativeWindow over, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const int n = run.FindInt("n").value_or(0);
  const std::string* title = run.FindString("title");
  if (verb == "capturePage") {
    if (!contents) {
      Captured(window, n, nullptr);
    } else if (title && *title == "full") {
      (new Screenshot(contents, window, n, /*whole=*/true))->Start();
    } else {
      CaptureView(contents, window, n);
    }
    return true;
  }
  if (verb == "dropCapture") {
    Pictures().erase(n);
    return true;
  }
  if (verb != "copyCapture" && verb != "saveCapture") {
    return false;
  }
  const auto found = Pictures().find(n);
  if (found == Pictures().end()) {
    Kept(window, n, verb == "copyCapture" ? "copy" : "save", false);
    return true;
  }
  if (verb == "copyCapture") {
    const SkBitmap bitmap = gfx::PNGCodec::Decode(base::span(*found->second));
    if (!bitmap.drawsNothing()) {
      ui::ScopedClipboardWriter(ui::ClipboardBuffer::kCopyPaste).WriteImage(bitmap);
    }
    Kept(window, n, "copy", !bitmap.drawsNothing());
    return true;
  }
  const std::string* text = run.FindString("text");
  SaveBytes(profile, over, text ? *text : "", DownloadPrefs::FromBrowserContext(profile)->DownloadPath(), title ? *title : "Capture.png",
            std::string(base::as_string_view(base::span(*found->second))), base::BindOnce(&Kept, window, n, "save"));
  return true;
}

bool ReplaceCapture(int n, const std::string& png) {
  std::optional<std::vector<uint8_t>> bytes = base::Base64Decode(png);
  if (!bytes || PngSize(base::as_string_view(*bytes)).first == 0) {
    return false;
  }
  Keep(n, base::MakeRefCounted<base::RefCountedBytes>(std::move(*bytes)));
  return true;
}

scoped_refptr<base::RefCountedMemory> CapturePicture(const std::string& n) {
  int number = 0;
  const auto found = base::StringToInt(n, &number) ? Pictures().find(number) : Pictures().end();
  return found == Pictures().end() ? nullptr : found->second;
}

}  // namespace cra_desktop

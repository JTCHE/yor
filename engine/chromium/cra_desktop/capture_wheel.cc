#include "cra_desktop/capture_wheel.h"

#include <array>
#include <cmath>
#include <optional>
#include <utility>
#include <vector>

#include "base/containers/span.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/memory/scoped_refptr.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_split.h"
#include "base/strings/string_view_util.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/web_contents.h"

namespace cra_desktop {
namespace {

// Two DevTools calls: how large the page's own pixels are, then the wheel. Gone with the last answer.
class Wheel : public content::DevToolsAgentHostClient {
 public:
  Wheel(content::WebContents* contents, const std::array<double, 4>& turn, base::OnceClosure done)
      : host_(content::DevToolsAgentHost::GetOrCreateFor(contents)), turn_(turn), done_(std::move(done)) {}

  void Start() {
    if (!host_->AttachClient(this)) {
      closed_ = true;
      End();
      return;
    }
    Send(1, "Page.getLayoutMetrics", base::DictValue());
  }

  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    const std::optional<base::DictValue> answer = base::JSONReader::ReadDict(base::as_string_view(message), base::JSON_PARSE_RFC);
    const std::optional<int> id = answer ? answer->FindInt("id") : std::nullopt;
    if (!done_ || !id) {
      return;
    }
    if (*id != 1) {
      End();
      return;
    }
    // Its zoom, and a pinch's.
    const base::DictValue* result = answer->FindDict("result");
    const base::DictValue* view = result ? result->FindDict("cssVisualViewport") : nullptr;
    const double k = view ? view->FindDouble("zoom").value_or(1) * view->FindDouble("scale").value_or(1) : 1;
    if (!std::isfinite(k) || k <= 0) {
      End();
      return;
    }
    Send(2, "Input.dispatchMouseEvent",
         base::DictValue().Set("type", "mouseWheel").Set("x", turn_[0] / k).Set("y", turn_[1] / k).Set("deltaX", turn_[2] / k).Set("deltaY", turn_[3] / k));
  }

  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    closed_ = true;
    if (done_) {
      End();
    }
  }

 private:
  void Send(int id, const std::string& method, base::DictValue params) {
    const std::string message = base::WriteJson(base::DictValue().Set("id", id).Set("method", method).Set("params", std::move(params))).value_or("");
    host_->DispatchProtocolMessage(this, base::as_byte_span(message));
  }

  void End() {
    // Not while the host is still in its own call.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
        [](Wheel* self, base::OnceClosure done) {
          if (!self->closed_) {
            self->host_->DetachClient(self);
          }
          delete self;
          std::move(done).Run();
        },
        base::Unretained(this), std::move(done_)));
  }

  scoped_refptr<content::DevToolsAgentHost> host_;
  const std::array<double, 4> turn_;
  // Null once it ended.
  base::OnceClosure done_;
  bool closed_ = false;
};

}  // namespace

void WheelOnPage(content::WebContents* contents, const std::string& turn, base::OnceClosure done) {
  const std::vector<std::string> parts = base::SplitString(turn, " ", base::TRIM_WHITESPACE, base::SPLIT_WANT_NONEMPTY);
  content::RenderWidgetHostView* view = contents->GetRenderWidgetHostView();
  std::array<double, 4> read;
  bool whole = view && parts.size() == read.size();
  for (size_t i = 0; whole && i < read.size(); ++i) {
    whole = base::StringToDouble(parts[i], &read[i]) && std::isfinite(read[i]);
    read[i] /= view->GetDeviceScaleFactor();
  }
  if (!whole) {
    std::move(done).Run();
    return;
  }
  (new Wheel(contents, read, std::move(done)))->Start();
}

}  // namespace cra_desktop

#include "cra_desktop/site_data.h"

#include <optional>
#include <utility>

#include "base/containers/span.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/scoped_refptr.h"
#include "base/memory/weak_ptr.h"
#include "base/strings/string_view_util.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/reload_type.h"
#include "content/public/browser/web_contents.h"

namespace cra_desktop {
namespace {

// One call, and gone with its answer.
class Call : public content::DevToolsAgentHostClient {
 public:
  Call(content::WebContents* contents, bool hard)
      : contents_(contents->GetWeakPtr()), host_(content::DevToolsAgentHost::GetOrCreateFor(contents)), hard_(hard) {}

  void Send(const std::string& message) {
    if (!host_->AttachClient(this)) {
      delete this;
      return;
    }
    host_->DispatchProtocolMessage(this, base::as_byte_span(message));
  }

  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    const std::optional<base::DictValue> answer = base::JSONReader::ReadDict(base::as_string_view(message), base::JSON_PARSE_RFC);
    if (done_ || !answer || answer->FindInt("id") != 1) {
      return;
    }
    done_ = true;
    if (answer->contains("error")) {
      LOG(WARNING) << "Cra: clearing site data failed";
    }
    if (contents_) {
      contents_->GetController().Reload(hard_ ? content::ReloadType::BYPASSING_CACHE : content::ReloadType::NORMAL, /*check_for_repost=*/true);
    }
    // Not while the host is still in its own call.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
        [](Call* self) {
          if (!self->closed_) {
            self->host_->DetachClient(self);
          }
          delete self;
        },
        base::Unretained(this)));
  }

  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    closed_ = true;
    if (!done_) {
      delete this;
    }
  }

 private:
  base::WeakPtr<content::WebContents> contents_;
  scoped_refptr<content::DevToolsAgentHost> host_;
  const bool hard_;
  bool done_ = false;
  bool closed_ = false;
};

}  // namespace

void ClearSiteData(content::WebContents* contents, const std::string& plan) {
  std::optional<base::DictValue> told = base::JSONReader::ReadDict(plan, base::JSON_PARSE_RFC);
  const std::string* method = told ? told->FindString("method") : nullptr;
  if (!method) {
    return;
  }
  base::DictValue message;
  message.Set("id", 1);
  message.Set("method", *method);
  if (const base::DictValue* params = told->FindDict("params")) {
    message.Set("params", params->Clone());
  }
  (new Call(contents, told->FindBool("hard").value_or(false)))->Send(base::WriteJson(message).value_or(""));
}

}  // namespace cra_desktop

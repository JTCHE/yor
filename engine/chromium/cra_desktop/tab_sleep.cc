#include "cra_desktop/tab_sleep.h"

#include <memory>
#include <optional>
#include <string_view>
#include <utility>

#include "base/feature_list.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/memory_pressure_listener.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/supports_user_data.h"
#include "base/task/thread_pool.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/common/chrome_render_frame.mojom.h"
#include "components/performance_manager/freezing/freezing_policy.h"
#include "components/performance_manager/public/freezing/cannot_freeze_reason.h"
#include "components/performance_manager/public/freezing/freezing.h"
#include "components/performance_manager/public/graph/graph.h"
#include "components/performance_manager/public/graph/page_node.h"
#include "components/performance_manager/public/performance_manager.h"
#include "components/performance_manager/public/user_tuning/prefs.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/render_process_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/common/content_features.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"
#include "mojo/public/cpp/bindings/associated_remote.h"
#include "mojo/public/cpp/bindings/callback_helpers.h"
#include "partition_alloc/memory_reclaimer.h"
#include "third_party/blink/public/common/associated_interfaces/associated_interface_provider.h"

namespace cra_desktop {
namespace {

namespace freezing = performance_manager::freezing;

void Tell(const base::DictValue& told) {
  ShellLibrary::Get().Send("", base::WriteJson(told).value_or(""));
}

class MemoryWatch : public base::MemoryPressureListener {
 public:
  void OnMemoryPressure(base::MemoryPressureLevel level) override {
    Tell(base::DictValue().Set("do", "memory").Set("title", level == base::MEMORY_PRESSURE_LEVEL_CRITICAL   ? "critical"
                                                           : level == base::MEMORY_PRESSURE_LEVEL_MODERATE ? "warning"
                                                                                                           : "normal"));
  }

 private:
  base::MemoryPressureListenerRegistration registration_{base::MemoryPressureListenerTag::kTest, this,
                                                         /*ignore_repeated_notifications=*/true};
};

const char kVoteKey[] = "cra-freezing-vote";

struct Vote : public base::SupportsUserData::Data {
  explicit Vote(content::WebContents* contents) : vote(contents) {}
  freezing::FreezingVote vote;
};

const performance_manager::PageNode* FreezablePage(content::WebContents* contents) {
  auto* graph = performance_manager::PerformanceManager::GetGraph();
  return graph && graph->GetRegisteredObjectAs<performance_manager::FreezingPolicy>()
             ? performance_manager::PerformanceManager::GetPrimaryPageNodeForWebContents(contents).get()
             : nullptr;
}

base::ListValue Reasons(content::WebContents* contents) {
  base::ListValue list;
  if (const performance_manager::PageNode* page = FreezablePage(contents)) {
    const freezing::CanFreezeDetails details = freezing::GetCanFreezeDetailsForPageNode(page);
    for (const auto& reasons : {details.cannot_freeze_reasons, details.cannot_freeze_reasons_connected_pages}) {
      for (freezing::CannotFreezeReason reason : reasons) {
        list.Append(freezing::CannotFreezeReasonToString(reason));
      }
    }
  }
  return list;
}

using Then = base::OnceCallback<void(base::Value)>;
using Frame = mojo::AssociatedRemote<chrome::mojom::ChromeRenderFrame>;

// What `script` gives in `frame`, also when Chromium has frozen the page: ExecuteJavaScript waits for the thaw (page_edits.py's CraAsk).
void AskFrame(content::RenderFrameHost* frame, const std::u16string& script, bool main_world, Then then) {
  if (!frame->IsRenderFrameLive()) {
    std::move(then).Run(base::Value());
    return;
  }
  auto remote = std::make_unique<Frame>();
  frame->GetRemoteAssociatedInterfaces()->GetInterface(remote.get());
  chrome::mojom::ChromeRenderFrame* const asked = remote->get();
  asked->CraAsk(script, main_world,
                mojo::WrapCallbackWithDefaultInvokeIfNotRun(
                    base::BindOnce([](std::unique_ptr<Frame>, Then then, base::Value value) { std::move(then).Run(std::move(value)); },
                                   std::move(remote), std::move(then)),
                    base::Value()));
}

void AskedBoth(base::WeakPtr<content::WebContents> contents, const std::string& id, const std::string& token, base::DictValue told, base::Value unload) {
  if (!contents) {
    return;
  }
  if (unload.is_string()) {
    told.Set("beforeUnload", unload.GetString());
  }
  told.Set("reasons", Reasons(contents.get()));
  told.Set("devTools", content::DevToolsAgentHost::IsDebuggerAttached(contents.get()));
  Answer(id, token, base::Value(std::move(told)));
}

// The page's own onbeforeunload is seen from its own world alone.
constexpr std::string_view kOwnBeforeUnload = "typeof window.onbeforeunload === 'function' ? 'beforeunload' : ''";

void AskedTyped(base::WeakPtr<content::WebContents> contents, const std::string& id, const std::string& token, base::Value typed) {
  if (!contents) {
    return;
  }
  base::DictValue told;
  if (typed.is_string()) {
    told.Set("typed", typed.GetString());
  }
  AskFrame(contents->GetPrimaryMainFrame(), base::UTF8ToUTF16(kOwnBeforeUnload), /*main_world=*/true,
           base::BindOnce(&AskedBoth, contents, id, token, std::move(told)));
}

// As Chrome discards one: the page keeps its back and forward list, and showing it loads it again.
bool Discard(content::WebContents* contents) {
  if (!base::FeatureList::IsEnabled(features::kWebContentsDiscard)) {
    return false;
  }
  if (!contents->WasDiscarded()) {
    contents->GetPrimaryMainFrame()->GetProcess()->FastShutdownIfPossible(1u, /*skip_unload_handlers=*/false, /*ignore_workers=*/false,
                                                                          /*ignore_keep_alive=*/false, /*ignore_pending_reuse=*/false,
                                                                          /*use_outermost_main_frame_check=*/true);
    contents->Discard(base::DoNothing());
  }
  // Not when it was about to go elsewhere.
  return contents->WasDiscarded();
}

}  // namespace

void WatchMemory() {
  static base::NoDestructor<MemoryWatch> watch;
}

bool RunSleep(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  const std::string* token = run.FindString("title");
  if (verb == "sleepAsk" && text && token) {
    AskFrame(contents->GetPrimaryMainFrame(), base::UTF8ToUTF16(*text), /*main_world=*/false,
             base::BindOnce(&AskedTyped, contents->GetWeakPtr(), id, *token));
  } else if (verb == "sleepPage" && token) {
    Answer(id, *token, base::Value(Discard(contents)));
  } else if (verb == "wakePage") {
    // Nothing for a page that isn't asleep.
    contents->GetController().LoadIfNecessary();
  } else if (verb == "freezeVote") {
    if (run.FindInt("n").value_or(0) == 0) {
      contents->RemoveUserData(kVoteKey);
    } else if (!contents->GetUserData(kVoteKey) && FreezablePage(contents)) {
      contents->SetUserData(kVoteKey, std::make_unique<Vote>(contents));
    }
  } else {
    return false;
  }
  return true;
}

bool RunMemory(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (verb == "reclaimMemory") {
    // It walks every partition: not on the UI thread.
    base::ThreadPool::PostTask(FROM_HERE, {base::TaskPriority::BEST_EFFORT},
                               base::BindOnce([] { ::partition_alloc::MemoryReclaimer::Instance()->ReclaimAll(); }));
    return true;
  }
  if (verb != "keepActive") {
    return false;
  }
  const char* const pref = performance_manager::user_tuning::prefs::kTabDiscardingExceptionsWithTime;
  const std::string* folder = run.FindString("profile");
  const std::string* text = run.FindString("text");
  for (Profile* profile : g_browser_process->profile_manager()->GetLoadedProfiles()) {
    const std::string name = profile->GetBaseName().AsUTF8Unsafe();
    if (!folder) {
      Tell(base::DictValue()
               .Set("do", "keepsActive")
               .Set("profile", name)
               .Set("text", base::WriteJson(profile->GetPrefs()->GetDict(pref)).value_or("{}")));
    } else if (*folder == name && text) {
      if (std::optional<base::DictValue> sites = base::JSONReader::ReadDict(*text, base::JSON_PARSE_RFC)) {
        profile->GetPrefs()->SetDict(pref, std::move(*sites));
      }
    }
  }
  return true;
}

}  // namespace cra_desktop

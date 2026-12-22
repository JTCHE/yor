#include "cra_desktop/link_handlers.h"

#include <algorithm>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include "base/json/json_writer.h"
#include "base/strings/string_split.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/custom_handlers/protocol_handler_registry_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "components/custom_handlers/protocol_handler.h"
#include "components/custom_handlers/protocol_handler_registry.h"
#include "cra_desktop/shell_library.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

using custom_handlers::ProtocolHandler;
using custom_handlers::ProtocolHandlerRegistry;

base::ListValue Rows(ProtocolHandlerRegistry* registry) {
  base::ListValue rows;
  const auto add = [&](const ProtocolHandler& handler, bool blocked) {
    rows.Append(base::DictValue()
                    .Set("scheme", handler.protocol())
                    .Set("url", handler.url().spec())
                    .Set("host", handler.url().host())
                    .Set("isDefault", !blocked && registry->IsDefault(handler))
                    .Set("blocked", blocked));
  };
  std::vector<std::string> schemes;
  registry->GetRegisteredProtocols(&schemes);
  std::ranges::sort(schemes);
  for (const std::string& scheme : schemes) {
    for (const ProtocolHandler& handler : registry->GetHandlersFor(scheme)) {
      add(handler, false);
    }
  }
  for (const ProtocolHandler& handler : registry->GetIgnoredHandlers()) {
    add(handler, true);
  }
  return rows;
}

void Remove(ProtocolHandlerRegistry* registry, const ProtocolHandler& handler, bool blocked) {
  if (blocked && registry->IsIgnored(handler)) {
    registry->RemoveIgnoredHandler(handler);
  } else if (!blocked && registry->IsRegistered(handler)) {
    registry->RemoveHandler(handler);
  }
}

}  // namespace

bool RunLinkHandlers(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || (*verb != "linkHandlers" && *verb != "removeLinkHandler")) {
    return false;
  }
  const std::string *folder = run.FindString("text"), *site = run.FindString("title");
  const std::optional<std::pair<std::string_view, std::string_view>> removed = site ? base::SplitStringOnce(*site, ' ') : std::nullopt;
  base::DictValue profiles;
  for (Profile* profile : g_browser_process->profile_manager()->GetLoadedProfiles()) {
    ProtocolHandlerRegistry* registry = ProtocolHandlerRegistryFactory::GetForBrowserContext(profile);
    if (!registry) {
      continue;
    }
    const std::string name = profile->GetBaseName().AsUTF8Unsafe();
    if (*verb == "removeLinkHandler" && folder && *folder == name && removed) {
      Remove(registry, ProtocolHandler::CreateProtocolHandler(std::string(removed->first), GURL(removed->second)), run.FindInt("n").value_or(0) == 1);
    }
    profiles.Set(name, Rows(registry));
  }
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "linkHandlers").Set("text", base::WriteJson(profiles).value_or("{}"))).value_or("{}"));
  return true;
}

}  // namespace cra_desktop

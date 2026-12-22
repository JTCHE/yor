#include "cra_desktop/search_engines.h"

#include <map>
#include <memory>
#include <utility>

#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/search_engines/template_url_service_factory.h"
#include "components/omnibox/browser/omnibox_pref_names.h"
#include "components/prefs/pref_service.h"
#include "components/search_engines/template_url.h"
#include "components/search_engines/template_url_data.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/disable_reason.h"
#include "extensions/browser/extension_registrar.h"
#include "extensions/browser/extension_registry.h"

namespace cra_desktop {

// static
std::shared_ptr<SearchEngines> SearchEngines::For(Profile* profile) {
  static base::NoDestructor<std::map<Profile*, std::weak_ptr<SearchEngines>>> all;
  profile = profile->GetOriginalProfile();
  std::shared_ptr<SearchEngines> one = (*all)[profile].lock();
  if (!one) {
    one = std::make_shared<SearchEngines>(profile);
    (*all)[profile] = one;
  }
  return one;
}

SearchEngines::SearchEngines(Profile* profile) : profile_(profile) {
  // Arc's keywords take Tab alone (SiteSearch.takesArcSpaceDefault), until the settings page says otherwise.
  PrefService* prefs = profile->GetPrefs();
  if (const PrefService::Preference* space = prefs->FindPreference(omnibox::kKeywordSpaceTriggeringEnabled); space && space->IsDefaultValue()) {
    prefs->SetBoolean(omnibox::kKeywordSpaceTriggeringEnabled, false);
  }
  if (TemplateURLService* service = TemplateURLServiceFactory::GetForProfile(profile)) {
    service_.Observe(service);
    service->Load();
    if (service->loaded()) {
      Tell();
    }
  }
}

SearchEngines::~SearchEngines() = default;

void SearchEngines::OnTemplateURLServiceChanged() {
  Tell();
}

void SearchEngines::OnTemplateURLServiceShuttingDown() {
  service_.Reset();
}

void SearchEngines::Tell() {
  TemplateURLService* service = service_.GetSource();
  if (!service || !service->loaded()) {
    return;
  }
  base::ListValue engines;
  const auto add = [&](const TemplateURL& engine) {
    const TemplateURLData& data = engine.data();
    engines.Append(base::DictValue()
                       .Set("id", static_cast<double>(data.id.value()))
                       .Set("name", data.short_name())
                       .Set("keyword", data.keyword())
                       .Set("url", data.url())
                       .Set("suggest", data.suggestions_url)
                       .Set("icon", data.favicon_url.is_valid() ? data.favicon_url.spec() : "")
                       .Set("prepopulated", data.prepopulate_id)
                       .Set("replaceable", data.safe_for_autoreplace)
                       .Set("active", static_cast<int>(data.is_active))
                       .Set("starter", static_cast<int>(data.starter_pack_id))
                       .Set("guid", data.sync_guid));
  };
  const TemplateURL* current = service->GetDefaultSearchProvider();
  for (const TemplateURL* engine : service->GetTemplateURLs()) {
    if (engine->type() == TemplateURL::NORMAL || engine == current) {
      add(*engine);
    }
  }
  base::DictValue told;
  told.Set("do", "searchEngines");
  told.Set("on", profile_->GetPrefs()->GetBoolean(omnibox::kKeywordSpaceTriggeringEnabled));
  // The person picked it, or an extension did: Cra's older setting is left out of it.
  told.Set("back", service->default_search_provider_source() != DefaultSearchManager::FROM_FALLBACK);
  if (current) {
    told.Set("title", current->keyword());
    if (current->type() == TemplateURL::NORMAL_CONTROLLED_BY_EXTENSION) {
      const extensions::Extension* extension = extensions::ExtensionRegistry::Get(profile_)->enabled_extensions().GetByID(current->GetExtensionId());
      told.Set("url", current->GetExtensionId());
      told.Set("name", extension ? extension->name() : base::UTF16ToUTF8(current->short_name()));
    }
  }
  told.Set("engines", std::move(engines));
  std::string json = base::WriteJson(told).value_or("");
  if (json != told_ && ShellLibrary::Get().Send("", json)) {
    told_ = json;
  }
}

void SearchEngines::Pick(const base::DictValue& told) {
  TemplateURLService* service = service_.GetSource();
  const std::string* keyword = told.FindString("keyword");
  const std::string* url = told.FindString("url");
  if (!service || !keyword || !url) {
    return;
  }
  const auto text = [&](std::string_view key) {
    const std::string* found = told.FindString(key);
    return found ? *found : std::string();
  };
  const std::u16string name = base::UTF8ToUTF16(text("name")), key = base::UTF8ToUTF16(*keyword);
  const std::string guid = text("guid");
  TemplateURL* engine = guid.empty() ? nullptr : service->GetTemplateURLForGUID(guid);
  if (!engine) {
    engine = service->GetTemplateURLForKeyword(key);
  }
  if (engine && engine->prepopulate_id() == 0 && (engine->keyword() != key || engine->short_name() != name || engine->url() != *url)) {
    service->ResetTemplateURL(engine, name, key, *url);
  }
  if (!engine) {
    TemplateURLData data;
    data.SetShortName(name);
    data.SetKeyword(key);
    data.SetURL(*url);
    data.suggestions_url = text("suggest");
    data.favicon_url = GURL(text("icon"));
    data.is_active = TemplateURLData::ActiveStatus::kTrue;
    if (!guid.empty()) {
      data.sync_guid = guid;
    }
    engine = service->Add(std::make_unique<TemplateURL>(data));
  }
  if (engine) {
    service->SetUserSelectedDefaultSearchProvider(engine);
  }
}

void SearchEngines::TurnOff(const std::string& id) {
  extensions::ExtensionRegistrar::Get(profile_)->DisableExtension(id, {extensions::disable_reason::DISABLE_USER_ACTION});
}

}  // namespace cra_desktop

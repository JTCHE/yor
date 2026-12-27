#include "cra_desktop/search_engines.h"

#include <map>
#include <memory>
#include <optional>
#include <string_view>
#include <utility>

#include "base/containers/fixed_flat_set.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/search_engines/template_url_service_factory.h"
#include "chrome/common/pref_names.h"
#include "components/language/core/browser/pref_names.h"
#include "components/omnibox/browser/omnibox_pref_names.h"
#include "components/prefs/pref_service.h"
#include "components/search_engines/template_url.h"
#include "components/search_engines/template_url_data.h"
#include "components/search_engines/template_url_starter_pack_data.h"
#include "components/spellcheck/browser/pref_names.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/disable_reason.h"
#include "extensions/browser/extension_registrar.h"
#include "extensions/browser/extension_registry.h"

namespace cra_desktop {

namespace {

std::map<Profile*, std::unique_ptr<SearchEngines>>& All() {
  static base::NoDestructor<std::map<Profile*, std::unique_ptr<SearchEngines>>> all;
  return *all;
}

std::string FolderOf(Profile* profile) {
  return profile->GetBaseName().AsUTF8Unsafe();
}

}  // namespace

// static
SearchEngines* SearchEngines::For(Profile* profile) {
  profile = profile->GetOriginalProfile();
  std::unique_ptr<SearchEngines>& one = All()[profile];
  if (!one) {
    one = std::make_unique<SearchEngines>(profile);
  }
  return one.get();
}

// static
bool SearchEngines::Run(const std::string& verb, const std::string& folder, const std::string& text, int n) {
  static constexpr auto kVerbs = base::MakeFixedFlatSet<std::string_view>({"setSearchEngine", "seedSiteSearches", "turnOffExtension", "setSpellCheck", "setDownloads", "setProfileName"});
  const bool loads = verb == "loadProfile";
  if (!loads && !kVerbs.contains(verb)) {
    return false;
  }
  // A folder of Cra's own, never a path out of Chrome's.
  const std::string& name = loads ? text : folder;
  if (!IsProfileFolder(name)) {
    LOG(WARNING) << "Cra: no profile " << name;
    return true;
  }
  ProfileManager* profiles = g_browser_process->profile_manager();
  profiles->CreateProfileAsync(profiles->user_data_dir().AppendASCII(name),
                               base::BindOnce(
                                   [](const std::string& verb, const std::string& text, int n, Profile* profile) {
                                     if (profile) {
                                       For(profile)->Do(verb, text, n);
                                     }
                                   },
                                   verb, text, n));
  return true;
}

void SearchEngines::Do(const std::string& verb, const std::string& text, int n) {
  PrefService* prefs = profile_->GetPrefs();
  if (verb == "setSearchEngine") {
    if (std::optional<base::DictValue> engine = base::JSONReader::ReadDict(text, base::JSON_PARSE_RFC)) {
      Pick(*engine);
    }
  } else if (verb == "seedSiteSearches") {
    if (const std::optional<base::ListValue> steps = base::JSONReader::ReadList(text, base::JSON_PARSE_RFC)) {
      Seed(*steps);
    }
  } else if (verb == "turnOffExtension") {
    TurnOff(text);
  } else if (verb == "setSpellCheck") {
    prefs->SetBoolean(spellcheck::prefs::kSpellCheckEnable, text == "on");
  } else if (verb == "setProfileName") {
    // ProfileNames.chromiumPrefs: Chrome copies it to its own list.
    prefs->SetString(prefs::kProfileName, text);
    prefs->SetBoolean(prefs::kProfileUsingDefaultName, false);
  } else if (verb == "setDownloads") {
    const base::FilePath folder = PathFromShell(text);
    if (folder.empty()) {
      prefs->ClearPref(prefs::kDownloadDefaultDirectory);
    } else if (prefs->GetFilePath(prefs::kDownloadDefaultDirectory) != folder) {
      prefs->SetFilePath(prefs::kDownloadDefaultDirectory, folder);
      // A new folder is where the save dialog starts too.
      prefs->SetFilePath(prefs::kSaveFileDefaultDirectory, folder);
    }
    prefs->SetBoolean(prefs::kPromptForDownload, n == 1);
  }
}

SearchEngines::SearchEngines(Profile* profile) : profile_(profile) {
  // Arc's keywords take Tab alone (SiteSearch.takesArcSpaceDefault), until the settings page says otherwise.
  PrefService* prefs = profile->GetPrefs();
  if (const PrefService::Preference* space = prefs->FindPreference(omnibox::kKeywordSpaceTriggeringEnabled); space && space->IsDefaultValue()) {
    prefs->SetBoolean(omnibox::kKeywordSpaceTriggeringEnabled, false);
  }
  living_.Observe(profile);
  prefs_.Init(prefs);
  for (const char* pref : {language::prefs::kAcceptLanguages, spellcheck::prefs::kSpellCheckEnable}) {
    prefs_.Add(pref, base::BindRepeating(&SearchEngines::TellSettings, base::Unretained(this)));
  }
  TellSettings();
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

void SearchEngines::OnProfileWillBeDestroyed(Profile* profile) {
  All().erase(profile);  // Deletes this.
}

void SearchEngines::TellSettings() {
  PrefService* prefs = profile_->GetPrefs();
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue()
                                                   .Set("do", "profileSettings")
                                                   .Set("profile", FolderOf(profile_))
                                                   .Set("languages", prefs->GetString(language::prefs::kAcceptLanguages))
                                                   .Set("on", prefs->GetBoolean(spellcheck::prefs::kSpellCheckEnable)))
                                   .value_or(""));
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
  told.Set("profile", FolderOf(profile_));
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

// SiteSearchSeed's steps, as site_search.mm's Apply.
void SearchEngines::Seed(const base::ListValue& steps) {
  TemplateURLService* service = service_.GetSource();
  if (!service || !service->loaded()) {
    return;
  }
  for (const base::Value& step : steps) {
    const base::DictValue* told = step.GetIfDict();
    const auto text = [&](std::string_view key) {
      const std::string* found = told ? told->FindString(key) : nullptr;
      return found ? *found : std::string();
    };
    const std::u16string keyword = base::UTF8ToUTF16(text("keyword"));
    if (keyword.empty()) {
      continue;
    }
    if (TemplateURL* row = service->GetTemplateURLForKeyword(keyword)) {
      // Added by Chrome itself as the site was searched on, and left inactive.
      if (row->type() == TemplateURL::NORMAL && row->safe_for_autoreplace() && row->is_active() == TemplateURLData::ActiveStatus::kUnspecified &&
          row->prepopulate_id() == 0 && row->starter_pack_id() == template_url_starter_pack_data::StarterPackId::kNone) {
        service->SetIsActiveTemplateURL(row, true);
      }
      continue;
    }
    if (text("step") != "add" || text("name").empty() || text("url").empty()) {
      continue;
    }
    TemplateURLData data;
    data.SetShortName(base::UTF8ToUTF16(text("name")));
    data.SetKeyword(keyword);
    data.SetURL(text("url"));
    // Not Chrome's to replace: one it may swap for its own when the site is visited would come back after a removal.
    data.safe_for_autoreplace = false;
    data.is_active = TemplateURLData::ActiveStatus::kTrue;
    service->Add(std::make_unique<TemplateURL>(data));
  }
}

void SearchEngines::TurnOff(const std::string& id) {
  extensions::ExtensionRegistrar::Get(profile_)->DisableExtension(id, {extensions::disable_reason::DISABLE_USER_ACTION});
}

}  // namespace cra_desktop

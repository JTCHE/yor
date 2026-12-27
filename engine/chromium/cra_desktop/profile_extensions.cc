#include "cra_desktop/profile_extensions.h"

#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_reader.h"
#include "base/location.h"
#include "base/no_destructor.h"
#include "base/one_shot_event.h"
#include "base/scoped_observation.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/cra_engine_hooks.h"
#include "extensions/browser/crx_installer.h"
#include "chrome/browser/extensions/extension_install_prompt.h"
#include "chrome/browser/extensions/extension_util.h"
#include "extensions/browser/unpacked_installer.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/extensions.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/save_file.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/crx_file_info.h"
#include "extensions/browser/disable_reason.h"
#include "extensions/browser/extension_registrar.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/extension_system.h"
#include "extensions/browser/image_loader.h"
#include "extensions/browser/install/crx_install_error.h"
#include "extensions/browser/install_approval.h"
#include "extensions/browser/management_policy.h"
#include "extensions/browser/uninstall_reason.h"
#include "extensions/browser/webstore_installer.h"
#include "extensions/common/constants.h"
#include "extensions/common/extension.h"
#include "extensions/common/icons/extension_icon_set.h"
#include "extensions/common/extension_set.h"
#include "extensions/common/manifest.h"
#include "extensions/common/manifest_constants.h"
#include "extensions/common/manifest_handlers/icons_handler.h"
#include "ui/gfx/geometry/size.h"
#include "ui/gfx/image/image.h"

namespace cra_desktop {
namespace {

using extensions::Extension;
using extensions::ExtensionRegistry;
using extensions::mojom::ManifestLocation;

// ExtensionIcons.settingsPoints, drawn twice as fine.
constexpr int kLogo = 64;

std::string FolderOf(const Profile* profile) {
  return profile->GetOriginalProfile()->GetBaseName().AsUTF8Unsafe();
}

Profile* Loaded(const std::string& folder) {
  ProfileManager* profiles = g_browser_process ? g_browser_process->profile_manager() : nullptr;
  return profiles ? profiles->GetProfileByPath(profiles->user_data_dir().AppendASCII(folder)) : nullptr;
}

// --- Shared ones ---

struct Storage {
  std::string home;
  std::set<std::string> profiles;
};
struct SharedOnes {
  std::map<std::string, std::set<std::string>> managed;   // folder → ids
  std::map<std::string, Storage> storage;                 // id → whose
  std::map<std::string, std::unique_ptr<extensions::ManagementPolicy::Provider>> policies;
};
SharedOnes& Shared() {
  static base::NoDestructor<SharedOnes> shared;
  return *shared;
}

bool Manages(const std::string& folder, const std::string& id) {
  const auto found = Shared().managed.find(folder);
  return found != Shared().managed.end() && found->second.contains(id);
}

std::u16string ManagedHint() {
  return Text("Cra manages this extension. Remove it, or choose its profiles, in Cra's Settings ▸ Extensions.");
}

// Kept installed where it is shared; still turned on and off, and given its sites, as any other.
class Policy : public extensions::ManagementPolicy::Provider {
 public:
  explicit Policy(std::string folder) : folder_(std::move(folder)) {}
  std::string GetDebugPolicyProviderName() const override { return "Yor shared extensions"; }
  bool MustRemainInstalled(const Extension* extension, std::u16string* error) const override {
    if (!extension || !Manages(folder_, extension->id())) {
      return false;
    }
    if (error) {
      *error = ManagedHint();
    }
    return true;
  }

 private:
  const std::string folder_;
};

// The words chrome://extensions says of one (SharedExtensions.managedTitle, .removalHint), in Cra's language.
const cra::ManagedExtensionText* ManagedByCra(content::BrowserContext* context, const std::string& id) {
  if (!context || !Manages(FolderOf(Profile::FromBrowserContext(context)), id)) {
    return nullptr;
  }
  static const base::NoDestructor<cra::ManagedExtensionText> text([] {
    const std::u16string hint = ManagedHint();
    return cra::ManagedExtensionText{.title = base::UTF16ToUTF8(Text("Managed by Cra")), .error = hint, .hint = base::UTF16ToUTF8(hint)};
  }());
  return text.get();
}

const Storage* StorageOf(content::BrowserContext* context, const std::string& id, std::string& folder) {
  const auto found = Shared().storage.find(id);
  if (!context || found == Shared().storage.end()) {
    return nullptr;
  }
  folder = FolderOf(Profile::FromBrowserContext(context));
  return found->second.profiles.contains(folder) ? &found->second : nullptr;
}

void LoadSoon(const std::string& folder) {
  if (!Loaded(folder)) {
    WithProfile(&folder, base::DoNothing());
  }
}

content::BrowserContext* StorageContext(content::BrowserContext* context, const std::string& id) {
  std::string folder;
  const Storage* shared = StorageOf(context, id, folder);
  if (!shared || shared->home == folder) {
    return context;
  }
  if (Profile* home = Loaded(shared->home)) {
    return home;
  }
  // This profile's own until it has loaded.
  LoadSoon(shared->home);
  return context;
}

std::vector<content::BrowserContext*> StoragePeers(content::BrowserContext* context, const std::string& id) {
  std::vector<content::BrowserContext*> peers;
  std::string folder;
  const Storage* shared = StorageOf(context, id, folder);
  // Only the home has the data, so only it tells the others.
  if (shared && shared->home == folder) {
    for (const std::string& each : shared->profiles) {
      if (Profile* peer = each == folder ? nullptr : Loaded(each)) {
        peers.push_back(peer);
      }
    }
  }
  return peers;
}

void Share(const base::DictValue& told) {
  SharedOnes& shared = Shared();
  shared.managed.clear();
  shared.storage.clear();
  const auto strings = [](const base::ListValue* list) {
    std::set<std::string> out;
    if (list) {
      for (const base::Value& each : *list) {
        if (each.is_string()) {
          out.insert(each.GetString());
        }
      }
    }
    return out;
  };
  if (const base::DictValue* managed = told.FindDict("managed")) {
    for (const auto [folder, ids] : *managed) {
      shared.managed[folder] = strings(ids.GetIfList());
    }
  }
  if (const base::DictValue* storage = told.FindDict("storage")) {
    for (const auto [id, value] : *storage) {
      const base::DictValue* one = value.GetIfDict();
      if (const std::string* home = one ? one->FindString("home") : nullptr) {
        shared.storage[id] = {*home, strings(one->FindList("profiles"))};
      }
    }
  }
  cra::g_extension_storage_context = &StorageContext;
  cra::g_extension_storage_peers = &StoragePeers;
  std::set<std::string> homes;
  for (const auto& [id, one] : shared.storage) {
    homes.insert(one.home);
  }
  for (const std::string& home : homes) {
    LoadSoon(home);
  }
}

// --- One profile's ---

struct Listing {
  explicit Listing(std::string token) : token(std::move(token)) {}
  // Answered as the last logo has come.
  ~Listing() { Answer("", token, base::Value(std::move(rows))); }
  const std::string token;
  base::ListValue rows;
};

void List(const std::string& token, Profile* profile) {
  auto listing = std::make_shared<Listing>(token);
  if (!profile) {
    return;
  }
  const ExtensionRegistry* registry = ExtensionRegistry::Get(profile);
  const extensions::ExtensionSet all = registry->GenerateInstalledExtensionsSet();
  for (const scoped_refptr<const Extension>& one : all) {
    // What a person installed: not Chrome's own parts, a theme or an old Chrome app.
    if (!one->is_extension() || extensions::Manifest::IsComponentLocation(one->location())) {
      continue;
    }
    base::DictValue row;
    row.Set("id", one->id());
    row.Set("name", one->name());
    row.Set("version", one->VersionString());
    if (const std::string* description = one->manifest()->FindStringPath(extensions::manifest_keys::kDescription)) {
      row.Set("description", *description);
    }
    row.Set("on", registry->enabled_extensions().Contains(one->id()));
    row.Set("store", one->from_webstore());
    if (extensions::Manifest::IsUnpackedLocation(one->location())) {
      row.Set("folder", one->path().AsUTF8Unsafe());
    }
    extensions::ImageLoader::Get(profile)->LoadImageAsync(
        one.get(), extensions::IconsInfo::GetIconResource(one.get(), kLogo, ExtensionIconSet::Match::kBigger), gfx::Size(kLogo, kLogo),
        base::BindOnce(
            [](std::shared_ptr<Listing> listing, base::DictValue row, const gfx::Image& logo) {
              if (std::string picture = PictureOf(logo.AsImageSkia()); !picture.empty()) {
                row.Set("logo", std::move(picture));
              }
              listing->rows.Append(std::move(row));
            },
            listing, std::move(row)));
  }
}

// The page the store's file is downloaded for: never shown, gone with the install or its profile.
class InstallPage : public base::RefCountedThreadSafe<InstallPage>, public ProfileObserver {
 public:
  explicit InstallPage(Profile* profile) : contents_(content::WebContents::Create(content::WebContents::CreateParams(profile))) { watch_.Observe(profile); }
  content::WebContents* contents() { return contents_.get(); }
  void OnProfileWillBeDestroyed(Profile* profile) override {
    watch_.Reset();
    contents_.reset();
  }

 private:
  friend class base::RefCountedThreadSafe<InstallPage>;
  ~InstallPage() override = default;
  std::unique_ptr<content::WebContents> contents_;
  base::ScopedObservation<Profile, ProfileObserver> watch_{this};
};

// As the store's Add to Chrome does, without its question: the person chose the profiles.
void Add(const std::string& id, const std::string& token, Profile* profile) {
  const auto say = [&](const std::string& wrong) { Answer("", token, base::Value(wrong)); };
  if (!profile) {
    return say("no profile");
  }
  const Extension* there = ExtensionRegistry::Get(profile)->GetInstalledExtension(id);
  if (there && there->from_webstore()) {
    return say("");
  }
  const Extension* model = nullptr;
  for (Profile* other : g_browser_process->profile_manager()->GetLoadedProfiles()) {
    const Extension* one = ExtensionRegistry::Get(other)->GetInstalledExtension(id);
    if (one && one->from_webstore()) {
      model = one;
    }
  }
  if (!model) {
    return say("no profile has it");
  }
  std::unique_ptr<extensions::InstallApproval> approval = extensions::InstallApproval::CreateWithNoInstallPrompt(
      profile, id, model->manifest()->value()->Clone(), /*strict_manifest_check=*/false);
  approval->skip_post_install_ui = true;
  approval->use_app_installed_bubble = false;
  auto page = base::MakeRefCounted<InstallPage>(profile);
  auto installer = base::MakeRefCounted<extensions::WebstoreInstaller>(
      profile, base::BindOnce([](scoped_refptr<InstallPage>, const std::string& token, const std::string&) { Answer("", token, base::Value("")); }, page, token),
      base::BindOnce([](scoped_refptr<InstallPage>, const std::string& token, const std::string&, const std::string& error,
                        extensions::WebstoreInstaller::FailureReason) { Answer("", token, base::Value(error.empty() ? "install failed" : error)); },
                     page, token),
      page->contents(), id, std::move(approval), extensions::WebstoreInstaller::INSTALL_SOURCE_OTHER);
  installer->Start();
}

// One the store doesn't have, from its own signed file, without a question: the person has it in another profile. Chrome
// checks the signature, that it is that extension and that it asks for no more than the copy there is, then updates it
// from its own address.
void AddPackage(const std::string& id, const base::FilePath& file, const std::string& token, Profile* profile) {
  const auto say = [&](const std::string& wrong) { Answer("", token, base::Value(wrong)); };
  if (!profile || profile->IsOffTheRecord()) {
    return say("no profile");
  }
  if (ExtensionRegistry::Get(profile)->GetInstalledExtension(id)) {
    return say("");
  }
  const Extension* model = nullptr;
  for (Profile* other : g_browser_process->profile_manager()->GetLoadedProfiles()) {
    if (const Extension* one = ExtensionRegistry::Get(other)->GetInstalledExtension(id)) {
      model = one;
    }
  }
  if (!model) {
    return say("no profile has it");
  }
  std::unique_ptr<extensions::InstallApproval> approval = extensions::InstallApproval::CreateWithNoInstallPrompt(
      profile, id, model->manifest()->value()->Clone(), /*strict_manifest_check=*/false);
  scoped_refptr<extensions::CrxInstaller> installer = extensions::CrxInstaller::Create(profile, nullptr, approval.get());
  installer->set_allow_silent_install(true);
  installer->set_error_on_unsupported_requirements(true);
  installer->set_off_store_install_allow_reason(extensions::CrxInstaller::OffStoreInstallAllowedFromSettingsPage);
  installer->set_install_immediately(true);
  installer->AddInstallerCallback(base::BindOnce(
      [](const std::string& token, const std::optional<extensions::CrxInstallError>& error) {
        const std::string wrong = error ? base::UTF16ToUTF8(error->message()) : std::string();
        Answer("", token, base::Value(error && wrong.empty() ? "install failed" : wrong));
      },
      token));
  installer->InstallCrx(file);
}

void Drop(const std::string& id, const std::string& token, Profile* profile) {
  std::u16string error;
  if (profile && ExtensionRegistry::Get(profile)->GetInstalledExtension(id) &&
      !extensions::ExtensionRegistrar::Get(profile)->UninstallExtension(id, extensions::UNINSTALL_REASON_USER_INITIATED, &error)) {
    Answer("", token, base::Value(error.empty() ? "not removed" : base::UTF16ToUTF8(error)));
    return;
  }
  Answer("", token, base::Value(profile ? "" : "no profile"));
}

void Switch(const std::string& id, bool on, Profile* profile) {
  if (!profile || !ExtensionRegistry::Get(profile)->GetInstalledExtension(id)) {
    return;
  }
  if (on) {
    extensions::ExtensionRegistrar::Get(profile)->EnableExtension(id);
  } else {
    extensions::ExtensionRegistrar::Get(profile)->DisableExtension(id, {extensions::disable_reason::DISABLE_USER_ACTION});
  }
}

// `then` once the profile and its extensions are loaded.
void WithExtensions(const std::string* folder, base::OnceCallback<void(Profile*)> then) {
  WithProfile(folder, base::BindOnce(
                          [](base::OnceCallback<void(Profile*)> then, Profile* profile) {
                            if (!profile) {
                              std::move(then).Run(nullptr);
                              return;
                            }
                            extensions::ExtensionSystem::Get(profile)->ready().Post(
                                FROM_HERE, base::BindOnce(
                                               [](base::OnceCallback<void(Profile*)> then, base::WeakPtr<Profile> profile) { std::move(then).Run(profile.get()); },
                                               std::move(then), profile->GetWeakPtr()));
                          },
                          std::move(then)));
}

void InstallCrx(const std::string& token, gfx::NativeWindow over, base::WeakPtr<Profile> profile, const base::FilePath& file) {
  if (!profile) {
    return;
  }
  // Chrome's own, which checks its signature; Cra's window asks (install_prompt.h).
  scoped_refptr<extensions::CrxInstaller> installer =
      extensions::CrxInstaller::Create(profile.get(), std::make_unique<ExtensionInstallPrompt>(
                                                                     profile.get(), over, std::make_unique<extensions::InstallPromptData>(extensions::InstallPromptData::INSTALL_PROMPT)));
  installer->set_error_on_unsupported_requirements(true);
  installer->set_off_store_install_allow_reason(extensions::CrxInstaller::OffStoreInstallAllowedFromSettingsPage);
  installer->set_install_immediately(true);
  installer->AddInstallerCallback(base::BindOnce(
      [](const std::string& token, const std::optional<extensions::CrxInstallError>& error) {
        Answer("", token, base::Value(error ? base::UTF16ToUTF8(error->message()) : std::string()));
      },
      token));
  installer->InstallCrx(file);
}

void InstallFolder(const std::string& token, base::WeakPtr<Profile> profile, const base::FilePath& folder) {
  if (!profile) {
    return;
  }
  // Chrome turns one off again without it: whoever adds a folder means it to run.
  extensions::util::SetDeveloperModeForProfile(profile.get(), true);
  scoped_refptr<extensions::UnpackedInstaller> installer = extensions::UnpackedInstaller::Create(profile.get());
  installer->set_be_noisy_on_failure(false);
  installer->set_completion_callback(base::BindOnce(
      [](const std::string& token, const Extension*, const base::FilePath&, const std::u16string& error) { Answer("", token, base::Value(base::UTF16ToUTF8(error))); }, token));
  installer->Load(folder);
}

}  // namespace

bool RunProfileExtensions(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string *text = run.FindString("text"), *title = run.FindString("title"), *folder = run.FindString("profile");
  const std::string token = title ? *title : "";
  if (verb == "listExtensions") {
    WithExtensions(folder, base::BindOnce(&List, token));
  } else if (verb == "addExtension" && text) {
    WithExtensions(folder, base::BindOnce(&Add, *text, token));
  } else if (const std::string* file = run.FindString("json"); verb == "addPackage" && text && file) {
    WithExtensions(folder, base::BindOnce(&AddPackage, *text, base::FilePath::FromUTF8Unsafe(*file), token));
  } else if (verb == "loadExtension" && text) {
    // One a profile runs from a folder, for a container.
    WithExtensions(folder, base::BindOnce(
                               [](const std::string& token, const base::FilePath& from, Profile* profile) {
                                 InstallFolder(token, profile ? profile->GetWeakPtr() : nullptr, from);
                               },
                               token, base::FilePath::FromUTF8Unsafe(*text)));
  } else if (verb == "dropExtension" && text) {
    WithExtensions(folder, base::BindOnce(&Drop, *text, token));
  } else if (verb == "switchExtension" && text) {
    WithExtensions(folder, base::BindOnce(&Switch, *text, run.FindInt("n").value_or(0) == 1));
  } else if (verb == "shareExtensions" && text) {
    Share(base::JSONReader::ReadDict(*text, base::JSON_PARSE_RFC).value_or(base::DictValue()));
  } else {
    return false;
  }
  return true;
}

bool RunExtensionPicks(const base::DictValue& run, gfx::NativeWindow over) {
  const std::string& verb = *run.FindString("do");
  if (verb != "pickExtension" && verb != "pickCrx") {
    return false;
  }
  const std::string *text = run.FindString("text"), *title = run.FindString("title");
  WithExtensions(run.FindString("profile"), base::BindOnce(
                                                [](bool crx, const std::string& token, const std::string& title, gfx::NativeWindow over, Profile* profile) {
                                                  if (!profile) {
                                                    return;
                                                  }
                                                  if (crx) {
                                                    PickFile(profile, over, base::BindOnce(&InstallCrx, token, over, profile->GetWeakPtr()));
                                                  } else {
                                                    PickFolder(profile, over, title, base::BindOnce(&InstallFolder, token, profile->GetWeakPtr()));
                                                  }
                                                },
                                                verb == "pickCrx", title ? *title : "", text ? *text : "", over));
  return true;
}

void WatchSharedExtensions(Profile* profile) {
  if (!profile || !profile->IsRegularProfile()) {
    return;
  }
  cra::g_extension_managed = &ManagedByCra;
  extensions::ManagementPolicy* policy = extensions::ExtensionSystem::Get(profile)->management_policy();
  if (!policy) {
    return;
  }
  std::unique_ptr<extensions::ManagementPolicy::Provider>& mine = Shared().policies[FolderOf(profile)];
  if (!mine) {
    mine = std::make_unique<Policy>(FolderOf(profile));
  }
  policy->RegisterProvider(mine.get());
}

}  // namespace cra_desktop

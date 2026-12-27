// What Chrome keeps for a profile and Cra's settings show: its search engines, languages and spelling, told to the shell as
// they change, and set as the shell asks.
#ifndef CRA_DESKTOP_SEARCH_ENGINES_H_
#define CRA_DESKTOP_SEARCH_ENGINES_H_

#include <memory>
#include <string>

#include "base/functional/callback_forward.h"

#include "base/memory/raw_ptr.h"
#include "base/scoped_observation.h"
#include "base/values.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "components/prefs/pref_change_registrar.h"
#include "components/search_engines/template_url_service.h"
#include "components/search_engines/template_url_service_observer.h"

class Profile;

namespace cra_desktop {

class SearchEngines : public TemplateURLServiceObserver, public ProfileObserver {
 public:
  // The profile's one, there as long as it is, for its incognito windows too.
  static SearchEngines* For(Profile* profile);
  // The one of the profile in `folder`, which is loaded first when it isn't. False for any order but these on a profile.
  static bool Run(const std::string& verb, const std::string& folder, const std::string& text, int n);
  explicit SearchEngines(Profile* profile);
  ~SearchEngines() override;

  void Tell();
  // Makes the engine `told` (as Tell writes one) the default, added or changed first when the list doesn't have it as it is.
  void Pick(const base::DictValue& told);
  void Seed(const base::ListValue& steps);
  // Turns off the extension `id`, which sets the default.
  void TurnOff(const std::string& id);

  void OnTemplateURLServiceChanged() override;
  void OnTemplateURLServiceShuttingDown() override;
  void OnProfileWillBeDestroyed(Profile* profile) override;

 private:
  void Do(const std::string& verb, const std::string& text, int n);
  void TellSettings();

  const raw_ptr<Profile> profile_;
  std::string told_;
  PrefChangeRegistrar prefs_;
  base::ScopedObservation<Profile, ProfileObserver> living_{this};
  base::ScopedObservation<TemplateURLService, TemplateURLServiceObserver> service_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SEARCH_ENGINES_H_

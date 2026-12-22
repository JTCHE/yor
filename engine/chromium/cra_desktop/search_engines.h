// The profile's search engines, Chrome's own list: told to the shell as they change, and the default the shell picks.
#ifndef CRA_DESKTOP_SEARCH_ENGINES_H_
#define CRA_DESKTOP_SEARCH_ENGINES_H_

#include <memory>
#include <string>

#include "base/memory/raw_ptr.h"
#include "base/scoped_observation.h"
#include "base/values.h"
#include "components/search_engines/template_url_service.h"
#include "components/search_engines/template_url_service_observer.h"

class Profile;

namespace cra_desktop {

class SearchEngines : public TemplateURLServiceObserver {
 public:
  // The profile's one, for each of its windows, the incognito ones too.
  static std::shared_ptr<SearchEngines> For(Profile* profile);
  explicit SearchEngines(Profile* profile);
  ~SearchEngines() override;

  void Tell();
  // Makes the engine `told` (as Tell writes one) the default, added or changed first when the list doesn't have it as it is.
  void Pick(const base::DictValue& told);
  // Turns off the extension `id`, which sets the default.
  void TurnOff(const std::string& id);

  void OnTemplateURLServiceChanged() override;
  void OnTemplateURLServiceShuttingDown() override;

 private:
  const raw_ptr<Profile> profile_;
  std::string told_;
  base::ScopedObservation<TemplateURLService, TemplateURLServiceObserver> service_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SEARCH_ENGINES_H_

#include "cra_desktop/interface_ui.h"

#include <memory>
#include <string>

#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/logging.h"
#include "base/memory/ref_counted_memory.h"
#include "base/task/thread_pool.h"
#include "base/values.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/webui/fileicon_source.h"
#include "content/public/browser/url_data_source.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_ui.h"
#include "content/public/browser/web_ui_data_source.h"
#include "content/public/browser/web_ui_message_handler.h"
#include "cra_desktop/capture.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/easel_live.h"
#include "cra_desktop/media.h"
#include "cra_desktop/page_icons.h"
#include "cra_desktop/shell_library.h"
#include "services/network/public/mojom/content_security_policy.mojom.h"

namespace cra_desktop {
namespace {

scoped_refptr<base::RefCountedMemory> ReadInterfaceFile(const std::string& file) {
  std::string bytes;
  if (file.empty() || !base::ReadFileToString(CraFolder().AppendASCII("ui").AppendUTF8(file), &bytes)) {
    LOG(ERROR) << "Cra: no interface file " << file;
    return nullptr;
  }
  return base::MakeRefCounted<base::RefCountedString>(std::move(bytes));
}

// chrome.send("cra", [json]) from the interface; craEngine's functions to it.
class InterfaceHandler : public content::WebUIMessageHandler {
 public:
  void RegisterMessages() override {
    web_ui()->RegisterMessageCallback(
        "cra", base::BindRepeating(&InterfaceHandler::OnMessage, base::Unretained(this)));
  }
  void OnJavascriptDisallowed() override {
    if (CraView* view = View()) {
      view->SetInterface({});
    }
  }

 private:
  CraView* View() { return CraView::FromInterface(web_ui()->GetWebContents()); }

  void OnMessage(const base::ListValue& args) {
    CraView* view = View();
    if (!view || args.size() != 1 || !args[0].is_string()) {
      return;
    }
    if (!IsJavascriptAllowed()) {
      AllowJavascript();
      view->SetInterface(base::BindRepeating(&InterfaceHandler::Call, weak_factory_.GetWeakPtr()));
    }
    view->OnInterfaceMessage(args[0].GetString());
  }

  void Call(const std::string& function, const std::string& json) {
    if (IsJavascriptAllowed()) {
      CallJavascriptFunction("craEngine." + function, base::Value(json));
    }
  }

  base::WeakPtrFactory<InterfaceHandler> weak_factory_{this};
};

}  // namespace

InterfaceUI::InterfaceUI(content::WebUI* web_ui) : WebUIController(web_ui) {
  Profile* profile = Profile::FromWebUI(web_ui);
  content::WebUIDataSource* source = content::WebUIDataSource::CreateAndAdd(profile, kInterfaceHost);
  source->SetRequestFilter(base::BindRepeating([](const std::string&) { return true; }),
                           base::BindRepeating([](base::WeakPtr<Profile> profile, const std::string& path, content::WebUIDataSource::GotDataCallback done) {
                             if (const std::string id = PictureTab(path); !id.empty()) {
                               std::move(done).Run(CraView::Picture(id));
                               return;
                             }
                             if (const std::string id = PictureTab(path, "away/"); !id.empty()) {
                               std::move(done).Run(CraView::Away(id));
                               return;
                             }
                             if (const std::string id = PictureTab(path, "peek/"); !id.empty()) {
                               std::move(done).Run(CraView::PeekPicture(id));
                               return;
                             }
                             if (const std::string n = PictureTab(path, "capture/", ".png"); !n.empty()) {
                               std::move(done).Run(CapturePicture(n));
                               return;
                             }
                             if (const std::string id = PictureTab(path, "easel/"); !id.empty()) {
                               std::move(done).Run(EaselLivePicture(id));
                               return;
                             }
                             if (path.starts_with("icon.png?")) {
                               IconPicture(profile.get(), path, std::move(done));
                               return;
                             }
                             // Its name ends as a picture's: from that Chrome says what it is.
                             if (path.starts_with("media/thumb.png?")) {
                               MediaThumbnail(path, std::move(done));
                               return;
                             }
                             base::ThreadPool::PostTaskAndReplyWithResult(
                                 FROM_HERE, {base::MayBlock(), base::TaskPriority::USER_BLOCKING},
                                 base::BindOnce(&ReadInterfaceFile, InterfaceFile(path)), std::move(done));
                           }, profile->GetWeakPtr()));
  source->OverrideContentSecurityPolicy(network::mojom::CSPDirectiveName::ImgSrc, "img-src 'self' chrome://fileicon cra-media: data:;");
  source->OverrideContentSecurityPolicy(network::mojom::CSPDirectiveName::MediaSrc, "media-src 'self' cra-media:;");
  // Svelte sets its own templates' markup through a policy Chrome's list doesn't have.
  source->DisableTrustedTypesCSP();
  content::URLDataSource::Add(profile, std::make_unique<FileIconSource>());
  web_ui->AddMessageHandler(std::make_unique<InterfaceHandler>());
}

InterfaceUI::~InterfaceUI() = default;

}  // namespace cra_desktop

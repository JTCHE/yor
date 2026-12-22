#include "cra_desktop/translator.h"

#include <algorithm>
#include <memory>
#include <optional>
#include <utility>
#include <vector>

#include "base/barrier_callback.h"
#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/i18n/language_tag.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/ref_counted_memory.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/task/thread_pool.h"
#include "chrome/app/chrome_command_ids.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "chrome/browser/translate/chrome_translate_client.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "components/translate/content/browser/content_translate_driver.h"
#include "components/translate/core/browser/translate_driver.h"
#include "components/translate/core/common/language_detection_details.h"
#include "components/translate/core/language_detection/language_detection_util.h"
#include "content/public/browser/context_menu_params.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_delegate.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/browser/web_contents_user_data.h"
#include "content/public/browser/web_ui.h"
#include "content/public/browser/web_ui_data_source.h"
#include "content/public/browser/web_ui_message_handler.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"
#include "mojo/public/cpp/bindings/callback_helpers.h"
#include "services/network/public/mojom/content_security_policy.mojom.h"
#include "third_party/blink/public/mojom/forms/form_control_type.mojom.h"
#include "ui/gfx/geometry/point.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/text_elider.h"
#include "ui/menus/simple_menu_model.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

void Tell(std::string_view what, std::string_view text = "") {
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "translator").Set("title", what).Set("text", text)).value_or("{}"));
}

// The page that translates: hidden, awake while it is there, in a process of its own.
class Translator : public content::WebContentsDelegate, public content::WebContentsObserver, public ProfileObserver {
 public:
  Translator(Profile* profile, base::FilePath languages) : languages_(std::move(languages)) {
    watched_.Observe(profile);
    content::WebContents::CreateParams params(profile);
    params.initially_hidden = true;
    contents_ = content::WebContents::Create(params);
    contents_->SetDelegate(this);
    // A hidden page's process is the last to get the processor.
    awake_ = contents_->IncrementCapturerCount(gfx::Size(1, 1), /*stay_hidden=*/false, /*stay_awake=*/false, /*is_activity=*/false);
    Observe(contents_.get());
  }
  ~Translator() override {
    Observe(nullptr);
    if (contents_) {
      contents_->SetDelegate(nullptr);
    }
  }

  void Load() { contents_->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(GURL("chrome://yor-translator/"))); }
  bool Holds(const content::WebContents* contents) const { return contents_.get() == contents; }
  const base::FilePath& languages() const { return languages_; }

  void SetPage(base::RepeatingCallback<void(const std::string&)> say) { say_ = std::move(say); }
  void Say(const std::string& text) {
    if (say_) {
      say_.Run(text);
    }
  }

  // content::WebContentsDelegate: it opens nothing.
  bool IsWebContentsCreationOverridden(content::RenderFrameHost*,
                                       content::SiteInstance*,
                                       content::mojom::WindowContainerType,
                                       const GURL&,
                                       const std::string&,
                                       const GURL&) override {
    return true;
  }
  void CanDownload(const GURL&, const std::string&, base::OnceCallback<void(bool)> callback) override { std::move(callback).Run(false); }

  // content::WebContentsObserver:
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus) override;

  // ProfileObserver:
  void OnProfileWillBeDestroyed(Profile*) override;

 private:
  const base::FilePath languages_;
  std::unique_ptr<content::WebContents> contents_;
  base::ScopedClosureRunner awake_;
  base::RepeatingCallback<void(const std::string&)> say_;
  base::ScopedObservation<Profile, ProfileObserver> watched_{this};
};

std::unique_ptr<Translator>& Current() {
  static base::NoDestructor<std::unique_ptr<Translator>> current;
  return *current;
}

// Not under a call of its own.
void Close() {
  if (Current()) {
    base::SequencedTaskRunner::GetCurrentDefault()->DeleteSoon(FROM_HERE, std::move(Current()));
  }
}

void Translator::PrimaryMainFrameRenderProcessGone(base::TerminationStatus) {
  // One already closed says nothing.
  if (Current().get() == this) {
    Close();
    Tell("gone");
  }
}

void Translator::OnProfileWillBeDestroyed(Profile*) {
  // Its page doesn't outlive it.
  watched_.Reset();
  Observe(nullptr);
  awake_.RunAndReset();
  contents_->SetDelegate(nullptr);
  contents_.reset();
  if (Current().get() == this) {
    Close();
  }
}

scoped_refptr<base::RefCountedMemory> ReadTranslatorFile(const base::FilePath& file) {
  std::string bytes;
  if (file.empty() || !base::ReadFileToString(file, &bytes)) {
    LOG(ERROR) << "translator: no file " << file.BaseName();
    return nullptr;
  }
  return base::MakeRefCounted<base::RefCountedString>(std::move(bytes));
}

// chrome.send("translator", [json]) from engine.js; craTranslator.say to it.
class TranslatorHandler : public content::WebUIMessageHandler {
 public:
  void RegisterMessages() override {
    web_ui()->RegisterMessageCallback("translator", base::BindRepeating(&TranslatorHandler::OnMessage, base::Unretained(this)));
  }

 private:
  void OnMessage(const base::ListValue& args) {
    Translator* translator = Current().get();
    if (!translator || !translator->Holds(web_ui()->GetWebContents()) || args.size() != 1 || !args[0].is_string()) {
      return;
    }
    if (!IsJavascriptAllowed()) {
      AllowJavascript();
      translator->SetPage(base::BindRepeating(&TranslatorHandler::Say, weak_factory_.GetWeakPtr()));
    }
    Tell("said", args[0].GetString());
  }
  void Say(const std::string& json) {
    if (IsJavascriptAllowed()) {
      CallJavascriptFunction("craTranslator.say", base::Value(json));
    }
  }

  base::WeakPtrFactory<TranslatorHandler> weak_factory_{this};
};

// Each document's language, as Chromium finds it (translate_agent.cc, in the page's own process).
class Language : public content::WebContentsUserData<Language>, public translate::TranslateDriver::LanguageDetectionObserver {
 public:
  ~Language() override {
    if (driver_) {
      driver_->RemoveLanguageDetectionObserver(this);
    }
  }

  std::u16string row;  // of its menu

  // translate::TranslateDriver::LanguageDetectionObserver:
  void OnTranslateDriverDestroyed(translate::TranslateDriver* driver) override {
    driver->RemoveLanguageDetectionObserver(this);
    driver_ = nullptr;
  }
  void OnLanguageDetermined(const translate::LanguageDetectionDetails& details) override {
    const std::string id = CraView::TabAnywhere(&GetWebContents());
    if (id.empty() || !details.url.SchemeIsHTTPOrHTTPS()) {
      return;
    }
    base::DictValue told;
    told.Set("do", "pageLanguage");
    told.Set("id", id);
    told.Set("url", GetWebContents().GetLastCommittedURL().spec());
    told.Set("title", details.adopted_language);
    told.Set("on", details.has_notranslate);
    ShellLibrary::Get().Send(CraView::WindowOf(&GetWebContents()), base::WriteJson(told).value_or("{}"));
  }

 private:
  explicit Language(content::WebContents* contents) : content::WebContentsUserData<Language>(*contents) {
    ChromeTranslateClient::CreateForWebContents(contents);
    driver_ = ChromeTranslateClient::FromWebContents(contents)->translate_driver();
    driver_->AddLanguageDetectionObserver(this);
  }

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  raw_ptr<translate::TranslateDriver> driver_ = nullptr;
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(Language);

// A web page's frame that can run a script, not an extension's in it.
bool Takes(content::RenderFrameHost* frame) {
  return frame->IsRenderFrameLive() && !frame->GetLastCommittedURL().SchemeIs("chrome-extension");
}

using FrameAnswer = std::pair<int, std::string>;

void EvaluateFrames(content::WebContents* contents, const std::string& id, const std::u16string& script, const std::string* token) {
  std::vector<content::RenderFrameHost*> frames;
  contents->GetPrimaryMainFrame()->ForEachRenderFrameHost([&](content::RenderFrameHost* frame) {
    if (Takes(frame)) {
      frames.push_back(frame);
    }
  });
  if (!token) {
    for (content::RenderFrameHost* frame : frames) {
      frame->ExecuteJavaScriptInIsolatedWorld(script, base::NullCallback(), ISOLATED_WORLD_ID_CHROME_INTERNAL);
    }
    return;
  }
  // At once when there are none.
  const auto each = base::BarrierCallback<FrameAnswer>(frames.size(), base::BindOnce(
                                                                          [](const std::string& id, const std::string& token, std::vector<FrameAnswer> answers) {
                                                                            base::DictValue said;
                                                                            for (auto& [frame, text] : answers) {
                                                                              if (!text.empty()) {
                                                                                said.Set(base::NumberToString(frame), std::move(text));
                                                                              }
                                                                            }
                                                                            Answer(id, token, base::Value(std::move(said)));
                                                                          },
                                                                          id, *token));
  for (content::RenderFrameHost* frame : frames) {
    const int number = frame->GetFrameTreeNodeId().value();
    // A frame that goes meanwhile never answers.
    frame->ExecuteJavaScriptInIsolatedWorld(
        script,
        mojo::WrapCallbackWithDefaultInvokeIfNotRun(
            base::BindOnce([](base::RepeatingCallback<void(FrameAnswer)> each, int number, base::Value said) { each.Run({number, said.is_string() ? said.GetString() : ""}); }, each,
                           number),
            base::Value()),
        ISOLATED_WORLD_ID_CHROME_INTERNAL);
  }
}

void EvaluateFrame(content::WebContents* contents, int number, const std::u16string& script) {
  contents->GetPrimaryMainFrame()->ForEachRenderFrameHost([&](content::RenderFrameHost* frame) {
    if (frame->GetFrameTreeNodeId().value() == number && Takes(frame)) {
      frame->ExecuteJavaScriptInIsolatedWorld(script, base::NullCallback(), ISOLATED_WORLD_ID_CHROME_INTERNAL);
    }
  });
}

// The language `text` is in, by Chromium's own reader (CLD3), "" when it can't tell. The person asked for this text.
std::string LanguageOf(const std::u16string& text) {
  std::string start;
  base::TruncateUTF8ToByteSize(base::UTF16ToUTF8(text), 2000, &start);
  bool reliable = false;
  float score = 0;
  const std::optional<base::i18n::LanguageTag> language = translate::DetermineTextLanguage(start, &reliable, score);
  return language && reliable ? std::string(language->tag_string()) : "";
}

}  // namespace

bool TranslatorUIConfig::IsWebUIEnabled(content::BrowserContext*) {
  return Current() != nullptr;
}

TranslatorUI::TranslatorUI(content::WebUI* web_ui) : WebUIController(web_ui) {
  content::WebUIDataSource* source = content::WebUIDataSource::CreateAndAdd(Profile::FromWebUI(web_ui), kTranslatorHost);
  source->SetRequestFilter(base::BindRepeating([](const std::string&) { return true; }),
                           base::BindRepeating([](const std::string& path, content::WebUIDataSource::GotDataCallback done) {
                             base::FilePath file;
                             if (const std::string model = TranslatorModel(path); !model.empty()) {
                               file = Current() ? Current()->languages().AppendASCII(model) : base::FilePath();
                             } else if (const std::string own = InterfaceFile(path); !own.empty()) {
                               file = CraFolder().AppendASCII("ui").AppendASCII("translator").AppendUTF8(own);
                             }
                             base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::MayBlock(), base::TaskPriority::USER_VISIBLE}, base::BindOnce(&ReadTranslatorFile, file),
                                                                          std::move(done));
                           }));
  using network::mojom::CSPDirectiveName;
  source->OverrideContentSecurityPolicy(CSPDirectiveName::DefaultSrc, "default-src 'none';");
  source->OverrideContentSecurityPolicy(CSPDirectiveName::ScriptSrc, "script-src 'self' 'wasm-unsafe-eval';");
  source->OverrideContentSecurityPolicy(CSPDirectiveName::WorkerSrc, "worker-src 'self';");
  source->OverrideContentSecurityPolicy(CSPDirectiveName::ConnectSrc, "connect-src 'self';");
  source->OverrideContentSecurityPolicy(CSPDirectiveName::FormAction, "form-action 'none';");
  source->OverrideContentSecurityPolicy(CSPDirectiveName::BaseURI, "base-uri 'none';");
  // Its worker is named by a text.
  source->DisableTrustedTypesCSP();
  web_ui->AddMessageHandler(std::make_unique<TranslatorHandler>());
}

TranslatorUI::~TranslatorUI() = default;

bool RunTranslator(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  if (verb == "translatorOpen" && text) {
    Close();
    if (Profile* profile = EngineProfile()) {
      Current() = std::make_unique<Translator>(profile, PathFromShell(*text));
      Current()->Load();
    } else {
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([] { Tell("gone"); }));
    }
  } else if (verb == "translatorSay" && text) {
    if (Current()) {
      Current()->Say(*text);
    }
  } else if (verb == "translatorClose") {
    Close();
  } else {
    return false;
  }
  return true;
}

bool RunTranslation(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  if (!text) {
    return false;
  }
  if (verb == "evaluateFrames") {
    EvaluateFrames(contents, id, base::UTF8ToUTF16(*text), run.FindString("title"));
  } else if (verb == "evaluateFrame") {
    EvaluateFrame(contents, run.FindInt("n").value_or(-1), base::UTF8ToUTF16(*text));
  } else if (verb == "translateMenu") {
    WatchLanguage(contents);
    Language::FromWebContents(contents)->row = base::UTF8ToUTF16(*text);
  } else {
    return false;
  }
  return true;
}

void WatchLanguage(content::WebContents* contents) {
  Language::CreateForWebContents(contents);
}

void AddTranslateRows(content::WebContents* contents, const content::ContextMenuParams& params, ui::SimpleMenuModel* model) {
  // Chrome's own send the page to Google.
  for (int id : {IDC_CONTENT_CONTEXT_TRANSLATE, IDC_CONTENT_CONTEXT_PARTIAL_TRANSLATE}) {
    while (std::optional<size_t> at = model->GetIndexOfCommandId(id)) {
      model->RemoveItemAt(*at);
    }
  }
  // With Save As…, Print… and Cast…, on the page itself.
  const Language* language = Language::FromWebContents(contents);
  if (language && !language->row.empty() && model->GetIndexOfCommandId(IDC_RELOAD)) {
    std::optional<size_t> after;
    for (int id : {IDC_SAVE_PAGE, IDC_PRINT, IDC_ROUTE_MEDIA}) {
      after = std::max(after, model->GetIndexOfCommandId(id));
    }
    if (after) {
      model->InsertItemAt(*after + 1, kMenuTranslatePage, language->row);
    }
  }
  // SelectionTranslation.canOffer and menuTitle.
  const std::u16string text = base::CollapseWhitespace(params.selection_text, /*trim_sequences_with_line_breaks=*/false);
  if (text.empty() || !params.link_url.is_empty() || params.form_control_type == blink::mojom::FormControlType::kInputPassword) {
    return;
  }
  std::optional<size_t> at;
  if (std::optional<size_t> search = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_SEARCHWEBFOR)) {
    at = *search + 1;
  } else {
    at = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_COPY);
  }
  if (at) {
    std::u16string title = Text("Translate “%@”");
    base::ReplaceFirstSubstringAfterOffset(&title, 0, u"%@", gfx::TruncateString(text, 32, gfx::WORD_BREAK));
    // A menu takes one for the key of the letter after it.
    base::ReplaceChars(title, u"&", u"&&", &title);
    model->InsertItemAt(*at, kMenuTranslateSelection, title);
  }
}

bool RunTranslateRow(content::WebContents* contents, const content::ContextMenuParams& params, int command) {
  if (command != kMenuTranslatePage && command != kMenuTranslateSelection) {
    return false;
  }
  if (!contents) {
    return true;
  }
  base::DictValue told;
  told.Set("do", command == kMenuTranslatePage ? "translatePage" : "translateText");
  told.Set("id", CraView::TabAnywhere(contents));
  if (command == kMenuTranslateSelection) {
    // Chrome moves the click's point from another site's frame to the page, but not the selection's rectangle (as on the Mac).
    gfx::Rect at = params.selection_rect;
    content::RenderFrameHost* frame = params.form_field_dom_node_id.document.AsRenderFrameHostIfValid();
    if (content::RenderWidgetHostView* view = frame ? frame->GetView() : nullptr) {
      at.set_origin(view->TransformPointToRootCoordSpace(at.origin()));
    }
    if (at.IsEmpty()) {
      at = gfx::Rect(params.x, params.y, 1, 1);
    }
    const gfx::Size page = contents->GetContainerBounds().size();
    told.Set("text", params.selection_text);
    told.Set("title", LanguageOf(params.selection_text));
    told.Set("x", at.x());
    told.Set("y", at.y());
    told.Set("width", at.width());
    told.Set("height", at.height());
    told.Set("screen", base::ListValue().Append(page.width()).Append(page.height()));
  }
  ShellLibrary::Get().Send(CraView::WindowOf(contents), base::WriteJson(told).value_or("{}"));
  return true;
}

}  // namespace cra_desktop

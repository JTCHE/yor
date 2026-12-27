#include "cra_desktop/page_menu.h"

#include <optional>
#include <string>

#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/strings/string_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/values.h"
#include "chrome/app/chrome_command_ids.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/search_engines/template_url_service_factory.h"
#include "components/search_engines/template_url.h"
#include "components/search_engines/template_url_service.h"
#include "content/public/browser/context_menu_params.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/opened_link.h"
#include "cra_desktop/shell_library.h"
#include "cra_desktop/translator.h"
#include "third_party/blink/public/mojom/context_menu/context_menu.mojom.h"
#include "ui/menus/simple_menu_model.h"

namespace cra_desktop {
namespace {

// No separator first, last or twice in a row, among the items that show.
void TidySeparators(ui::SimpleMenuModel* model) {
  bool separator_after = true;  // walking back from the end, which counts as one
  for (size_t i = model->GetItemCount(); i-- > 0;) {
    if (model->GetTypeAt(i) != ui::MenuModel::TYPE_SEPARATOR) {
      separator_after = separator_after && !model->IsVisibleAt(i);
    } else if (separator_after) {
      model->RemoveItemAt(i);
    } else {
      separator_after = true;
    }
  }
  for (size_t i = 0; i < model->GetItemCount();) {
    if (model->GetTypeAt(i) == ui::MenuModel::TYPE_SEPARATOR) {
      model->RemoveItemAt(i);
    } else if (model->IsVisibleAt(i)) {
      break;
    } else {
      ++i;
    }
  }
}

// Chrome's own rows as Cra's are written, which is the Mac's way: Windows' and Linux's Chrome writes them as sentences. In English
// alone: the other languages write both as sentences. An extension's rows, a word's spellings and other programs' names are theirs.
void WriteAsCra(ui::SimpleMenuModel* model) {
  if (!base::StartsWith(g_browser_process->GetApplicationLocale(), "en")) {
    return;
  }
  for (size_t i = 0; i < model->GetItemCount(); ++i) {
    const int id = model->GetCommandIdAt(i);
    const bool theirs = (id >= IDC_SPELLCHECK_SUGGESTION_0 && id < IDC_SPELLCHECK_LANGUAGES_FIRST) ||
                        (id >= IDC_CONTENT_CONTEXT_CUSTOM_FIRST && id < IDC_CONTENT_CONTEXT_CUSTOM_FIRST + 1000) ||
                        (id >= IDC_EXTENSIONS_CONTEXT_CUSTOM_FIRST && id < IDC_EXTENSIONS_CONTEXT_CUSTOM_FIRST + 1000) ||
                        (id >= IDC_CONTENT_CONTEXT_PROTOCOL_HANDLER_FIRST && id < IDC_CONTENT_CONTEXT_PROTOCOL_HANDLER_SETTINGS);
    if (!theirs && model->GetTypeAt(i) != ui::MenuModel::TYPE_SEPARATOR) {
      model->SetLabel(i, base::UTF8ToUTF16(MenuTitle(base::UTF16ToUTF8(model->GetLabelAt(i)))));
    }
  }
}

std::u16string SearchEngine(content::WebContents* contents) {
  TemplateURLService* engines = TemplateURLServiceFactory::GetForProfile(Profile::FromBrowserContext(contents->GetBrowserContext()));
  const TemplateURL* engine = engines ? engines->GetDefaultSearchProvider() : nullptr;
  return engine ? engine->short_name() : std::u16string();
}

void Send(content::WebContents* contents, const char* what, const GURL& url) {
  base::DictValue told;
  told.Set("do", what);
  told.Set("id", CraView::TabAnywhere(contents));
  told.Set("url", url.spec());
  ShellLibrary::Get().Send(CraView::WindowOf(contents), base::WriteJson(told).value_or("{}"));
}

}  // namespace

void BuildPageMenu(content::WebContents* contents, const content::ContextMenuParams& params, ui::SimpleMenuModel* model) {
  if (!contents || CraView::TabAnywhere(contents).empty()) {
    return;
  }
  // Under New Window: Split View, then Little Window, which incognito has none of.
  if (std::optional<size_t> at = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_OPENLINKNEWWINDOW)) {
    model->InsertItemAt(*at + 1, kMenuOpenLinkSplitView, Text("Open Link in Split View"));
    if (!contents->GetBrowserContext()->IsOffTheRecord()) {
      model->InsertItemAt(*at + 2, kMenuOpenLinkLittleWindow, Text("Open Link in Little Window"));
    }
  }
  for (int id : {IDC_CONTENT_CONTEXT_GENERATE_QR_CODE, IDC_CONTENT_CONTEXT_OPENLINKINPROFILE, IDC_CONTENT_CONTEXT_OPENLINKSPLITVIEW,
                 IDC_CONTENT_CONTEXT_OPENLINKBOOKMARKAPP, IDC_CONTENT_CONTEXT_SEARCHLENSFORVIDEOFRAME,
                 IDC_CONTENT_CONTEXT_SEARCHWEBFORVIDEOFRAME, IDC_CONTENT_CONTEXT_OPEN_IN_READING_MODE,
                 IDC_CONTENT_CONTEXT_LISTEN_TO_THIS_PAGE,
                 // Google's search of a part of the page, which Arc's menu hasn't.
                 IDC_CONTENT_CONTEXT_LENS_REGION_SEARCH, IDC_CONTENT_CONTEXT_WEB_REGION_SEARCH}) {
    while (std::optional<size_t> at = model->GetIndexOfCommandId(id)) {
      model->RemoveItemAt(*at);
    }
  }
  TidySeparators(model);
  // Selected text: Search <engine> for "…" before Copy, but not with a link.
  const std::optional<size_t> search = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_SEARCHWEBFOR);
  const std::optional<size_t> copy = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_COPY);
  if (params.link_url.is_empty() && !params.is_editable && search && copy && *search > *copy) {
    const std::u16string label = model->GetLabelAt(*search);
    model->RemoveItemAt(*search);
    model->InsertItemAt(*copy, IDC_CONTENT_CONTEXT_SEARCHWEBFOR, label);
  }
  AddTranslateRows(contents, params, model);
  // Google Lens's item becomes the engine's own search for the picture. In a language Cra hasn't those words in,
  // Chrome's item stays, as on the Mac.
  if (std::optional<size_t> lens = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_SEARCHLENSFORIMAGE);
      lens) {
    std::u16string words = Text("Search %@ for Image");
    const bool speaks = base::UTF16ToUTF8(words) != "Search %@ for Image" || base::StartsWith(g_browser_process->GetApplicationLocale(), "en");
    if (const std::u16string engine = SearchEngine(contents); speaks && !engine.empty()) {
      model->RemoveItemAt(*lens);
      base::ReplaceFirstSubstringAfterOffset(&words, 0, u"%@", engine);
      model->InsertItemAt(*lens, IDC_CONTENT_CONTEXT_SEARCHWEBFORIMAGE, words);
    }
  }
  if (std::optional<size_t> save_image = model->GetIndexOfCommandId(IDC_CONTENT_CONTEXT_SAVEIMAGEAS);
      save_image && params.media_type == blink::mojom::ContextMenuDataMediaType::kImage) {
    model->InsertItemAt(*save_image + 1, kMenuCaptureImage, Text("Capture Image…"));
  }
  TidySeparators(model);
  WriteAsCra(model);
  // For desktop/tests/page_menu_test.mjs: --vmodule=page_menu=1.
  if (VLOG_IS_ON(1)) {
    for (size_t i = 0; i < model->GetItemCount(); ++i) {
      if (model->IsVisibleAt(i)) {
        VLOG(1) << "page menu: " << (model->GetTypeAt(i) == ui::MenuModel::TYPE_SEPARATOR ? "-" : base::UTF16ToUTF8(model->GetLabelAt(i)));
      }
    }
    VLOG(1) << "page menu shown";
  }
}

bool RunPageMenu(content::WebContents* contents, const content::ContextMenuParams& params, int command) {
  if (RunTranslateRow(contents, params, command)) {
    return true;
  }
  if (command == kMenuCaptureImage) {
    // In the page's pixels, as its picture is.
    if (content::RenderWidgetHostView* view = contents ? contents->GetRenderWidgetHostView() : nullptr) {
      const float scale = view->GetDeviceScaleFactor();
      base::DictValue told;
      told.Set("do", "captureImage");
      told.Set("id", CraView::TabAnywhere(contents));
      told.Set("x", params.x * scale);
      told.Set("y", params.y * scale);
      ShellLibrary::Get().Send(CraView::WindowOf(contents), base::WriteJson(told).value_or("{}"));
    }
    return true;
  }
  if (command != kMenuOpenLinkSplitView && command != kMenuOpenLinkLittleWindow) {
    return false;
  }
  if (contents) {
    // As Chrome's own menu opens a link (RenderViewContextMenuBase::OpenURLWithExtraHeaders).
    const GURL& document = params.frame_url.is_empty() ? params.page_url : params.frame_url;
    NoteLink(contents, params.link_url, /*click=*/false, params.frame_origin,
             content::Referrer::SanitizeForRequest(params.link_url, content::Referrer(document.GetAsReferrer(), params.referrer_policy)));
    Send(contents, command == kMenuOpenLinkSplitView ? "openLinkInSplit" : "openLinkInLittle", params.link_url);
  }
  return true;
}

}  // namespace cra_desktop

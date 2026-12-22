#include "cra_desktop/panes.h"

#include <algorithm>
#include <map>
#include <string>
#include <utility>

#include "base/strings/string_number_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/ui/sad_tab_helper.h"
#include "chrome/browser/ui/views/frame/contents_web_view.h"
#include "components/tabs/public/tab_interface.h"
#include "content/public/browser/web_contents.h"
#include "third_party/skia/include/core/SkColor.h"
#include "ui/aura/env.h"
#include "ui/aura/window.h"
#include "ui/aura/window_tree_host.h"
#include "ui/compositor/layer.h"
#include "ui/gfx/animation/tween.h"
#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/views/border.h"
#include "ui/views/controls/menu/menu_controller.h"
#include "ui/views/controls/native/native_view_host.h"
#include "ui/views/controls/webview/webview.h"
#include "ui/views/view.h"

namespace cra_desktop {
namespace {

// ToolbarMetrics' bar, and a Developer Mode site's (barHeight in toolbar.ts), the card's corner and SplitPaneLook's ring.
constexpr int kBar = 32;
constexpr int kDeveloperBar = 40;
constexpr int kRing = 2;

// A list of a page, or a menu.
bool HasOpenMenu(const aura::Window* window) {
  return (window->GetType() == aura::client::WINDOW_TYPE_MENU && window->IsVisible()) ||
         std::ranges::any_of(window->children(), [](const aura::Window* child) { return HasOpenMenu(child); });
}

}  // namespace

Panes::Panes(views::View& window,
             base::RepeatingClosure changed,
             base::RepeatingClosure released)
    : window_(window),
      changed_(std::move(changed)),
      released_(std::move(released)),
      slide_(base::Milliseconds(200), gfx::LinearAnimation::kDefaultFrameRate, this) {
  aura::Env::GetInstance()->AddEventObserver(this, aura::Env::GetInstance(),
                                             {ui::EventType::kMouseReleased, ui::EventType::kTouchReleased, ui::EventType::kTouchCancelled});
}

Panes::~Panes() {
  aura::Env::GetInstance()->RemoveEventObserver(this);
}

void Panes::Read(const base::DictValue& state) {
  std::vector<Pane> next;
  // The line above a page whose headers an agent changes, whole or thin (bannerOf in agents.svelte.ts).
  std::map<std::string, int> lines;
  if (const base::ListValue* headers = state.FindList("headers")) {
    for (const base::Value& line : *headers) {
      if (const std::string* page = line.is_dict() ? line.GetDict().FindString("page") : nullptr) {
        lines[*page] = line.GetDict().FindBool("small").value_or(false) ? 6 : 34;
      }
    }
  }
  const base::DictValue* panes = state.FindDict("panes");
  if (const base::ListValue* list = panes ? panes->FindList("panes") : nullptr) {
    for (const base::Value& value : *list) {
      const base::DictValue* pane = value.GetIfDict();
      const base::DictValue* frame = pane ? pane->FindDict("frame") : nullptr;
      const std::string* id = pane ? pane->FindString("id") : nullptr;
      if (!frame || !id) {
        continue;
      }
      const base::DictValue* bar = pane->FindDict("bar");
      const auto at = [&](std::string_view key) { return static_cast<float>(frame->FindDouble(key).value_or(0)); };
      next.push_back({.id = *id,
                      .frame = gfx::RectF(at("x"), at("y"), at("width"), at("height")),
                      .bar = (!bar || pane->FindBool("floats").value_or(false) ? 0 : bar->FindDict("developer") ? kDeveloperBar : kBar) + (lines.contains(*id) ? lines[*id] : 0),
                      .empty = pane->FindBool("empty").value_or(false)});
    }
  }
  const std::string* ringed = panes ? panes->FindString("ringed") : nullptr;
  const std::string* colour = panes ? panes->FindString("ring") : nullptr;
  ringed_ = ringed ? *ringed : "";

  if (const base::DictValue* slide = state.FindDict("slide"); slide && slide->FindInt("n").value_or(0) != slides_) {
    slides_ = slide->FindInt("n").value_or(0);
    const base::ListValue* curve = slide->FindList("curve");
    from_.clear();
    for (const Pane& pane : shown_) {
      from_[pane.id] = FrameOf(pane);
    }
    if (curve && curve->size() == 4 && !from_.empty() && gfx::Animation::ShouldRenderRichAnimation()) {
      const auto at = [&](size_t i) { return (*curve)[i].GetIfDouble().value_or(0); };
      curve_ = gfx::CubicBezier(at(0), at(1), at(2), at(3));
      slide_.Stop();
      slide_.Start();
    }
  }
  shown_ = std::move(next);

  if (!ringed_.empty() && colour && window_->parent()) {
    if (!ring_) {
      ring_ = window_->parent()->AddChildView(std::make_unique<views::View>());
      ring_->SetPaintToLayer();
      ring_->layer()->SetFillsBoundsOpaquely(false);
      ring_->SetCanProcessEventsWithinSubtree(false);
    }
    uint32_t rgb = 0;
    if ((*colour != ring_colour_ || ring_corner_ != corner_) && colour->size() == 7 && base::HexStringToUInt(colour->substr(1), &rgb)) {
      ring_colour_ = *colour;
      ring_corner_ = corner_;
      ring_->SetBorder(views::CreateRoundedRectBorder(kRing, corner_, SkColorSetA(rgb, SK_AlphaOPAQUE)));
    }
  }
}

const Panes::Pane* Panes::Find(const std::string& id) const {
  const auto found = std::ranges::find(shown_, id, &Pane::id);
  return found == shown_.end() ? nullptr : &*found;
}

gfx::RectF Panes::FrameOf(const Pane& pane) const {
  const auto from = from_.find(pane.id);
  return slide_.is_animating() && from != from_.end()
             ? gfx::Tween::RectFValueBetween(curve_.Solve(slide_.GetCurrentValue()), from->second, pane.frame)
             : pane.frame;
}

std::optional<gfx::Rect> Panes::PageAt(const std::string& id, const gfx::Rect& area) const {
  const Pane* pane = Find(id);
  if (!pane) {
    return area;
  }
  if (pane->empty) {
    return std::nullopt;
  }
  gfx::Rect at = gfx::ToNearestRect(FrameOf(*pane)) + area.OffsetFromOrigin();
  at.Inset(gfx::Insets::TLBR(pane->bar, 0, 0, 0));
  return at;
}

gfx::RoundedCornersF Panes::CornersOf(const std::string& id) const {
  const Pane* pane = Find(id);
  return pane && pane->bar ? gfx::RoundedCornersF(0, 0, corner_, corner_) : gfx::RoundedCornersF(corner_);
}

std::optional<gfx::Rect> Panes::RingAt(const gfx::Rect& area) const {
  const Pane* pane = Find(ringed_);
  return pane ? std::optional(gfx::ToNearestRect(FrameOf(*pane)) + area.OffsetFromOrigin()) : std::nullopt;
}

void Panes::Host(const std::vector<content::WebContents*>& pages) {
  std::vector<content::WebContents*> gone;
  for (const auto& [page, view] : views_) {
    if (!std::ranges::contains(pages, page)) {
      gone.push_back(page);
    }
  }
  std::ranges::for_each(gone, [&](content::WebContents* page) { Drop(page); });
  for (content::WebContents* page : pages) {
    if (!views_.contains(page) && window_->parent()) {
      // Chrome's own view of a page: its status bubble, its background, and the page it shows for a crash.
      ContentsWebView* view = window_->parent()->AddChildView(std::make_unique<ContentsWebView>(page->GetBrowserContext()));
      view->SetWebContents(page);
      views_[page] = view;
      tabs::TabInterface* tab = tabs::TabInterface::MaybeGetFromContents(page);
      if (SadTabHelper* crash = tab ? SadTabHelper::From(tab) : nullptr) {
        crash->ReinstallInWebView();
      }
    }
  }
}

void Panes::Drop(content::WebContents* page) {
  const auto found = views_.find(page);
  if (found == views_.end()) {
    return;
  }
  ContentsWebView* view = found->second;
  views_.erase(found);
  view->SetWebContents(nullptr);
  if (view->parent()) {
    view->parent()->RemoveChildViewT(view);
  }
}

bool Panes::Busy() {
  aura::Env* env = aura::Env::GetInstance();
  waiting_ = env->IsMouseButtonDown() || env->is_touch_down();
  if (waiting_) {
    return true;
  }
  if (views::MenuController::GetActiveInstance() ||
      std::ranges::any_of(env->window_tree_hosts(), [](aura::WindowTreeHost* host) { return HasOpenMenu(host->window()); })) {
    again_.Start(FROM_HERE, base::Milliseconds(50), released_);
    return true;
  }
  return false;
}

void Panes::OnEvent(const ui::Event& event) {
  if (std::exchange(waiting_, false)) {
    // Once the page has had it.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, released_);
  }
}

void Panes::AnimationProgressed(const gfx::Animation* animation) {
  changed_.Run();
}

void Panes::AnimationEnded(const gfx::Animation* animation) {
  changed_.Run();
}

}  // namespace cra_desktop

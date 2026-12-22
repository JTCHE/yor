#include "cra_desktop/cra_layout.h"

#include <algorithm>
#include <utility>

#include "chrome/browser/ui/views/frame/contents_web_view.h"
#include "chrome/browser/ui/views/frame/multi_contents_view.h"
#include "chrome/browser/ui/views/frame/layout/browser_view_layout_delegate.h"
#include "chrome/browser/ui/views/frame/tab_strip_region_view.h"
#include "chrome/browser/ui/views/infobars/infobar_container_view.h"
#include "chrome/browser/ui/views/side_panel/side_panel.h"
#include "cra_desktop/cra_view.h"
#include "ui/gfx/geometry/rounded_corners_f.h"
#include "ui/views/controls/native/native_view_host.h"

namespace cra_desktop {
namespace {
// Where the page goes until the interface has said: beside a sidebar of the default width. Never over the interface,
// which Chrome would then take for hidden and stop drawing, so it would never say.
constexpr int kSidebarWidth = 328;
constexpr int kContentInset = 10;
// Between the page and a side panel, as between two panes; and what a panel leaves of the page.
constexpr int kPanelGap = 8;
constexpr int kPageBesidePanel = 320;

// `page` within `window`, but past its right edge as it is: beside the Library
// a page keeps its width, and the window cuts it off (LibraryWidth.page).
gfx::Rect Inside(const gfx::Rect& page, const gfx::Rect& window) {
  gfx::Rect shown = gfx::IntersectRects(page, window);
  if (!shown.IsEmpty()) {
    shown.set_width(page.right() - shown.x());
  }
  return shown;
}

}  // namespace

CraLayout::CraLayout(std::unique_ptr<BrowserViewLayoutDelegate> delegate, BrowserViewLayoutViews views, CraView* cra)
    : BrowserViewLayoutImpl(std::move(delegate), std::move(views)), cra_(cra) {}

CraLayout::~CraLayout() = default;

gfx::Size CraLayout::GetMinimumSize(const views::View* host) const {
  return cra_->minimum();
}

BrowserViewLayoutImpl::ProposedLayout CraLayout::CalculateProposedLayout(const BrowserLayoutParams& params) const {
  ProposedLayout layout;
  const gfx::Rect window = params.visual_client_area;
  // A page that took the screen has all of it. A window that has it keeps its layout, whose page fills it once the sidebar is
  // hidden.
  const bool fullscreen = is_fullscreen(delegate().GetBrowserWindowState()) && !cra_->WindowFillsScreen();
  if (views().window_scrim) {
    layout.AddChild(views().window_scrim, window);
  }
  layout.AddChild(cra_, window);

  gfx::Rect page = window;
  gfx::RoundedCornersF corners;
  bool shown = true;
  if (!fullscreen) {
    gfx::Rect area = window;
    area.Inset(gfx::Insets::TLBR(kContentInset, kSidebarWidth, kContentInset, kContentInset));
    if (cra_->page_bounds()) {
      area = *cra_->page_bounds() + window.OffsetFromOrigin();
    }
    const Panes& panes = cra_->panes();
    const std::string active = cra_->ActiveTab();
    const bool peek = !active.empty() && active == cra_->peek();
    const std::optional<gfx::Rect> at = panes.PageAt(active, area);
    shown = at && !cra_->ShowsBlank() && !cra_->ShowsSide();
    page = at.value_or(gfx::Rect());
    page = Inside(page, window);
    corners = panes.CornersOf(active);
    if (peek) {
      // Its card's; until the interface has said where that is, it is out of sight.
      page = cra_->peek_bounds().value_or(gfx::Rect(area.size())) + window.OffsetFromOrigin();
      corners = cra_->peek_corners();
    }
    for (const auto& [contents, view] : panes.views()) {
      const std::string id = cra_->TabOf(contents);
      // A Peek of another profile's page is in a view of its own.
      const bool peeks = peek && id == active;
      const std::optional<gfx::Rect> pane = peeks ? std::optional(page) : panes.PageAt(id, area);
      const gfx::RoundedCornersF round = cra_->little() ? gfx::RoundedCornersF() : peeks ? corners : panes.CornersOf(id);
      layout.AddChild(view, Inside(pane.value_or(gfx::Rect()), window), pane.has_value());
      view->holder()->SetNativeViewCornerRadii(round);
      view->SetBackgroundRadii(round);
    }
    if (views::View* ring = cra_->panes().ring()) {
      const std::optional<gfx::Rect> around = panes.RingAt(area);
      layout.AddChild(ring, around.value_or(gfx::Rect()), around.has_value());
    }
  }
  if (fullscreen) {
    for (const auto& [contents, view] : cra_->panes().views()) {
      if (cra_->TabOf(contents) == cra_->ActiveTab()) {
        layout.AddChild(view, window);
        shown = false;
      }
    }
  }
  if (views().infobar_container && views().infobar_container->parent() == views().browser_view) {
    const bool visible = delegate().IsInfobarVisible();
    gfx::Rect bar = page;
    bar.set_height(visible ? std::min(views().infobar_container->GetPreferredSize().height(), page.height()) : 0);
    layout.AddChild(views().infobar_container, bar, visible);
    page.Inset(gfx::Insets::TLBR(bar.height(), 0, 0, 0));
  }
  // An extension's side panel is beside the page, on its right, at the width the person gave it.
  SidePanel* side = views().side_panel;
  const bool opened = side && shown && !fullscreen && !cra_->little() && cra_->ShowsSidePanel() && side->state() != SidePanel::State::kClosed;
  if (opened) {
    gfx::Rect panel = page;
    const int width = std::min(side->GetPreferredSize().width(), std::max(0, page.width() - kPageBesidePanel));
    panel.set_width(width);
    // It slides in as Chrome's does.
    page.set_width(page.width() - static_cast<int>((width + kPanelGap) * side->GetAnimationValue()));
    panel.set_x(page.right() + kPanelGap);
    layout.AddChild(side, panel, true);
    side->SetBackgroundRadii(corners);
  }
  // Chrome never expects a page of no size.
  page.set_size(gfx::Size(std::max(page.width(), 1), std::max(page.height(), 1)));
  layout.AddChild(views().multi_contents_view, page, shown);
  if (cra_->little()) {
    corners = gfx::RoundedCornersF();
  }
  views().multi_contents_view->SetBackgroundRadii(corners);

  cra_->PutPagesSoon();

  for (size_t i = 0; i < cra_->page_blurs().views().size(); ++i) {
    layout.AddChild(cra_->page_blurs().views()[i], cra_->page_blurs().places()[i] + window.OffsetFromOrigin(), !fullscreen);
  }

  // The rest is Chrome's own bars, and buttons it floats over the page's corner.
  for (views::View* other : views().browser_view->children()) {
    if (!layout.children.contains(other)) {
      layout.AddChild(other, gfx::Rect(), false);
    }
  }
  return layout;
}

gfx::Rect CraLayout::CalculateTopContainerLayout(ProposedLayout& layout,
                                                 BrowserLayoutParams params,
                                                 bool needs_exclusion) const {
  return gfx::Rect();
}

}  // namespace cra_desktop

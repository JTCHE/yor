// The layout of Cra's window: the interface everywhere, the page where it asked, Chrome's own bars nowhere.
#ifndef CRA_DESKTOP_CRA_LAYOUT_H_
#define CRA_DESKTOP_CRA_LAYOUT_H_

#include <memory>

#include "base/memory/raw_ptr.h"
#include "chrome/browser/ui/views/frame/layout/browser_view_layout_impl.h"

namespace cra_desktop {

class CraView;

class CraLayout : public BrowserViewLayoutImpl {
 public:
  CraLayout(std::unique_ptr<BrowserViewLayoutDelegate> delegate, BrowserViewLayoutViews views, CraView* cra);
  ~CraLayout() override;

 protected:
  gfx::Size GetMinimumSize(const views::View* host) const override;
  ProposedLayout CalculateProposedLayout(const BrowserLayoutParams& params) const override;
  gfx::Rect CalculateTopContainerLayout(ProposedLayout& layout,
                                        BrowserLayoutParams params,
                                        bool needs_exclusion) const override;

 private:
  raw_ptr<CraView, DisableDanglingPtrDetection> cra_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_CRA_LAYOUT_H_

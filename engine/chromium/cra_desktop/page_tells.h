// What a page has to say to the shell besides where it is: the pop-ups held back, the link under the pointer, its zoom, what
// a search in it found, where it has been, and another program it wants opened. And what the shell does about them.
#ifndef CRA_DESKTOP_PAGE_TELLS_H_
#define CRA_DESKTOP_PAGE_TELLS_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

void InstallPageTells();

// The shell's {"do":…} for the page of the tab `id`; false for another order.
//   findText     `text` in the page, or its next match when it is the text it looks for; `n`: 1 forward, 0 back
//   findStop     no more matches; with `n` 1 the one it is on is left selected
//   allowPopups  its site's pop-ups, always (`n` 1) or as before
//   tellHistory  answered with {"do":"pageHistory","id":…,"text":…}, `text` as DevTools' Page.getNavigationHistory
//   tellState    answered with {"do":"pageState","id":…} and page_state.h's PageState
//   goToEntry    the entry `n` of that
//   showSelection  scrolls to what is selected
bool RunPageOrder(content::WebContents* contents, const std::string& id, const base::DictValue& run);

// {"do":"pageZoomed","id":…,"x":level}
void TellZoom(content::WebContents* contents);

// Runs the shell's order when it is its answer about another program, "answerApp" (`text`: open, always or cancel).
bool RunAppAnswer(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_TELLS_H_

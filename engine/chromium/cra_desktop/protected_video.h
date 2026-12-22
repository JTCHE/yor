#ifndef CRA_DESKTOP_PROTECTED_VIDEO_H_
#define CRA_DESKTOP_PROTECTED_VIDEO_H_

namespace cra_desktop {

// Netflix and the others need Widevine, which Chromium's component updater brings: one component every quarter of an hour, so
// hours after the first start. While it is missing it is asked for first; on Linux, which loads it as it starts, the shell is
// told once it is there.
void FetchWidevine();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PROTECTED_VIDEO_H_

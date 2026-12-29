"""Chrome's lines for a window the desktop shows through (cra_desktop/glass.cc): its frame clear, and the blur KWin and
ext-background-effect-v1 give under Wayland, which Chromium doesn't ask for. For apply-desktop.py."""
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
FRAME = "chrome/browser/ui/views/frame/"
WAYLAND = "ui/ozone/platform/wayland/"
CONNECTION = WAYLAND + "host/wayland_connection"
BUILD = WAYLAND + "BUILD.gn"
CLEAR = "cra_desktop::g_clear_frame && cra_desktop::g_clear_frame(this)"


def edits() -> list[tuple[str, str, str]]:
    """browser_frame_view_linux.cc and browser_frame_view_win.cc have the hooks' header from the window buttons' edits."""
    new = [(path, "", (HERE / "ozone" / pathlib.Path(path).name).read_text()) for path in
           ("ui/ozone/public/cra_backdrop.h", WAYLAND + "host/cra_wayland_backdrop.h", WAYLAND + "host/cra_wayland_backdrop.cc")]
    return new + [
        (FRAME + "opaque_browser_frame_view.cc", '#include "chrome/browser/ui/views/frame/opaque_browser_frame_view.h"\n',
         '#include "chrome/browser/ui/views/frame/opaque_browser_frame_view.h"\n#include "chrome/browser/cra_desktop_hooks.h"\n'),
        (FRAME + "opaque_browser_frame_view.cc", "  frame_background_->set_frame_color(frame_color);\n",
         f"  if ({CLEAR}) {{\n    frame_color = SK_ColorTRANSPARENT;\n  }}\n  frame_background_->set_frame_color(frame_color);\n"),
        # What the compositor is told is opaque: nothing, as under a clear title bar as high as the window.
        (FRAME + "browser_frame_view_linux.cc", "int BrowserFrameViewLinux::GetTranslucentTopAreaHeight() const {\n",
         f"int BrowserFrameViewLinux::GetTranslucentTopAreaHeight() const {{\n  if ({CLEAR}) {{\n    return height();\n  }}\n"),
        # The line along the top edge stays.
        (FRAME + "browser_frame_view_win.cc", "  canvas->DrawRect(gfx::RectF(0, 0, width() * scale, y), flags);\n",
         f"  canvas->DrawRect(gfx::RectF(0, 0, width() * scale, y), flags);\n  if ({CLEAR}) {{\n    return;\n  }}\n"),
        # Chrome's own windows on Windows are never see-through, since it draws all of their frame. It asks once, before the window has
        # its layout, as g_draws_buttons is. apply-desktop.py has the hooks' header there.
        (FRAME + "browser_desktop_window_tree_host_win.cc", "  CHECK(browser_view_);\n  return false;\n",
         "  CHECK(browser_view_);\n  return views::DesktopWindowTreeHostWin::ShouldWindowContentsBeTransparent() &&\n"
         "         cra_desktop::g_draws_buttons && cra_desktop::g_draws_buttons(browser_view_->browser());\n"),
        # Chrome sizes the window it draws in and never places it: once off, it stayed off (PutSurfaceBack in cra_view.cc).
        ("ui/gl/child_window_win.cc", "SWP_NOACTIVATE | SWP_NOCOPYBITS | SWP_NOMOVE |\n", "SWP_NOACTIVATE | SWP_NOCOPYBITS |\n"),
        ("third_party/wayland-protocols/BUILD.gn", 'wayland_protocol("org_kde_kwin_idle") {\n',
         'wayland_protocol("org_kde_kwin_blur") {\n  sources = [ "kde/src/src/protocols/blur.xml" ]\n}\n\n'
         'wayland_protocol("org_kde_kwin_idle") {\n'),
        (BUILD, '    "host/org_kde_kwin_idle.cc",\n',
         '    "host/cra_wayland_backdrop.cc",\n    "host/cra_wayland_backdrop.h",\n    "host/org_kde_kwin_idle.cc",\n'),
        (BUILD, '    "//third_party/wayland-protocols:org_kde_kwin_idle",\n',
         '    "//third_party/wayland-protocols:ext_background_effect_protocol",\n    "//third_party/wayland-protocols:org_kde_kwin_blur",\n'
         '    "//third_party/wayland-protocols:org_kde_kwin_idle",\n'),
        ("ui/ozone/BUILD.gn", '    "public/gl_ozone.h",\n', '    "public/cra_backdrop.h",\n    "public/gl_ozone.h",\n'),
        (CONNECTION + ".h", "\nclass OrgKdeKwinIdle;\n", "\nclass CraWaylandBackdrop;\nclass OrgKdeKwinIdle;\n"),
        (CONNECTION + ".h", "  friend class OrgKdeKwinIdle;\n", "  friend class CraWaylandBackdrop;\n  friend class OrgKdeKwinIdle;\n"),
        (CONNECTION + ".h", "  std::unique_ptr<OrgKdeKwinIdle> org_kde_kwin_idle_;\n",
         "  std::unique_ptr<OrgKdeKwinIdle> org_kde_kwin_idle_;\n  std::unique_ptr<CraWaylandBackdrop> cra_backdrop_;\n"),
        (CONNECTION + ".cc", '#include "ui/ozone/platform/wayland/host/org_kde_kwin_idle.h"\n',
         '#include "ui/ozone/platform/wayland/host/cra_wayland_backdrop.h"\n#include "ui/ozone/platform/wayland/host/org_kde_kwin_idle.h"\n'),
        (CONNECTION + ".cc", "  RegisterGlobalObjectFactory(OrgKdeKwinIdle::kInterfaceName,\n",
         "  RegisterGlobalObjectFactory(CraWaylandBackdrop::kExtName,\n                              &CraWaylandBackdrop::Instantiate);\n"
         "  RegisterGlobalObjectFactory(CraWaylandBackdrop::kKwinName,\n                              &CraWaylandBackdrop::Instantiate);\n"
         "  RegisterGlobalObjectFactory(OrgKdeKwinIdle::kInterfaceName,\n"),
        # KWin takes its blur back when the effect is turned off.
        (CONNECTION + ".cc", "  if (self->SupportsAckGlobalRemove()) {\n",
         "  if (self->cra_backdrop_) {\n    self->cra_backdrop_->OnGlobalRemoved(name);\n  }\n\n  if (self->SupportsAckGlobalRemove()) {\n"),
    ]

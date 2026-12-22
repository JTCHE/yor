"""A Boost's colours drawn by Blink on Windows and Linux: the Mac's patches/cra-boost-tint.patch, as edits for
apply-desktop.py. The code is the patch's own; only where it goes is said here, in Chrome's own files, without the
patches the Mac has under this one."""
import pathlib

PATCH = pathlib.Path(__file__).resolve().parent / "patches/cra-boost-tint.patch"
PREFERENCES = "third_party/blink/{}common/web_preferences/web_preferences"
CORE = "third_party/blink/renderer/core/"
CONTEXT = "third_party/blink/renderer/platform/graphics/graphics_context"

# (file, the patch's nth run of added lines in it, Chrome's line, whether the run goes before or after it, or in its place)
PLACES = [
    ("cc/paint/color_filter.cc", 0, '#include "third_party/skia/include/effects/SkLumaColorFilter.h"\n', "after"),
    ("cc/paint/color_filter.cc", 1, "class HighContrastColorFilter final : public ColorFilter {\n", "before"),
    ("cc/paint/color_filter.cc", 2, "sk_sp<ColorFilter> ColorFilter::MakeHighContrast(\n", "before"),
    ("cc/paint/color_filter.cc", 3, "      return MakeHighContrast(config);\n    }\n", "after"),
    ("cc/paint/color_filter.h", 0, "  static sk_sp<ColorFilter> MakeHighContrast(\n      const SkHighContrastConfig& config);\n", "after"),
    ("cc/paint/color_filter.h", 1, "    kMaxValue = kHighContrast,\n", "instead"),
    (PREFERENCES.format("") + "_mojom_traits.cc", 0, "  out->strict_mixed_content_checking = data.strict_mixed_content_checking();\n", "before"),
    (PREFERENCES.format("public/") + ".h", 0, "  // Strict mixed content checking disables both displaying and running insecure\n", "before"),
    (PREFERENCES.format("public/") + "_mojom_traits.h", 0, "  static bool strict_mixed_content_checking(\n", "before"),
    ("third_party/blink/public/mojom/webpreferences/web_preferences.mojom", 0,
     "  // Strict mixed content checking disables both displaying and running insecure\n", "before"),
    # These three runs start with the end of what they follow, and Chrome's own next line ends them.
    (CORE + "exported/web_settings_impl.cc", 0, "  dev_tools_emulator_->SetCookieEnabled(enabled);\n", "after"),
    (CORE + "frame/settings.json5", 0, '      name: "disableReadingFromCanvas",\n      initial: false,\n', "after"),
    (CONTEXT + ".cc", 2, "  return dark_mode_filter_.get();\n", "after"),
    (CORE + "exported/web_settings_impl.h", 0, "  void SetCookieEnabled(bool) override;\n", "after"),
    (CORE + "exported/web_view_impl.cc", 0, "  settings->SetDisableReadingFromCanvas(prefs.disable_reading_from_canvas);\n", "after"),
    (CORE + "frame/local_frame_view.cc", 0, '#include "third_party/blink/renderer/core/frame/local_frame_view.h"\n', "after"),
    (CORE + "frame/local_frame_view.cc", 1, '#include "third_party/blink/renderer/platform/widget/frame_widget.h"\n', "after"),
    (CORE + "frame/local_frame_view.cc", 3, "std::optional<cc::PaintRecord> GetCanvasSnapshot(DOMNodeId id) {\n", "before"),
    (CORE + "frame/local_frame_view.cc", 4, "    GraphicsContext graphics_context(*paint_controller);\n", "after"),
    (CONTEXT + ".cc", 0, "                        const SkColor4f& color,\n                        const AutoDarkMode& auto_dark_mode) {\n", "after"),
    (CONTEXT + ".cc", 1, "                const AutoDarkMode& auto_dark_mode,\n                const cc::PaintFlags& flags) {\n", "after"),
    (CONTEXT + ".h", 0, "  // Pushes a dark mode inversion pause state on construction and pops it on\n", "before"),
    (CONTEXT + ".h", 1, "  std::unique_ptr<DarkModeFilter> dark_mode_filter_;\n", "after"),
]


def runs(patch: str) -> dict[str, list[str]]:
    """The added lines of each file, each run of them as one text."""
    out: dict[str, list[str]] = {}
    file, on = "", False
    for line in patch.splitlines():
        if line.startswith("+++ b/"):
            file, on = line[6:], False
        elif line.startswith("+"):
            texts = out.setdefault(file, [])
            if not on:
                texts.append("")
            texts[-1] += line[1:] + "\n"
            on = True
        else:
            on = False
    return out


def edits() -> list[tuple[str, str, str]]:
    added = runs(PATCH.read_text())
    counts = {file: len(texts) for file, texts in added.items()}
    # A run nobody places: the patch changed. Chrome's client has the bridge's own (apply-desktop.py), and one is an empty line.
    placed = {(file, n) for file, n, _, _ in PLACES} | {("chrome/browser/chrome_content_browser_client.cc", 0), (CORE + "frame/local_frame_view.cc", 2)}
    if placed != {(file, n) for file, count in counts.items() for n in range(count)}:
        raise SystemExit("boost_tint.py: patches/cra-boost-tint.patch has other runs than PLACES")
    return [(file, line, {"after": line + added[file][n], "before": added[file][n] + line, "instead": added[file][n]}[where])
            for file, n, line, where in PLACES]

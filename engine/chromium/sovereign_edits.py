"""This fork's own edits of Chrome's files, for apply-desktop.py: what still ties the engine to Google's services after the
ungoogled patches. Each is (file, Chrome's text, this fork's)."""

COMPONENTS = "chrome/browser/extensions/component_loader.cc"

EDITS = [
    # Google's built-in extensions that its own sites may talk to: "Gemini in Chrome", the one of its AI Mode and the one of
    # its AI side panel. They ran in the background of every profile.
    (COMPONENTS, "\n  AddAimEligibilityExtension();\n", "\n"),
    (COMPONENTS, "  AddGlicExtension();\n  AddContextualTasksExtension();\n", ""),
]

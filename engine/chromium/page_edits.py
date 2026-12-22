"""What pages and their privacy need of Chrome's own files on Windows and Linux, as edits for apply-desktop.py: (file,
Chrome's text, Cra's). Chrome's text must be there exactly once."""

INCLUDE = '#include "chrome/browser/cra_desktop_hooks.h"\n'
SPELLING = "chrome/browser/spellchecker/spellcheck_hunspell_dictionary.cc"

EDITS = [
    # Not asked of Google at rest, on top of the Mac's patches/ungoogled: whether its AI search may be offered in an address
    # bar Cra doesn't have, and a connection to the search engine kept open in case of a search.
    ("components/omnibox/browser/aim_eligibility_service_features.cc",
     "BASE_FEATURE(kAimServerRequestOnStartupEnabled,\n             base::FEATURE_ENABLED_BY_DEFAULT);\n",
     "BASE_FEATURE(kAimServerRequestOnStartupEnabled,\n             base::FEATURE_DISABLED_BY_DEFAULT);\n"),
    ("chrome/browser/navigation_predictor/search_engine_preconnector.cc",
     "BASE_FEATURE(kPreconnectToSearch, base::FEATURE_ENABLED_BY_DEFAULT);\n",
     "BASE_FEATURE(kPreconnectToSearch, base::FEATURE_DISABLED_BY_DEFAULT);\n"),
    # The dictionaries that come with Cra (cra_desktop/BUILD.gn); Google's server is asked for the other languages alone. On
    # Windows the folder beside the program is Chrome's own place for them, and Windows checks the spelling itself.
    (SPELLING, "      spellcheck::GetVersionedFileName(language, dict_dir);\n\n  return OpenDictionaryFile(task_runner, dict_path);\n",
     "      spellcheck::GetVersionedFileName(language, dict_dir);\n"
     "#if BUILDFLAG(IS_LINUX)\n  base::FilePath program;\n"
     "  if (!base::PathExists(dict_path) && base::PathService::Get(base::DIR_EXE, &program)) {\n"
     "    const base::FilePath own = program.Append(\"Dictionaries\").Append(dict_path.BaseName());\n"
     "    if (base::PathExists(own)) {\n      dict_path = own;\n    }\n  }\n#endif\n\n"
     "  return OpenDictionaryFile(task_runner, dict_path);\n"),
]

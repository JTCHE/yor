"""Safe Browsing's lists with Yor's own Google key, which nothing else in Chromium gets: with a key for all of it (Chromium's
google_api_key) the services of Google's that Yor leaves alone would start. The key is never in the repository: the machine that
builds the engine has it in a file, and without one the engine is built as before, with no lists. For apply-desktop.py."""
import os
import pathlib
import re

DB = "components/safe_browsing/core/browser/db/"
HEADER = DB + "cra_key.h"
KEY_FILE = pathlib.Path(os.environ.get("YOR_SAFE_BROWSING_KEY", "~/yor-cle-google.txt"))


def key(file: pathlib.Path = KEY_FILE) -> str:
    file = file.expanduser()
    text = file.read_text().strip() if file.is_file() else ""
    if text and not re.fullmatch(r"AIza[0-9A-Za-z_-]{35}", text):
        raise SystemExit(f"apply-desktop.py: {file} doesn't hold a Google key and nothing else")   # not its text
    return text


def header(text: str) -> str:
    return ('// Written by engine/chromium/safe_browsing_edits.py.\n#ifndef CRA_SAFE_BROWSING_KEY_H_\n#define CRA_SAFE_BROWSING_KEY_H_\n\n#include <string>\n\n'
            f'namespace safe_browsing {{\ninline std::string CraKey() {{\n  return "{text}";\n}}\n}}  // namespace safe_browsing\n\n#endif  // CRA_SAFE_BROWSING_KEY_H_\n')


def _asks(name: str) -> list[tuple[str, str, str]]:
    include = f'#include "{DB}{name}.h"\n'
    return [(f"{DB}{name}.cc", include, f'{include}#include "{HEADER}"\n')]


# The warning in Yor's own type, buttons and measures, after Google's rules. Still red: that is what people know as a danger.
STYLE = """
/* Cra: */
body.safe-browsing {
  --google-red-40: rgb(165, 34, 28);
  -webkit-font-smoothing: antialiased;
  font-family: Inter, "Segoe UI Variable Text", "Segoe UI", system-ui, sans-serif;
}

.safe-browsing .interstitial-wrapper {
  font-size: 15px;
  line-height: 1.55;
  margin-top: 16vh;
  max-width: 520px;
}

.safe-browsing .icon,
.safe-browsing .new-icon {
  background-size: 52px;
  height: 52px;
  margin: 0 0 20px -6px;
  width: 52px;
}

.safe-browsing h1 {
  font-size: 26px;
  font-weight: 700;
  letter-spacing: -0.01em;
  line-height: 1.2;
  margin: 0 0 12px;
}

.safe-browsing p {
  color: rgba(255, 255, 255, .86);
}

.safe-browsing a {
  text-underline-offset: 2px;
}

.safe-browsing .nav-wrapper {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-top: 32px;
}

.safe-browsing .nav-wrapper::after {
  display: none;
}

.safe-browsing .nav-wrapper button {
  border: 0;
  border-radius: 10px;
  color: rgb(140, 27, 22);
  float: none;
  font-family: inherit;
  font-size: 14px;
  font-weight: 600;
  height: 38px;
  padding: 0 18px;
}

.safe-browsing .nav-wrapper button:hover {
  background: rgba(255, 255, 255, .9);
}

.safe-browsing .nav-wrapper .secondary-button {
  background-color: rgba(255, 255, 255, .14);
  border: 0;
  color: white;
}

.safe-browsing .nav-wrapper .secondary-button:hover {
  background-color: rgba(255, 255, 255, .22);
}

.safe-browsing #details {
  background: rgba(0, 0, 0, .16);
  border-radius: 14px;
  font-size: 14px;
  margin-top: 24px;
  padding: 2px 18px;
}
"""
LAST_RULE = ".safe-browsing-enhanced-protection-message .icon {\n  background-image: url(images/light_bulb_red.svg);\n}\n"

EDITS = [
    *_asks("sb_protocol_config"),
    (DB + "sb_protocol_config.cc", "                          google_apis::GetAPIKey(),\n", "                          CraKey(),\n"),
    *_asks("v5_update_protocol_manager"),
    (DB + "v5_update_protocol_manager.cc", "  auto api_key = google_apis::GetAPIKey();\n", "  auto api_key = CraKey();\n"),
    *_asks("v5_search_hashes_util"),
    (DB + "v5_search_hashes_util.cc", "  auto api_key = google_apis::GetAPIKey();\n", "  auto api_key = CraKey();\n"),
    # "Turn on enhanced protection" sends every address to Google: offered neither on this warning nor on a certificate's.
    ("chrome/browser/safe_browsing/interstitials/chrome_safe_browsing_blocking_page_factory.cc",
     "          true,   // is_enhanced_protection_message_enabled\n", "          false,  // is_enhanced_protection_message_enabled\n"),
    ("components/security_interstitials/content/ssl_blocking_page_base.cc",
     "      can_show_enhanced_protection_message_(\n          can_show_enhanced_protection_message) {}", "      can_show_enhanced_protection_message_(false) {}"),
    ("components/security_interstitials/core/browser/resources/interstitial_safebrowsing.css", LAST_RULE, LAST_RULE + STYLE),
]

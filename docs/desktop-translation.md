# Page translation on Windows and Linux

The Mac translates with Apple's translator, on the Mac. Here it is Mozilla's: Bergamot (Marian in WebAssembly) with the models Firefox
uses. A page's words stay on the computer; the only thing the network sees is the download of a language, once, after the person said yes.

**Why not Chromium's own.** Its Translator API (`components/on_device_translation`) is private once installed, but it is TranslateKit: a
closed library and language packs, both from Google's component updater. Bergamot and its models are under the MPL 2.0
(`resources/licenses/Bergamot.txt`). The Mac's "Translate with Google" has no switch here: it would send the page's text to Google.

## The parts

| What | Where |
|---|---|
| Decides: languages, routes, what is offered, the choices, the words | `CraCore/DesktopTranslation.swift` |
| The models on disk, their download, the translator's page and its jobs | `desktop/shell/Translator.swift` |
| A page's translation, the popover, the settings, a selection | `desktop/shell/Shell+Translate.swift` |
| In the page: takes its texts, puts them back | `desktop/ui/public/translator/page.js` |
| The translator: `chrome://cra-translator`, a hidden page | `desktop/ui/public/translator/{index.html,engine.js,worker.js}`, `cra_desktop/translator.cc` |

- **The language** of each document comes from Chromium's reader, CLD3, in the page's own process. Chrome's newer reader waits for a model
  from Google, which never comes here: `page_edits.py` lets CLD3 answer in its place.
- **The translator** has a process of its own, no network (its content security policy has its own files alone) and SIMD. It opens for
  the first text and closes two minutes after the last, with all its memory (350 MB with one language, 550 with two).
- **`page.js`** runs in Cra's isolated world of every frame, so a site's policy has no say in it. A text is a block's sentence, its links
  and bold words written `<b i="N">`; it comes back into the page's own elements and text nodes. Nothing is parsed as HTML. It gives what
  is near the screen first, then what comes near, and what the page adds. The shell asks for more four times a second at most, once a
  second on a page at rest.
- **Every pair goes through English**: French to German takes two models. A model is about 25 MB.

Models are in `Translation/<from>-<to>/` of the data folder, the choices of each profile in `translation.json`; an incognito window's
are forgotten with it.

## The models

`resources/translation/models.json` lists them, each file with its address, size and SHA-256. The shell downloads no other and keeps
none whose sum differs. Before a release:

    python3 -I scripts/translation-models.py check     # is each file still at Mozilla's?
    python3 -I scripts/translation-models.py update    # takes Mozilla's list of today

A language already on a computer goes on with the files it came with. `scripts/fetch-bergamot.sh` has the translator's own versions.

## Tests

- `scripts/test-desktop-translator.sh models`: `page.js` in a real Chromium, then the translator on French, German and English.
- `scripts/test-desktop-shell.sh` (`translate`, `translate-again`): the shell, with models served by the test.
- `python3 -I scripts/translation-models.py fetch vendor/translation-models fr-en`, then
  `scripts/test-desktop-browser.sh <folder> translate_test`: the whole, in the built browser.

# Moteur Windows, compilé depuis Linux

Étape 3 de [windows-linux-plan.md](windows-linux-plan.md). Tout se compile sur Linux : Chromium, le pont C++ et le shell Swift
(`YorShell.dll`). Le PC Windows ne sert qu'à essayer le résultat.

## 1. Les outils Microsoft

```sh
scripts/build-chromium-windows.sh tools --accept-license
```

`scripts/fetch-windows-tools.py` les prend sur les serveurs de Microsoft (environ 650 Mo), vérifie l'empreinte de chaque fichier
et fabrique la même archive que le script de Chromium, sans PC Windows. `--accept-license` dit que la personne accepte la
[licence de Visual Studio](https://go.microsoft.com/fwlink/?LinkId=2327616).

**Cette archive ne va jamais dans le dépôt ni sur internet** : la licence de Microsoft ne permet pas de la redistribuer.

### L'autre moyen : l'archive faite sur un PC Windows

Versions lues dans les sources de Chromium 159.0.8154.113 (`build/vs_toolchain.py`, `docs/windows_build_instructions.md`)
et dans `depot_tools/win_toolchain/package_from_installed.py` :

| Quoi | Version | Pourquoi |
|---|---|---|
| Visual Studio **Community** 2026 (ou Professional, Enterprise) | 18.x, une seule installation | le script cherche `vswhere` = 18. « Build Tools » seul n'est pas vu |
| `Microsoft.VisualStudio.Workload.NativeDesktop` | avec les composants recommandés | compilateur, en-têtes, `DIA SDK` |
| `Microsoft.VisualStudio.Component.VC.ATLMFC` | | ATL/MFC, exigés par Chromium |
| Outils MSVC | **un seul** dossier dans `VC\Tools\MSVC` et un seul dans `VC\Redist\MSVC` | le script s'arrête s'il en trouve deux |
| SDK Windows | **10.0.28000.2270** (dossier `10.0.28000.0`) | `SDK_VERSION` de Chromium |
| Debugging Tools for Windows | 10.0.26100.3323 ou plus | une case du SDK ; sans elle l'archivage s'arrête |
| `Windows Kits\10\Redist\D3D\x64\d3dcompiler_47.dll` | avec le SDK | le seul fichier du kit que le build copie nommément |

```bat
vs_community.exe --add Microsoft.VisualStudio.Workload.NativeDesktop --add Microsoft.VisualStudio.Component.VC.ATLMFC --includeRecommended
```

Le SDK s'installe avec l'installeur de Visual Studio s'il propose la 28000, sinon depuis le site de Microsoft. Pour les outils
de débogage : Applications installées ▸ Windows Software Development Kit ▸ Modifier ▸ Debugging Tools for Windows.

Puis, avec Python 3 et Git :

```bat
git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git
cd depot_tools\win_toolchain
python package_from_installed.py 2026 -w 10.0.28000.0 --noarm --dryrun
python package_from_installed.py 2026 -w 10.0.28000.0 --noarm
```

`--dryrun` dit d'abord ce qui manque. Le résultat s'appelle `<10 caractères>.zip`. Le nom est l'empreinte du contenu : ne pas
le changer. Le copier sur le PC Linux dans `~/chromium-cra-win/toolchain/`.

## 2. Chromium (sur Linux)

```sh
scripts/build-chromium-windows.sh plain    # sync, gn, compilation, puis ~/chromium-cra-win/chromium-win-x64.zip
```

Ou étape par étape : `sync`, `toolchain`, `gen`, `build`, `zip`. Le dossier `~/chromium-cra-win` est à part : le build Linux
n'est pas touché. La première synchro copie celui de Linux (instantané sur Btrfs). Les en-têtes de Microsoft veulent un
disque qui ignore la casse : `ciopfs`, fourni par Chromium, le monte dans le conteneur.

Sur Windows : décompresser, lancer `Yor\yor.exe`. À vérifier : la fenêtre, une page, une vidéo, le zoom d'écran.

Ensuite, avec le pont, dans le même dossier de sortie (seul ce qui change est recompilé) :

```sh
scripts/build-chromium-windows.sh bridge && scripts/build-chromium-windows.sh gen
scripts/build-chromium-windows.sh build && scripts/build-chromium-windows.sh zip   # ~/chromium-cra-win/yor-win-x64.zip
```

## 3. Le shell Swift

```sh
scripts/desktop-ui.sh build
scripts/build-desktop-windows.sh          # YorShell.dll et tout le dossier yor, à côté de yor.exe
scripts/test-desktop-shell-windows.sh     # les tests du shell sur cette DLL, sous Wine
```

Le compilateur Swift de Linux produit aussi du code Windows. Le script prend les bibliothèques Swift de Windows dans l'installeur
officiel de swift.org (2,1 Go, une fois) et utilise les outils Microsoft de l'étape 1. Il vérifie les fonctions exportées et copie les
DLL de Swift nécessaires. À lancer avant `build-chromium-windows.sh zip`, qui prend le dossier `yor`.

Le dernier essai est une mise à jour entière : la DLL la télécharge d'un serveur local, la vérifie, et l'installeur d'un faux Yor la
met en place et l'ouvre.

Wine n'est pas Windows : ces tests attrapent les erreurs grossières, l'essai sur un vrai PC reste à faire.

### Sur un PC Windows

Il faut Swift 6.4.4 pour Windows x64 (swift.org), Visual Studio 2026 et, si l'interface n'est pas déjà construite, Node :

```powershell
scripts\build-desktop-windows.ps1 -To C:\chemin\vers\Yor    # le dossier de yor.exe
swift build -c release --scratch-path .build\desktop -Xswiftc -DCRA_DESKTOP --product YorShell    # la compilation seule
```

Sans dossier `yor`, ou si la DLL ne se charge pas, `yor.exe` ouvre un Chromium ordinaire et l'écrit dans son journal
(`--enable-logging=stderr`).

### L'installeur

```sh
scripts/package-windows.sh                      # ~/chromium-cra-win/yor-win-x64.zip → build/windows/yor-setup-x64.exe
scripts/package-windows.sh dossier/Yor sortie   # ou le dossier décompressé
scripts/test-desktop-installer-windows.sh       # installer, mettre à jour, désinstaller un faux Yor sous Wine
```

Fait sur Linux avec NSIS ([desktop/windows/yor.nsi](../desktop/windows/yor.nsi)), sans droits d'administrateur : `%LOCALAPPDATA%\Programs\Yor`,
menu Démarrer, bureau au choix, Paramètres ▸ Applications. Le relancer met à jour : la nouvelle version est écrite en entier à côté,
puis les dossiers sont échangés. Si Yor est ouvert, il propose de le fermer, comme Windows à l'arrêt, et ne le fait pas sans un oui. La désinstallation laisse
`%LOCALAPPDATA%\Yor` (et `HKCU\Software\Yor`, où Chromium protège les réglages du profil), et le dit. Sa fenêtre a une case, décochée, « Also delete my Yor data » : cochée, tout
`%LOCALAPPDATA%\Yor` est supprimé, sans retour. Jamais avec `/S`, ni si un programme utilise ce dossier ou s'il est un lien vers un
autre ; un lien dedans est retiré, pas ce qu'il désigne. En ligne de commande : `/S`,
`/DESKTOP=1`, `/D=dossier` en dernier ; code 3 si Yor était ouvert.

[desktop/windows/registration.py](../desktop/windows/registration.py) écrit dans HKCU ce qui fait de Yor un navigateur pour Windows, et
`check <src>` compare ses noms au code de Chromium (à relancer à chaque nouvelle version). Les noms n'ont pas de suffixe : Chromium garde
ceux d'une installation déjà inscrite sans, et un Yor lancé d'un autre dossier prend les siens, avec suffixe. L'AppUserModelID du
raccourci a toujours le suffixe de la personne, comme les fenêtres du navigateur.

`apply-desktop.py` donne au programme le nom, l'éditeur et l'icône de Yor (`windows_icon.py`, depuis les images de l'identité). ninja produit
toujours `chrome.exe`, `chrome_proxy.exe` et `chrome_pwa_launcher.exe` ; l'archive de `build-chromium-windows.sh zip` les nomme `yor.exe`,
`yor_proxy.exe` et `yor_pwa_launcher.exe`, les noms que `engine/chromium/yor_name.py` met partout où Chromium cherche ces programmes.
`chrome.dll` et `chrome_elf.dll` gardent les leurs. D'où vient le nom et comment Yor prend la place de Cra : [yor-name.md](yor-name.md).

### L'API C attendue

[desktop/include/cra_shell.h](../desktop/include/cra_shell.h) fait foi. Dix fonctions, convention C, exportées par leur nom,
textes en UTF-8, toutes appelées sur le même thread, le principal du navigateur :

| Fonction | Rôle |
|---|---|
| `int cra_shell_start(CraShellListener, void*)` | charge le dossier de données ; 1, ou 0 si déjà démarré |
| `int cra_shell_locale(char* out, int size)` | la langue que doit parler Chromium (`fr`, `en-US`) ; 0 : à lui de choisir. Avant `cra_shell_start` |
| `const char* cra_shell_text(const char* english)` | un texte dessiné par le moteur, dans la langue de Yor |
| `int cra_shell_window(int incognito, char id[37], double frame[4])` | nouvelle fenêtre ; 1, 2 (personne ne l'a demandée) ou 0 |
| `void cra_shell_window_closed(const char* window)` | fenêtre fermée pour de bon |
| `int cra_shell_send(const char* window, const char* json)` | une commande ; 1 ou 0 |
| `int cra_shell_open(const char* window, const char* url, const char* opener, int select, char id[37])` | un onglet pour une page qui existe déjà |
| `int cra_shell_key(const char* window, int code, int modifiers, int phase)` | une touche ; 1 si elle est à Yor |
| `double cra_shell_pump(void)` | minuteries et files dues ; secondes avant le prochain appel |
| `void cra_shell_stop(void)` | écrit ce qui reste |

Les chemins passent avec des `/`, même sous Windows (`C:/Users/…`) : `PathToShell` et `PathFromShell` font la conversion.

### Quand Yor s'arrête tout seul

Chaque arrêt brutal laisse un rapport, dès le premier lancement : `%LOCALAPPDATA%\Yor\Chromium\Crashpad\reports\<identifiant>.dmp`.
Rien n'est envoyé. La personne peut joindre le plus récent à un signalement ; il contient des morceaux de la mémoire de Yor (des
adresses, du texte de pages) : à envoyer en privé, jamais dans un ticket public.

Sans rapport à cet endroit (l'alpha 1 ne crée pas le dossier avant son premier lancement, et s'arrête alors sans un mot), on le demande
depuis PowerShell, dans un dossier qui existe :

```powershell
$d = "$env:USERPROFILE\Desktop\cra-crash"; mkdir -Force $d
$env:BREAKPAD_DUMP_LOCATION = $d
& "$env:LOCALAPPDATA\Programs\Yor\yor.exe" --enable-logging
```

Pour le lire il faut `chrome.dll`, `YorShell.dll` et leurs `.pdb` de cette version exacte, à garder pour chaque version publiée, hors du
dépôt :

- sur Windows, WinDbg : ouvrir le `.dmp`, `.sympath <dossier des .pdb>`, `.reload /f`, puis `!analyze -v` ;
- sur Linux, `lldb --core <rapport.dmp>`, puis `target modules add` et `target symbols add` pour chacun, et `bt all`. Une adresse seule
  se lit avec `llvm-symbolizer --obj=chrome.dll --relative-address -f -C 0x<adresse>` (`third_party/llvm-build` de Chromium l'a).

Le code `0x80000003` est un `CHECK` de Chromium, `0xc000001d` une erreur de Swift (indice hors d'un tableau, `nil` déballé).
`desktop/tests/crash_test.mjs` vérifie que le rapport est écrit.

## Ce qui est propre à Linux, et son équivalent

| Où | Linux | Windows |
|---|---|---|
| `install.cc` | dossier `~/.config/yor/Chromium` par `CHROME_USER_DATA_DIR` | `%LOCALAPPDATA%\Yor\Chromium`, dans `chrome/install_static/user_data_dir.cc` : `yor.exe` le lit avant de charger `chrome.dll` |
| `install.cc` | `CHROME_DESKTOP`, `yor.desktop` | noms de Yor dans `chromium_install_modes.h` (registre, barre des tâches, navigateur par défaut) |
| `shell_library.cc` | `yor/libYorShell.so` à côté du programme | `yor\YorShell.dll` à côté de `chrome.dll` |
| boutons de la fenêtre | `browser_frame_view_linux.cc` | `browser_frame_view_win.cc` |
| `downloads.cc` | `XDGTrash` dans le shell | Corbeille par `SHFileOperation` |
| `chrome/BUILD.gn` | lié au programme `chrome` | lié à `chrome.dll` |
| `SyncStandIns.swift` | inotify, descripteurs POSIX | `WindowsStandIns.swift` : `FindFirstChangeNotification`, `MoveFileEx`… |
| `BundleDirectory.swift` (Mac et Linux) | `openat`, sans suivre de lien | `WindowsBundleDirectory.swift` : chaque dossier est vérifié par son chemin |
| `Shell+Onboarding.swift` | dossier `autostart` | clé `Run` du registre, et le choix fait dans le Gestionnaire des tâches |
| `Blocking.swift` | `/proc/self/maps` | `GetModuleFileName` |
| `IOKit.swift` (nom de l'ordinateur) | `/etc/machine-id` | `MachineGuid` du registre |
| `Credentials.swift` | libsecret, KWallet, AES-CBC | la clé de « Local State » ouverte par DPAPI, AES-256-GCM (v10). Ce qu'un navigateur lie à son propre programme (v20, Chrome depuis 2024) n'est pas lu : compté, dit, et son export CSV est proposé |

## État

- Vérifié sur Linux : `gn gen` accepte la configuration Windows avec et sans le pont.
- `YorShell.dll` se compile ; ses tests (onglets, espaces, réglages, ouverture au démarrage, synchro, archive) passent sous Wine.
- **Jamais compilé :** le C++ du pont pour Windows. **Jamais essayé sur un vrai Windows :** tout.
- Sous Wine aussi : l'import d'un Chrome fabriqué (DPAPI de Wine), l'installeur, sa mise à jour et sa désinstallation. Wine ne garde
  pas l'AppUserModelID d'un raccourci : à vérifier sur Windows (Yor épinglé et ses fenêtres font un seul bouton).
- Sous Wine encore : le premier lancement, et l'import d'Arc, Dia, Chrome, Edge, Firefox et Zen fabriqués, à leur place sous Windows et
  leurs fichiers ouverts (`make_browsers.py`). Aucun vrai profil de ces navigateurs n'a été lu.
- L'installeur n'est pas signé : SmartScreen avertit. Il inscrit `notification_helper.exe` et son identifiant COM : les notifications
  passent alors par Windows, et un clic rouvre Cra fermé. À essayer sur un vrai Windows.
- À regarder au premier lancement : une Little Window est un peu plus petite que demandé (Windows compte ses bords
  invisibles), Ctrl+Alt sur un clavier AZERTY, les touches et la souris quand le shell travaille, l'extinction de Windows
  avec Yor ouvert (rien ne doit être perdu).
- Différences acceptées pour l'instant : une fenêtre se ferme sans fondu. Le menu d'ancrage de Windows 11 doit sortir du bouton
  Agrandir, qui se déclare à Windows comme celui de Chrome : à voir sur un vrai Windows 11.
- Les services d'élévation et de traçage ont encore les identifiants COM de Chromium. Une installation par personne ne les inscrit pas.
- Les textes de Chromium disent encore « Chromium », sauf le nom du produit.
- Pas commencé : mises à jour automatiques, raccourci global, Mica.

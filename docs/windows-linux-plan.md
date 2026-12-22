# Cra sur Windows et Linux : plan

Objectif : toutes les fonctions de Cra pour Mac, utilisables au quotidien sur Windows et Linux, depuis un seul code.
État au 22 décembre 2026. **[à vérifier]** : pas encore essayé.

## Décisions (21 décembre 2026)

- **Moteur :** le Chromium de Cra avec ses patchs, pas CEF.
- **Compilation :** sur le PC de développement, une fois de l'espace libéré (250 Go libres visés). Linux d'abord.
- **Public :** usage personnel d'abord, publication ensuite (étape 6).
- **Indispensables :** extensions Chrome, synchro avec Cra Mac et iPhone, Netflix et Disney+ (sans garantie, voir Risques).
- **Pour la 1.0.0 :** Windows ARM et Linux ARM aussi (22 décembre 2026) : un moteur, un shell et des paquets de plus pour chacun, essayés sur de vraies machines ARM.
- **Pas indispensable :** Arc Max (IA). À reprendre après l'étape 5, avec un modèle local.

## Où on en est

| Partie | Linux | Windows |
|---|---|---|
| `CraCore` : modèles et décisions | 139 tests propres à Windows et Linux, en plus de ceux du Mac | compile ; 40 échecs au dernier essai, avant les corrections Linux |
| Moteur : Chromium 159.0.8154.113 et le pont `engine/chromium/cra_desktop` | construit ; Widevine et les extensions marchent | rien |
| Moteur : les 116 patchs du Mac | trois refaits pour les extensions, le reste à trier | rien |
| Shell `desktop/shell` : le `SidebarStore`, la barre de commande et les raccourcis du Mac, inchangés | testé par son API C | rien |
| Interface `desktop/ui` | 125 tests, plus le navigateur entier (`desktop/tests`) | la même, jamais lancée |

Marchent dans le vrai navigateur, sous Linux : onglets, espaces, dossiers, favoris, barre de commande, raccourcis, réglages,
Ctrl+Tab, thèmes, historique, permissions, téléchargements, extensions, centre de contrôle du site, Split View, plusieurs
fenêtres (une page passe de l'une à l'autre sans se recharger), navigation privée, Blank Window, session retrouvée au
redémarrage, profils (un par espace : cookies, extensions, téléchargements et historique séparés), barre latérale flottante et redimensionnable, parcours de la barre au clavier, moteurs de recherche,
Bibliothèque (téléchargements, espaces, onglets archivés), Peek, Little Windows (Ctrl+Alt+N, Ctrl+Alt-clic, liens ouverts
par une autre application), blocage des pubs et des traqueurs (les listes et le code du Mac : Standard, Strict, listes au
choix, « My filters », pause par site, bandeaux de cookies), import des autres navigateurs (espaces, onglets, dossiers, icônes,
mots de passe, cookies, historique ; par un fichier pour Firefox, Zen et les favoris), export des espaces, premier lancement
complet (animation, navigateur par défaut, ouverture à la connexion, import, favoris, thème), feuilles de confirmation (installer
ou retirer une extension, quitter avec Ctrl+Q, téléchargements en cours, supprimer un espace, renommer un favori), police Inter
fournie avec l'interface, Picture in Picture (en quittant l'onglet, par la commande, par site, avec les boutons d'Arc), synchro par un dossier partagé (espaces, onglets,
réglages, raccourcis ; export et import des réglages), icônes des espaces, des onglets, des splits et des dossiers (emoji, symbole, image),
page d'accueil (recherche, sites, fonds, salutation, astuces).

Les dossiers dynamiques (Azure DevOps, Documents, GitHub, GitLab, Jira, RSS) ont le code, les plugins, les menus et les textes du Mac.
Vérifié dans le navigateur par `desktop/tests/livefolders_test.mjs`.

`scripts/package-linux.sh` en fait un dossier et une archive, avec un `install.sh` sans root ; `package_test` l'installe, le
lance et l'enlève.

Pas encore faits : Easels (plan :
[desktop-easels-plan.md](desktop-easels-plan.md)), tout Windows, mises à jour, paquets des distributions. Jamais essayé : un vrai film sur
Netflix ou Disney+, ni la synchro avec un vrai Mac.

`scripts/test-desktop-store.sh` lance sous Linux les tests du store écrits pour le Mac (`Tests/StoreTests.swift`), synchro comprise.

### Ce qui n'est qu'approché

- Réglages : une page au-dessus de la fenêtre, pas une fenêtre à part. Les onglets sont ceux du Mac, avec les pages à gauche ; la recherche (Ctrl+F) ne trouve
  que les lignes qui existent ici. Il manque les onglets IA et Extensions, et les lignes sans effet hors du Mac ou qui demandent le moteur
  (DNS, traduction, économie d'énergie, sons…). « Click beside the Library closes it » retient aussi le clic droit. L'éditeur de thème est opaque.
- Page d'accueil : sans la lumière qui court autour de la recherche à l'arrivée, ni la dictée, ni le fond d'écran du bureau.
  « Try It for a Week » manque : il faudrait connaître le navigateur par défaut d'avant.
- Fond : sans la transparence du bureau. Sans compositeur, la fenêtre a un bord de 4 px.
- Téléchargements : pas d'animation d'envol, pas de glisser vers le bureau, icônes de fichier au lieu de vignettes.
- Synchro : le Mac doit choisir le même dossier (« Use a Folder… »). L'iPhone ne lit qu'iCloud : il ne voit pas ce dossier.
  Un Easel reçu d'un Mac ne s'ouvre pas.
- Icônes : les SF Symbols n'existent que chez Apple. Leurs dessins viennent d'Ionicons (les 56 d'Arc) et de Phosphor ; un
  symbole sans équivalent prend le plus proche, et son nom est gardé. « More folder icons » a son réglage.
- Bibliothèque : pas de bouton « Share Cra », un fichier ne se glisse pas
  hors de la liste, et le balayage à deux doigts ne l'ouvre pas.
- Médias : la vignette d'une vidéo est sa première image, lue dans le fichier quand elle approche de l'écran, sans vignette gardée. Les fichiers
  passent par `cra-media:` (`cra_desktop/media.cc`), pour l'interface seule et dans les seuls dossiers cochés. Une image HEIC ou TIFF, que
  Chromium ne lit pas, a l'icône du système. « Open » ne nomme pas l'application. Les captures d'écran sont
  cherchées dans `Screenshots` parmi les images, sinon sur le bureau. Les dossiers sont ceux que nomme `user-dirs.dirs`, dans la langue du système. Vérifié par `media_test`.
- Boosts : la teinte est celle du Mac, dessinée par le moteur (`boost_tint.py` reprend le code de `patches/cra-boost-tint.patch`).
  Les polices d'Apple absentes ont un équivalent du même genre. Renommer et Supprimer passent par la
  feuille de Cra. En vue partagée, la barre de Zap est sous tous les volets. Le bouton des outils de développement ne sait pas
  s'ils ont été fermés autrement. Vérifié par `boosts_test`.
- Extensions : la fenêtre d'une extension est celle de Chrome ; son menu n'a ni ses propres lignes ni l'accès aux sites.
- Centre de contrôle du site : sans Partager ni captures ; des réglages du site, sans « Developer Mode ».
- Aperçus à côté d'un favori : l'agenda et Outlook sont lus sur une page cachée du moteur (`cra_desktop/hidden_pages.cc`), avec les
  cookies du profil, comme sur Mac. Jamais essayé avec un vrai compte Google ou Microsoft. `previews_test` n'a pas encore été lancé.
- Peek : deux doigts vers la droite le ferment, mais la carte ne suit pas les doigts.
- Split View : l'image qui suit un onglet
  glissé est celle de sa ligne, pas la carte de 216 × 238 px. Pas de « Share Split View… » ; un split
  renommé s'ouvre sur son premier volet, pas sur le dernier utilisé.
- Peek : pas de fermeture en balayant à deux doigts, et « Quitter le site ? » n'est pas
  demandé à la fermeture. Une page qui s'ouvre avec des
  dimensions (une connexion) reste une fenêtre de Chrome.
- Little Windows : pas d'animation d'agrandissement à l'ouverture, pas de balayage sur la barre,
  pas de pastille de profil. Ctrl+Alt+N ne marche que dans Cra, pas depuis les autres applications. Beaucoup de
  bureaux Linux gardent Alt-clic pour déplacer les fenêtres : il n'atteint alors pas la page.
- Barre flottante : fond opaque, comme sur Mac avec « Réduire la transparence », et non la page floutée. Elle ne sort pas
  au-dessus d'une page qui a pris l'écran. Sous Wayland, le pointeur hors de la fenêtre n'est pas connu. Le clic
  qui ferme le parcours au clavier n'atteint pas la page.
- Blocage des pubs : pas de « Choose File… » pour une liste, pas de réglage du DNS sécurisé ni d'anti-empreinte dans Privacy.
  Au tout premier lancement, une page ouverte dans la première seconde peut passer avant que les listes soient lues.
  `NETWORK=1 scripts/test-desktop-browser.sh <dossier> strict_test` essaie Strict avec les vraies listes.
- Import : les extensions arrivent comme leurs pages du Chrome Web Store, dans un dossier « Extensions to Add » : le moteur n'en installe
  que de là (celles du magasin d'Edge restent). Dia pour Windows (octobre 2026) est lu comme un Chromium : favoris, onglets, historique,
  mots de passe ; ses espaces sont dans `tabs.db`, chiffré, et rien de public ne dit comment Windows en garde la clé. Arc et Dia
  n'existent pas sous Linux. Les dossiers de chaque navigateur et leurs
  sources : `DesktopBrowsers.swift`. Sous Windows, pas les mots de passe et cookies qu'un navigateur lie à son propre programme (Chrome) : son export CSV est proposé. Tout va dans le profil Default, comme sur le Mac (seuls Arc et Dia y apportent leurs profils). Avec le portefeuille de KDE, jamais
  essayé. `scripts/test-desktop-host.sh` essaie un vrai trousseau GNOME, isolé, avec les bibliothèques et le réseau de la machine.
- Réseau : une requête abandonnée va au bout (`finishedData`). L'annuler arrêtait tout le navigateur, un défaut de
  swift-corelibs-foundation 6.4.4, quand la réponse arrivait au même moment.
- Fermer la dernière fenêtre pendant un téléchargement montre encore la question de Chrome, pas la feuille de Cra.
- Installer depuis le Chrome Web Store : `NETWORK=1`, `webstore_test`, avec uBlock Origin Lite.
- Picture in Picture : sous Wayland, c'est le bureau qui place la fenêtre et décide si elle reste au-dessus des autres ; une
  application ne peut pas le demander : le lancer vers un coin n'existe que sous X11, le pincement change la taille partout où le
  pavé tactile le dit (Ctrl et la molette ailleurs). Fenêtre recouverte : dite par Windows, et par X11 sans compositeur (avec
  lui, X ne dit plus que réduite) ; Wayland dit seulement qu'une fenêtre est suspendue. Pour un appel, c'est Chrome qui ouvre la fenêtre que demande la page. Les icônes sont redessinées.
- Lecteur : les cartes d'Arc, et « Player with artwork ». Les symboles sont redessinés. Vérifié par `player_test`.
- Onglets endormis : un onglet épinglé dont un split montre la copie ne lui donne pas sa page et ne s'endort pas aussitôt ; il attend son
  tour. La mémoire de Chromium est rendue sans attendre une seconde de repos. Linux et Windows n'ont pas les
  niveaux de macOS : « Running low » est 1 000 Mo libres, « Critically low » 400, ceux de Chromium pour Windows. Le manque de mémoire
  n'est essayé que dans `shell_test`. Vérifié par `sleep_test`.
- Premier lancement : dans la fenêtre du navigateur, pas dans la sienne ; pas de ligne sur le partage des statistiques, Cra n'en
  envoyant pas ici.
- Dossiers dynamiques : le moteur demande les pages avec les cookies du profil (`cra_desktop/fetch.cc`), pas encore essayé avec un vrai compte. Les plugins tournent
  dans QuickJS, dans le navigateur : ni fichiers ni réseau, mais pas de processus isolé comme sur le Mac, donc pas de plugin à
  installer depuis les réglages. Pas de carte d'aperçu d'une pull request.
  `scripts/test-desktop-plugins.sh` lance sur ce moteur les tests des plugins écrits pour le Mac.
- Moteurs de recherche : pas de lien de session Kagi.
- Boutons de la fenêtre, sous Windows et Linux : ceux de Windows 11, en haut à droite, dans une bande qui déplace la fenêtre ; avec la barre d’adresse au-dessus de la page, ils sont au bout de cette barre. `CRA_WINDOW_BUTTONS=circles` rend les trois ronds du Mac, à gauche. La barre latérale à droite n'existe pas encore ici.
- Fenêtres : pas d'onglet détaché en le glissant dehors ; le plein écran n'est pas
  retrouvé. Sous Wayland, le bureau place les fenêtres lui-même. Les pop-ups sont ceux de Chrome.

Des tests propres à macOS (CoreGraphics, ImageIO, SQLite3, JavaScriptCore, `assetutil`) sont exclus hors Mac : le code
qu'ils couvrent a besoin d'un remplaçant avant d'être déclaré porté.

### Langues

Le texte de Cra suit la langue de l'ordinateur, sans sélecteur, comme sur le Mac : sous Linux `LC_ALL`, `LC_MESSAGES`, `LANG` et
`LANGUAGE`, sous Windows la liste de langues d'affichage de la personne. Le shell choisit parmi `resources/l10n/shipped-desktop.txt`
(à part de `shipped.txt`, celle du Mac et de l'iPhone) et envoie les traductions une fois à l'interface, qui les lit par
`t("…")` (`desktop/ui/src/l10n.ts`). `CRA_L10N_LANGUAGE=en` ou `=fr` impose une langue pour un lancement ;
`scripts/l10n.py status` dit où en est chacune, et `scripts/l10n.py check` refuse un texte qui n'y passe pas.

**Le français (`resources/l10n/fr.lproj`) est un brouillon.** Personne ne l'a encore relu. Une personne francophone doit le relire
ligne par ligne avant qu'il parte vers le projet d'origine, dont les règles (CONTRIBUTING.md, « Translating Cra ») refusent une
traduction automatique non relue. D'ici là il ne sert que dans nos alphas.

Ce que le moteur dessine lui-même (menu contextuel d'une page, commandes de l'image dans l'image, noms des boutons de la fenêtre)
s'écrit `Text("…")` dans `engine/chromium/cra_desktop` : le moteur demande le mot au shell (`cra_shell_text`), et `l10n.py` le ramasse.

**Le texte de Chromium** (dialogues des pages, impression, noms des autorisations, menu contextuel) vient d'un fichier de `locales/`
à côté du programme. Chromium le choisit seul au démarrage : sous Linux d'après `LANGUAGE`, `LC_ALL`, `LC_MESSAGES` et `LANG`, sous
Windows d'après `--lang`, puis sa langue enregistrée, puis les langues d'affichage. Cra lui dit la sienne (`cra_shell_locale`,
`DesktopLanguage.chromium`) avant que ce fichier soit lu : par `LANGUAGE` sous Linux, le temps du démarrage, et par `--lang` sous
Windows. Dans une langue que Cra n'a pas (l'allemand), Chromium garde celle de l'ordinateur, comme sur le Mac. Les deux paquets
portent toutes les langues de Chromium, le français compris.

Restent en anglais : les noms des emojis et des symboles, et les mots par lesquels on les cherche ; les noms propres des listes de
filtres.

## Architecture

    Interface HTML/CSS/TypeScript   barre latérale, barre de commande, réglages, bibliothèque, easels
              | messages JSON
    CraShell (Swift)                magasins, services, raccourcis ; s'appuie sur CraCore
              | API C
    Moteur Cra (Chromium, C++)      pages, extensions, téléchargements, profils, fenêtres
              |
    Couche système                  Windows : Win32 / WinRT        Linux : Wayland, X11, D-Bus

- **Pas de traduction d'AppKit.** Swift n'a pas d'interop Objective-C hors d'Apple, SwiftUI est fermé, et le moteur
  resterait à porter.
- **Le Chromium de Cra plutôt que CEF.** Cra a quitté CEF pour la mémoire et les mises à jour (chromium-engine.md), et ses
  patchs portent des fonctions : blocage, anti-empreinte, extensions par profil, Manifest V2, dialogues. 87 patchs sur 102
  ne touchent aucun fichier nommé comme propre au Mac, dont 8 contiennent du code Mac. Aucun n'a été essayé ailleurs.
- **Interface en HTML/CSS**, affichée par le moteur déjà présent : un seul code pour les deux systèmes. Les mesures et les
  animations viennent de `CraCore` et de docs/arc-parity.md.
- **L'app Mac ne change pas.** Le nouveau code vit à part, pour continuer à fusionner les mises à jour de Cra.

Dossiers prévus : `desktop/ui` (interface), `desktop/shell` (Swift), `engine/chromium/cra_desktop` (pont C++),
`desktop/platform/{linux,windows}`, `desktop/packaging`.

## Étapes

Chacune se termine par une preuve, pas par « le code est écrit ».

| # | Étape | Terminée quand |
|---|---|---|
| 0 | **Socle.** Script de test Linux dans le dépôt, CI Linux et Windows pour `CraCore`, `CGPath` complet, corrections revérifiées sur Windows et sur Mac | la CI est verte sur les deux systèmes |
| 1 | **Moteur Linux.** Construire Chromium au tag de Cra sans patchs, puis appliquer les patchs par groupes. Essayer tout de suite Widevine, une extension du Chrome Web Store et le placement des fenêtres sous Wayland | le navigateur démarre et ouvre une page, chaque patch est classé : appliqué, adapté ou inutile, et on sait ce que Netflix et Disney+ acceptent |
| 2 | **Première fenêtre.** Pont C, `CraShell`, barre latérale, onglets, adresse | on ouvre, change et ferme des onglets, et la session revient après un redémarrage |
| 3 | **Moteur Windows.** Même pont, même interface ([windows-engine.md](windows-engine.md)) | l'étape 2 passe sur Windows |
| 4 | **Usage quotidien.** Espaces, favoris, dossiers, barre de commande, raccourcis, profils, navigation privée, téléchargements, permissions, recherche, impression, DevTools, extensions, blocage, mots de passe | chaque ligne de `Tests/web-features.tsv` a un résultat sur les deux systèmes ; une semaine d'usage réel |
| 5 | **Fonctions d'Arc.** Split View, Little Windows, Peek, Picture in Picture, bibliothèque, archive, Air Traffic Control, dossiers dynamiques, Boosts, Easels, thèmes, réglages, import des autres navigateurs, MCP | chaque ligne du tableau « Coming from Arc » du README est faite ou a son équivalent ci-dessous |
| 6 | **Distribution.** Installeurs, mises à jour signées, icônes, navigateur par défaut, rapports de crash | installation, mise à jour et désinstallation testées sur machines propres |

Les 1 572 scénarios de `Tests/Scenarios` pilotent l'app Mac par `cra://debug`. La nouvelle app reprend cette interface
pour réutiliser ceux qui ne dépendent pas de macOS : c'est la mesure de l'avancement à partir de l'étape 2.

## Ce qui dépend d'Apple et son remplaçant

| Sur Mac | Windows | Linux |
|---|---|---|
| Trousseau | DPAPI, par Chromium | Secret Service ou KWallet, par Chromium |
| Passkeys Touch ID / iCloud | Windows Hello | clé de sécurité, téléphone, extension (1Password, Bitwarden) |
| Synchro iCloud | dossier synchronisé, déjà prévu par Cra | dossier synchronisé (Syncthing, Nextcloud…) |
| Apple Intelligence (Arc Max), après l'étape 5 | modèle local | modèle local |
| Netflix, Disney+… par WebKit et FairPlay **[à vérifier]** | Widevine | Widevine |
| Sparkle | mise à jour intégrée, depuis les Releases GitHub du dépôt | la même, depuis les Releases GitHub |
| Effet de verre | Mica ou Acrylic | transparence si le bureau la permet, sinon couleur unie |
| ⌘ | Ctrl, avec une table de conflits | Ctrl, avec une table de conflits |
| Raccourci global | API Win32 | portail `GlobalShortcuts` sous Wayland **[à vérifier]** |
| Handoff, AppleScript | sans équivalent | sans équivalent |

## Risques

1. **DRM.** Cra Mac contourne Widevine en passant par WebKit, ce qui n'existe pas ici. Certains services exigent un
   navigateur reconnu par Google : Netflix et d'autres peuvent rester bloqués ou limités en qualité, quoi qu'on code.
2. **H.264/AAC.** Les activer est simple ; distribuer publiquement un binaire qui les contient pose des questions de brevets.
3. **Moyens de compilation.** Chromium demande au moins 100 Go libres. Cette machine en a 126 et 31 Go de RAM : un seul
   système à la fois, sans marge confortable.
4. **Wayland** limite le placement des fenêtres par l'app : Little Windows, PiP et barre flottante sont à essayer tôt.
5. **Sécurité.** Un navigateur doit suivre chaque correctif de Chromium. Sans reconstruction régulière, il devient dangereux
   à utiliser : la publication attend un rythme tenable.
6. **Volume.** L'interface Mac fait ~115 000 lignes. Le HTML en demandera moins, mais c'est le plus gros poste.

## Règles

- **Fidélité** (21 décembre 2026) : l'interface est refaite, mais elle doit être indiscernable de l'originale. Tailles,
  couleurs et durées viennent de CraCore ou du code des vues Mac, jamais à l'œil ; chaque élément est comparé à son
  équivalent Mac (`Tests/Snapshots` quand il y est) et a son test. Ce qui reste approximatif est noté ici.

Celles de CLAUDE.md s'appliquent : décisions dans `CraCore`, un test par correctif et par fonction, formats de fichiers
inchangés pour qu'un même dossier de données s'ouvre sur les trois systèmes.

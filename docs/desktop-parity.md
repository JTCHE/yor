# Windows et Linux face au Mac : ce qui manque

Ce que Cra fait sur Mac, et où en est chaque chose sous Windows et Linux. Relevé du 23 décembre 2026, pour la bêta 1, fait en lisant le code des deux
côtés, de l'interface au moteur, sans relancer le navigateur. « Fait » veut donc dire : le code est là d'un bout à l'autre.
Les approximations déjà connues sont dans [windows-linux-plan.md](windows-linux-plan.md).

## En bref

| État | Lignes | Sens |
|---|---|---|
| fait | 194 | le code est là, de l'interface au moteur |
| partiel | 43 | marche, mais il manque ce que dit la ligne |
| absent | 0 | rien à l'écran |
| sans objet | 17 | n'a pas de sens hors du Mac |
| **total** | **246** | |

Il reste donc **43 lignes** à finir. Une ligne « fait » en regroupe souvent plusieurs du Mac : ces nombres comparent des sujets, pas un
pourcentage.

Le même relevé, compté dans les sources :

| Quoi | Total | Fait | Partiel | Absent | Sans objet ou interne |
|---|---|---|---|---|---|
| Commandes (annexe A) | 136 | 134 | 0 | 0 | 2 |
| Réglages enregistrés (annexe B) | 204 | 162 | 0 | 4 | 38 |
| Patchs du moteur du Mac (annexe C) | 119 | 60 | 0 | 21 à reprendre, 6 à trier | 32 |

Tailles : S, une ligne, un menu ou un petit geste ; M, un sujet entier avec ses essais ; L, plusieurs écrans ou un nouveau morceau du moteur.
« Lot » renvoie aux lots de travail, à la fin.

Repris de la dernière fusion de Cra (moteur -16), il reste, hors des tableaux :

- **Size d'un Boost** : le Mac en fait le zoom du site ; ici c'est encore le zoom CSS. Demande un ordre au moteur. (S, C++)
- **Barre latérale fixe sous un thème de l'éditeur, système sombre** : le Mac garde le gris clair d'Arc (`dockedOnDarkGrey`, #2363), ici le gris foncé sert à la barre fixe comme à la flottante. (S)
- **« Ask to clean up tabs »** : la carte des vieux onglets (`OldTabsCard`), éteinte par défaut sur Mac. (M)
- **Separate From Pinned Tab** : la commande et la page gardée vivante. (M)
- **Une extension qui ne répond plus** : le Mac l'éteint et la rallume (`ExtensionPulse`, #1766) ; rien ici. (M, C++)
- **Recherche des réglages** : ouvrir la feuille des listes de blocage sur la ligne trouvée. (S)

### Les changements de Cra repris pour la 1.0.0

Cra du 24 décembre 2026 (`2b6875aa8`), 141 changements dont 48 fusions, triés un à un.

| Porté | Où | Essai |
|---|---|---|
| Les Boosts d'Arc à l'import, lus dans une copie (#1858) | `ArcBoostsImport.swift`, `Shell+Import.swift` | `ArcBoostsImportTests`, `shell_test` (Wine) ; **le dossier d'un vrai Arc de Windows reste à vérifier** |
| Edit Boost… dans la Bibliothèque | `boosts.ts` | `ui.test.ts` |
| Air Traffic Control : une règle se glisse (#258, #2529) | `Routes.svelte`, `routeDrag.ts`, `Shell+Routes.swift` | `commands.test.ts`, `command_checks.inc`, `routes_test` |
| Réglages ▸ General ▸ Language, et Restart Cra (#2539) | `DesktopSettings.swift`, `Texts.swift`, `Updates.swift` | `DesktopSettingsTests`, `shell_test`, `surfaces.test.ts`, `language_test` |
| La carte des favoris vides, plus large quand sa phrase prend une troisième ligne | `FavoritesCard.svelte` | `language_test` (en français) |
| Favoris dans les fenêtres détachées (#2589) | `Shell.swift`, `Sidebar.svelte` | `sidebar_checks.inc`, `ui.test.ts` |
| New Header with 1 Item dans le menu d'un onglet (#2526) | `Shell+Picks.swift`, `menus.ts` | `sidebar_checks.inc`, `sidebar.test.ts` |
| Fenêtre d'une extension sans icône à montrer (#2434) | `cra_view.cc` | `extension_windows_test` |
| Lien ouvert dans un Peek, une Little Window ou Split View : couleur d'un lien visité (#2609) | `opened_link.cc` | `visited_links_test` |
| Recherches sur les sites d'Arc dans les mots-clés du profil (#2563) | `SearchEngines.swift`, `search_engines.cc` | `library_checks.inc`, `site_searches_test` |
| Carte vivante d'un Easel hors de la vue : plus d'images | `Easel.svelte`, `Shell+Easels.swift`, `easel_live.cc` | `easels.test.ts`, `easels_test` |
| Extensions gérées par Cra : ce qui les remet, dans la langue de Cra (#2608) | `profile_extensions.cc` | pas d'essai à part |
| Ni téléchargements de composants inutiles, ni histogrammes gardés sur le disque (#2635) | `mac_patches.py` | `network_test` |

Venus avec la fusion, sans code à part : le blocage plus rapide, la vérification de YouTube (#2667) et les scriptlets, le bruit contre le pistage
et la lecture de la couleur des pages du moteur ; dans la barre, effacer une page visitée garde la ligne du dossier ; Zap reste dans sa fenêtre
(#2349) ; le verbe Archiver dans l'aperçu d'un dossier (#2607) ; les résumés et les liens instantanés en français ; les langues à deux écritures ;
les traductions, dont le français.

Propre au Mac : les compositeurs gardés pour les pages cachées, la mémoire ARM64, les scripts de page natifs (#2231), la couleur lue sur un écran P3, les
pages des Réglages plus rapides (SwiftUI), les questions derrière Clear… (#2650), le cadre des Little Windows, Mission Control (#2596), les largeurs
des sélecteurs d'icônes, du nom d'un Boost, des bulles et de l'aperçu d'un média, que la page règle seule ici ;
l'iPhone ; et 5-Second Previews et Tidy Downloads, qui demandent une IA.

Laissés de côté :

- **La mémoire rendue quand Cra est masqué** (#2638) : à mesurer ici d'abord. (S)
- **Le groupe d'onglets qu'une extension apprend de la barre latérale** (#2096) : sur le Mac, le moteur a l'appel et rien ne s'en sert encore. (M)
- **Japonais, ukrainien et turc** : de 85 à 86 % des textes de Windows et Linux ; il en faut 90.

### Les 178 changements de Cra repris pour la bêta 4

Venus avec la fusion, sans code à part : la recherche sur un site complétée par les anciennes (#2478), `⇧⌘T` qui ne rouvre plus une Little Window
d'abord, l'onglet dupliqué suivant dans le sélecteur (#2575), toutes les commandes et leurs autres noms dans Actions (#2588, #2590), le séparateur de
Split View, les cadres transparents des sites assombris (#2541), les mots de passe d'une connexion du navigateur (#2492), les tableaux larges de Reader.

| Porté | Où | Essai |
|---|---|---|
| New Folder prend les onglets choisis (#2516) | `Shell+Rows.swift` | `follow_more_checks.inc` |
| Clic du milieu ou Ctrl-clic sur Recharger : l'onglet en double | `Shell.swift` (`reloadClick`), `Navigation.svelte`, `PaneBar.svelte` | `follow_more_checks.inc`, `commands.test.ts` |
| Le centre de contrôle se ferme avec son onglet (#2565) | `Shell+SiteControls.swift` | `follow_more_checks.inc` |
| Sélecteur : les touches repartent de leur carte, les cartes glissent à la place d'une carte fermée (#2473) | `Shell+Switcher.swift`, `Switcher.svelte` | `follow_more_checks.inc`, `ui.test.ts` |
| Change Space Icon reste ouvert ; « / » ouvre la recherche des réglages (#2568) | `IconPicker.svelte`, `Settings.svelte` | `ui.test.ts`, `emoji.test.ts` |
| Reader : pastilles de couleur, et la ligne lue reste en place quand la taille change | `Reader.svelte`, `DesktopReader.swift` | `reader_test`, `reading.test.ts` |
| Formes d'une capture en contour, forme survolée soulignée (#2154) | `DesktopEasels.swift`, `Easel.svelte` | `DesktopEaselsTests`, `easels.test.ts` |
| Coin des bulles d'aide (#1815), touches qui s'enfoncent, anneau d'un raccourci qu'on enregistre (#2156) | `hangs.ts`, `Tips.svelte`, `Settings.svelte` | `hangs.test.ts`, `small-looks.test.ts` |
| Volets pas chargés d'une Split View estompés (#2549) | `DesktopAppearance.swift`, `SplitRow.svelte` | `follow_more_checks.inc`, `sidebar.test.ts` |
| Média : la croix de la présentation laisse la page ouverte ; une adresse tapée peut aller en Little Window ; l'historique demandé en navigation privée | `Shell+Media.swift`, `Shell+Bar.swift`, `Shell+Profiles.swift` | `follow_more_checks.inc` |
| Réglages ▸ Profils ▸ Raccourcis de sites, chacun à l'adresse qu'on veut | `Shell+SearchEngines.swift`, `SearchEngines.svelte` | `shell_test`, `ui.test.ts` |
| Les agents gardent leurs outils quand Yor redémarre (#2567) | `AgentsPosix.swift`, `AgentsPipes.swift` | `agents_client.py` (Linux) |
| Sous-titres de la vidéo dans sa fenêtre (#2485) | `DesktopPictureCaptions.swift`, `picture_in_picture.cc`, `picture_controls.cc` | `bridge_test`, `picture_test` ; **moteur à compiler** |
| uBlock Origin partagé entre profils (#2521) | `UBlockOriginPackage.swift`, `profile_extensions.cc` | `extension_checks.inc`, `UBlockOriginTests` ; **moteur à compiler** |
| Extensions prioritaires sur un ordinateur chargé (#2499) | `apply-desktop.py` | `ChromiumStartFeaturesTests` ; **moteur à compiler** |

Déjà bon ici : le clic droit derrière un Peek, `Ctrl+W` dans le sélecteur, la longue traduction d'une sélection qui défile (#2514), et les demandes d'un panneau d'extension,
qui n'ont pas d'onglet (#2534).

Reste à faire :

- **Fermer la fenêtre posée sur celle d'une vidéo** : le Mac rend les touches à l'autre fenêtre et la vidéo rentre (#2530) ; pas essayé ici. (S)
- **Nom d'un Boost** : ses « … » glissent d'une place à l'autre sur Mac ; ici seule la largeur change. (S)
- **Barre latérale cachée, au-dessus d'un Peek** : un clic y revient à la barre (#2594) ; pas essayé ici. (S)
- **Calendrier en pause quand toutes les fenêtres sont couvertes** : branché, sans essai à lui. (S)

Sans objet hors du Mac : l'iPhone, Mission Control, Liquid Glass, les espaces du bureau, l'écran verrouillé, les noms remis au propre et le reste de ce que font les modèles d'Apple (le balai, lui, est là, par des règles), le Gestionnaire des tâches du Mac, les icônes Arcade et Landscape de Cra.

## 1. Fenêtre, démarrage et menus

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Boutons de la fenêtre | fait |  |  |  |  | `Lights.svelte` |
| Une seule barre d'adresse | fait |  |  |  |  | `Sidebar.svelte`, `PaneBar.svelte` |
| Rouvrir après un arrêt brutal | fait |  |  |  |  | `cra_layout.cc`, `apply-desktop.py` |
| Déplacer la fenêtre par le haut de la barre | fait |  |  |  |  | `cra_view.cc` (Drags) |
| Plusieurs fenêtres, navigation privée, Blank Window | fait |  |  |  |  | `windows_test` |
| Rouvrir les fenêtres et onglets au démarrage | partiel | Sous Wayland, la place n'est pas retrouvée : une application n'y sait pas où elle est. Chromium a de quoi la confier au bureau (`kWaylandSessionManagement`, éteint d'office, protocole encore expérimental) ; rien n'est écrit | non | S |  | `Shell.swift`, `commands_test` |
| Menu de l'application (Fichier, Édition, Présentation, Espaces, Onglets, Archive, Extensions, Fenêtre, Aide) | fait | Le bouton « ⋯ » a les menus du Mac, avec leurs touches et leurs cases ; les lignes d'Édition attendent un moteur reconstruit (`editPage`) |  |  |  | `DesktopAppMenu.swift`, `Shell+AppMenu.swift`, `commands_test`, `DesktopAppMenuTests` |
| Undo, Redo, Copier, Coller, Tout sélectionner | fait | Par les touches et le menu de la page |  |  |  | moteur |
| Adresses `cra://` | fait | `yor://` : tapée, `yor://settings` ouvre la page du moteur, et `chrome://` s'affiche `yor://` ; d'un autre programme, une page, `open`, `commandbar`, `dismiss` ; d'une page web, une page et après un clic. Le passage par le système est à essayer sur le moteur compilé ([yor-name.md](yor-name.md)) |  |  |  | `DesktopAddress.swift`, `address_test` |
| À propos de Yor, version copiée d'un clic | fait | La version de Yor et celle du moteur, dans Réglages ▸ Système, avec « Basé sur Cra de Victor Kildahl » et les licences |  |  |  | `DesktopSettings.swift`, `troubleshooting_test` |
| Aide ▸ Essential Keyboard Shortcuts | fait | Sur la fenêtre, pas dans une fenêtre à elle : on l’y déplace par son fond |  |  |  | `Essentials.svelte` |
| Aide ▸ Dépannage (données, infos, diagnostics) | fait | Les diagnostics sont un ZIP, sans noms de sites si on le veut |  |  |  | `DesktopDiagnostics.swift`, `Shell+Troubleshooting.swift`, `troubleshooting_test` |
| Fenêtre ▸ Stay On Top | fait | Absent du menu sous Wayland, qui ne le permet pas |  |  |  | `Shell+Commands.swift`, `cra_view.cc` |
| Plein écran de la fenêtre | fait | Barre latérale à sa place, ou cachée et sortie du bord ; la page remplit alors l'écran |  |  |  | `cra_layout.cc`, `look_test` |
| Quitter : question, téléchargements en cours | fait | Fermer la dernière fenêtre pendant un téléchargement pose la question de Cra |  |  |  | `Shell+Dialog.swift`, `downloads.cc`, `quit_test` |
| Premier lancement : animation, import, favoris, thème | fait | Dans sa propre fenêtre, où le blocage des publicités est Standard, Strict ou rien ; « Try It for a Week » est sur la page d'accueil, comme sur le Mac. Windows ne laisse que la personne rendre les liens à l'autre navigateur : ses réglages s'ouvrent | non | S | H | `Shell+Onboarding.swift`, `Shell+Panel.swift` |
| Import de Zen | fait |  |  |  |  | `ZenImporter.swift`, `Shell+Import.swift` |
| Import d'Arc, Dia, Chrome, Edge, Firefox | partiel | Les Boosts d'Arc viennent avec ses espaces, lus dans une copie de ce qu'il garde du compte ; sous Windows leur dossier est celui que dit son application, jamais vu sur un vrai Arc ; Dia sous Windows sans ses espaces (fichier chiffré) ; mots de passe de Chrome sous Windows par un fichier CSV ; extensions choisies une à une, qui arrivent en pages du magasin | non | M | H | `DesktopBrowsers.swift` |
| Import du fichier exporté par Arc (`Arc Data Export.md`) | fait | Propre à Windows et Linux : pour qui n'a plus Arc, arrêté le 22 décembre 2026. Le fichier n'a ni titres, ni icônes, ni thèmes, et ne dit pas quels onglets étaient favoris : tout arrive épinglé |  |  |  | `ArcDataFile.swift`, `Shell+Import.swift`, `arc_file_test` |
| Import de Safari, Crest, Phi, Yab, Ardia | sans objet | Ces navigateurs n'existent que sur Mac |  |  |  | `Services/Import` |
| Menu du Dock, icône dans la barre des menus | sans objet | Remplacés par la liste de la barre des tâches (partie 15) |  |  |  | `MenuBarItem.swift` |
| Lueur qui monte au lancement | fait | Par-dessus la page aussi, une fois par fenêtre |  |  |  | `App.svelte`, `Shared.swift` |
| Choisir l'icône de Yor | partiel | Six icônes de Yor (Original, Midnight, Mono, Paper, Neon, Forest) et la sienne. La page et l'icône du lanceur de Linux marchent ; celle des fenêtres et des raccourcis de Windows est écrite, à compiler et à essayer | oui | S | L | `AppIcons.svelte`, `Shell+AppIcon.swift`, `app_icon.cc` |
| Ombres, coins et contour de fenêtre de macOS | sans objet | C'est le bureau qui les dessine |  |  |  | `WindowRimLayer.swift` |

## 2. Barre latérale

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Favoris, onglets épinglés, onglets du jour, dossiers | fait |  |  |  |  | `Sidebar.svelte`, `browser_test` |
| Glisser pour ranger, ranger dans un dossier, faire un split | fait | Le trait d'Arc, ou l'espace de Dia avec « Ouvrir les dossiers sur des cartes ». Un glisser qui repose une demi-seconde sur un dossier fermé l'ouvre, un lien aussi un onglet (#2320) ; le dossier se referme si rien n'y est lâché |  |  |  | `drag.svelte.ts`, `DropLine.svelte`, `gap.ts`, `DropGap.svelte`, `Shell+Spring.swift` |
| Déposer pour épingler, ajouter aux favoris, tenir au bord pour changer d'espace, Échap | fait |  |  |  |  | `Sidebar.svelte`, `drag.svelte.ts` |
| Choisir plusieurs onglets (⌘-clic, ⇧-clic) | fait |  |  |  |  | `Shell+Picks.swift`, `sidebar_test` |
| Balayer à deux doigts pour changer d'espace | fait |  |  |  |  | `swipe.ts`, `pager.svelte.ts`, `wheels.cc` |
| Boutons de souris pour changer d'espace | fait |  |  |  |  | `App.svelte` |
| Balayer jusqu'à la Bibliothèque ou au nouvel espace | fait |  |  |  |  | `pager.svelte.ts`, `NewSpacePlus.svelte` |
| Déposer un lien, un texte ou un fichier dans la barre | fait |  |  |  |  | `drop.ts`, `Shell+Rows.swift` |
| Sortir un onglet dans sa propre fenêtre en le glissant | fait |  |  |  |  | `Shell+TearOff.swift` |
| Glisser un onglet vers une autre fenêtre | fait |  |  |  |  | `drop.ts`, `TabRow.svelte` |
| ⌥-clic : ouvrir à côté, un favori aussi ; ⌥-glisser : copier | fait | Ctrl copie aussi |  |  |  | `TabRow.svelte` |
| Clic du milieu sur un onglet : le fermer | fait | Pas sur un favori |  |  |  | `TabRow.svelte` |
| Favori : clic du milieu, double-clic, ⌘-clic | fait |  |  |  |  | `hand.svelte.ts`, `Shell+Rows.swift` |
| Double-clic sur le vide : nouvel onglet ; sur un nom : renommer | fait |  |  |  |  | `hand.svelte.ts` |
| Carte au survol d'un onglet (titre, adresse, mémoire) | fait | Settings ▸ Tab card on hover, éteinte au départ comme sur Mac |  |  |  | `TabCard.svelte` |
| Bulles d'aide d'Arc, avec le raccourci | fait | Celles du système aussi, partout où un bouton a un titre ; leurs touches s'enfoncent quand on les tient, et la bulle part quand on tape le raccourci |  |  |  | `Tips.svelte`, `hangs.ts` |
| Lignes, nom de l'espace, trait au-dessus du jour, glyphes : mesures et mouvements du Mac | partiel | Reste les notes de musique, le cadre du mode développeur et le glissement de la lueur |  | S |  | `sidebar-look.test.ts`, `bar-glyphs.test.ts`, `small-looks.test.ts`, `glyphs.test.ts`, `drop.test.ts` |
| Images des choix dans les Réglages (88 × 56) | fait | Les dessins du Mac refaits en SVG, clairs et sombres ; une ligne sans réglage du Mac n’en a pas |  |  |  | `settingsArt.ts`, `SettingsArt.svelte`, `settings-art.test.ts` |
| Messages (Copied Current URL…) : la pilule brillante d'Arc, aux couleurs de l'espace | partiel | Le bouton Partager et « Edit the shortcut » dans le message | non | S |  | `Toast.svelte`, `toast.test.ts` |
| Menu du + : celui d'Arc, avec ses six lignes | fait |  |  |  |  | `CreateMenu.svelte`, `create-menu.test.ts` |
| Menus : le raccourci à droite de chaque commande | fait | La barre d'une page a aussi Show Full URL et Automatically Hide Toolbar |  |  |  | `menus.ts`, `menu-keys.test.ts` |
| Pastille de messages non lus sur un favori | fait |  |  |  |  | `Shell+Previews.swift`, `FavoriteBadge` |
| Favoris aux couleurs du site | fait | Couleur du site, Tile Color ▸, Colorful favorite outline |  |  |  | `tints.ts`, `look.test.ts` |
| Haut-parleur, muet, onglet non lu, point d'enregistrement | fait |  |  |  |  | `TabRow.svelte`, `player_test` |
| Bouton « aller à l'onglet ouvert » quand la liste défile | fait |  |  |  |  | `JumpButton.svelte` |
| Cartes de dossier (groupes façon Dia) | fait | Fichier ▸ Fermer le groupe ferme celui de l'onglet ouvert ; chaque page est demandée d'abord |  |  |  | `Shell+Rows.swift`, `TabRow.svelte` |
| Aperçu d'un dossier au survol | fait | La carte est opaque, là où le Mac floute la page ; un split y est une seule ligne, ses icônes côte à côte |  |  |  | `FolderPreview.svelte`, `Shell+Previews.swift` |
| Dossiers dynamiques (GitHub, Jira, RSS…) | partiel | Un module ajouté tourne à part, sans fichiers ni réseau, sous Linux seulement ; jamais essayé avec un vrai compte | non | S | I | `Shell+LiveFolders.swift`, `Shell+Plugins.swift`, `cra_plugin_apart.c`, `livefolders_test` |
| Onglets non chargés estompés | fait |  |  |  |  | `DesktopFade`, `look.test.ts` |
| Barre latérale à droite | fait | Les boutons de la fenêtre restent à droite, au-dessus d'elle |  |  |  | `App.svelte`, `Shell+Floating.swift`, `look_test` |
| Barre flottante quand elle est cachée | partiel | En verre sur la page avec « Barre translucide » ; sous Wayland, le pointeur hors de la fenêtre n'est pas connu | oui | M | G | `Shell+Floating.swift` |
| Largeur, double-clic pour revenir, navigation au clavier | fait |  |  |  |  | `floating_test`, `Shell+KeyRing.swift` |
| Taille des onglets, texte, barre étroite | fait |  |  |  |  | `DesktopAppearance`, `look.test.ts` |
| Lecteur en bas de la barre | fait | Voir la partie 12 |  |  |  | `Player.svelte`, `player_test` |
| Annuler « Clear Today » | fait | Ctrl+Z hors d'un champ ; le Mac n'a pas de bouton non plus |  |  |  | `sidebar_checks.inc` |

## 3. Menus du clic droit

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Onglet : copier, renommer, icône, muet, split, dupliquer, favori, archiver | fait |  |  |  |  | `menus.ts` |
| Onglet : Share… | fait |  |  |  |  | `menus.ts`, `Shell+Capture.swift` |
| Onglet : New Folder with Tab, Move to Folder, New Space… | fait |  |  |  |  | `menus.ts` |
| Onglet : Archive Tabs Above | fait |  |  |  |  | `menus.ts` |
| Onglet épinglé : Edit Pinned URL… | fait |  |  |  |  | `Shell+Rows.swift` |
| Onglet : couleur, New Group with Tab, Move to Group | fait |  |  |  |  | `Shell+Rows.swift` |
| Onglet : Cast…, Notify Me… | fait |  |  |  |  | `menus.ts`, `Shell+Watch.swift` |
| Onglet : Move to Container | fait |  |  |  |  | `DesktopContainers.swift`, `Shell+Containers.swift` |
| Plusieurs onglets choisis | fait |  |  |  |  | `Shell+Picks.swift` |
| Dossier | fait |  |  |  |  | `menus.ts` |
| Split | fait |  |  |  |  | `menus.ts` |
| Espace | fait |  |  |  |  | `DesktopSpaceMenu.swift`, `Shell+Containers.swift` |
| Bouton + | fait | Avec New Easel |  |  |  | `menus.ts` |
| Lien dans une page : ouvrir en onglet, split, Little Window, fenêtre, privé | fait | Split View et Little Window sous New Window ; sans les lignes en trop de Chrome |  |  |  | `page_menu.cc`, `pages_test` |
| Image : chercher avec son moteur, Capture Image… | fait | La recherche suit le moteur choisi (en anglais, comme sur Mac) |  |  |  | `page_menu.cc`, `Shell+Capture.swift` |
| Texte choisi : Search … for au-dessus de Copy | fait |  |  |  |  | `page_menu.cc` |
| Page : Translate, View Source, Inspect | fait |  |  |  |  | `page_menu.cc` |
| Extension (barre et centre de contrôle) | fait | Avec ses propres lignes et son accès au site ; son icône se change (monochrome, symbole, image), sa pastille n'est alors plus dessinée ; à vérifier par `extension_menu_test` sur un moteur reconstruit |  |  |  | `DesktopExtensions.swift`, `extensions.cc`, `DesktopExtensionIcon.swift` |
| Précédent et Suivant, appui long : l'historique de l'onglet | fait | Aussi au clic droit ; Ctrl-clic sur un bouton : la page dans un nouvel onglet |  |  |  | `pages.svelte.ts`, `PageOver.svelte`, `pages_test`, `taken_test` |
| Recharger, appui long : vider le cache… | fait | Clic droit sur Recharger dans la barre de la page, comme sur Mac |  |  |  | `Shell+Address.swift`, `PaneBar.svelte` |
| Téléchargement | fait |  |  |  |  | `Downloads.svelte`, `Shell+Downloads.swift` |
| Bibliothèque : archives, espaces, Boosts, médias | fait | Edit Boost… est dans le menu d'un Boost ; Share Boost… est dans la Bibliothèque et dans l'éditeur |  |  |  | `Library.svelte`, `boosts.ts`, `boosts_test` |
| Services, dictée, partage de macOS dans les menus | sans objet | Fonctions de macOS |  |  |  | `AppDelegate.swift` |

## 4. Barre de commande et raccourcis

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Onglets, historique, archives, recherche, commandes, espaces, dossiers | fait |  |  |  |  | `Shell+Bar.swift`, `search_test` |
| Symbole de chaque commande, glyphe devant le texte, « Tab or Space » | fait |  |  |  |  | `RowGlyph.svelte`, `command-look.test.ts` |
| Recherche dans un site (Tab), un espace, les onglets | fait |  |  |  |  | `SuggestionEngine.swift` |
| Ouvrir en arrière-plan ou à côté depuis la barre | fait |  |  |  |  | `BarField.svelte` |
| Les commandes du Mac qui manquaient | fait | Toutes, sauf les deux sans objet (annexe A) |  |  | 
| Edit Theme, Rename Space, Delete Space, Mute Tab par la barre | fait |  |  |  |  | `Shell+Commands.swift` |
| Paste and Go | fait | Aussi en tenant Ctrl sur la ligne New Tab, qui montre le texte copié |  |  |  | `Shell+Commands.swift`, `cra_view.cc`, `Sidebar.svelte` |
| Copy URL as Quote | fait |  |  |  |  | `Shell+Commands.swift` |
| Copy URL : ligne choisie dans la barre, ou plusieurs onglets | fait |  |  |  |  | `Shell+Commands.swift` |
| Quick Actions (mots-clés à soi) | fait |  |  |  |  | `QuickActions.svelte`, `Shell+Routes.swift` |
| New ChatGPT Message | partiel | La commande marche ; son interrupteur (Max) n'est pas dans les réglages | non | S | D | `Shell+Commands.swift` |
| Commandes d'extensions dans la barre | fait |  |  |  |  | `ExtensionCommand`, `Shell+SiteControls.swift` |
| Couleur du site sur la ligne choisie | fait |  |  |  |  | `DesktopScopeLook`, `CommandBar.svelte` |
| Raccourcis modifiables, priorité page ou Cra | fait | S'enregistrent sur la touche de la ligne ; celle qu'une autre commande a aussi est marquée ; un onglet épinglé ou un favori peut avoir la sienne, qui l'ouvre depuis n'importe quel espace ; chaque commande a sa description, et la page le menu « … » du Mac |  |  |  | `DesktopKeys.swift`, `Settings.svelte`, `Smiley.svelte`, `settings_test`, `DesktopShortcuts.swift` |
| Un raccourci sur les autres claviers (AZERTY…) | partiel | Le moteur donne la lettre tapée ; jamais essayé sur Windows | non | S | H | `KeyboardLayoutCharacters.swift` |
| Raccourci Little Window depuis une autre application | partiel | Ctrl+Alt+N, à changer ou à couper dans les réglages ; à essayer sous Windows et Wayland | oui | S | H | `global_keys.cc`, partie 15 |
| Air Traffic Control : tel site dans tel espace | fait | Une règle se glisse par sa poignée pour changer l'ordre : la première qui convient sert. Elle a autant d'adresses qu'il faut (+ et −), et vaut aussi pour un onglet archivé choisi dans la barre |  |  |  | `Routes.svelte`, `routeDrag.ts`, `Shell+Routes.swift` |
| Liens d'autres applications vers Cra | fait | Un lien qui démarre Yor va au même endroit que pendant qu'il tourne |  |  |  | `little_test`, `outside_link_start_test` |
| Clic sur un lien qui part dans un autre navigateur | fait |  |  |  |  | `g_external_link` |
| Demander avant d'ouvrir une application (mailto, Zoom) | fait | La question est celle de Cra ; les sites qui ouvrent des liens sont dans les réglages, comme sur Mac, qui n'a pas de liste des applications |  |  |  | `page_tells.cc`, `link_handlers.cc`, `LinkHandlers.svelte`, `taken_test` |

## 5. Adresse, navigation et page

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Barre au-dessus de la page, avec les extensions épinglées | fait |  |  |  |  | `PaneBar.svelte` |
| Modifier l'adresse sur place, avec suggestions | fait | Le panneau d'Arc sur l'adresse, la saisie sur place et les suggestions sous la barre ; pas la barre de développeur |  |  |  | `Shell+Address.swift`, `AddressEdit.svelte`, `commands_test` |
| Cacher la barre jusqu'à ce qu'on en ait besoin | fait |  |  |  |  | `DesktopFloatingBar`, `Shell+Toolbar.swift`, `Hang.svelte`, `look_test` |
| Barre de chargement | fait | Elle part avec un chargement arrêté avant que rien ne vienne |  |  |  | `LoadingBar.svelte`, `DesktopLoadingLook.swift` |
| Adresse d'un lien survolé | fait |  |  |  |  | `DesktopPageTurn.swift`, `PageOver.svelte`, `pages_test` |
| Chercher dans la page | fait | Avec « Use Selection to Find » et « Jump to Selection » |  |  |  | `PageOver.svelte`, `cra_view.cc`, `pages_test` |
| Zoom, avec son avis | fait |  |  |  |  | `cra_view.cc`, `pages_test` |
| Balayer à deux doigts pour revenir | fait | Celui de Chromium, avec sa flèche ; ferme aussi l'onglet venu d'un lien et la Little Window. Jamais essayé sur un vrai pavé tactile |  |  |  | `page_edits.py`, `page_tells.cc`, `Shell+Page.swift` |
| Précédent, sur un onglet ouvert par un lien : le ferme et revient | fait |  |  |  |  | `Shell+Page.swift`, `shell_test` |
| « Quitter le site ? » en fermant un onglet, un Peek, en quittant | fait | Onglet, onglet épinglé, Peek, archivage : la question vient avant que l'onglet parte ; fenêtre et sortie : celle de Chrome |  |  |  | `DesktopPageLeaves.swift`, `cra_view.cc`, `leave_test` |
| Page qui ne répond plus ; page plantée | fait | La page plantée a la carte d'Arc ; celle qui ne répond plus a la fenêtre de Chrome et n'empêche pas de fermer son onglet. Les raccourcis marchent sur une page plantée. L'interface elle-même se recharge si son processus s'arrête (moteur à reconstruire) |  |  |  | `PageOver.svelte`, `Shell+Page.swift`, `pages_test`, `leave_test`, `interface_gone_test` |
| Pop-ups bloqués : avis, et ouvrir | fait | Un bouton dans l'adresse : ouvrir, tout ouvrir, toujours permettre |  |  |  | `Popups.svelte`, `page_tells.cc`, `pages_test` |
| Pop-ups demandés par une page (connexion) | fait | Un onglet, ou un Peek depuis un onglet épinglé ; la page qui l'a ouvert reçoit sa réponse |  |  |  | `Shell+Links.swift`, `page_edits.py`, `taken_test` |
| Certificat, cadenas, « Not Secure » | fait | Cadenas rouge dans l'adresse d'une page http ; la fiche du certificat est celle de Chrome |  |  |  | `Address.svelte`, `SiteControls.svelte`, `privacy.cc` |
| Page Historique sans limite de temps | fait |  |  |  |  | `cra-history-no-expiry.patch` |
| La page mesure sa vraie largeur | fait |  |  |  |  | `cra_view.cc`, `pages_test` |
| Page d'accueil : recherche, sites, fonds, astuces | partiel | Pas de dictée. Le fond du bureau est lu sous Windows, Plasma, GNOME, Cinnamon, XFCE, MATE, LXQt, LXDE, Deepin et COSMIC ; les autres bureaux ne le disent pas. MATE, LXQt, LXDE, Deepin et COSMIC n'ont pas été essayés sur un vrai bureau | non | S | L | `Home.svelte`, `Wallpaper.swift` |
| Enregistrer la page (HTML, une seule page, PDF) | fait | Par la fenêtre de Chrome : HTML seul, un seul fichier, page complète ; un PDF s'enregistre tel quel, une page en PDF passe par Imprimer |  |  |  | `Shell+Perform.swift` |
| Imprimer | fait | Aperçu de Chrome |  |  |  | `Shell+Perform.swift` |
| Outils de développement | fait | Ancrés avec la poignée d'Arc ; pour la page d'un autre profil, dans leur propre fenêtre |  |  |  | `devtools.cc`, `webext_edits.py`, `dialogs_test` |
| Mode développeur par site, sa barre, ses captures | fait | Le menu des extensions a Add Extension… et Manage Extensions…, et suit la pièce de puzzle |  |  |  | `DesktopDeveloperBar.swift`, `Shell+Developer.swift`, `DeveloperBar.svelte`, `devtools.cc`, `developer_test` |
| En-têtes modifiés, avec leur bandeau | partiel | L'outil `browser_headers` des agents et son bandeau, entier ou réduit à un trait ; le moteur reste à recompiler pour l'essayer | oui | S | L | `BrowserHeadersService.swift`, `Agents.svelte`, `agents.cc`, `agents_test` |

## 6. Ce que les pages demandent au navigateur

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Notifications, position, caméra, micro : la question | fait | Dessinée par Cra |  |  |  | `permission_prompt.cc`, `chrome_ui_test` |
| Une question attend que son onglet soit devant | fait |  |  |  |  | `Shell+Permissions.swift` |
| Alertes et questions des pages | fait | Dans la feuille de Cra, sur leur page |  |  |  | `page_asks.cc`, `Shell+Asks.swift`, `asks_test` |
| Connexion HTTP, FedCM, paiement, certificat client | partiel | Fenêtres de Chrome, comme sur Mac pour la connexion HTTP, sur la page ou le volet qui demande, aussi dans un autre profil ; FedCM et certificat client jamais essayés avec un vrai site | non | S | A | `page_place.cc`, `dialogs_test`, `asks_test` |
| Enregistrer un mot de passe | fait | Dans la feuille de Cra |  |  |  | `page_asks.cc`, `Shell+Asks.swift`, `asks_test` |
| Remplir un mot de passe | fait | Par Chromium |  |  |  | moteur |
| Menus, dates, couleurs, pipette, choix de fichiers | fait | Ceux de Chrome et du bureau |  |  |  | moteur |
| USB, série, HID, Bluetooth | partiel | Fenêtres de Chrome, en vue, aussi pour la page d'une extension ; rien n'a été fait avec un vrai appareil | non | S | A | `webext_edits.py`, `choosers_test` |
| Partager son écran ou un onglet | partiel | Fenêtre de Chrome (portail du bureau sous Wayland) ; la ligne, le volet d'une vue partagée et la page en jaune, « Partager plutôt cet onglet ». À essayer dans une vraie visio | non | S | C | `tab_sharing.cc`, `Shell+Sharing.swift`, `sharing_test`, `dialogs_test` |
| Clés de sécurité | fait | Fenêtre de Chrome ou de Windows Hello |  |  |  | moteur |
| Passkeys du trousseau iCloud, Touch ID | sans objet | Fonctions d'Apple |  |  |  | `PasskeyAccessService.swift` |
| Codes reçus par SMS remplis tout seuls | sans objet | Viennent de l'iPhone par macOS |  |  |  | `VerificationField.swift` |
| Cast | partiel | Fenêtre de Chrome, en haut de la page et au milieu ; à essayer sur un vrai appareil | non | S | J | `webext_edits.py` |
| Partager depuis une page (navigator.share) | fait | Windows a son panneau ; sous Linux une feuille copie le texte ou l'envoie par e-mail, pas les fichiers |  |  |  | `page_asks.cc`, `DesktopPageAsk.swift`, `dialogs_test` |
| Plein écran et pointeur : l'avis | fait | Le message de Cra ; Échap deux fois si la page tient aussi le clavier |  |  |  | `DesktopPageTaken.swift`, `Shell+Page.swift`, `taken_test` |
| Déposer un fichier dans une page | fait |  |  |  |  | moteur |
| Films protégés (Widevine) | partiel | Netflix marche sur un vrai PC sous Linux ; Disney+ et Windows jamais essayés. Sous Linux, le module ne sert qu’au démarrage qui suit son arrivée, et Yor le dit | non | S | H | `widevine_test` |

## 7. Split View, Peek et Little Window

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Split : ajouter, fermer, tourner, grille, piles, focus au clavier | fait |  |  |  |  | `Shell+Split.swift`, `split_test` |
| Split : saisir un séparateur | fait |  |  |  |  | `Panes.svelte` |
| Split : image d'un onglet glissé, animation d'ouverture | partiel | Sur Linux le moteur cache l'image du système au-dessus de Yor et l'interface dessine la ligne, puis la carte sur une page. Sur Windows, pas encore essayé sur un vrai PC : seulement avec `CRA_DRAG_PICTURE=1`, sinon l'image du système reste la ligne (`0` le coupe partout). L'ouverture est comme sur le Mac, qui ne l'anime pas (`transitionDuration` vaut 0) | non | S | G | `Ghost.svelte`, `drag_edits.py`, `drag_picture.cc` |
| Split renommé : rouvrir le dernier volet utilisé | fait |  |  |  |  | `Shell+Split.swift` |
| Peek : Maj-clic, liens d'autres sites, agrandir, fermer | fait | Ctrl+Maj+T le rend avec ses pages précédentes et suivantes : à vérifier par `peek_test` sur un moteur reconstruit |  |  |  | `Shell+Peek.swift`, `page_state.cc`, `peek_test` |
| Peek : fermer en balayant | fait | La carte et sa page suivent les doigts ; à essayer sur un vrai pavé tactile | oui | S | G | `Peek.svelte`, `Shell+Peek.swift` |
| Peek : barre qui se cache | fait |  |  |  |  | `DesktopFloatingBar`, `Peek.svelte` |
| Little Window : ouvrir, déplacer dans un espace, extensions | fait |  |  |  |  | `Little.svelte`, `little_test` |
| Little Window : profil du site | fait | La page se recharge dans l'autre profil, comme sur Mac ; à essayer dans le navigateur |  |  |  | `Shell+Little.swift`, `Little.svelte` |
| Little Window : animation, balayage, barre qui se cache | partiel | Elle grandit depuis le pointeur sous Linux ; sous Windows c'est l'ouverture du système, qui dessine lui-même l'ombre de la fenêtre | oui | S | G | `growth.cc`, `LittleToolbarView.swift` |
| Little Window : archivée après un temps | fait |  |  |  |  | `Shell+Little.swift` |

## 8. Espaces, profils, thèmes et synchro

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Créer, renommer, ranger, supprimer, exporter un espace | fait |  |  |  |  | `Shell+SpaceMenu.swift` |
| Espace verrouillé sur un Mac | partiel | Ses onglets ne se montrent nulle part ; le mot de passe de l'ordinateur les ouvre (polkit sous Linux, la fenêtre de Windows, à essayer sur un vrai PC), et il se reverrouille à la main, après la veille ou l'inactivité. Ce qui agirait derrière le verrou attend le mot de passe ; une petite fenêtre qui en vient part avec lui (réduite, faute d'un ordre du moteur qui la cache ; sous Wayland elle montre le verrou). Restent : verrouiller un espace d'ici, Windows Hello seul, l'écran verrouillé |  |  |  | `Shell+SpaceLock.swift`, `desktop/unlock`, `locked_space_test` |
| Glisser les espaces en bas de la barre | fait |  |  |  |  | `Dock.svelte` |
| Profils séparés, un par espace | fait | Déplacer un onglet vers un espace d'un autre profil demande d'abord |  |  |  | `Shell+ProfileMove.swift`, `profiles_test` |
| Éditeur de thème, grain, clair et sombre | fait | La page se voit floue à travers la carte (`ThemeEditorCard`) | non | S | G | `ThemeEditor.svelte` |
| Fenêtre translucide | fait | Le bureau se voit à travers la barre et le fond : acrylique de Windows 11 (22H2), flou de KWin sous Wayland et X11, simple transparence ailleurs sous Linux avec le réglage. Opaque sous Windows 10, qui n'a pas d'API de flou documentée, et sans carte graphique sous Windows | oui | M | G | `DesktopGlass`, `glass.cc` |
| Bureaux en mosaïque (Sway, i3, Hyprland) | fait | Little Window, Picture in Picture et les réglages flottent à leur place, demandé au bureau par sa socket ; ailleurs (niri, river…) ils ont leurs propres noms, `yor-little`, `yor-picture` et `yor-settings`, pour les règles de la personne. D'après les cas relevés par Sylvain Reynaud | non |  |  | `DesktopTiling`, `Tiling.swift`, `tiling_test` (`scripts/test-desktop-tiling.sh`) |
| Verre liquide | sans objet | Matière de macOS 26 |  |  |  | `ArcGlassImage.swift` |
| Conteneurs (cookies séparés par onglet) | fait |  |  |  |  | `DesktopContainers.swift`, `Shell+Containers.swift`, `Containers.svelte`, `containers_test` |
| Synchro par iCloud | sans objet | iCloud n'existe pas ici ; un dossier partagé la remplace |  |  |  | `CloudKitSyncTransport.swift` |
| Synchro par un dossier | partiel | Marche ; jamais essayée avec un vrai Mac, invisible de l'iPhone | non | S | H | `Shell+Sync.swift`, `sync_test` |
| Handoff | sans objet | Entre appareils Apple |  |  |  | `HandoffPublisher.swift` |

## 9. Bibliothèque et téléchargements

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Bouton de la Bibliothèque | fait |  |  |  |  | `LibraryButton.svelte` |
| Téléchargements, archives, espaces | fait |  |  |  |  | `library_test` |
| Médias | fait |  |  |  |  | `media_test` |
| Boosts dans la Bibliothèque | fait | Interrupteur, Edit Boost…, Rename, Share Boost…, Delete ; `boosts_test` passe |  |  |  | `boosts_test` |
| Easels | fait | La page de la Bibliothèque ; voir la partie 14 |  |  |  | `EaselGrid.svelte`, `easels_test` |
| Téléchargement : animation, vignette, glisser le fichier dehors | fait | Barre latérale cachée : un bouton de la Bibliothèque vient sur la page le recevoir |  |  |  | `DownloadFlight.svelte`, `drag_file.cc` |
| Téléchargement : renommer, annuler le nom | fait |  |  |  |  | `DownloadRenameCard.svelte`, `Shell+Downloads.swift` |
| Noms de téléchargement remis au propre | sans objet | Fait par Apple Intelligence |  |  |  | `TidyDownloadsService.swift` |
| Captures d'écran récentes dans la liste | fait |  |  |  |  | `DesktopDownloads.swift`, `Shell+Downloads.swift` |
| Share Cra, carte de membre | fait | Un lien à copier ; la carte a le partage du système là où il existe (Windows) |  |  |  | `MemberCard.svelte`, `ShareCra.svelte`, `Shell+Member.swift`, `troubleshooting_test` |

## 10. Extensions

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Installer du Chrome Web Store, retirer, options | fait |  |  |  |  | `extensions_test`, `webstore_test` |
| Clic sur une extension, sa fenêtre | fait | La fenêtre d'Arc (barre, coins, place gardée), ou une bulle accrochée à l'icône ; sans icône à montrer, la fenêtre en haut à gauche ; un clic à côté la ferme sans rien faire d'autre |  |  |  | `popup_frame.cc`, `DesktopExtensionLook.swift`, `extension_windows_test` |
| Épingler, ordre, pastille de nombre | fait | Une extension épinglée se glisse à la place d'une autre, dans le champ d'adresse, la grille et la barre d'outils ; Alt+Gauche et Alt+Droite la déplacent d'un rang |  |  |  | `extensions.cc`, `pins.ts`, `pins.test.ts` |
| Ordre et numéros des onglets que voient les extensions (#2678, #2862) | fait | Ceux de la barre latérale. Leurs groupes d'onglets (#2096) restent ceux de Chromium. | oui |  |  | `tab_order.cc`, `Shell+ExtensionTabs.swift`, `extension_order_test` |
| Page Extensions des réglages | fait | Liste par profil, dossier ou fichier .crx, dans le profil de l'espace affiché ; à vérifier par `extension_menu_test` sur un moteur reconstruit |  |  |  | `Extensions.svelte`, `Shell+Extensions.swift`, `profile_extensions.cc` |
| Raccourcis des extensions | fait | Réglables par la page de Chrome ; une commande de Cra garde sa touche, même quand la page l'a d'abord |  |  |  | `ExtensionCommands`, `Shell+Perform.swift`, `extension_windows_test` |
| Panneaux latéraux d'extension | fait | La carte du Mac, ou le nom au-dessus ; aussi à côté de la page d'un autre profil |  |  |  | `side_panel.cc`, `DesktopSidePanels.swift`, `SidePanel.svelte`, `extension_windows_test` |
| Anciennes extensions (Manifest V2, uBlock Origin) | fait | Le patch du Mac, tel quel ; à vérifier par `extension_menu_test` sur un moteur reconstruit |  |  |  | `mac_patches.py` |
| Partager une extension entre profils | fait | Les patchs du Mac, tels quels ; l'installation depuis le magasin est à essayer sur un moteur reconstruit |  |  |  | `DesktopExtensionList.swift`, `Shell+Extensions.swift`, `profile_extensions.cc` |
| Accès aux sites | fait | À vérifier par `extension_menu_test` sur un moteur reconstruit |  |  |  | `ExtensionSiteAccess`, `extensions.cc` |
| Programmes liés (1Password, etc.) | fait | Sous Linux, ceux de Chrome et de Chromium sont liés au démarrage ; sous Windows, Chromium lit déjà la clé de Chrome. 1Password vérifie aussi le navigateur : à essayer avec le vrai programme |  |  |  | `DesktopNativeHosts.swift`, `extension_windows_test` |
| Extensions voient les bons onglets et la bonne fenêtre | fait | Les patchs du Mac, pris ou refaits (annexe C) |  |  |  | `mac_patches.py`, `webext_edits.py`, `extension_windows_test` |

## 11. Centre de contrôle, Boosts et vie privée

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Panneau du site : extensions, Boosts, pubs, PiP, données | fait |  |  |  |  | `SiteControls.svelte` |
| Panneau du site : partager, capturer | fait |  |  |  |  | `SiteControls.svelte` |
| Panneau du site : Developer Mode, Dark Website | fait |  |  |  |  | `Shell+SiteControls.swift` |
| Panneau du site : More dans un Peek | fait |  |  |  |  | `Shell+SiteControls.swift` |
| Boosts : couleurs, polices, zap, code | fait | Le code a ses numéros de ligne, ses couleurs, ses pastilles et ses complétions (CodeMirror 6, chargé avec l’éditeur) |  |  |  | `Shell+Boosts.swift` |
| Blocage : Standard, Strict, listes, cookies, « My filters » | fait | La première page attend les listes, 2,5 s au plus |  |  |  | `Shell+Blocking.swift`, `blocking.cc`, `adblock_test`, `first_page_test` |
| HTTPS seulement | fait |  |  |  |  | `Shell+Settings.swift` |
| DNS sécurisé | fait | Dans Réglages ▸ Privacy |  |  |  | `DesktopSecureDNS.swift`, `privacy.cc`, `asks_test` |
| Protection contre l'empreinte | fait | Le patch du Mac, tel quel, et son réglage |  |  |  | `mac_patches.py`, `blocking.cc` |
| Couper les appels de Chromium à Google | fait | 13 des 14 patchs du Mac, tels quels ; le 14e (RLZ) ne sert qu'à un Chrome de marque. En plus, Google n'est plus interrogé au démarrage sur les comptes des cookies ; à vérifier par `network_test` sur un moteur reconstruit |  |  |  | `mac_patches.py`, `page_edits.py`, `network_test` |
| Safe Browsing | fait | Celui de Chromium, avec les patchs du Mac pour ses mises à jour. Yor a sa propre clé Google, que seules les listes reçoivent ; elles arrivent quelques minutes après le premier lancement. L'avertissement dit Yor, sans la « protection renforcée » de Google | oui |  |  | `safe_browsing_edits.py`, `rebrand_strings.py`, `safe_browsing_test.mjs` |
| Le profil de tous les jours ne s'ouvre à aucun autre programme (`--remote-debugging-port`, #2658) | fait | Les options qui l'ouvriraient sont retirées, aussi celles de `CHROME_EXTRA_FLAGS` ; un dossier à soi (`--user-data-dir`) les prend, et garde aussi les fichiers du shell (`.yor`). | oui |  |  | `SettleFolders` dans `install.cc`, `everyday_test` |
| L'historique effacé dans Chromium l'est aussi dans Yor | fait | Par ses pages, une extension ou autre chose ; pas ce que Chromium oublie de lui-même avec l'âge. | oui |  |  | `history.cc`, `Shell+HistoryDeletions.swift`, `history_deleted_test` |
| Statistiques et rapports d'arrêt, si on accepte | sans objet | Rien n'est envoyé ici ; à décider avant d'ajouter |  |  |  | `SharingService.swift` |

## 12. Vidéo, son et mémoire

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Picture in Picture automatique et ses boutons | partiel | Écrit, à essayer sur le moteur construit : appels (`auto-pip-tab-hidden`), fenêtre couverte ou réduite, pincer (Wayland ; Ctrl et la molette partout), lancer vers un coin à deux doigts (X11). Sous Wayland, xdg-shell ne laisse aucune application déplacer sa fenêtre : pas de lancer, et le bureau ne dit que « suspendue » (réduite, autre bureau), pas couverte. Sous Windows, la fenêtre ne reçoit que des crans de molette, sans la levée des doigts : pas de lancer | oui | M | C | `picture_controls.cc`, `picture_gesture.cc`, `covered.cc`, `picture_test` |
| Fenêtre vidéo rangée au bord de l'écran (#2680) | fait | Réglage du Mac (`pictureInPictureTucksAway`), coupé d'origine : glissée au-delà du bord gauche ou droit, il en reste une bande de 24 points, qu'un clic ramène. Pas sous Wayland, où aucune application ne place sa fenêtre ; sous X11, GNOME (75 pixels) et Openbox (un dixième) en gardent davantage à l'écran, et la bande s'élargit d'autant. | oui |  |  | `picture_tuck.h`, `picture_gesture.cc`, `tuck_test` |
| Le processeur graphique qui lâche : relancer (#2637) | fait | Après trois arrêts rapprochés, une fois par lancement ; Entrée ne répond pas à la question. | oui |  |  | `graphics_fallback.cc`, `Shell+Graphics.swift`, `graphics_test` |
| Lecteur : titre, pochette, pause, suivant, volume | partiel | « Player with artwork » y est (pochette, avancement, sauts de 15 s) ; la pochette attend le moteur construit | non | S | C | `DesktopPlayer.swift`, `Shell+Player.swift`, `Player.svelte`, `now_playing.cc` |
| Lecteur pendant un appel : micro, caméra | fait |  |  |  |  | `PlayerCall`, `player_test` |
| Pause All Media | fait |  |  |  |  | `Shell+Player.swift`, `now_playing.cc` |
| Couper le son d'un onglet | fait |  |  |  |  | `Shell+Menu.swift` |
| Vidéo plein écran dans son propre bureau | sans objet | Mission Control |  |  |  | `VideoSpaceWindow.swift` |
| Endormir les onglets inutilisés | fait | Sauf l'original d'un onglet épinglé dont un split montre la copie : il reste en mémoire comme les autres |  |  |  | `DesktopTabSleep.swift`, `Shell+Sleep.swift`, `tab_sleep.cc`, `sleep_test` |
| Garder des sites éveillés | fait | La même liste que chrome://settings/performance |  |  |  | `DesktopKeepActive.swift`, `KeepActive.svelte` |
| Économie d'énergie | fait | Celle de Chromium, avec les trois choix du Mac |  |  |  | `PowerSource.swift` → `system_watch.cc`, `system_test` (pas encore lancé) |
| Pages d'avance pour ouvrir plus vite | sans objet | Chromium garde déjà un processus de page d'avance ; le Mac y ajoute la vue qu'il fait pour chaque page, qui n'existe pas ici |  |  |  | `SparePages.swift` |

## 13. Réglages

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Fenêtre des réglages | fait | Sa propre fenêtre, 864 × 650 | oui | S | L | `Settings.svelte`, `Shell+Panel.swift` |
| Recherche, raccourcis, profils, moteurs, vie privée | fait | Avec la clé de Kagi (lien de session privée) à côté du moteur |  |  |  | `settings_test`, `profile_settings_test`, `Shell+SearchEngines.swift` |
| Apparence : translucide, taille, couleurs, coins, marge | fait | | oui | M | G | `DesignPages.swift` |
| Sites sombres, et sites gardés clairs | fait |  |  |  |  | `DesktopDarkWebsites`, `Shell+DarkWebsites.swift`, `cra_desktop/dark_websites.cc`, `look_test` |
| Aperçus (dossiers, agenda, mail, Notion, GitHub) | fait |  |  |  |  | `DesktopSitePreview`, `Shell+SitePreviews.swift`, `cra_desktop/hidden_pages.cc`, `previews_test` |
| Liens : ouvrir devant, applications, sites, Air Traffic Control | fait | Une règle par application d'origine n'existe pas sur Mac non plus, et aucun système ici ne dit laquelle ouvre un lien |  |  |  | `DesktopSettings.swift`, `Shell+Routes.swift`, `system_test` (pas encore lancé) |
| Onglets : ⌃Tab entre espaces, onglets non chargés | fait | Un clic depuis une autre application ouvre toujours l'onglet, comme partout sous Windows et Linux |  |  |  | `Shell+Switcher.swift`, `DesktopFade` |
| Barre d'adresse : édition sur place, suggestions, Reader | fait |  |  |  |  | `DesktopSettings.swift` |
| Système : mémoire, énergie, sons | fait | L'économie d'énergie est celle de Chromium (images et minuteurs) ; la barre de chargement se fige derrière une autre fenêtre. Les ombres des fenêtres sont au système |  |  |  | `system_watch.cc`, `Shell+System.swift`, `system_test` (pas encore lancé) |
| Traduction, langue | fait | Langues, correcteur, langues à traduire ; pas « Translate with Google », qui enverrait le texte de la page |  |  |  | `DesktopTranslation.swift`, `Translations.svelte`, `translate_test` (pas encore lancé) |
| Mises à jour et canal | partiel | Le canal New/Stable ; à sa place, un choix : seules, seulement prévenir, jamais. Un paquet .deb, .rpm ou Arch s'installe d'un clic, avec le mot de passe ; venu d'un dépôt ou de l'AUR, il est seulement annoncé | non | S | H | `SystemPages.swift`, `DesktopUpdate.swift` |
| Mesure des performances | fait | Sans la température, la pile d'un blocage ni l'historique de 24 h ; les chiffres restent en mémoire |  |  |  | `perf_watch.cc`, `Shell+Performance.swift`, `DesktopPerformance`, `system_test` (pas encore lancé) |
| Retour haptique du pavé tactile | sans objet | Pavés tactiles d'Apple |  |  |  | `SidebarModel.swift` |
| Moteur de Safari par site | sans objet | WebKit d'Apple |  |  |  | `SiteEnginesView.swift` |

## 14. Captures, Easels, lecture, agents et IA

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Capturer une partie de la page | partiel | Save to Library, Edit, New Easel et les easels du menu, le son (synthétisé, celui du Mac étant à Apple) et son réglage y sont ; la molette sur un cadre d'un autre site attend le moteur construit | non | S | K | `Capture.svelte`, `CaptureEditor.svelte`, `Shell+Capture.swift`, `Shell+CaptureEditor.swift`, `capture_wheel.cc`, `capture_test` |
| Capturer toute la page, en portrait | fait | Le fond d'écran n'est pas proposé comme fond du portrait |  |  |  | `Portrait.svelte`, `capture.cc`, `capture_test` |
| Capturer une image, une fenêtre | fait | Une image par son menu ; la fenêtre par l'outil du système, Cra n'en a qu'une à prendre |  |  |  | `Capture.svelte`, `page_menu.cc` |
| Partager une page, un dossier, un split | fait | La page par le panneau de Windows ; sous Linux, copier le lien ou l'envoyer par e-mail |  |  |  | `share.cc`, `Shell+Capture.swift` |
| Easels : dessiner, coller, page vivante | fait |  |  |  |  | `Easel.svelte`, `Shell+Easels.swift`, `easel_live.cc`, `easels_test` |
| Lecteur de texte (Reader) | fait | L'article est posé dans la page, sans les styles ni les scripts du site |  |  |  | `DesktopReader.swift`, `Reader.svelte`, `reader_test` |
| Traduire une page | fait | Sur l'ordinateur, avec le traducteur de Mozilla (Bergamot) et ses modèles, téléchargés par langue avec l'accord de la personne (25 Mo environ par sens) ; 58 langues, tout passe par l'anglais ; une sélection aussi ; le moteur reste à recompiler pour l'essayer en entier |  |  |  | `Shell+Translate.swift`, `Translator.swift`, `translator/page.js`, `cra_desktop/translator.cc`, `translate_test`, `scripts/test-desktop-translator.sh` |
| Être prévenu quand une page change | partiel | Sans Apple Intelligence : les prix, les nombres et les mots de la phrase sont comparés par des règles, en anglais et en français ; le moteur reste à recompiler pour l'essayer | oui | S | J | `PageWatchWords.swift`, `watched_pages.cc`, `watch_test` |
| Installer un site comme application | fait | Les applications web de Chrome, avec la fenêtre de question de Cra ; le moteur reste à recompiler pour l'essayer |  |  |  | `web_apps.cc`, `Shell+WebApps.swift`, `apps_test` |
| Prochaine réunion, Join Meeting | fait |  |  |  |  | `Shell+SitePreviews.swift`, `SitePreview.svelte`, `previews_test` |
| Agents : MCP, contrôle des pages, marques | partiel | Les outils du Mac, par `yor-mcp` : une socket Unix 0600 sur Linux, un tube nommé réservé à la personne sur Windows. Un programme est reconnu à sa place sur le disque, sans signature. Une fenêtre réduite ne dessine pas toujours ses pages sous Wayland ; pas d'images animées dans les réglages, ni les icônes des agents ; le moteur reste à recompiler pour l'essayer | oui | S | L | `Services/MCP*.swift`, `Shell+Agents.swift`, `AgentsPipes.swift`, `yor_mcp.c`, `Agents.svelte`, `AgentSettings.svelte`, `agents.cc`, `agents_test` |
| Rangement des onglets (Tidy Tabs, le balai) | fait | Par des règles, sans IA : le sujet que des onglets de plusieurs sites partagent, le genre de site, le site. Le bouton, l'onde et le balayage sont ceux du Mac ; Ctrl+Z défait | oui |  |  | `TidyTabs+Rules.swift`, `Shell+Tidy.swift`, `Tidy.svelte` |
| Titres, résumés, questions sur la page | sans objet | Apple Intelligence ; le projet n'accepte pas d'IA en ligne |  |  |  | `MaxPane.swift` |
| AppleScript, Événements Apple | sans objet | Automatisation de macOS |  |  |  | `AppleScripting.swift` |

## 15. À la place d'une chose du Mac (Windows et Linux)

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Mises à jour automatiques (Sparkle) | partiel | Redémarre seul quand la personne est absente, reprend un téléchargement coupé. Jamais essayé sur un vrai Windows ni depuis GitHub, et rien n'est installé tant que la clé publique manque ([desktop-updates.md](desktop-updates.md)) | non | S | H | `SoftwareUpdater.swift` → `Updates.swift`, `DesktopUpdate.swift` |
| Notifications du système | partiel | L'installeur inscrit `notification_helper.exe`, qui rouvre Yor quand on clique une notification une fois Yor fermé ; à essayer sur un vrai Windows | oui | S | H | `SystemNotificationCenter.swift`, `registration.py`, `yor.nsi` |
| Touches de lecture du clavier, panneau de lecture du système | partiel | Chromium parle à Windows et à MPRIS. À essayer sur un vrai bureau : lecture et piste suivante au clavier, onglet caché ; le nom affiché. Sous Linux le lecteur s'appelle Yor sur le bus (`mpris_test`, à lancer sur le moteur construit) ; Windows affiche le nom de l'application installée | oui | S | C | `NowPlaying.swift`, `mpris_test` |
| Liste de la barre des tâches (menu du Dock) | partiel | New Window, New Incognito Window, New Little Window et les espaces, sous Linux et Windows ; à voir sur un vrai Windows | oui | S | H | `DesktopLauncher`, `taskbar.cc`, `yor.desktop`, `system_test` (pas encore lancé) |
| Avancée et pastille sur l'icône | partiel | Le nombre et l'avancée, par le signal d'Unity sous Linux (KDE, Dash to Dock, Ubuntu) et la pastille de Windows ; à voir sur de vrais bureaux. GNOME sans extension n'a pas de quoi les montrer | oui | S | H | `taskbar.cc`, `DownloadBadge` |
| Clair ou sombre du système | partiel | Suivi par Chromium, qui lit le réglage du portail (`org.freedesktop.appearance`, donc GNOME et KDE) et ses changements ; à voir sous GNOME, KDE et Windows | non | S | H | `palette.ts` |
| Navigateur par défaut | partiel | Marche, par les réglages et par sa commande ; Windows ouvre ses réglages. À essayer sur un vrai Windows | non | S | H | `default_browser.cc`, `registration.py` |
| Raccourci global | partiel | RegisterHotKey, X11 ou le portail GlobalShortcuts ; les réglages disent quand la touche est prise ou refusée. À essayer sous Windows et Wayland | oui | S | H | `GlobalHotkey.swift` → `global_keys.cc`, `DesktopGlobalKey`, `system_test` (pas encore lancé) |
| Imprimer | fait | Aperçu de Chrome, imprimantes du système |  |  |  | moteur |
| Choix de l'écran à partager | partiel | Portail sous Wayland. À essayer sur un vrai bureau : un écran, une fenêtre, un onglet, et le refus | oui | S | C | moteur |
| Correcteur d'orthographe | fait | Réglable par profil ; neuf langues sont fournies avec la version Linux, les autres viennent de Google ; Windows a son propre correcteur |  |  |  | `page_edits.py`, `cra_desktop/BUILD.gn`, `search_engines.cc` |
| Clavier chinois, japonais, coréen | partiel | Par Chromium dans les pages ; jamais essayé dans la barre de commande | non | S | H | `BarField.svelte` |
| Écrans à 125 %, 150 %, 200 % | partiel | Les dessins sont refaits aux pixels de l'écran où va la fenêtre ; à regarder sur de vrais écrans | non | S | H | `density.svelte.ts`, `scale_test` |
| Plusieurs écrans, échelles différentes | partiel | Places gardées sauf sous Wayland ; débranchement non essayé | oui | S | H | `cra_view.cc` |
| Pavé tactile | fait |  |  |  |  | `wheels.cc`, `swipe.ts` |
| Écran tactile | partiel | Appui long, onglet glissé et passage d'un espace à l'autre, essayés avec un doigt simulé ; la barre cachée sort d'un glissement depuis le bord. Rien n'a été essayé sur un vrai écran | non | S | L | `touch.ts`, `DesktopFloating`, `access_test` |
| Fenêtres côte à côte de Windows (Snap) | partiel | Le bouton Agrandir se déclare comme celui de Chrome (HTMAXBUTTON), ce qu'attend Windows 11 pour son menu ; à voir sur un vrai Windows 11 | oui | S |  | `install.cc`, `legacy_render_widget_host_win.cc` |
| Lecteurs d'écran (Narrateur, Orca) | partiel | Chaque bouton essayé a un nom, les avis sont annoncés ; reste à écouter avec Narrateur et Orca | non | S | L | `App.svelte`, `BarField.svelte`, `access_test` |
| Mouvements réduits du système | fait | Seul ce qui dit une attente tourne encore |  |  |  | `app.css`, `motion.ts`, `access_test` |
| Trousseau (GNOME, KDE, Windows) | partiel | GNOME essayé ; KDE jamais | non | S | H | `Credentials.swift` |
| Installeur signé, paquets, magasins | partiel | L'installeur de Windows n'est pas signé : SmartScreen prévient. Dépôts apt et dnf, AUR et winget préparés et essayés en conteneur (winget : seulement son schéma), rien n'est publié ([package-repositories.md](package-repositories.md)) | non | M | H | `yor.nsi`, `package-linux-distros.sh` |
| Textes de Chromium | fait | Ses fenêtres, ses bulles et ses pages d'avertissement disent Yor, dans toutes les langues ; restent les noms de Google (Chrome Web Store) | oui | S | H | `rebrand_strings.py` |

## Dans quel ordre

Trois temps, quatre lots à la fois. Dans un même temps, chaque lot a ses fichiers. Six fichiers servent à tous : `Shell.swift`, `host.ts`, `cra_view.cc`,
`DesktopSettings.swift`, `BUILD.gn` et `apply-desktop.py`. On n'y ajoute que ses propres lignes, dans un commit à part, vite fusionné ; le reste va dans un
fichier neuf. Le moteur est long à compiler : regrouper le C++ d'un temps en une ou deux compilations. Les lignes « en cours » passent d'abord.

### Premier temps : ce qu'une personne venue d'Arc cherche dans la première heure

#### Lot A : Pages et vie privée (3 lignes)

Restent les fenêtres de Chrome jamais essayées ici (FedCM, paiement, certificat client, appareils).

- **Lignes** : Connexion HTTP, FedCM, paiement, certificat client ; USB, série, HID, Bluetooth.
- **À suivre sur Mac** : `engine/chromium/cra/bridge.mm` (1700 à 1850), `PageCloseAsk.swift`, `BrowserManager+BlockedPopups.swift`, `ChromiumDialogs.swift`, `LinkPreview*`.
- **Fichiers touchés** : `cra_desktop/page_tells.cc`, `page_edits.py`, `Shell+Page.swift`, `PageOver.svelte` ; `apply-desktop.py`, `cra_view.cc`.
- **Essais** : `leave_test`, `pages_test`, `asks_test`, `taken_test` et `network_test` pour ce qui est fait ; `chrome_ui_test` pour les fenêtres de Chrome.

#### Lot B : Barre latérale à la main (1 ligne)

Fait, sauf les bulles d'aide hors de la barre.

- **Lignes** : Bulles d'aide d'Arc, avec le raccourci.
- **À suivre sur Mac** : `SidebarMenus.swift`, `SidebarWheel.swift`, `SpaceListView+Drop.swift`, `TabHoverCardController.swift`, `SidebarRowPicks`, `PickedTabsMenu`.
- **Fichiers touchés** : `Sidebar.svelte`, `TabRow.svelte`, `SplitRow.svelte`, `menus.ts`, `drop.ts`, `Shell+Menu.swift` ; nouveau `Shell+Picks.swift` ; `cra_view.cc` pour sortir un onglet.
- **Essais** : essais de l'interface pour chaque geste et menu ; `browser_test` (choix, glisser) ; `windows_test` (onglet sorti) ; `shell_test`.

#### Lot C : Son, lecteur et mémoire (7 lignes)

Le lecteur, Pause All Media, le sommeil des onglets et ses réglages, le point rouge des appels sont faits. Il reste :

- **Lignes** : Partager son écran ou un onglet ; Picture in Picture automatique et ses boutons ; Lecteur : titre, pochette, pause, suivant, volume ; Économie d'énergie ; Système : mémoire, énergie, sons ; Touches de lecture du clavier, panneau de lecture du système ; Choix de l'écran à partager.
- **À suivre sur Mac** : `NowPlayingIsland.swift`, `TabSharing`, `PowerSource.swift`.
- **Fichiers touchés** : `Player.svelte`, `Shell+Player.swift`, `cra_desktop/now_playing.cc`, `picture_controls.cc`.
- **Essais** : `player_test` et `sleep_test`, avec `tone.mp4` (`CRA_SLEEP_SPEED` fait passer les minutes plus vite) ; `picture_test`.

#### Lot D : Commandes, adresse et liens (17 lignes)

Le menu de Cra, les commandes manquantes, Air Traffic Control, la barre de chargement, l'édition de l'adresse sur place.

- **Lignes** : Rouvrir les fenêtres et onglets au démarrage ; Menu de l'application (Fichier, Édition, Présentation, Espaces, Onglets, Archive, Extensions, Fenêtre, Aide) ; Aide ▸ Essential Keyboard Shortcuts ; Fenêtre ▸ Stay On Top ; Recharger, appui long : vider le cache… ; 35 commandes du Mac ; Edit Theme, Rename Space, Delete Space, Mute Tab par la barre ; Paste and Go ; Copy URL as Quote ; Copy URL : ligne choisie dans la barre, ou plusieurs onglets ; Quick Actions (mots-clés à soi) ; New ChatGPT Message ; Air Traffic Control : tel site dans tel espace ; Modifier l'adresse sur place, avec suggestions ; Barre de chargement ; Liens : ouvrir devant, applications, sites, Air Traffic Control ; Barre d'adresse : édition sur place, suggestions, Reader.
- **Commandes** : `newChatGPTMessage`, `copyURLQuote`, `pasteAndGo`, `editTheme`, `renameSpace`, `deleteSpace`, `muteTab`, `resetSpaceTabs`, `stayOnTop`, `quickActions`, `setDefaultBrowser`, `essentialShortcuts`.
- **À suivre sur Mac** : `KeyBindings.swift`, `AppDelegate.buildMenus`, `AirTrafficControlView.swift`, `LinksPane.swift`, `QuickActionsView.swift`, `SidebarAddressEdit`.
- **Fichiers touchés** : `Shell+Perform.swift`, `Shell+Bar.swift`, `PaneBar.svelte`, `Panes.svelte` ; nouveaux `AppMenu.svelte`, `Shell+Routes.swift`, `Routes.svelte`.
- **Essais** : `shell_test` (chaque commande fait quelque chose), `search_test`, `settings_test` (une règle envoie un site dans son espace).

### Deuxième temps

#### Lot E : Captures, partage, fichiers (1 ligne)

Fait, sauf le partage demandé par une page sous Linux ; l'éditeur des captures attend le dessin des Easels (lot K).

- **Lignes** : Partager depuis une page (navigator.share).
- **À suivre sur Mac** : `CaptureOverlay.swift`, `CaptureEditor.swift`, `PageCapture.swift`, `DownloadFlight.swift`, `DownloadRenameCard.swift`.
- **Fichiers touchés** : nouveaux `Capture.svelte`, `Shell+Capture.swift`, `Shell+Share.swift`, `cra_desktop/capture.cc` ; `Downloads.svelte`, `downloads.cc`.
- **Essais** : nouveau `capture_test` (taille et contenu de l'image) ; `chrome_ui_test` (téléchargement).

#### Lot F : Extensions (11 lignes)

Page des réglages, panneaux latéraux, Manifest V2, accès aux sites, raccourcis, partage entre profils.

- **Lignes** : Extension (barre et centre de contrôle) ; Commandes d'extensions dans la barre ; Clic sur une extension, sa fenêtre ; Page Extensions des réglages ; Raccourcis des extensions ; Panneaux latéraux d'extension ; Anciennes extensions (Manifest V2, uBlock Origin) ; Partager une extension entre profils ; Accès aux sites ; Programmes liés (1Password, etc.) ; Extensions voient les bons onglets et la bonne fenêtre.
- **À suivre sur Mac** : `ExtensionsPane.swift`, `ExtensionSidePanel.swift`, `ExtensionPopupWindow.swift`, `ExtensionActionMenu`, patchs `extension-*`.
- **Fichiers touchés** : `extensions.cc`, `DesktopExtensions.swift`, `SiteControls.svelte`, `apply-desktop.py` ; nouveaux `Extensions.svelte`, `side_panel.cc`.
- **Essais** : `extensions_test` avec une extension V2 et une à panneau ; `webstore_test`.

#### Lot G : Apparence et mise en page (21 lignes)

Taille et couleurs des onglets, barre à droite, sites sombres, transparence, marges, barres qui se cachent, plein écran.

- **Lignes** : Plein écran de la fenêtre ; Favoris aux couleurs du site ; Onglets non chargés estompés ; Barre latérale à droite ; Barre flottante quand elle est cachée ; Taille des onglets, texte, barre étroite ; Couleur du site sur la ligne choisie ; Cacher la barre jusqu'à ce qu'on en ait besoin ; Split : saisir un séparateur ; Split : image d'un onglet glissé, animation d'ouverture ; Peek : fermer en balayant ; Peek : barre qui se cache ; Little Window : profil du site ; Little Window : animation, balayage, barre qui se cache ; Éditeur de thème, grain, clair et sombre ; Fenêtre translucide ; Panneau du site : More dans un Peek ; Blocage : Standard, Strict, listes, cookies, « My filters » ; Apparence : translucide, taille, couleurs, coins, marge ; Sites sombres, et sites gardés clairs ; Onglets : ⌃Tab entre espaces, onglets non chargés.
- **Commandes** : `toggleDarkWebsites`, `toggleDarkWebsiteForSite`.
- **À suivre sur Mac** : `DesignPages.swift`, `SidebarSide`, `ToolbarAutoHide`, `DarkWebsitesSetting.swift`, `FloatingSidebar.swift`.
- **Fichiers touchés** : `App.svelte`, `app.css`, `palette.ts`, `cra_layout.cc`, `Shell+Floating.swift`, `Little.svelte`, `Peek.svelte` ; nouveau `DesktopLookSettings.swift`.
- **Essais** : `floating_test`, `little_test`, `peek_test`, `settings_test` ; images comparées à celles du Mac.

#### Lot H : Installation et système (20 lignes)

Mises à jour, notifications, raccourci global, liste de la barre des tâches, essais sur de vrais postes.

- **Lignes** : Premier lancement : animation, import, favoris, thème ; Import d'Arc, Dia, Chrome, Edge, Firefox ; Un raccourci sur les autres claviers (AZERTY…) ; Raccourci Little Window depuis une autre application ; Films protégés (Widevine) ; Synchro par un dossier ; Mises à jour et canal ; Mises à jour automatiques (Sparkle) ; Notifications du système ; Liste de la barre des tâches (menu du Dock) ; Avancée et pastille sur l'icône ; Clair ou sombre du système ; Navigateur par défaut ; Raccourci global ; Clavier chinois, japonais, coréen ; Écrans à 125 %, 150 %, 200 % ; Plusieurs écrans, échelles différentes ; Trousseau (GNOME, KDE, Windows) ; Installeur signé, paquets, magasins ; Textes de Chromium.
- **Commandes** : `rebuildArcProfiles`.
- **À suivre sur Mac** : `SoftwareUpdater.swift`, `UpdateBanner.swift`, `GlobalHotkey.swift`, `SystemNotificationCenter.swift`, `SystemPages.swift`.
- **Fichiers touchés** : `desktop/linux`, `desktop/windows`, `scripts/package-*` ; nouveaux `cra_desktop/global_keys.cc`, `taskbar.cc`.
- **Essais** : `installer_test`, `package_test`, nouveau `update_test` (fausse version servie en local) ; une liste à cocher sur Windows 11, GNOME et KDE.

### Troisième temps

#### Lot I : Aperçus et services (5 lignes)

Favoris qui montrent agenda, courrier et pull requests, dossiers au survol, prochaine réunion.

- **Lignes** : Pastille de messages non lus sur un favori ; Aperçu d'un dossier au survol ; Dossiers dynamiques (GitHub, Jira, RSS…) ; Aperçus (dossiers, agenda, mail, Notion, GitHub) ; Prochaine réunion, Join Meeting.
- **Commandes** : `joinNextMeeting`.
- **À suivre sur Mac** : `FavoritePreviewCard.swift`, `FolderPreview.swift`, `LiveCalendarClient.swift`, `OutlookClient.swift`.
- **Fichiers touchés** : nouveaux `Preview.svelte`, `Shell+Previews.swift` ; `fetch.cc`, `Shell+LiveFolders.swift`.
- **Essais** : tests CraCore des aperçus, déjà écrits ; nouveau `previews_test` sur de fausses pages ; `livefolders_test`.

#### Lot J : Lire et développer (11 lignes)

Reader, traduction, Notify Me, sites en applications, conteneurs, mode développeur.

- **Lignes** : Onglet : Cast…, Notify Me… ; Outils de développement ; Mode développeur par site, sa barre, ses captures ; Cast ; Conteneurs (cookies séparés par onglet) ; Panneau du site : Developer Mode, Dark Website ; Traduction, langue ; Lecteur de texte (Reader) ; Traduire une page ; Être prévenu quand une page change ; Installer un site comme application.
- **Commandes** : `installApp`, `notifyMe`, `readerMode`, `toggleDeveloperMode`.
- **À suivre sur Mac** : `ReaderOverlayView.swift`, `BrowserManager+Translation.swift`, `PageWatchService.swift`, `InstallPageAsApp.swift`, `DeveloperExtensionsPopover.swift`.
- **Fichiers touchés** : nouveaux `Reader.svelte`, `Shell+Reader.swift`, `Shell+Watch.swift`, `Developer.svelte`, `cra_desktop/web_apps.cc`.
- **Essais** : un essai par fonction, sur des pages servies en local.

#### Lot K : Easels (3 lignes)

La toile, ses fichiers, sa page dans la Bibliothèque.

- **Lignes** : Capturer une partie de la page (son éditeur) ; Bouton + ; Bibliothèque : archives, espaces, Boosts, médias ; Easels ; Easels : dessiner, coller, page vivante.
- **À suivre sur Mac** : `UI/Easel`, `docs/desktop-easels-plan.md`.
- **Fichiers touchés** : nouveaux `Easel.svelte`, `Shell+Easels.swift`, `DesktopEasels.swift` ; `Library.svelte`.
- **Essais** : tests CraCore de l'éditeur ; nouveau `easel_test`.

#### Lot L : Agents et finitions (9 lignes)

MCP, carte de membre, icône au choix, accessibilité, écran tactile, performances.

- **Lignes** : Lueur qui monte au lancement ; Choisir l'icône de Cra ; Page d'accueil : recherche, sites, fonds, astuces ; Share Cra, carte de membre ; Pages d'avance pour ouvrir plus vite ; Fenêtre des réglages ; Mesure des performances ; Agents : MCP, contrôle des pages, marques ; Écran tactile ; Lecteurs d'écran (Narrateur, Orca) ; Mouvements réduits du système ; En-têtes modifiés, avec leur bandeau.
- **Commandes** : `connectAgent`.
- **À suivre sur Mac** : `Services/MCP*.swift`, `AgentsPane.swift`, `MemberCardView.swift`, `AppIconPicker.swift`.
- **Fichiers touchés** : nouveaux `Shell+Agents.swift`, `Agents.svelte`, `cra_desktop/agents.cc` ; `Home.svelte`, `motion.ts`.
- **Essais** : tests CraCore de MCP, déjà écrits ; nouveau `agents_test` ; un essai avec Orca et Narrateur.

## Annexe A : les commandes

Celles de `KeyBindings.swift`. Une commande absente n'est ni proposée ni prise au clavier : la touche va à la page.

- **fait** (134) : `newTab`, `newWindow`, `newBlankWindow`, `newIncognitoWindow`, `newLittleWindow`, `reopenClosedTab`, `editURL`, `newFolder`, `newSpace`, `newProfile`, `newBoost`, `closeWindow`, `closeTab`, `savePageAs`, `share`, `capturePage`, `captureFullPage`, `capturePortrait`, `print`, `copyURL`, `copyURLMarkdown`, `find`, `findNext`, `findPrevious`, `useSelectionForFind`, `jumpToSelection`, `toggleSidebar`, `toggleToolbar`, `appearanceAutomatic`, `appearanceLight`, `appearanceDark`, `collapsePinned`, `stop`, `exit`, `reload`, `hardReload`, `clearCache`, `clearCookies`, `clearSiteData`, `openPasswords`, `resetZoom`, `zoomIn`, `zoomOut`, `viewSource`, `devTools`, `inspectElement`, `jsConsole`, `cast`, `taskManager`, `pictureInPicture`, `addSplitView`, `addRightSplit`, `addBottomSplit`, `closeSplitPane`, `separateFromSplit`, `expandSplitPane`, `flipSplitOrientation`, `nextSplitPane`, `previousSplitPane`, `focusPaneLeft`, `focusPaneRight`, `focusPaneUp`, `focusPaneDown`, `nextSpace`, `previousSpace`, `changeProfile`, `manageSpaces`, `pinTab`, `nextTab`, `previousTab`, `revealTab`, `recentTab`, `recentTabBackward`, `recentTabAllSpaces`, `recentTabAllSpacesBackward`, `clearToday`, `favoriteTab`, `renameTab`, `duplicateTab`, `openTabInLittleWindow`, `newTabInGroup`, `resetTab`, `unloadTab`, `collapseAllFolders`, `expandAllFolders`, `manageExtensions`, `openExtensions`, `goBack`, `goForward`, `viewArchive`, `showArchive`, `clearArchive`, `openLibrary`, `viewDownloads`, `viewBoosts`, `viewMedia`, `promoteLittleWindow`, `littleWindowOpenInMenu`, `closeLittleWindows`, `settings`, `importData`, `clearBrowsingData`, `languageSettings`, `releaseNotes`, `replacePinWithCurrent`, `newDocument`, `checkForUpdates`, `newGroupWithTab`, `pauseAllMedia`, `newChatGPTMessage`, `copyURLQuote`, `pasteAndGo`, `editTheme`, `renameSpace`, `deleteSpace`, `muteTab`, `resetSpaceTabs`, `stayOnTop`, `quickActions`, `setDefaultBrowser`, `essentialShortcuts`, `installApp`, `notifyMe`, `readerMode`, `toggleDeveloperMode`, `toggleDarkWebsites`, `toggleDarkWebsiteForSite`, `joinNextMeeting`, `newEasel`, `viewEasels`, `shareCra`, `revealData`, `copyAppInfo`, `connectAgent`.
- **sans objet** (2) : `allowAppleEventsJavaScript`, `rebuildArcProfiles` (elle répare un import d'Arc fait par une ancienne version de Cra ; ici chaque import a déjà rendu à chaque espace son profil).

Les suites numérotées (`splitPane1`…, `item1` à `item9`, `space1`…, `moveTabToSpace1`…) et celles des dossiers dynamiques sont faites.

## Annexe B : les réglages enregistrés

Les champs d'`AppSettings`. Le fichier garde ceux qui n'ont pas d'effet ici, pour la synchro avec un Mac. « Interne » : une
marque de migration ou un ancien champ, sans ligne dans les réglages.

- **fait** (152) : `siteSearchHistory`, `openPinnedTabsInToday`, `showLaunchAnimation`, `tabColors`, `translucentSidebar`, `tabHoverCard`, `swipeBetweenSpaces`, `searchEngine`, `customSearchEngines`, `newTabsAtTop`, `newFoldersAtTop`, `newTabButtonAtTop`, `showToolbar`, `toolbarShowsFullURL`, `memberName`, `peekClosesOnBack`, `hasSeenImportPrompt`, `introPlayed`, `peekLinksToOtherSites`, `peekInEveryTab`, `peekExpandInSourceTab`, `peekOnShiftClick`, `littleWindowOnOptionCommandClick`, `splitMorePanes`, `splitGrid`, `splitStacks`, `splitMiddleClickAddsPane`, `groupCommandClickedLinks`, `optionShiftClickOpensTabInGroup`, `linksStayInPinnedFolders`, `folderCards`, `recentTabsInCurrentSpace`, `backgroundTabsBelowCurrent`, `autoPictureInPicture`, `autoPictureInPictureOnSpaceSwitch`, `autoPictureInPictureSites`, `adAwayEnabled`, `anudeepEnabled`, `customBlocklists`, `disabledCustomBlocklists`, `strictListsVersion`, `personalBlockFilters`, `pausedFilterHosts`, `personalFiltersEnabled`, `warnBeforeQuitting`, `autoArchiveToast`, `httpsOnly`, `websiteAppearance`, `mediaLibraryEnabled`, `mediaFolders`, `mediaHidden`, `littleWindowArchiveAfter`, `restoreWindows`, `startOnNewTab`, `newTabOpens`, `newTabPageAddress`, `homeHiddenSites`, `homePage`, `blockCookieBanners`, `boostsEnabled`, `searchSuggestions`, `commandBarCurrentSpaceOnly`, `commandBarRecentRows`, `commandBarRows`, `followSidebarOrderOnClose`, `sidebarCloseDirection`, `reuseExistingTabs`, `reopenClosedTabCurrentSpaceOnly`, `reopenClosedTabKeepsSelection`, `resetPinnedTabsOnLaunch`, `loadPinnedTabsOnLaunch`, `renamedPinnedTabsShowPage`, `showLoadedTabsInClosedFolders`, `showSpaceHeader`, `showSpaceHeaderOnSingleSpace`, `sharedFavorites`, `floatingSidebarOutline`, `favoritesPerRow`, `stretchLastFavoritesRow`, `revealHiddenSidebarAtOnce`, `libraryClickBesideCloses`, `newDocumentApps`, `profileAutoArchive`, `tabSleepTimerEnabled`, `tabSleepAfter`, `tabSleepOnMemoryPressure`, `keepActiveSites`, `nowPlayingTint`, `sidebarPlayer`, `editAddressInPlace`, `suggestionsUnderToolbarAddress`, `linkRoutes`, `showReaderButton`, `readerFont`, `readerTextSize`, `readerWidth`, `readerTheme`, `appLinks`, `notifyMe`, `developerHosts`, `disabledDefaultDeveloperHosts`, `ignoreCacheHosts`, `tabContainersEnabled`, `autoHideToolbar`, `revealToolbarAtOnce`, `autoHideLittleWindowToolbar`, `autoHidePeekToolbar`, `siteIconsOnFolders`, `tabSwitcherRingsAcrossSpaces`, `folderPreviews`, `favoriteBadgeOffHosts`, `shareThemeWithWebsites`, `favoritePreviews`, `recentPagesPreviews`, `outlookMailPreviews`, `outlookCalendarPreviews`, `notionCalendarPreviews`, `pullRequestPreviews`, `favoriteLogoOutline`, `liveCalendar`, `calendarHoverPreview`, `calendarTimeToNextMeeting`, `calendarMeetingLink`, `fadeUnloadedPinnedTabs`, `fadeUnloadedTodayTabs`, `fadeUnloadedFavorites`, `commandBarSiteColor`, `edgeToEdgeContent`, `edgeToEdgeRoundedCorners`, `pageMargin`, `darkenWebsites`, `lightWebsites`, `selectedTabGlow`, `sidebarFollowsPage`, `sidebarDensity`, `tabTextSize`, `cornerRoundness`, `narrowSidebar`, `tabHeight`, `sidebarSide`, `defaultLinkDestination`, `littleWindowShortcutEverywhere`, `openLinksInForeground`, `recentGroupColors`, `powerSavingMode`, `powerSavingOnBatteryOnly`, `powerSavingLowBatteryOnly`, `fingerprintingProtection`, `perfRecording`, `perfHidesSiteNames`, `autoArchive`, `tabSleepAtCriticalMemory`.
- **fait depuis** (5) : `tidyTabs`, `moreFolderIcons`, `manualTabHeaders`, `downloadLocations`, `adaptiveDarkSites`.
- **ajoutés depuis** (7) : `soundEffects`, `nowPlayingStyle`, `nowPlayingArtworkGradient`, `sidePanelHeaderAbove`, `extensionPopupsAttachedToIcon`, `favoritesInDraggedOutWindows`, `language` (anglais et français : les autres langues n'ont pas encore 90 % des textes).
- **absent** (4) : `adBlocker` (le choix uBlock Origin à la place des listes de Cra, avec son installation ; l'extension s'installe par son fichier .crx, et se partage ensuite entre profils), `translateWithGoogle` (envoie le texte à Google), `chatGPTInCommandBar` (IA), `askedToStar` (la ligne « Star » de la carte de mise à jour).
- **interne** (11) : `siteSearchHistoryDefaultMigrated`, `autoArchiveDays`, `newTabButtonDefaultMigrated`, `showStatusBar`, `toolbarDefaultMigrated`, `littleWindowOnOptionCommandClickDefaultMigrated`, `splitStacksDefaultMigrated`, `backgroundTabsBelowCurrentDefaultMigrated`, `warnBeforeQuittingDefaultMigrated`, `autoArchiveEnabled`, `commandBarScopeMigrated`.
- **sans objet** (27) : `disableSidebarEmptyWindowDrag`, `chromeEngine`, `fullscreenVideosOwnSpace`, `hapticFeedbackOnReorder`, `hapticFeedbackOnSpaceSwipe`, `keepInMenuBar`, `allowAppleEventsJavaScript`, `liquidGlassCommandBar`, `liquidGlassSidebarControls`, `glassStyle`, `sidebarGlassActiveOnly`, `sidebarGlassMonochromeTint`, `sidebarGlassOpacity`, `tidyTabTitles`, `tidyDownloads`, `tidyGroupNames`, `groupAutoColor`, `groupEmoji`, `fiveSecondPreviews`, `askOnPage`, `instantLinks`, `sendAnonymousData`, `shareUsageStats`, `crashReports`, `askedToShare`, `switchTabsFromBehind`, `pageTopWindowDrag` (ici un clic prend toujours le premier plan, et le haut de la fenêtre la déplace déjà).

## Annexe C : les patchs du moteur

Sous Windows et Linux, `mac_patches.py` applique tels quels ceux de `engine/chromium/patches` qui conviennent ; `apply-desktop.py` et les
crochets de `cra_desktop` en refont d'autres.

- **repris tel quel** (43) par `mac_patches.py` : `cra-dark-page-frames`, `settings-cra-owns`, `blink-xr-camera-update-uaf`, `0003-disable-autofill-download-manager`, `disable-dial-repeating-discovery`, `disable-domain-reliability`, `disable-fetching-field-trials`, `disable-fonts-googleapis-references`, `disable-intranet-redirect-detector`, `disable-mei-preload`, `disable-network-time-tracker`, `disable-profile-avatar-downloading`, `disable-untraceable-urls`, `disable-webrtc-log-uploader`, `safe_browsing-disable-incident-reporting`, `safe_browsing-disable-reporting-of-safebrowsing-over`, `safe-browsing-update-interval`, `safe-browsing-launch-update`, `blocked-popups`, `cra-history-no-expiry`, `cra-returning-page-loads-fresh`, `cra-paint-holding`, `settings-no-on-startup`, `settings-like-arc`, `cra-service-worker-bfcache-evict`, `cra-dialog-dismissal-detached-contents`, `cra-accessibility-selection-no-node`, `cra-feature-observer-after-performance-manager`, `renderer-startup-reused-process`, `tab-group-sync-closed-window`, `fingerprinting-protection`, `cra-prefs`, `cra-pip-session-gone`, `page-live-connections`, `extension-managed-by-cra`, `extension-shared-remove-hint`, `extension-shared-storage`, `extensions-manifest-v2`, `webstore-installer-own-install`, `cra-adaptive-dark-mode`, `cra-dark-site-own-theme`, `cra-dark-websites-background-threshold`, `cra-shared-worker-attach-ended` (compilé sous Linux ; Windows reste à compiler).
- **refait** (22) : `cra-downloads`, `cra-download-tabs`, `cra-download-started-animation`, `cra-keys`, `cra-boost-tint`, `cra-content-blocking`, `cra-extension-install-prompt`, `extension-popup-no-popout-wait`, `extension-install-ui-null-tab`, `cra-permissions`, `cra-session-cookies`, `cra-close-without-asking`, `cra-page-menu`, `cra-links`, `cra-page-window-bounds`, `cra-exclusive-access-notice`, `cra-link-handlers`, `cra-native-page-dialogs`, `cra-password-save-prompt`, `extension-side-panels`, `cra-web-app-folder`, `cra-fullscreen-status`.
- **repris depuis** : `auto-pip-tab-hidden`, `cra-prune-component-updater`, `cra-no-persistent-histograms`.
- **venus avec la fusion du 24 décembre 2026** : écartés, `cra-hidden-compositor-cap` (la classe est celle du Mac) et `cra-native-scripts` (les scripts de page passent déjà par le moteur ici) ; la mémoire rendue quand Cra est masqué (`TrimMemory`) n'est pas reprise.
- **venus avec la 1.0.1** : `cra-tab-indexes-extensions` pris tel quel ; en partie, `cra-native-scripts` (une page endormie répond quand même au moteur, #2674, `page_edits.py`) et `cra-page-logo` (la marque de Yor dans les pages internes, #2865, `yor_name.py`). `engine_pages_test` les essaie, avec les corrections de Chromium venues de la fusion.
- **lot F, fini** : pris tels quels, `cra-hidden-pages-tabs-query`, `cra-tabs-shown-index`, `cra-shown-pages-tabs-discard` ; refaits dans `webext_edits.py`, `cra-extension-dialogs-parent`, `cra-extension-page-chooser`, `cra-extension-popup-window`, `extension-tab-activate`, `extension-window-focus`. Écartés : `extension-profiles`, `extension-reload-location` et `extension-store-copies-install-type` ne servent qu'aux extensions de `--load-extension`, que Windows et Linux n'emploient pas ; `extensions-action-updates` dit par CDP ce qu'ici `ToolbarActionsModel` dit déjà.
- **lot A, fini** : `cra-page-dialogs` refait (`page_place.cc`). Écartés : `cra-fedcm-dialog` (la page a toujours une fenêtre de Chrome) et `cra-find-bar-hosted-page` (`g_front` place déjà la recherche).
- **lot J** : `cra-cast-dialog` et `cra-devtools` refaits, `speech-on-device` pris tel quel, jamais essayé avec un micro ; le modèle de Google n'existe pas pour Linux ARM. Reste `translate-ui`, avec la traduction.
- **« à trier », finis** : `cra-browser-element-checks` pris tel quel ; `cra-file-picker-window`, `cra-page-host-tab-strip` et `page-activate` refaits dans `webext_edits.py`. Écartés : `cra-hosted-pages` (`g_out_of_sight` fait ce travail) et `cra-permission-tabs` (la question n'est posée que pour la page devant, dans les deux cas).
- **sans objet** (32) : `cra-crash-dump-rosetta`, `cra-launch-without-descriptors`, `cra-adopted-page-draws`, `cra-alerts-helper-launch`, `cra-allocator-zone-fallback`, `cra-file-stream-unguard-on-delete`, `cra-helper-framework-gone`, `cra-notifications-modern-client`, `cra-page-compositor`, `cra-secure-input-field-blur`, `cra-test-pasteboard`, `cra-webauthn-icloud-keychain-window`, `keychain-service-name`, `secure-input-active-app`, `webauthn-keychain-access-group`, `context-menu-embedded-view`, `cra-download-dock-badge`, `0021-disable-rlz`, `cra-about-no-update-check`, `cra-locale`, `cra-relaunch`, `cra-input-unreadable-events`, `cra-hidden-filter-helper`, `cra-page-enable-detached-host`, `cra-dialog-closed-frame-gone`, `cra-page-hang`, `cra-demand-content-filter`, `cra-private-content-filter`. `cra-payments-window` est pris tel quel, pour les pages d'un autre profil.

## Annexe D : les scénarios du Mac

Les 1572 scénarios de `Tests/Scenarios` pilotent l'application du Mac et ne tournent pas ici. Par premier mot de leur nom, la partie qui en parle (le
nombre de scénarios entre parenthèses) :

| Partie | Familles |
|---|---|
| 1. Fenêtre, démarrage et menus | window (22), app (19), new (17), fullscreen (16), arc (10), incognito (10), reopen (10), quit (5), blank (4), dialog (3), engine (3), hidden (3), onboarding (3), first (2), helper (2), native (2), overlay (2), overlays (2), perf (2), session (2), warn (2), yab (2), about (1), alerts (1), allocator (1), appearance (1), appkit (1), bookmarks (1), bundle (1), cef (1), child (1), code (1), coming (1), component (1), corner (1), cra (1), crest (1), dock (1), handoff (1), help (1), host (1), idle (1), kana (1), launch (1), macos27 (1), menu (1), offscreen (1), one (1), phi (1), rapid (1), recorder (1), restore (1), restored (1), safari (1), services (1), start (1), stays (1), zen (1) |
| 2. Barre latérale | sidebar (96), tab (75), floating (45), favorite (25), folder (20), clear (10), pinned (9), favorites (8), live (8), auto (6), background (6), tidy (6), close (5), fade (4), tooltip (4), plus (3), middle (2), mouse (2), picked (2), pin (2), rename (2), renamed (2), reset (2), reuse (2), same (2), selected (2), tabs (2), title (2), today (2), closed (1), collapsed (1), compact (1), delete (1), duplicate (1), edge (1), expand (1), expanded (1), fifty (1), hover (1), icon (1), load (1), long (1), more (1), narrow (1), reveal (1), slept (1), stretch (1), tear (1), tip (1), unload (1) |
| 4. Barre de commande et raccourcis | command (76), link (27), copy (4), custom (4), external (3), open (3), option (3), chatgpt (2), shortcut (2), add (1), deleted (1), forward (1), idn (1), kagi (1), paste (1), quick (1), search (1), startpage (1), switch (1), switcher (1) |
| 5. Adresse, navigation et page | page (63), toolbar (22), find (15), site (15), home (13), developer (11), devtools (11), back (5), loading (5), swipe (5), history (4), dev (3), refresh (3), secure (3), view (3), website (2), canvas (1), cookie (1), failed (1), reload (1), serialized (1), spare (1) |
| 6. Ce que les pages demandent au navigateur | blocked (5), permission (4), drop (3), popup (3), save (2), upload (2), widevine (2), accept (1), accessibility (1), autofill (1), debugger (1), fedcm (1), otp (1), password (1), protected (1), webrtc (1) |
| 7. Split View, Peek et Little Window | little (65), peek (47), split (29), empty (5), cross (1), next (1) |
| 8. Espaces, profils, thèmes et synchro | space (41), theme (31), spaces (7), container (5), profile (3), sync (2), colourless (1), containers (1), grain (1), solid (1), translucent (1) |
| 9. Bibliothèque et téléchargements | library (37), download (20), downloads (10), member (3), share (2) |
| 10. Extensions | extension (78), extensions (4), manifest (1), side (1), unpacked (1), userscript (1) |
| 11. Centre de contrôle, Boosts et vie privée | boost (9), filter (7), zap (4), fingerprinting (2), https (2), block (1), boosts (1), bundled (1), cookiebot (1), safe (1), sw (1) |
| 12. Vidéo, son et mémoire | pip (41), player (25), meet (7), silent (2), freezing (1), keep (1), music (1), muted (1), pause (1), sleep (1), speaker (1), video (1), youtube (1) |
| 13. Réglages | settings (19), chromium (7), export (1) |
| 14. Captures, Easels, lecture, agents et IA | agent (16), webkit (16), web (12), easel (8), dark (7), translate (7), mcp (6), ask (5), capture (3), applescript (2), local (2), meeting (2), instant (1), localhost (1), portrait (1), reader (1), recent (1), recording (1) |
| 15. À la place d'une chose du Mac (Windows et Linux) | sharing (4), update (4), power (3), screenshot (3), global (2), task (2), toast (2), updated (2), updater (2), install (1), notifications (1), spellcheck (1), system (1), two (1) |

## Annexe E : ce que les pages demandent

Les 42 lignes « feature » de `Tests/web-features.tsv`. « Partiel » : la fenêtre est celle de Chrome, ou l'essai reste à faire.

- **fait** (17) : `notification permission`, `location permission`, `camera and microphone permission`, `MIDI permission`, `window management permission`, `permission waits for its tab`, `select menu`, `date picker`, `print preview`, `HTML-only page export`, `security key dialog`, `extension popup from the extension`, `extension options from its popup`, `file drop`, `page canvas before the first frame`, `recording dot`, `call controls`.
- **partiel** (23) : `page notification after Allow`, `HTTP sign-in`, `password save`, `USB chooser`, `HID chooser`, `serial chooser`, `Bluetooth chooser`, `screen share picker`, `tab share prompt`, `payment sheet`, `passkey from an extension`, `client certificate`, `Cast dialog`, `FedCM sign-in`, `external app link`, `downloads`, `translate`, `infobars`, `full screen and pointer notices`, `Leave site? on close`.
- **fait depuis** : `shared tab marks` (`tab_sharing.cc`), `share picker`, `extension dialogs`, `extension popup the extension sets`.
- **sans objet** (1) : `passkey with Touch ID`.

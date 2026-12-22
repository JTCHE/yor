# Windows et Linux face au Mac : ce qui manque

Ce que Cra fait sur Mac, et où en est chaque chose sous Windows et Linux. Relevé du 22 décembre 2026, fait en lisant le code des deux
côtés, de l'interface au moteur, sans relancer le navigateur. « Fait » veut donc dire : le code est là d'un bout à l'autre.
Les approximations déjà connues sont dans [windows-linux-plan.md](windows-linux-plan.md).

## En bref

| État | Lignes | Sens |
|---|---|---|
| fait | 36 | le code est là, de l'interface au moteur |
| partiel | 79 | marche, mais il manque ce que dit la ligne |
| absent | 105 | rien à l'écran |
| en cours | 9 | un autre agent y travaille en ce moment |
| sans objet | 16 | n'a pas de sens hors du Mac |
| **total** | **245** | |

Il reste donc **184 lignes** à faire : 109 petites (S), 60 moyennes (M), 15 grandes (L). 93 demandent du C++, donc une
recompilation du moteur. Une ligne « fait » en regroupe souvent plusieurs du Mac : ces nombres comparent des sujets, pas un pourcentage.

Le même relevé, compté dans les sources :

| Quoi | Total | Fait | Partiel | Absent | Sans objet ou interne |
|---|---|---|---|---|---|
| Commandes (annexe A) | 136 | 100 | 0 | 35 | 1 |
| Réglages enregistrés (annexe B) | 194 | 76 | 3 | 80 | 35 |
| Patchs du moteur du Mac (annexe C) | 116 | 6 | 0 | 73 à reprendre, 22 à trier | 15 |

Tailles : S, une ligne, un menu ou un petit geste ; M, un sujet entier avec ses essais ; L, plusieurs écrans ou un nouveau morceau du moteur.
« Lot » renvoie aux lots de travail, à la fin.

## 1. Fenêtre, démarrage et menus

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Boutons de la fenêtre | en cours | Dessinés comme sur Mac, à gauche ; il les faut à droite, comme sous Windows | oui | S |  | `Lights.svelte` |
| Une seule barre d'adresse | en cours | Deux adresses se voient à la fois | non | S |  | `Sidebar.svelte`, `PaneBar.svelte` |
| Rouvrir après un arrêt brutal | en cours | La barre « Restaurer » de Chrome s'affiche | oui | S |  | `cra_layout.cc`, `apply-desktop.py` |
| Déplacer la fenêtre par le haut de la barre | fait |  |  |  |  | `cra_view.cc` (Drags) |
| Plusieurs fenêtres, navigation privée, Blank Window | fait |  |  |  |  | `windows_test` |
| Rouvrir les fenêtres et onglets au démarrage | partiel | Le plein écran n'est pas retrouvé ; sous Wayland, la place non plus | oui | S | D | `Shell.swift`, `cra_view.cc` |
| Menu de l'application (Fichier, Édition, Présentation, Espaces, Onglets, Archive, Extensions, Fenêtre, Aide) | absent | Rien ne liste les commandes : il faut connaître le raccourci ou la barre de commande. Un bouton « Menu » doit les offrir | non | M | D | `AppDelegate.buildMenus`, `SpacesMenu.swift` → nouveau `AppMenu.svelte` |
| Undo, Redo, Copier, Coller, Tout sélectionner | fait | Par les touches et le menu de la page |  |  |  | moteur |
| À propos de Cra, version copiée d'un clic | absent | Ni numéro de version ni version du moteur visibles | non | S | H | `SystemPages.swift` → `DesktopSettings.swift` |
| Aide ▸ Essential Keyboard Shortcuts | absent | La fiche des raccourcis | non | S | D | `EssentialShortcutsWindow.swift` |
| Aide ▸ Dépannage (données, infos, diagnostics) | absent | Reveal Cra Data, Copy Cra Info, Export Diagnostics | non | S | H | `AppDelegate.swift`, `Diagnostics.swift` |
| Fenêtre ▸ Stay On Top | absent | Garder la fenêtre au-dessus des autres (Wayland ne le permet pas à une application) | oui | S | D | `MainWindowController.toggleStayOnTop` → `cra_view.cc` |
| Plein écran de la fenêtre | partiel | Le plein écran d'une page marche ; dans celui de la fenêtre, la barre latérale au bord n'apparaît pas | oui | M | G | `FloatingSidebar.swift` → `cra_layout.cc` |
| Quitter : question, téléchargements en cours | partiel | Fermer la dernière fenêtre pendant un téléchargement montre la question de Chrome | oui | S | A | `Shell+Dialog.swift`, `quit_test` |
| Premier lancement : animation, import, favoris, thème | partiel | Dans la fenêtre du navigateur et non la sienne ; « Try It for a Week » manque | non | S | H | `Shell+Onboarding.swift` |
| Import de Zen | en cours | Les espaces ne viennent pas | non | M |  | `ZenImporter.swift`, `Shell+Import.swift` |
| Import d'Arc, Dia, Chrome, Edge, Firefox | partiel | Dia sous Windows sans ses espaces (fichier chiffré) ; mots de passe de Chrome sous Windows par un fichier CSV ; extensions proposées en pages du magasin | non | M | H | `DesktopBrowsers.swift` |
| Import de Safari, Crest, Phi, Yab, Ardia | sans objet | Ces navigateurs n'existent que sur Mac |  |  |  | `Services/Import` |
| Menu du Dock, icône dans la barre des menus | sans objet | Remplacés par la liste de la barre des tâches (partie 15) |  |  |  | `MenuBarItem.swift` |
| Lueur qui monte au lancement | absent | Tout | non | S | L | `LaunchShimmerPanel.swift` |
| Choisir l'icône de Cra | absent | La page App Icon ; Windows le permet par le raccourci, Linux par le lanceur | non | M | L | `AppIconManager.swift`, `AppIconPicker.swift` |
| Ombres, coins et contour de fenêtre de macOS | sans objet | C'est le bureau qui les dessine |  |  |  | `WindowRimLayer.swift` |

## 2. Barre latérale

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Favoris, onglets épinglés, onglets du jour, dossiers | fait |  |  |  |  | `Sidebar.svelte`, `browser_test` |
| Glisser pour ranger, ranger dans un dossier, faire un split | fait |  |  |  |  | `TabRow.svelte`, `drop.ts` |
| Choisir plusieurs onglets (⌘-clic, ⇧-clic) | absent | Les clics avec Ctrl ou Maj ne choisissent rien ; ni glisser, ni archiver, ni ranger plusieurs onglets | non | M | B | `SidebarRowPicks`, `PickedTabsMenu` → `TabRow.svelte`, `Shell+Menu.swift` |
| Balayer à deux doigts pour changer d'espace | absent | Aucun geste ni molette n'est écouté dans la barre | non | M | B | `SidebarWheel.swift`, `SpacePagerView.swift` → `Sidebar.svelte` |
| Boutons de souris pour changer d'espace | absent | Tout | non | S | B | `MouseButtonSpaceSwitch` |
| Balayer jusqu'à la Bibliothèque ou au nouvel espace | absent | Tout | non | S | B | `LibrarySwipe`, `NewSpaceSwipe` |
| Déposer un lien, un texte ou un fichier dans la barre | absent | Seuls les onglets de Cra sont acceptés | non | S | B | `SpaceListView+Drop.swift` → `Sidebar.svelte` |
| Sortir un onglet dans sa propre fenêtre en le glissant | absent | Tout | oui | M | B | `TabTearOff` → `TabRow.svelte`, `cra_view.cc` |
| Glisser un onglet vers une autre fenêtre | absent | Le glisser ne connaît que sa fenêtre | non | M | B | `SidebarListDrop.swift` |
| ⌥-clic : ouvrir à côté ; ⌥-glisser : copier | absent | Tout | non | S | B | `SidebarOptionDrop` |
| Clic du milieu sur un onglet : le fermer | fait | Pas sur un favori |  |  |  | `TabRow.svelte` |
| Favori : clic du milieu, double-clic, ⌘-clic | absent | Tout | non | S | B | `SidebarItemView.swift` |
| Double-clic sur le vide : nouvel onglet ; sur un nom : renommer | absent | Le nom se change par le menu | non | S | B | `SpaceListView.swift` |
| Carte au survol d'un onglet (titre, adresse, mémoire) | absent | Seulement la bulle du système avec le titre | non | M | B | `TabHoverCardController.swift` |
| Bulles d'aide d'Arc, avec le raccourci | partiel | Dans les Little Windows seulement ; ailleurs, celles du système | non | S | B | `ArcTooltip.swift` |
| Pastille de messages non lus sur un favori | absent | Tout | non | S | I | `FavoriteBadge` |
| Favoris aux couleurs du site | absent | Couleur et contour (Colorful favorite outline) | non | S | G | `TileColor.swift` |
| Haut-parleur, muet, onglet non lu, point d'enregistrement | partiel | Son, muet et non lu sont là ; pas le point rouge de caméra ou micro sur l'onglet partagé | non | S | C | `RecordingDot` |
| Bouton « aller à l'onglet ouvert » quand la liste défile | absent | Tout | non | S | B | `SidebarJumpPill.swift` |
| Cartes de dossier (groupes façon Dia) | partiel | Le réglage et la création existent ; pas les couleurs, les menus de groupe, ni « Move to Group » | non | M | B | `TabGroupHeader`, `GroupColorPicker.swift` |
| Aperçu d'un dossier au survol | absent | Tout | non | M | I | `FolderPreview.swift` |
| Dossiers dynamiques (GitHub, Jira, RSS…) | partiel | L'essai dans le navigateur n'a pas été lancé ; pas de carte de pull request ; pas de plugin à installer | non | M | I | `Shell+LiveFolders.swift`, `livefolders_test` |
| Onglets non chargés estompés | absent | Tout | non | S | G | `UnloadedTabFade` |
| Barre latérale à droite | absent | Tout | oui | M | G | `SidebarSide` → `App.svelte`, `cra_layout.cc` |
| Barre flottante quand elle est cachée | partiel | Fond opaque, pas au-dessus du plein écran ; sous Wayland, le pointeur hors de la fenêtre n'est pas connu | oui | M | G | `Shell+Floating.swift` |
| Largeur, double-clic pour revenir, navigation au clavier | fait |  |  |  |  | `floating_test`, `Shell+KeyRing.swift` |
| Taille des onglets, texte, barre étroite | absent | Tout | non | M | G | `TabSize`, `NarrowSidebar` |
| Lecteur en bas de la barre | absent | Voir la partie 12 | oui | L | C | `NowPlayingTray.swift` |
| Annuler « Clear Today » | partiel | Ctrl+Maj+T rend un onglet ; pas de bouton Annuler dans l'avis | non | S | B | `ShinyToast.swift` |

## 3. Menus du clic droit

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Onglet : copier, renommer, icône, muet, split, dupliquer, favori, archiver | fait |  |  |  |  | `menus.ts` |
| Onglet : Share… | absent | Tout | non | S | E | `SidebarMenus.swift` |
| Onglet : New Folder with Tab, Move to Folder, New Space… | absent | « Move to » ne propose que les espaces qui existent | non | S | B | `SidebarMenus.swift` → `menus.ts` |
| Onglet : Archive Tabs Above | absent | Le code du dessous sait le faire ; la ligne manque | non | S | B | `menus.ts` |
| Onglet épinglé : Edit Pinned URL… | absent | Seuls remplacer et revenir sont là | non | S | B | `EditPinnedURLDialog.swift` |
| Onglet : couleur, New Group with Tab, Move to Group | absent | Tout | non | S | B | `GroupColorSwatches.swift` |
| Onglet : Cast…, Notify Me… | absent | Cast existe comme commande | non | S | J | `SidebarMenus.swift` |
| Onglet : Move to Container | absent | Tout | oui | L | J | `ContainersPage.swift` |
| Plusieurs onglets choisis | absent | Leur menu entier | non | S | B | `PickedTabsMenu` |
| Dossier | partiel | Manquent Share Folder…, les couleurs et les lignes de groupe | non | S | B | `menus.ts` |
| Split | partiel | Manquent Share Split View…, New Space…, Archive Tabs Above | non | S | B | `menus.ts` |
| Espace | partiel | Manque Default Container | oui | S | J | `DesktopSpaceMenu.swift` |
| Bouton + | partiel | Manque New Easel | non | S | K | `menus.ts` |
| Lien dans une page : ouvrir en onglet, split, Little Window, fenêtre, privé | partiel | C'est le menu de Chrome ; seul « split » va à Cra. Pas de Little Window ; des lignes d'Arc et des lignes de Chrome en trop (code QR, profil, lecture) | oui | M | A | `bridge.mm` BuildArcMenu → nouveau `page_menu.cc` |
| Image : chercher avec son moteur, Capture Image… | partiel | Enregistrer et copier marchent ; la recherche d'image est celle de Google | oui | S | A | `PageMenuLabels` → `page_menu.cc` |
| Texte choisi : Search … for au-dessus de Copy | partiel | La ligne est là, à la place de Chrome | oui | S | A | `page_menu.cc` |
| Page : Translate, View Source, Inspect | partiel | Lignes de Chrome, sans l'ordre d'Arc | oui | S | A | `page_menu.cc` |
| Extension (barre et centre de contrôle) | partiel | Ni les lignes de l'extension ni l'accès aux sites | oui | M | F | `ExtensionActionMenu` → `extensions.cc` |
| Précédent et Suivant, appui long : l'historique de l'onglet | absent | Tout | oui | S | A | `BackForwardMenuView.swift` |
| Recharger, appui long : vider le cache… | absent | Tout | non | S | D | `ReloadMenuRows` |
| Téléchargement | partiel | Manque Rename | non | S | E | `DownloadRowMenu.swift` |
| Bibliothèque : archives, espaces, Boosts, médias | partiel | Pas les Easels ; Share Boost à vérifier avec l'agent Boosts | non | S | K | `Library.svelte` |
| Services, dictée, partage de macOS dans les menus | sans objet | Fonctions de macOS |  |  |  | `AppDelegate.swift` |

## 4. Barre de commande et raccourcis

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Onglets, historique, archives, recherche, commandes, espaces, dossiers | fait |  |  |  |  | `Shell+Bar.swift`, `search_test` |
| Recherche dans un site (Tab), un espace, les onglets | fait |  |  |  |  | `SuggestionEngine.swift` |
| Ouvrir en arrière-plan ou à côté depuis la barre | fait |  |  |  |  | `BarField.svelte` |
| 35 commandes du Mac | absent | Liste exacte en annexe A ; certaines n'attendent que leur ligne, les autres attendent la fonction | non | M | D | `KeyBindings.swift` → `Shell+Perform.swift` |
| Edit Theme, Rename Space, Delete Space, Mute Tab par la barre | absent | Existent déjà dans les menus | non | S | D | `Shell+Perform.swift` |
| Paste and Go | absent | Tout | non | S | D | `PasteAndGo` |
| Copy URL as Quote | absent | Tout | oui | S | D | `PageCommands.swift` |
| Copy URL : ligne choisie dans la barre, ou plusieurs onglets | partiel | Copie toujours l'onglet ouvert | non | S | D | `CopyURL` → `Shell+Perform.swift` |
| Quick Actions (mots-clés à soi) | absent | Tout | non | M | D | `QuickActionsView.swift` |
| New ChatGPT Message | absent | Tout | non | S | D | `ChatGPTCommandBar` |
| Commandes d'extensions dans la barre | absent | Tout | oui | S | F | `ExtensionCommands` |
| Couleur du site sur la ligne choisie | absent | Tout | non | S | G | `commandBarSiteColor` |
| Raccourcis modifiables, priorité page ou Cra | fait |  |  |  |  | `DesktopKeys.swift`, `settings_test` |
| Un raccourci sur les autres claviers (AZERTY…) | partiel | Le moteur donne la lettre tapée ; jamais essayé sur Windows | non | S | H | `KeyboardLayoutCharacters.swift` |
| Raccourci Little Window depuis une autre application | absent | Ctrl+Alt+N ne marche que dans Cra | oui | M | H | `GlobalHotkey.swift` → partie 15 |
| Air Traffic Control : tel site dans tel espace | partiel | Les règles importées ou synchronisées sont suivies ; aucun écran pour en faire | non | M | D | `AirTrafficControlView.swift` → `Settings.svelte` |
| Liens d'autres applications vers Cra | fait |  |  |  |  | `little_test` |
| Clic sur un lien qui part dans un autre navigateur | en cours | Chrome s'est ouvert à côté | oui | S |  | `g_external_link` |
| Demander avant d'ouvrir une application (mailto, Zoom) | partiel | La question est celle de Chrome ; pas de liste dans les réglages | oui | S | A | `AppLinkPrompt.swift` |

## 5. Adresse, navigation et page

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Barre au-dessus de la page, avec les extensions épinglées | fait |  |  |  |  | `PaneBar.svelte` |
| Modifier l'adresse sur place, avec suggestions | absent | Un clic ouvre la barre de commande | non | M | D | `SidebarAddressEdit`, `ToolbarAddressPanel` |
| Cacher la barre jusqu'à ce qu'on en ait besoin | absent | Tout | oui | M | G | `ToolbarAutoHide` |
| Barre de chargement | absent | Rien ne montre l'avancée ; seul Recharger devient Arrêter | non | S | D | `LoadingIndicatorView.swift` → `Panes.svelte` |
| Adresse d'un lien survolé | absent | La bulle de Chrome est cachée avec ses barres ; ni bulle d'Arc | oui | M | A | `LinkPreview`, `LittleLinkPreview.swift` |
| Chercher dans la page | partiel | La barre de Chrome, pas celle d'Arc ; pas « Use Selection to Find » ni « Jump to Selection » | oui | M | A | `FindBar*` → `cra_view.cc` |
| Zoom, avec son avis | partiel | Le zoom marche ; pas l'avis d'Arc avec le pourcentage | oui | S | A | `PageZoom.swift` |
| Balayer à deux doigts pour revenir | partiel | Laissé à Chromium, sans l'animation du Mac ; jamais essayé | oui | M | A | `ChromiumHistorySwipe.swift` |
| Précédent, sur un onglet ouvert par un lien : le ferme et revient | absent | Précédent reste grisé | non | S | A | `BackToReferrer` |
| « Quitter le site ? » en fermant un onglet, un Peek, en quittant | absent | Un texte non envoyé peut être perdu | oui | M | A | `PageCloseAsk.swift`, `PageCloseQuestion` → `cra_view.cc` |
| Page qui ne répond plus ; page plantée | partiel | Fenêtre et page de Chrome | oui | S | A | `cra-page-hang.patch` |
| Pop-ups bloqués : avis, et ouvrir | absent | Aucun avis de Cra ; l'icône de Chrome est dans sa barre, qui est cachée | oui | M | A | `BrowserManager+BlockedPopups.swift` |
| Pop-ups demandés par une page (connexion) | partiel | Fenêtre de Chrome, pas un Peek | oui | M | A | `MainWindowController+PageWindows.swift` |
| Certificat, cadenas, « Not Secure » | partiel | La pastille est dans le centre de contrôle ; pas dans l'adresse ni la fiche du certificat | oui | S | A | `CertificateWindow.swift` |
| Page Historique sans limite de temps | absent | Chromium efface après 90 jours | oui | S | A | `cra-history-no-expiry.patch` |
| La page mesure sa vraie largeur | absent | Des sites comme Discord croient les outils de développement ouverts | oui | S | A | `cra-page-window-bounds.patch` |
| Page d'accueil : recherche, sites, fonds, astuces | partiel | Ni la lumière à l'arrivée, ni dictée, ni fond du bureau | non | S | L | `Home.svelte` |
| Enregistrer la page (HTML, une seule page, PDF) | partiel | HTML par la fenêtre de Chrome ; PDF par Imprimer | oui | S | E | `PageCommands.swift` |
| Imprimer | fait | Aperçu de Chrome |  |  |  | `Shell+Perform.swift` |
| Outils de développement | partiel | Ceux de Chrome, ancrés sans la poignée ni les coins d'Arc | oui | S | J | `EmbeddedDevTools.swift` |
| Mode développeur par site, sa barre, ses captures | absent | Tout | oui | L | J | `DeveloperExtensionsPopover.swift`, `PaneToolbarView.swift` |
| En-têtes modifiés, avec leur bandeau | absent | Tout | oui | M | J | `BrowserHeadersService.swift`, `HeaderOverrideBanner.swift` |

## 6. Ce que les pages demandent au navigateur

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Notifications, position, caméra, micro : la question | fait | Dessinée par Cra |  |  |  | `permission_prompt.cc`, `chrome_ui_test` |
| Une question attend que son onglet soit devant | fait |  |  |  |  | `Shell+Permissions.swift` |
| Alertes et questions des pages | partiel | Dialogues de Chrome, non dessinés comme ceux d'Arc | oui | M | A | `PageDialogs.swift` |
| Connexion HTTP, FedCM, paiement, certificat client | partiel | Fenêtres de Chrome ; jamais essayées ici | oui | M | A | `Tests/web-features.tsv` |
| Enregistrer un mot de passe | partiel | Bulle de Chrome ; sa place n'est pas vérifiée, la barre dont elle dépend étant cachée | oui | M | A | `PasswordSavePrompts.swift` |
| Remplir un mot de passe | fait | Par Chromium |  |  |  | moteur |
| Menus, dates, couleurs, pipette, choix de fichiers | fait | Ceux de Chrome et du bureau |  |  |  | moteur |
| USB, série, HID, Bluetooth | partiel | Fenêtres de Chrome attachées à une barre cachée ; à essayer | oui | S | A | `g_popup_anchor` |
| Partager son écran ou un onglet | partiel | Fenêtre de Chrome (portail du bureau sous Wayland) ; pas les marques d'onglet partagé | oui | M | C | `TabSharing` |
| Clés de sécurité | fait | Fenêtre de Chrome ou de Windows Hello |  |  |  | moteur |
| Passkeys du trousseau iCloud, Touch ID | sans objet | Fonctions d'Apple |  |  |  | `PasskeyAccessService.swift` |
| Codes reçus par SMS remplis tout seuls | sans objet | Viennent de l'iPhone par macOS |  |  |  | `VerificationField.swift` |
| Cast | partiel | Fenêtre de Chrome ; à essayer sur un vrai appareil | oui | S | J | `cra-cast-dialog.patch` |
| Partager depuis une page (navigator.share) | partiel | Windows a son panneau ; Linux n'en a pas | oui | S | E | `SharingService.swift` |
| Plein écran et pointeur : l'avis | partiel | Celui de Chrome | oui | S | A | `ExclusiveAccessNotice` |
| Déposer un fichier dans une page | fait |  |  |  |  | moteur |
| Films protégés (Widevine) | partiel | Le module est là ; jamais essayé avec un vrai film | non | S | H | `widevine_test` |

## 7. Split View, Peek et Little Window

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Split : ajouter, fermer, tourner, grille, piles, focus au clavier | fait |  |  |  |  | `Shell+Split.swift`, `split_test` |
| Split : saisir un séparateur | partiel | 10 px au lieu de 18 | non | S | G | `Panes.svelte` |
| Split : image d'un onglet glissé, animation d'ouverture | partiel | La ligne suit le pointeur, pas la carte | non | S | G | `SplitPaneTransition.swift` |
| Split renommé : rouvrir le dernier volet utilisé | partiel | S'ouvre sur le premier | non | S | B | `Shell+Split.swift` |
| Peek : Maj-clic, liens d'autres sites, agrandir, fermer | fait |  |  |  |  | `Shell+Peek.swift`, `peek_test` |
| Peek : fermer en balayant | absent | Tout | oui | S | G | `PeekSwipe` |
| Peek : barre qui se cache | absent | Tout | non | S | G | `PeekChrome.swift` |
| Little Window : ouvrir, déplacer dans un espace, extensions | fait |  |  |  |  | `Little.svelte`, `little_test` |
| Little Window : profil du site | absent | Pas de pastille ni de choix de profil | oui | S | G | `LittleWindowController+Profile.swift` |
| Little Window : animation, balayage, barre qui se cache | absent | Tout | oui | S | G | `LittleToolbarView.swift` |
| Little Window : archivée après un temps | fait |  |  |  |  | `Shell+Little.swift` |

## 8. Espaces, profils, thèmes et synchro

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Créer, renommer, ranger, supprimer, exporter un espace | fait |  |  |  |  | `Shell+SpaceMenu.swift` |
| Glisser les espaces en bas de la barre | absent | Se rangent dans la Bibliothèque seulement | non | S | B | `SpacePagerView.swift` → `Sidebar.svelte` |
| Profils séparés, un par espace | fait |  |  |  |  | `profiles_test` |
| Éditeur de thème, grain, clair et sombre | partiel | Le panneau est opaque | non | S | G | `ThemeEditor.svelte` |
| Fenêtre translucide | absent | Le bureau ne se voit pas à travers (Mica ou Acrylic sous Windows ; flou de KDE) | oui | M | G | `SidebarBackdrop` |
| Verre liquide | sans objet | Matière de macOS 26 |  |  |  | `ArcGlassImage.swift` |
| Conteneurs (cookies séparés par onglet) | absent | Tout | oui | L | J | `TabContainer`, `ExtensionStore+Containers.swift` |
| Synchro par iCloud | sans objet | iCloud n'existe pas ici ; un dossier partagé la remplace |  |  |  | `CloudKitSyncTransport.swift` |
| Synchro par un dossier | partiel | Marche ; jamais essayée avec un vrai Mac, invisible de l'iPhone | non | S | H | `Shell+Sync.swift`, `sync_test` |
| Handoff | sans objet | Entre appareils Apple |  |  |  | `HandoffPublisher.swift` |

## 9. Bibliothèque et téléchargements

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Bouton de la Bibliothèque | en cours | Un clic en bas fait planter Cra | oui | S |  | `LibraryButton.svelte` |
| Téléchargements, archives, espaces | fait |  |  |  |  | `library_test` |
| Médias | en cours | L'essai n'avait pas été lancé | non | S |  | `media_test` |
| Boosts dans la Bibliothèque | en cours | L'essai n'avait pas été lancé | non | S |  | `boosts_test` |
| Easels | absent | Voir la partie 14 | non | L | K | `LibraryEaselGrid.swift` |
| Téléchargement : animation, vignette, glisser le fichier dehors | partiel | Icône du fichier seule ; rien ne se glisse vers le bureau | oui | M | E | `DownloadFlight.swift`, `DragPasteboardPromises.swift` |
| Téléchargement : renommer, annuler le nom | absent | Tout | non | S | E | `DownloadRenameCard.swift` |
| Noms de téléchargement remis au propre | sans objet | Fait par Apple Intelligence |  |  |  | `TidyDownloadsService.swift` |
| Captures d'écran récentes dans la liste | partiel | Dans Médias ; pas dans la liste au survol | non | S | E | `ScreenshotWatcher.swift` |
| Share Cra, carte de membre | absent | Tout | non | S | L | `MemberCardView.swift` |

## 10. Extensions

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Installer du Chrome Web Store, retirer, options | fait |  |  |  |  | `extensions_test`, `webstore_test` |
| Clic sur une extension, sa fenêtre | partiel | Fenêtre de Chrome ; pas les coins, l'accroche ni la taille gardée d'Arc | oui | M | F | `ExtensionPopupWindow.swift` |
| Épingler, ordre, pastille de nombre | fait |  |  |  |  | `extensions.cc` |
| Page Extensions des réglages | absent | Liste par profil, ajout d'un dossier ou d'un fichier .crx, options | oui | M | F | `ExtensionsPane.swift` |
| Raccourcis des extensions | partiel | Réglables par la page de Chrome ; l'ordre entre Cra et l'extension n'est pas celui du Mac | oui | S | F | `ExtensionCommands` |
| Panneaux latéraux d'extension | absent | Cra cache le panneau de Chrome | oui | M | F | `ExtensionSidePanel.swift`, `extension-side-panels.patch` |
| Anciennes extensions (Manifest V2, uBlock Origin) | absent | Tout | oui | M | F | `extensions-manifest-v2.patch` |
| Partager une extension entre profils | absent | Tout | oui | L | F | `ShareAcrossProfilesSheet.swift`, `extension-shared-storage.patch` |
| Accès aux sites | absent | Tout | oui | S | F | `ExtensionSiteAccess` |
| Programmes liés (1Password, etc.) | partiel | Dossiers propres à Chromium ; ceux de Chrome ne sont pas lus | oui | S | F | `NativeMessagingHosts.swift` |
| Extensions voient les bons onglets et la bonne fenêtre | partiel | Les patchs du Mac pour les onglets cachés n'ont pas été repris | oui | M | F | `cra-hidden-pages-tabs-query.patch`, `cra-tabs-shown-index.patch` |

## 11. Centre de contrôle, Boosts et vie privée

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Panneau du site : extensions, Boosts, pubs, PiP, données | fait |  |  |  |  | `SiteControls.svelte` |
| Panneau du site : partager, capturer | absent | Tout | non | S | E | `SiteControlCenter.swift` |
| Panneau du site : Developer Mode, Dark Website | absent | Tout | non | S | J | `SiteControlCenter.swift` |
| Panneau du site : More dans un Peek | partiel | Ouvre un onglet | non | S | G | `Shell+SiteControls.swift` |
| Boosts : couleurs, polices, zap, code | fait | Essai en cours par un autre agent |  |  |  | `Shell+Boosts.swift` |
| Blocage : Standard, Strict, listes, cookies, « My filters » | partiel | Pas de « Choose File… » ; la toute première seconde peut passer | non | S | G | `Shell+Blocking.swift`, `adblock_test` |
| HTTPS seulement | fait |  |  |  |  | `Shell+Settings.swift` |
| DNS sécurisé | absent | Tout | oui | S | A | `SecureDNSSetting.swift` |
| Protection contre l'empreinte | absent | Tout | oui | M | A | `fingerprinting-protection.patch` |
| Couper les appels de Chromium à Google | absent | Aucun des 14 patchs du Mac qui le font n'est appliqué ici, alors que le projet promet que rien ne sort. Ce que Chromium envoie encore n'a pas été mesuré | oui | M | A | `patches/ungoogled` → `apply-desktop.py` |
| Safe Browsing | partiel | Celui de Chromium, sans les réglages du Mac | oui | S | A | `safe-browsing-*.patch` |
| Statistiques et rapports d'arrêt, si on accepte | sans objet | Rien n'est envoyé ici ; à décider avant d'ajouter |  |  |  | `SharingService.swift` |

## 12. Vidéo, son et mémoire

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Picture in Picture automatique et ses boutons | partiel | Sous Wayland, le bureau place la fenêtre ; ni lancer, ni pincer, ni fenêtre couverte ; appels dans la fenêtre de Chrome | oui | M | C | `picture_controls.cc` |
| Lecteur : titre, pochette, pause, suivant, volume | absent | Rien ne dit quel onglet joue hors de sa ligne | oui | L | C | `NowPlaying.swift`, `NowPlayingTray.swift` → `Player.svelte`, `Shell+Player.swift`, `now_playing.cc` |
| Lecteur pendant un appel : micro, caméra | absent | Tout | oui | M | C | `PlayerCall` |
| Pause All Media | absent | Tout | oui | S | C | `PauseAllMedia.swift` |
| Couper le son d'un onglet | fait |  |  |  |  | `Shell+Menu.swift` |
| Vidéo plein écran dans son propre bureau | sans objet | Mission Control |  |  |  | `VideoSpaceWindow.swift` |
| Endormir les onglets inutilisés | absent | Seul « Unload Tab » à la main ; tout onglet ouvert reste en mémoire | oui | M | C | `TabSleepPolicy`, `PageLoading.swift` → `cra_view.cc` |
| Garder des sites éveillés | absent | Tout | non | S | C | `KeepActiveSitesView.swift` |
| Économie d'énergie | absent | Chromium la règle seul | oui | S | C | `PowerSource.swift` |
| Pages d'avance pour ouvrir plus vite | absent | Tout | oui | S | L | `SparePages.swift` |

## 13. Réglages

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Fenêtre des réglages | partiel | Un panneau sur la page, pas une fenêtre | non | S | L | `Settings.svelte` |
| Recherche, raccourcis, profils, moteurs, vie privée | fait |  |  |  |  | `settings_test`, `profile_settings_test` |
| Apparence : translucide, taille, couleurs, coins, marge | absent | Une quinzaine de lignes | oui | M | G | `DesignPages.swift` |
| Sites sombres, et sites gardés clairs | absent | Le clair et le sombre des sites se choisissent ; pas l'assombrissement des autres | oui | M | G | `DarkWebsitesSetting.swift`, `cra-adaptive-dark-mode.patch` |
| Aperçus (dossiers, agenda, mail, Notion, GitHub) | absent | Toute la page Previews | oui | L | I | `FavoritePreviewCard.swift` |
| Liens : ouvrir devant, applications, sites, Air Traffic Control | absent | Tout | non | M | D | `LinksPane.swift`, `LinkHandlersView.swift` |
| Onglets : ⌃Tab entre espaces, onglets non chargés | partiel | Ctrl+Tab a son réglage d'espace ; pas l'anneau entre espaces ni depuis une autre application | non | S | G | `TabsLinksPages.swift` |
| Barre d'adresse : édition sur place, suggestions, Reader | absent | Tout | non | S | D | `TabsLinksPages.swift` |
| Système : mémoire, énergie, sons | absent | Tout | non | S | C | `SystemPages.swift` |
| Traduction, langue | partiel | Langues et correcteur oui ; traduction non | oui | M | J | `TranslatePopover.swift` |
| Mises à jour et canal | absent | Tout | non | S | H | `SystemPages.swift` |
| Mesure des performances | absent | Tout | non | M | L | `PerformancePane.swift` |
| Retour haptique du pavé tactile | sans objet | Pavés tactiles d'Apple |  |  |  | `SidebarModel.swift` |
| Moteur de Safari par site | sans objet | WebKit d'Apple |  |  |  | `SiteEnginesView.swift` |

## 14. Captures, Easels, lecture, agents et IA

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Capturer une partie de la page | absent | Tout | oui | L | E | `CaptureOverlay.swift`, `CaptureEditor.swift` → `Capture.svelte`, `capture.cc` |
| Capturer toute la page, en portrait | absent | Tout | oui | M | E | `PageCapture.swift`, `PortraitCapturePopover.swift` |
| Capturer une image, une fenêtre | absent | Tout | oui | S | E | `ScreenshotPick` |
| Partager une page, un dossier, un split | absent | Tout | non | M | E | `FolderShareLink`, `SharingService.swift` |
| Easels : dessiner, coller, page vivante | absent | Un plan existe | oui | L | K | `UI/Easel`, `docs/desktop-easels-plan.md` |
| Lecteur de texte (Reader) | absent | Tout | oui | L | J | `ReaderOverlayView.swift`, `BrowserManager+Reader.swift` |
| Traduire une page | partiel | Seulement ce que propose Chromium, sans bouton : sa bulle est dans la barre cachée | oui | L | J | `TranslatePopover.swift`, `translate-ui.patch` |
| Être prévenu quand une page change | absent | Tout | oui | M | J | `PageWatchService.swift` |
| Installer un site comme application | absent | Tout | oui | L | J | `InstallPageAsApp.swift`, `ChromeAppController.swift` |
| Prochaine réunion, Join Meeting | absent | Tout | oui | M | I | `LiveCalendarClient.swift` |
| Agents : MCP, contrôle des pages, marques | absent | Tout | oui | L | L | `Services/MCP*.swift`, `AgentsPane.swift` |
| Rangement, titres, résumés, questions sur la page | sans objet | Apple Intelligence ; le projet n'accepte pas d'IA en ligne |  |  |  | `MaxPane.swift` |
| AppleScript, Événements Apple | sans objet | Automatisation de macOS |  |  |  | `AppleScripting.swift` |

## 15. À la place d'une chose du Mac (Windows et Linux)

| Sur Mac | État | Ce qui manque | C++ | Taille | Lot | Où |
|---|---|---|---|---|---|---|
| Mises à jour automatiques (Sparkle) | absent | Rien ne prévient : ni les corrections de sécurité ni les versions. Windows : relancer l'installeur ; Linux : paquets ou avis | non | L | H | `SoftwareUpdater.swift` → nouveau `Updates.swift` |
| Notifications du système | partiel | Celles de Chromium ; celle de Windows, une fois Cra fermé, n'a pas été essayée | oui | S | H | `SystemNotificationCenter.swift`, `registration.py` |
| Touches de lecture du clavier, panneau de lecture du système | partiel | Chromium parle à Windows et à MPRIS ; jamais essayé, et le nom affiché peut être Chromium | oui | S | C | `NowPlaying.swift` |
| Liste de la barre des tâches (menu du Dock) | partiel | Linux : New Window et Incognito. Windows : celle de Chromium, à vérifier ; ni Little Window ni espaces | oui | S | H | `cra.desktop` |
| Avancée et pastille sur l'icône | partiel | Chromium le fait sous Windows ; à vérifier sous Linux | oui | S | H | `cra-download-dock-badge.patch` |
| Clair ou sombre du système | partiel | Suivi au travers de Chromium ; à essayer sous GNOME, KDE et Windows | non | S | H | `palette.ts` |
| Navigateur par défaut | partiel | Marche ; Windows ouvre ses réglages. Pas de commande | non | S | H | `default_browser.cc`, `registration.py` |
| Raccourci global | absent | RegisterHotKey sous Windows, portail GlobalShortcuts sous Linux | oui | M | H | `GlobalHotkey.swift` |
| Imprimer | fait | Aperçu de Chrome, imprimantes du système |  |  |  | moteur |
| Choix de l'écran à partager | partiel | Portail sous Wayland ; à essayer | oui | S | C | moteur |
| Correcteur d'orthographe | partiel | Réglable par profil ; les dictionnaires viennent des serveurs de Google, à regarder avec la vie privée | oui | S | A | `SpellCheckSetting.swift` |
| Clavier chinois, japonais, coréen | partiel | Par Chromium dans les pages ; jamais essayé dans la barre de commande | non | S | H | `BarField.svelte` |
| Écrans à 125 %, 150 %, 200 % | partiel | L'interface suit ; les bords et images n'ont pas été contrôlés à chaque échelle | non | S | H | `App.svelte` |
| Plusieurs écrans, échelles différentes | partiel | Places gardées sauf sous Wayland ; débranchement non essayé | oui | S | H | `cra_view.cc` |
| Pavé tactile | absent | Aucun geste dans l'interface | non | M | B | `Sidebar.svelte` |
| Écran tactile | absent | Rien pour l'appui long ni pour glisser un onglet au doigt | non | M | L | `TabRow.svelte` |
| Fenêtres côte à côte de Windows (Snap) | en cours | Le menu du bouton Agrandir ne sort pas ; suit les boutons de fenêtre | oui | S |  | `browser_frame_view_win.cc` |
| Lecteurs d'écran (Narrateur, Orca) | partiel | Les boutons ont un nom ; les avis ne sont pas lus, rien n'a été essayé | non | M | L | `desktop/ui/src` |
| Mouvements réduits du système | partiel | Suivi par une partie des écrans | non | S | L | `motion.ts` |
| Trousseau (GNOME, KDE, Windows) | partiel | GNOME essayé ; KDE jamais | non | S | H | `Credentials.swift` |
| Installeur signé, paquets, magasins | partiel | L'installeur de Windows n'est pas signé : SmartScreen prévient | non | M | H | `cra.nsi`, `package-linux-distros.sh` |
| Textes de Chromium | partiel | Ses fenêtres disent encore « Chromium » | oui | S | H | `rebrand_strings.py` |

## Dans quel ordre

Trois temps, quatre lots à la fois. Dans un même temps, chaque lot a ses fichiers. Six fichiers servent à tous : `Shell.swift`, `host.ts`, `cra_view.cc`,
`DesktopSettings.swift`, `BUILD.gn` et `apply-desktop.py`. On n'y ajoute que ses propres lignes, dans un commit à part, vite fusionné ; le reste va dans un
fichier neuf. Le moteur est long à compiler : regrouper le C++ d'un temps en une ou deux compilations. Les lignes « en cours » passent d'abord.

### Premier temps : ce qu'une personne venue d'Arc cherche dans la première heure

#### Lot A : Pages et vie privée (29 lignes)

Le clic droit d'Arc, les pop-ups bloqués, « Quitter le site ? », la recherche dans la page, l'adresse d'un lien survolé, les patchs utiles du Mac et la fin des appels à Google. Commencer par `blink-xr-camera-update-uaf` (faille de sécurité), à vérifier dans la version de Chromium utilisée ici.

- **Lignes** : Quitter : question, téléchargements en cours ; Lien dans une page : ouvrir en onglet, split, Little Window, fenêtre, privé ; Image : chercher avec son moteur, Capture Image… ; Texte choisi : Search … for au-dessus de Copy ; Page : Translate, View Source, Inspect ; Précédent et Suivant, appui long : l'historique de l'onglet ; Demander avant d'ouvrir une application (mailto, Zoom) ; Adresse d'un lien survolé ; Chercher dans la page ; Zoom, avec son avis ; Balayer à deux doigts pour revenir ; Précédent, sur un onglet ouvert par un lien : le ferme et revient ; « Quitter le site ? » en fermant un onglet, un Peek, en quittant ; Page qui ne répond plus ; page plantée ; Pop-ups bloqués : avis, et ouvrir ; Pop-ups demandés par une page (connexion) ; Certificat, cadenas, « Not Secure » ; Page Historique sans limite de temps ; La page mesure sa vraie largeur ; Alertes et questions des pages ; Connexion HTTP, FedCM, paiement, certificat client ; Enregistrer un mot de passe ; USB, série, HID, Bluetooth ; Plein écran et pointeur : l'avis ; DNS sécurisé ; Protection contre l'empreinte ; Couper les appels de Chromium à Google ; Safe Browsing ; Correcteur d'orthographe.
- **Commandes** : `useSelectionForFind`, `jumpToSelection`.
- **À suivre sur Mac** : `engine/chromium/cra/bridge.mm` (1700 à 1850), `PageCloseAsk.swift`, `BrowserManager+BlockedPopups.swift`, `ChromiumDialogs.swift`, `LinkPreview*`.
- **Fichiers touchés** : nouveaux `cra_desktop/page_menu.cc`, `page_questions.cc`, `Shell+Page.swift`, `LinkPreview.svelte` ; `apply-desktop.py`, `cra_view.cc`.
- **Essais** : `chrome_ui_test` (menu, pop-up, fermeture, recherche) ; nouveau `page_menu_test` ; un essai réseau qui compte les appels vers Google au repos.

#### Lot B : Barre latérale à la main (25 lignes)

Choisir plusieurs onglets, balayer entre les espaces, déposer un lien, sortir un onglet, menus complets, cartes de groupe, bulles.

- **Lignes** : Choisir plusieurs onglets (⌘-clic, ⇧-clic) ; Balayer à deux doigts pour changer d'espace ; Boutons de souris pour changer d'espace ; Balayer jusqu'à la Bibliothèque ou au nouvel espace ; Déposer un lien, un texte ou un fichier dans la barre ; Sortir un onglet dans sa propre fenêtre en le glissant ; Glisser un onglet vers une autre fenêtre ; ⌥-clic : ouvrir à côté ; ⌥-glisser : copier ; Favori : clic du milieu, double-clic, ⌘-clic ; Double-clic sur le vide : nouvel onglet ; sur un nom : renommer ; Carte au survol d'un onglet (titre, adresse, mémoire) ; Bulles d'aide d'Arc, avec le raccourci ; Bouton « aller à l'onglet ouvert » quand la liste défile ; Cartes de dossier (groupes façon Dia) ; Annuler « Clear Today » ; Onglet : New Folder with Tab, Move to Folder, New Space… ; Onglet : Archive Tabs Above ; Onglet épinglé : Edit Pinned URL… ; Onglet : couleur, New Group with Tab, Move to Group ; Plusieurs onglets choisis ; Dossier ; Split ; Split renommé : rouvrir le dernier volet utilisé ; Glisser les espaces en bas de la barre ; Pavé tactile.
- **Commandes** : `newGroupWithTab`.
- **À suivre sur Mac** : `SidebarMenus.swift`, `SidebarWheel.swift`, `SpaceListView+Drop.swift`, `TabHoverCardController.swift`, `SidebarRowPicks`, `PickedTabsMenu`.
- **Fichiers touchés** : `Sidebar.svelte`, `TabRow.svelte`, `SplitRow.svelte`, `menus.ts`, `drop.ts`, `Shell+Menu.swift` ; nouveau `Shell+Picks.swift` ; `cra_view.cc` pour sortir un onglet.
- **Essais** : essais de l'interface pour chaque geste et menu ; `browser_test` (choix, glisser) ; `windows_test` (onglet sorti) ; `shell_test`.

#### Lot C : Son, lecteur et mémoire (13 lignes)

Lecteur en bas de la barre, touches de lecture, pause générale, onglets qui s'endorment, marques de partage, PiP.

- **Lignes** : Haut-parleur, muet, onglet non lu, point d'enregistrement ; Lecteur en bas de la barre ; Partager son écran ou un onglet ; Picture in Picture automatique et ses boutons ; Lecteur : titre, pochette, pause, suivant, volume ; Lecteur pendant un appel : micro, caméra ; Pause All Media ; Endormir les onglets inutilisés ; Garder des sites éveillés ; Économie d'énergie ; Système : mémoire, énergie, sons ; Touches de lecture du clavier, panneau de lecture du système ; Choix de l'écran à partager.
- **Commandes** : `pauseAllMedia`.
- **À suivre sur Mac** : `NowPlaying.swift`, `NowPlayingTray.swift`, `PlayerCall`, `PauseAllMedia.swift`, `TabSleepPolicy`, `PageLoading.swift`.
- **Fichiers touchés** : nouveaux `Player.svelte`, `Shell+Player.swift`, `Shell+Sleep.swift`, `cra_desktop/now_playing.cc` ; `picture_controls.cc` ; `Sidebar.svelte` (une ligne).
- **Essais** : nouveaux `player_test` et `sleep_test`, avec `tone.mp4` ; tests CraCore du lecteur et du sommeil, déjà écrits.

#### Lot D : Commandes, adresse et liens (17 lignes)

Le menu de Cra, les commandes manquantes, Air Traffic Control, la barre de chargement, l'édition de l'adresse sur place.

- **Lignes** : Rouvrir les fenêtres et onglets au démarrage ; Menu de l'application (Fichier, Édition, Présentation, Espaces, Onglets, Archive, Extensions, Fenêtre, Aide) ; Aide ▸ Essential Keyboard Shortcuts ; Fenêtre ▸ Stay On Top ; Recharger, appui long : vider le cache… ; 35 commandes du Mac ; Edit Theme, Rename Space, Delete Space, Mute Tab par la barre ; Paste and Go ; Copy URL as Quote ; Copy URL : ligne choisie dans la barre, ou plusieurs onglets ; Quick Actions (mots-clés à soi) ; New ChatGPT Message ; Air Traffic Control : tel site dans tel espace ; Modifier l'adresse sur place, avec suggestions ; Barre de chargement ; Liens : ouvrir devant, applications, sites, Air Traffic Control ; Barre d'adresse : édition sur place, suggestions, Reader.
- **Commandes** : `newChatGPTMessage`, `copyURLQuote`, `pasteAndGo`, `editTheme`, `renameSpace`, `deleteSpace`, `muteTab`, `resetSpaceTabs`, `stayOnTop`, `quickActions`, `setDefaultBrowser`, `essentialShortcuts`.
- **À suivre sur Mac** : `KeyBindings.swift`, `AppDelegate.buildMenus`, `AirTrafficControlView.swift`, `LinksPane.swift`, `QuickActionsView.swift`, `SidebarAddressEdit`.
- **Fichiers touchés** : `Shell+Perform.swift`, `Shell+Bar.swift`, `PaneBar.svelte`, `Panes.svelte` ; nouveaux `AppMenu.svelte`, `Shell+Routes.swift`, `Routes.svelte`.
- **Essais** : `shell_test` (chaque commande fait quelque chose), `search_test`, `settings_test` (une règle envoie un site dans son espace).

### Deuxième temps

#### Lot E : Captures, partage, fichiers (12 lignes)

Capturer une partie, toute la page, en portrait ; partager ; glisser et renommer un téléchargement.

- **Lignes** : Onglet : Share… ; Téléchargement ; Enregistrer la page (HTML, une seule page, PDF) ; Partager depuis une page (navigator.share) ; Téléchargement : animation, vignette, glisser le fichier dehors ; Téléchargement : renommer, annuler le nom ; Captures d'écran récentes dans la liste ; Panneau du site : partager, capturer ; Capturer une partie de la page ; Capturer toute la page, en portrait ; Capturer une image, une fenêtre ; Partager une page, un dossier, un split.
- **Commandes** : `share`, `capturePage`, `captureFullPage`, `capturePortrait`.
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

#### Lot H : Installation et système (22 lignes)

Mises à jour, notifications, raccourci global, liste de la barre des tâches, essais sur de vrais postes.

- **Lignes** : À propos de Cra, version copiée d'un clic ; Aide ▸ Dépannage (données, infos, diagnostics) ; Premier lancement : animation, import, favoris, thème ; Import d'Arc, Dia, Chrome, Edge, Firefox ; Un raccourci sur les autres claviers (AZERTY…) ; Raccourci Little Window depuis une autre application ; Films protégés (Widevine) ; Synchro par un dossier ; Mises à jour et canal ; Mises à jour automatiques (Sparkle) ; Notifications du système ; Liste de la barre des tâches (menu du Dock) ; Avancée et pastille sur l'icône ; Clair ou sombre du système ; Navigateur par défaut ; Raccourci global ; Clavier chinois, japonais, coréen ; Écrans à 125 %, 150 %, 200 % ; Plusieurs écrans, échelles différentes ; Trousseau (GNOME, KDE, Windows) ; Installeur signé, paquets, magasins ; Textes de Chromium.
- **Commandes** : `rebuildArcProfiles`, `checkForUpdates`, `revealData`, `copyAppInfo`.
- **À suivre sur Mac** : `SoftwareUpdater.swift`, `UpdateBanner.swift`, `GlobalHotkey.swift`, `SystemNotificationCenter.swift`, `SystemPages.swift`.
- **Fichiers touchés** : `desktop/linux`, `desktop/windows`, `scripts/package-*` ; nouveaux `Updates.swift`, `Update.svelte`, `cra_desktop/global_keys.cc`, `taskbar.cc`.
- **Essais** : `installer_test`, `package_test`, nouveau `update_test` (fausse version servie en local) ; une liste à cocher sur Windows 11, GNOME et KDE.

### Troisième temps

#### Lot I : Aperçus et services (5 lignes)

Favoris qui montrent agenda, courrier et pull requests, dossiers au survol, prochaine réunion.

- **Lignes** : Pastille de messages non lus sur un favori ; Aperçu d'un dossier au survol ; Dossiers dynamiques (GitHub, Jira, RSS…) ; Aperçus (dossiers, agenda, mail, Notion, GitHub) ; Prochaine réunion, Join Meeting.
- **Commandes** : `joinNextMeeting`.
- **À suivre sur Mac** : `FavoritePreviewCard.swift`, `FolderPreview.swift`, `LiveCalendarClient.swift`, `OutlookClient.swift`.
- **Fichiers touchés** : nouveaux `Preview.svelte`, `Shell+Previews.swift` ; `fetch.cc`, `Shell+LiveFolders.swift`.
- **Essais** : tests CraCore des aperçus, déjà écrits ; nouveau `previews_test` sur de fausses pages ; `livefolders_test`.

#### Lot J : Lire et développer (14 lignes)

Reader, traduction, Notify Me, sites en applications, conteneurs, mode développeur.

- **Lignes** : Onglet : Cast…, Notify Me… ; Onglet : Move to Container ; Espace ; Outils de développement ; Mode développeur par site, sa barre, ses captures ; En-têtes modifiés, avec leur bandeau ; Cast ; Conteneurs (cookies séparés par onglet) ; Panneau du site : Developer Mode, Dark Website ; Traduction, langue ; Lecteur de texte (Reader) ; Traduire une page ; Être prévenu quand une page change ; Installer un site comme application.
- **Commandes** : `installApp`, `notifyMe`, `readerMode`, `toggleDeveloperMode`.
- **À suivre sur Mac** : `ReaderOverlayView.swift`, `BrowserManager+Translation.swift`, `PageWatchService.swift`, `InstallPageAsApp.swift`, `DeveloperExtensionsPopover.swift`.
- **Fichiers touchés** : nouveaux `Reader.svelte`, `Shell+Reader.swift`, `Shell+Watch.swift`, `Developer.svelte`, `cra_desktop/web_apps.cc`.
- **Essais** : un essai par fonction, sur des pages servies en local.

#### Lot K : Easels (4 lignes)

La toile, ses fichiers, sa page dans la Bibliothèque.

- **Lignes** : Bouton + ; Bibliothèque : archives, espaces, Boosts, médias ; Easels ; Easels : dessiner, coller, page vivante.
- **Commandes** : `newEasel`, `viewEasels`.
- **À suivre sur Mac** : `UI/Easel`, `docs/desktop-easels-plan.md`.
- **Fichiers touchés** : nouveaux `Easel.svelte`, `Shell+Easels.swift`, `DesktopEasels.swift` ; `Library.svelte`.
- **Essais** : tests CraCore de l'éditeur ; nouveau `easel_test`.

#### Lot L : Agents et finitions (11 lignes)

MCP, carte de membre, icône au choix, accessibilité, écran tactile, performances.

- **Lignes** : Lueur qui monte au lancement ; Choisir l'icône de Cra ; Page d'accueil : recherche, sites, fonds, astuces ; Share Cra, carte de membre ; Pages d'avance pour ouvrir plus vite ; Fenêtre des réglages ; Mesure des performances ; Agents : MCP, contrôle des pages, marques ; Écran tactile ; Lecteurs d'écran (Narrateur, Orca) ; Mouvements réduits du système.
- **Commandes** : `shareCra`, `connectAgent`.
- **À suivre sur Mac** : `Services/MCP*.swift`, `AgentsPane.swift`, `MemberCardView.swift`, `AppIconPicker.swift`.
- **Fichiers touchés** : nouveaux `Shell+Agents.swift`, `Agents.svelte`, `cra_desktop/agents.cc` ; `Home.svelte`, `motion.ts`.
- **Essais** : tests CraCore de MCP, déjà écrits ; nouveau `agents_test` ; un essai avec Orca et Narrateur.

## Annexe A : les commandes

Celles de `KeyBindings.swift`. Une commande absente n'est ni proposée ni prise au clavier : la touche va à la page.

- **fait** (100) : `newTab`, `newWindow`, `newBlankWindow`, `newIncognitoWindow`, `newLittleWindow`, `reopenClosedTab`, `editURL`, `newFolder`, `newSpace`, `newProfile`, `newBoost`, `closeWindow`, `closeTab`, `savePageAs`, `print`, `copyURL`, `copyURLMarkdown`, `find`, `findNext`, `findPrevious`, `toggleSidebar`, `toggleToolbar`, `appearanceAutomatic`, `appearanceLight`, `appearanceDark`, `collapsePinned`, `stop`, `exit`, `reload`, `hardReload`, `clearCache`, `clearCookies`, `clearSiteData`, `openPasswords`, `resetZoom`, `zoomIn`, `zoomOut`, `viewSource`, `devTools`, `inspectElement`, `jsConsole`, `cast`, `taskManager`, `pictureInPicture`, `addSplitView`, `addRightSplit`, `addBottomSplit`, `closeSplitPane`, `separateFromSplit`, `expandSplitPane`, `flipSplitOrientation`, `nextSplitPane`, `previousSplitPane`, `focusPaneLeft`, `focusPaneRight`, `focusPaneUp`, `focusPaneDown`, `nextSpace`, `previousSpace`, `changeProfile`, `manageSpaces`, `pinTab`, `nextTab`, `previousTab`, `revealTab`, `recentTab`, `recentTabBackward`, `recentTabAllSpaces`, `recentTabAllSpacesBackward`, `clearToday`, `favoriteTab`, `renameTab`, `duplicateTab`, `openTabInLittleWindow`, `newTabInGroup`, `resetTab`, `unloadTab`, `collapseAllFolders`, `expandAllFolders`, `manageExtensions`, `openExtensions`, `goBack`, `goForward`, `viewArchive`, `showArchive`, `clearArchive`, `openLibrary`, `viewDownloads`, `viewBoosts`, `viewMedia`, `promoteLittleWindow`, `littleWindowOpenInMenu`, `closeLittleWindows`, `settings`, `importData`, `clearBrowsingData`, `languageSettings`, `releaseNotes`, `replacePinWithCurrent`, `newDocument`.
- **absent** (35) : `newEasel`, `share`, `capturePage`, `newChatGPTMessage`, `captureFullPage`, `capturePortrait`, `installApp`, `notifyMe`, `copyURLQuote`, `pasteAndGo`, `useSelectionForFind`, `jumpToSelection`, `toggleDarkWebsites`, `toggleDarkWebsiteForSite`, `readerMode`, `toggleDeveloperMode`, `editTheme`, `renameSpace`, `deleteSpace`, `joinNextMeeting`, `newGroupWithTab`, `muteTab`, `pauseAllMedia`, `resetSpaceTabs`, `viewEasels`, `stayOnTop`, `quickActions`, `shareCra`, `setDefaultBrowser`, `connectAgent`, `rebuildArcProfiles`, `checkForUpdates`, `essentialShortcuts`, `revealData`, `copyAppInfo`.
- **sans objet** (1) : `allowAppleEventsJavaScript`.

Les suites numérotées (`splitPane1`…, `item1` à `item9`, `space1`…, `moveTabToSpace1`…) et celles des dossiers dynamiques sont faites.

## Annexe B : les réglages enregistrés

Les champs d'`AppSettings`. Le fichier garde ceux qui n'ont pas d'effet ici, pour la synchro avec un Mac. « Interne » : une
marque de migration ou un ancien champ, sans ligne dans les réglages.

- **fait** (76) : `searchEngine`, `customSearchEngines`, `newTabsAtTop`, `newFoldersAtTop`, `newTabButtonAtTop`, `showToolbar`, `toolbarShowsFullURL`, `memberName`, `peekClosesOnBack`, `hasSeenImportPrompt`, `introPlayed`, `peekLinksToOtherSites`, `peekInEveryTab`, `peekExpandInSourceTab`, `peekOnShiftClick`, `littleWindowOnOptionCommandClick`, `splitMorePanes`, `splitGrid`, `splitStacks`, `splitMiddleClickAddsPane`, `groupCommandClickedLinks`, `optionShiftClickOpensTabInGroup`, `linksStayInPinnedFolders`, `folderCards`, `recentTabsInCurrentSpace`, `backgroundTabsBelowCurrent`, `autoPictureInPicture`, `autoPictureInPictureOnSpaceSwitch`, `autoPictureInPictureSites`, `adAwayEnabled`, `anudeepEnabled`, `customBlocklists`, `disabledCustomBlocklists`, `strictListsVersion`, `personalBlockFilters`, `pausedFilterHosts`, `personalFiltersEnabled`, `warnBeforeQuitting`, `autoArchiveToast`, `httpsOnly`, `websiteAppearance`, `mediaLibraryEnabled`, `mediaFolders`, `mediaHidden`, `littleWindowArchiveAfter`, `restoreWindows`, `startOnNewTab`, `newTabOpens`, `newTabPageAddress`, `homeHiddenSites`, `homePage`, `blockCookieBanners`, `boostsEnabled`, `searchSuggestions`, `commandBarCurrentSpaceOnly`, `commandBarRecentRows`, `commandBarRows`, `followSidebarOrderOnClose`, `sidebarCloseDirection`, `reuseExistingTabs`, `reopenClosedTabCurrentSpaceOnly`, `reopenClosedTabKeepsSelection`, `resetPinnedTabsOnLaunch`, `loadPinnedTabsOnLaunch`, `renamedPinnedTabsShowPage`, `showLoadedTabsInClosedFolders`, `showSpaceHeader`, `showSpaceHeaderOnSingleSpace`, `sharedFavorites`, `floatingSidebarOutline`, `favoritesPerRow`, `stretchLastFavoritesRow`, `revealHiddenSidebarAtOnce`, `libraryClickBesideCloses`, `newDocumentApps`, `profileAutoArchive`.
- **partiel** (3) : `linkRoutes`, `moreFolderIcons`, `downloadLocations`.
- **absent** (80) : `autoHideToolbar`, `revealToolbarAtOnce`, `autoHideLittleWindowToolbar`, `autoHidePeekToolbar`, `developerHosts`, `disabledDefaultDeveloperHosts`, `ignoreCacheHosts`, `sidePanelHeaderAbove`, `extensionPopupsAttachedToIcon`, `defaultLinkDestination`, `appLinks`, `littleWindowShortcutEverywhere`, `openLinksInForeground`, `tabColors`, `siteIconsOnFolders`, `recentGroupColors`, `switchTabsFromBehind`, `tabSwitcherRingsAcrossSpaces`, `tabHoverCard`, `folderPreviews`, `favoriteBadgeOffHosts`, `swipeBetweenSpaces`, `powerSavingMode`, `powerSavingOnBatteryOnly`, `powerSavingLowBatteryOnly`, `tabSleepTimerEnabled`, `tabSleepAfter`, `tabSleepOnMemoryPressure`, `translateWithGoogle`, `keepActiveSites`, `fingerprintingProtection`, `soundEffects`, `tabContainersEnabled`, `shareThemeWithWebsites`, `pageTopWindowDrag`, `favoritePreviews`, `recentPagesPreviews`, `outlookMailPreviews`, `outlookCalendarPreviews`, `notionCalendarPreviews`, `pullRequestPreviews`, `favoriteLogoOutline`, `liveCalendar`, `calendarHoverPreview`, `calendarTimeToNextMeeting`, `calendarMeetingLink`, `fadeUnloadedPinnedTabs`, `fadeUnloadedTodayTabs`, `fadeUnloadedFavorites`, `commandBarSiteColor`, `editAddressInPlace`, `suggestionsUnderToolbarAddress`, `showReaderButton`, `edgeToEdgeContent`, `edgeToEdgeRoundedCorners`, `pageMargin`, `darkenWebsites`, `lightWebsites`, `adaptiveDarkSites`, `translucentSidebar`, `selectedTabGlow`, `sidebarFollowsPage`, `nowPlayingTint`, `nowPlayingStyle`, `sidebarPlayer`, `sidebarDensity`, `tabTextSize`, `cornerRoundness`, `narrowSidebar`, `tabSize`, `readerFont`, `readerTextSize`, `readerWidth`, `readerTheme`, `sidebarSide`, `perfRecording`, `perfHidesSiteNames`, `chatGPTInCommandBar`, `notifyMe`, `askedToStar`.
- **interne** (10) : `autoArchiveDays`, `newTabButtonDefaultMigrated`, `showStatusBar`, `toolbarDefaultMigrated`, `littleWindowOnOptionCommandClickDefaultMigrated`, `splitStacksDefaultMigrated`, `backgroundTabsBelowCurrentDefaultMigrated`, `warnBeforeQuittingDefaultMigrated`, `autoArchiveEnabled`, `commandBarScopeMigrated`.
- **sans objet** (25) : `chromeEngine`, `fullscreenVideosOwnSpace`, `hapticFeedbackOnReorder`, `hapticFeedbackOnSpaceSwipe`, `keepInMenuBar`, `allowAppleEventsJavaScript`, `liquidGlassCommandBar`, `liquidGlassSidebarControls`, `glassStyle`, `sidebarGlassActiveOnly`, `sidebarGlassMonochromeTint`, `sidebarGlassOpacity`, `tidyTabs`, `tidyTabTitles`, `tidyDownloads`, `tidyGroupNames`, `groupAutoColor`, `groupEmoji`, `fiveSecondPreviews`, `askOnPage`, `instantLinks`, `sendAnonymousData`, `shareUsageStats`, `crashReports`, `askedToShare`.

## Annexe C : les patchs du moteur

Aucun patch de `engine/chromium/patches` n'est appliqué tel quel sous Windows et Linux ; `apply-desktop.py` en refait quelques-uns.

- **refait** (6) : `cra-boost-tint`, `cra-content-blocking`, `cra-extension-install-prompt`, `extension-popup-no-popout-wait`, `extension-install-ui-null-tab`, `cra-permissions`.
- **à reprendre, lot A** (26) : `blink-xr-camera-update-uaf`, `blocked-popups`, `cra-close-without-asking`, `cra-demand-content-filter`, `cra-exclusive-access-notice`, `cra-fedcm-dialog`, `cra-find-bar-hosted-page`, `cra-history-no-expiry`, `cra-keys`, `cra-link-handlers`, `cra-links`, `cra-native-page-dialogs`, `cra-page-dialogs`, `cra-page-hang`, `cra-page-menu`, `cra-page-window-bounds`, `cra-password-save-prompt`, `cra-payments-window`, `cra-session-cookies`, `fingerprinting-protection`, `safe-browsing-launch-update`, `safe-browsing-update-interval`, `cra-prefs`, `settings-cra-owns`, `settings-like-arc`, `settings-no-on-startup`.
- **à reprendre, lot C** (3) : `auto-pip-tab-hidden`, `page-live-connections`, `cra-pip-session-gone`.
- **à reprendre, lot E** (3) : `cra-downloads`, `cra-download-tabs`, `cra-download-started-animation`.
- **à reprendre, lot F** (18) : `cra-extension-dialogs-parent`, `cra-extension-page-chooser`, `cra-extension-popup-window`, `cra-hidden-pages-tabs-query`, `cra-shown-pages-tabs-discard`, `cra-tabs-shown-index`, `extension-managed-by-cra`, `extension-profiles`, `extension-reload-location`, `extensions-action-updates`, `extension-shared-remove-hint`, `extension-shared-storage`, `extension-side-panels`, `extensions-manifest-v2`, `extension-store-copies-install-type`, `extension-tab-activate`, `extension-window-focus`, `webstore-installer-own-install`.
- **à reprendre, lot G** (4) : `cra-adaptive-dark-mode`, `cra-dark-site-own-theme`, `cra-dark-websites-background-threshold`, `cra-fullscreen-status`.
- **à reprendre, lot J** (5) : `cra-cast-dialog`, `cra-devtools`, `cra-web-app-folder`, `speech-on-device`, `translate-ui`.
- **à reprendre, lot A, dossier `ungoogled`** (14) : `0003-disable-autofill-download-manager`, `0021-disable-rlz`, `disable-dial-repeating-discovery`, `disable-domain-reliability`, `disable-fetching-field-trials`, `disable-fonts-googleapis-references`, `disable-intranet-redirect-detector`, `disable-mei-preload`, `disable-network-time-tracker`, `disable-profile-avatar-downloading`, `disable-untraceable-urls`, `disable-webrtc-log-uploader`, `safe_browsing-disable-incident-reporting`, `safe_browsing-disable-reporting-of-safebrowsing-over`.
- **à trier** (22), corrections de pannes ou de fenêtres cachées propres à la façon dont le Mac montre les pages : `cra-about-no-update-check`, `cra-accessibility-selection-no-node`, `cra-browser-element-checks`, `cra-dialog-closed-frame-gone`, `cra-dialog-dismissal-detached-contents`, `cra-feature-observer-after-performance-manager`, `cra-file-picker-window`, `cra-hidden-filter-helper`, `cra-hosted-pages`, `cra-input-unreadable-events`, `cra-locale`, `cra-page-enable-detached-host`, `cra-page-host-tab-strip`, `cra-paint-holding`, `cra-permission-tabs`, `cra-private-content-filter`, `cra-relaunch`, `cra-returning-page-loads-fresh`, `cra-service-worker-bfcache-evict`, `page-activate`, `renderer-startup-reused-process`, `tab-group-sync-closed-window`.
- **sans objet** (15) : `cra-adopted-page-draws`, `cra-alerts-helper-launch`, `cra-allocator-zone-fallback`, `cra-file-stream-unguard-on-delete`, `cra-helper-framework-gone`, `cra-notifications-modern-client`, `cra-page-compositor`, `cra-secure-input-field-blur`, `cra-test-pasteboard`, `cra-webauthn-icloud-keychain-window`, `keychain-service-name`, `secure-input-active-app`, `webauthn-keychain-access-group`, `context-menu-embedded-view`, `cra-download-dock-badge`.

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

- **fait** (15) : `notification permission`, `location permission`, `camera and microphone permission`, `MIDI permission`, `window management permission`, `permission waits for its tab`, `select menu`, `date picker`, `print preview`, `HTML-only page export`, `security key dialog`, `extension popup from the extension`, `extension options from its popup`, `file drop`, `page canvas before the first frame`.
- **partiel** (22) : `page notification after Allow`, `HTTP sign-in`, `password save`, `USB chooser`, `HID chooser`, `serial chooser`, `Bluetooth chooser`, `screen share picker`, `tab share prompt`, `payment sheet`, `passkey from an extension`, `client certificate`, `share picker`, `Cast dialog`, `FedCM sign-in`, `external app link`, `downloads`, `translate`, `infobars`, `extension dialogs`, `extension popup the extension sets`, `full screen and pointer notices`.
- **absent** (4) : `shared tab marks`, `recording dot`, `call controls`, `Leave site? on close`.
- **sans objet** (1) : `passkey with Touch ID`.

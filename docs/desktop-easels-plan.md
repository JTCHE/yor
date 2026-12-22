# Easels sous Linux et Windows : le plan

Rien n'est écrit. Sur le Mac un easel est un onglet `easel://<id>`, son document `Easels/<id>.json`, ses images dans `Easels/<id>/`.
Le modèle et presque toutes les décisions sont déjà dans CraCore (`Easel*.swift`, avec leurs tests) ; il manque la toile
(`EaselCanvasView.swift`, 1 890 lignes d'AppKit), les cartes (`EaselCards.swift`), la page vivante et la liste.

## Où va quoi

- **La toile est dessinée par l'interface**, dans `main`, à la place de la page : aucun moteur n'a de page `easel://`. Le shell ne
  donne donc jamais d'ordre `load` pour cette adresse (`Shell+Bar.swift`, et partout où un onglet s'ouvre, se restaure ou se
  partage), et l'interface compte la toile parmi ce qui couvre la page. À vérifier d'abord, sur un vrai Cra : qu'un onglet sans
  page laisse la place à l'interface et lui laisse le clavier, y compris dans une vue partagée où l'autre volet est une page.
- **Le document vit dans le shell**, qui décide avec CraCore ; l'interface dessine et envoie des points de la toile.

## Étapes, chacune livrable

1. **CraCore, `DesktopEasels.swift`** : `DesktopEaselEditor` (le document, `EaselHistory`, l'outil, les éléments choisis, ce qui est
   tiré), avec `press`, `drag`, `release`, `move`, `key` et `act`, sur le modèle de `DesktopBoostEditor`. Il reprend l'ordre des essais de
   `mouseDown`, `mouseDragged` et `mouseUp` (lignes 623 à 822) et appelle ce qui existe : `resized`, `snapped`, `moving`, `picked`,
   `makingSpace`, `captureBarButton`, `hoverOutline`, `EaselToolbarLayout`. Les mesures du texte viennent de l'interface
   (`longestLine`, `wrappedHeight`). Les menus sont ceux d'`objectMenu` et `canvasMenu`. Les mesures vont dans `easels.json`, vérifié contre les sources du Mac.
2. **Les fichiers** : `EaselFiles` (dans `EaselBrowser.swift`) est lié à `NSImage` et à `EaselCanvasView`. Écrire
   `desktop/shell/Shell+Easels.swift` avec `EaselFolder` (déjà partagé) et `JSONStore<Easel>` : créer, lister, enregistrer 0,4 s après une
   modification, supprimer sans qu'un onglet qui se ferme réécrive le fichier, `changeOpen` et `synced` pour la synchro.
   Commandes : `{do:"easel", id, title, x, y, n, url, on}`. État : `ShellState.easels` (un par volet) et `LibraryState.easels`.
3. **Bibliothèque ▸ Easels** : grille de deux tuiles (`MediaGridMetrics`, `EaselTileHover`), carte à 9 px, bord blanc de 3 px, coins de 8,
   gribouillis rose et titre gras de 13. La vignette est un SVG fait du document, aux règles d'`EaselThumbnail`. Un clic ouvre
   l'easel en Peek ; menu Share Easel… et Delete.
4. **La toile, `Easel.svelte`** : un SVG par élément, le texte dans un champ, la barre d'outils, la pastille de taille, le choix de
   couleur, les guides, « make space », le zoom (`Easel.magnification`) et l'étendue (`Easel.extent`). Voile et couleurs : `EaselTones`.
5. **Les commandes** : New Easel (Ctrl+Shift+E s'il est libre ; `newEasel`, aujourd'hui refusé, voir `shell_test.cc`), le menu +,
   la barre de commandes, Share Easel… sur la ligne d'un onglet.
6. **Le partage** : `EaselShareLink` fait et lit le lien ; réduire les images demande un décodeur (ordre C++ ci-dessous). Un lien
   `cra-easel:` est proposé comme un Boost (`offerBoost`).
7. **Liens et captures** : `EaselLinkMetadata.parse` sur une page lue par `URLSession` ; les captures attendent l'outil de capture,
   qui n'existe pas sur le bureau ; la page vivante vient en dernier.

## C++ nécessaire

- `interface_ui.cc` : servir `chrome://cra/easel/<uuid>/<fichier>` depuis `Easels/` du dossier de données, noms simples seulement
  (`Easel.isPlainFileName`), avec le même code que `media/file`.
- `cra_view.cc` : `{"do":"shrinkPicture","text":chemin,"n":côté}` → `{"do":"picture","title":chemin,"text":base64}` pour le partage ;
  l'image du presse-papiers écrite dans un fichier donné, pour coller.
- Page vivante : une page sans fenêtre (`agentURL` du Mac), et `Page.captureScreenshot`, `Runtime.evaluate`,
  `Emulation.setDeviceMetricsOverride` sur elle.

## Tests

CraCore pour l'éditeur (chaque outil, annuler, touches) ; `shell_test` pour les fichiers (créer, modifier, fermer, supprimer pendant que
l'onglet se ferme, synchro d'un easel ouvert) ; `ui.test.ts` pour la grille, la toile et les menus ; `easels_test.mjs` pour dessiner, écrire,
relancer et retrouver. Un easel fait par le Mac doit ressortir identique après un aller-retour.

# Travail de nuit

Le carnet du travail fait sans personne devant l'écran. Il est dans le dépôt pour
que le travail reprenne d'ici après une coupure.

## Comment ça marche

1. Des spécialistes regardent le jeu et rapportent : graphiste, UX, équilibrage,
   texte. Ils ne modifient rien.
2. Leurs constats sont vérifiés, triés et mis dans « À faire », le plus gênant
   pour qui joue en premier.
3. Un seul chantier à la fois : corriger, regarder l'écran, vérifier que le test
   échoue sans la correction, suite complète, export, commit, push, tests en ligne.
4. Quand « À faire » est vide, un nouveau tour de spécialistes, sur ce qui a changé.

Ce qui demande une décision d'auteur (direction artistique, difficulté générale,
licence, règle qui change) n'est pas fait : c'est noté dans « À décider ».

## À faire

### 0. Demandé par l'auteur (passe avant tout le reste)

- [x] Plus de « commune, air… » sur les cartes ; « une seule fois » = bord qui brûle.
- [x] Une seule bulle par carte ; panneau du personnage court ; énergie en bas à gauche ;
      mains plus grandes ; personnages refaits, de face et animés.
- [x] Export web, jouable au doigt sur un téléphone à l'horizontale (pas de vertical).

- [x] Deux progressions : ce qu'on a fait (compté, visible) et ce qu'on sait (secrets, comme
      les 3615). Carnet, signes à ouvrir, page de fin. Voir `PROGRESSION.md`.
- [x] Difficulté : Maire à 150, Ermite une fois par visite, niveaux 2 et 4 refaits.
- [x] Pauses non limitées, mais chacune rend les suivants 5 % plus lourds, et
      l'apothicaire monte ses prix. Mesuré : tout refuser finit 31 % des parties,
      recevoir tout le monde 76 %, y mêler l'apothicaire 87 %. Avant : 96, 80 et 96.

- [x] Refaits selon « montrer peu, révéler quand on choisit » : le choix du signe, la
      carte de la soirée, le décompte (sur la table, plus de fenêtre), l'apothicaire.
- [x] Au doigt, un appui regarde et un bouton prend, partout.
- [x] Les piles et les marques se consultent en pleine lecture ; les règles tiennent en
      cinq phrases, le reste replié ; RECOMMENCER reste à l'écran sur téléphone.
- [x] La bougie de la table est allumée (dessinée, elle bouge ; immobile sans animations).
- [x] L'en-tête : JEU, MARQUES et MENU ; règles, paramètres et sortie sont derrière MENU.
- [x] On choisit d'abord, on découvre après : les événements se racontent une fois la
      réponse donnée ; une carte, une marque ou un signe dit son effet quand on l'a déjà
      vécu une fois, et le savoir reste d'une partie à l'autre (`Profile.knows()`). Les
      sept cartes de base sont connues. « Tout me dire » dans les paramètres.
- [x] Sept voyantes ont un don qui grandit avec ce qu'elles portent (`grows` dans
      `readers.json`), et le champ est resserré, vers le bas : montée à 0,018 / 0,0084.
      Sur 650 soirées, 67 % pour qui calcule, de 58 à 76 % selon la voyante (44 à 96 à
      l'origine). Débutant : 32 %. Le Lion a une carte de moins en main ; les Gémeaux
      ont +2 à l'air ; l'Archer donne deux lectures et ne grandit pas.
- [x] Nouvelle DA choisie par l'auteur (gravure de tarot dans la nuit et la lueur) :
      visiteurs, 56 cartes, signes, pièce, porte, Minitel, interface et mains refaits
      dans `art/ink/`. Référence : `art/ink/reference.webp`.
- [x] Deuxième tour : visages des arcanes et des signes distincts, marques dessinées,
      animation en papier découpé à 12 dessins par seconde, téléphone (un appui regarde,
      un bouton pose), contenu du jeu allégé de moitié environ.
- [x] Quatrième tour : soirées entières jouées au clavier, au doigt et à la souris (onze
      défauts), relecture du code (mémoire divisée par deux), dos des cartes à leur forme.
- [x] Sixième tour : tout le français relu (166 lignes réécrites, un mot par notion) ; la
      toute première soirée s'apprend en jouant, six phrases dites une seule fois par la
      pièce (`tests/test_first_evening.gd`), deux premiers visiteurs doux.
- [x] Septième tour : la porte dit qu'un visiteur difficile laisse une marque ; la liste de la
      soirée répond au doigt ; icônes regravées ; tasse, manteau, chaise et pétales ont un
      son ; la Gardienne de la lanterne a son portrait ; après le Maire, on va à la fin.
- [ ] Sur téléphone, la bulle d'une heure couvre les deux heures du dessus (`Tips._place()`).
- [x] Cinquième tour : visites plus courtes, visiteurs difficiles vraiment risqués, cartes
      et marques faibles relevées (`PORTING_NOTES.md`, « Two nights nobody could lose ») ;
      la phrase posée a sa feuille ; les codes 3615 s'allument sur le Minitel.
- [x] Troisième tour : sons refaits (28 moments, personne ne les a écoutés : les cinq à
      juger d'abord sont dans `docs/SOUND_GUIDE.md`), apothicaire sur téléphone, une
      forme par bague, menu et écrans restants, un clic regarde et un bouton prend.
- [x] On choisit la carte à brûler, et on ne paie que si elle brûle.

### 1. Erreurs nettes (UX, texte)

- [x] Le décompte « VOUS LISEZ À VOIX HAUTE » est en partie en anglais : notes et
      liens de `Rules.gd` à découper sur « · » et à traduire ; ne pas dire FLAT.
- [x] Sans énergie, le focus saute sur JEU au lieu de LIRE (`Reading.gd`, repli).
- [x] R joue le tour même quand le paquet ou les règles sont ouverts par-dessus.
- [x] La carte de la soirée annonce un nombre de lectures sans l'effet du métier,
      et « déni N » à tous alors que seuls Taureau et Poissons ont un mur.
- [x] PERCE « ignore complètement le déni » : faux, il traverse le mur.
- [x] « Seize coups à la porte » : il y en a vingt-quatre.
- [x] Rien n'annonce qu'un seul départ termine la partie.
- [x] Sept marques annoncent un mauvais chiffre (anglais compris). Le code fait foi
      pour l'instant ; voir « À décider ».
- [x] Relecture du français : `docs/nuit/texte.json` (89 clés, actuel → proposé).
- [x] Fin de partie qui dépasse en 720p, « Apaisés » dit deux fois.
- [x] Menu : la confirmation de COMMENCER déplace la sélection sur REPRENDRE.
- [x] Paquet et règles ouverts en jeu : pas de règle de carte ni de défilement sans souris.

### 2. Défauts visuels (graphiste)

- [x] Sprites de table abîmés : manteau déchiré, soucoupe fantôme
      (`art/blender/sprites.py`, seuil d'opacité et capteur d'ombre).
- [x] La carte levée au bord d'une main de 7 est coupée (`_fit_headroom()`).
- [x] Article trop cher translucide.
- [x] Titre du menu sur des cadres dorés.
- [x] Cartes neutres violettes, émaux des signes trop primaires.
- [x] Le portrait ne vit pas : respiration lente, lumière de la lampe.
- [x] Cartes qui se confondent : balances, trois chaises, mouchoir, tapis.
- [x] Matière pour l'interface : noyer ciré et laiton (`wood.gdshader`, `UIKit.wood()`).
- [x] Bulle géante au-dessus de la main dès que la phrase passait à la ligne.
- [x] Le Minitel pousse sur la table : racines, mousse, champignons jusqu'aux livres et à la bougie.
- [x] Les mains : peau moins rose, articulations, terre sous les ongles.

### 3. Équilibrage

13 000 soirées jouées par la machine. Quelqu'un qui calcule tout en finit 74 %, un
débutant 46 %.

- [x] Une marque offerte sur quatre ne faisait rien (effet déjà possédé) : écartées.
- [x] Le débutant simulé ne posait rien contre le Lion et le Bélier : ses chiffres
      parlaient de deux signes, pas du jeu.

- [x] Neuf rares et trois peu communes refaites, trois cartes à deux énergies renforcées,
      deux marques de build ajoutées (le fil pour un seul élément, la roue pour en changer).
      Mesures finales. Joueur qui calcule 74 %, débutant 42 % (195 soirées, niveau 0).
      Par façon de bâtir son paquet, au niveau 3, 80 soirées chacune (±10) : ouverture et
      fermeture 82 %, meilleures cartes 80, cartes chères 79, roue 76, paquet mince 75, un
      seul élément 72, pioche et énergie 65, gros chiffres 36. Avec le paquet de départ, les
      voyantes vont de 46 à 80 %.

## Fait

- Minitel plus sombre et plus organique, images sur son écran, codes de deux à
  douze lettres, annuaire caché qui se remplit de papiers trouvés en jouant.
  Cinq services de plus.

## À décider

- Les marques « une carte de plus » en donnent trois : corriger le texte ou l'effet ?
- Le Bateleur « compte comme tous les éléments » mais prend celui du client : vrai joker ?
- PERCE doit-il ignorer tous les signes, ou seulement les murs ?
- Annoncer en main ce que la carte rapportera vraiment (moins de calcul mental) ?
- « Soirée » veut dire une nuit, une partie et une pause : quel vocabulaire ?

- Réunir le résultat et la récompense sur un seul écran (une pression de moins par
  visiteur ; risque : qu'on saute l'adieu) ?

- « Payer » le loyer ne coûte rien et donne de la foi : voulu ?

- Une pause rend les visiteurs suivants 5 % plus lourds : trois pauses font tomber la
  réussite de 65 à 44 %. Descendre à 2 % ?

- Mathis Aubert : iel, il ou elle ? (« iel » surprend dans ce village, et le métier
  dit « l'électricien ».)
- « Lecture » ou « tirage » ; « restaure +3 » ou « apaise de 3 » ; VIRAGE ou SUITE.

Équilibrage, avec les chiffres (ordre conseillé) :

- PERCE n'est pas un build : l'assumer comme outil contre les murs ?

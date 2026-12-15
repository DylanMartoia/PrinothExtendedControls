# Prinoth Extended Controls (WRS3) — v1.3.0

Réglages supplémentaires pour les dameuses **PRINOTH** (Bison X, Leitwolf, Husky) :
décalage parallèle de la fraise, profondeur, pression d'appui, vitesse de rotation,
informations sur le treuil, un **écran de bord dynamique** dans la cabine et une tablette
**Leica iCON alpine** de mesure de hauteur de neige. Le mod n'agit pas sur les autres dameuses.

## Nouveautés v1.3.0
- Son des Prinoth retravaillé : moteur plus présent, chenilles, bips et klaxon plus forts
  (voir « Son »).
- Trois curseurs dans Paramètres > Audio : moteur, chenilles, bips et klaxon des Prinoth.
- Les touches du mod ont un titre traduit dans le menu des commandes.
- Journal (log.txt) allégé : seules les erreurs et le chargement y sont écrits.

## Nouveautés v1.2.0
- Écran de bord Prinoth de la cabine animé en direct (voir « Écran de bord »).
- Compteurs d'heures moteur et de kilomètres de chaque machine, gardés dans la sauvegarde.
- La tablette Leica s'éteint quand on coupe le moteur ou qu'on descend de la machine.
- Les jauges du panneau des outils ne s'affichent plus qu'en vue extérieure
  (en vue cabine, elles sont sur l'écran de bord).
- Correctif du jeu : au chargement d'une sauvegarde faite dans une machine, le panneau de la
  lame / fraise restait vide jusqu'à ce qu'on descende et remonte. Il se remplit maintenant seul.
- Correctif : après avoir rechargé une partie sans quitter le jeu, le panneau du mod est
  reconstruit correctement.

## Installation
Jeu fermé, copier le dossier `PrinothExtendedControls` dans
`Documents\My Games\Winter Resort Simulator 3\Mods\`
(`enableLocalMods = true` doit être présent dans `config.lua`).
Pour mettre à jour depuis une version précédente, remplacer tout le dossier.

## Touches
| Touche | Effet |
|---|---|
| Pavé numérique 7 / 9 | Décale la fraise de 5 cm à gauche / à droite (max 45 cm, Bison X et Leitwolf) |
| Pavé numérique 8 | Recentre la fraise |
| Pavé numérique `*` / `/` | Profondeur : plus profond / moins profond (50 % = réglage d'origine) |
| I / M | Pression d'appui : plus / moins (0 % = réglage d'origine) |
| Pavé numérique `.` | Vitesse de rotation : 100 → 75 → 50 → 25 → 0 % |
| U / J | Force du treuil : +10 % / −10 % (0 à 100 %) |

Les touches sont modifiables dans les réglages de touches du jeu (catégorie véhicule),
où elles apparaissent avec la mention « (mod Prinoth Extended Controls) ».
Le décalage n'agit que fraise baissée et verrouillée ; il est remis à zéro quand la
fraise est relevée. Pas de décalage sur la Husky.

## Panneau (vue extérieure)
En vue extérieure, les valeurs sont affichées dans le cadre flou du panneau des outils, avec des jauges :
- fraise : profondeur, vitesse de rotation, pression d'appui, articulation (verrouillée + décalage, ou flottante),
  chambre à neige (50 %, pas de réglage dans le jeu) ;
- treuil : force réglée, longueur de câble (cercle plein = 1200 m), tours du bras
  (+1 à droite, −1 à gauche, sur 14), mode A (réglages d'origine) / M et heures de travail.

En vue cabine, ces jauges sont masquées : les mêmes informations sont sur l'écran de bord.

## Écran de bord
L'écran Prinoth du tableau de bord de la cabine affiche en direct :
- **bandeau du haut** : température de la météo en cours, date et heure du jeu, pseudo du joueur ;
- **treuil** (en haut à gauche) : jauges d'effort, de câble et de tours, avec leurs valeurs,
  le compteur horaire du treuil et le mode A / M ;
- **fraise** (en bas à droite) : profondeur, vitesse de rotation, pression d'appui, articulation
  et chambre à neige (jauges à 0 % si la machine n'a pas de fraise) ;
- **vue de la machine** : ailerons de la fraise baissés en vert (gauche et droite séparés),
  feux de position, phares de travail 1 / 2 / 3, gyrophares et clignotants / warnings allumés
  selon l'état réel de la machine, quelle que soit la touche choisie pour les commander ;
- **voyants** : gyrophares, feux de position et feux de route ;
- **inclinomètre** : dévers et pente en degrés, silhouettes inclinées et curseurs bleus qui suivent l'angle ;
- **compte-tours** : bande et aiguille bleues qui suivent le régime moteur, flèches de clignotants
  vertes ; au centre, heures moteur, kilomètres, vitesse en km/h, P rouge (frein à main serré)
  et N jaune (machine à l'arrêt) ;
- **jauge de carburant** qui suit le niveau du réservoir (orange sous 20 %).

L'écran est mis à jour 10 fois par seconde ; seules les zones qui changent sont redessinées.

## Compteurs
Les heures moteur et les kilomètres de chaque machine sont comptés par le mod (le jeu n'en a pas)
et gardés dans la sauvegarde, comme les heures de travail, les tours et la force du treuil.
Les heures moteur avancent quand le moteur tourne, les kilomètres quand la machine roule.

## Son
Trois curseurs sont ajoutés dans Paramètres > Audio (100 % = volume d'origine du jeu,
de 0 à 600 %) ; ils ne concernent que les Prinoth :
- **Moteur des Prinoth** (400 % par défaut) : ralenti, haut régime, charge et roulage ;
- **Chenilles des Prinoth** (200 % par défaut) : chenilles et neige ;
- **Bips et klaxon des Prinoth** (400 % par défaut) : bip de recul, bip de marche avant et klaxon.

Le jeu n'applique un nouveau volume du moteur qu'au redémarrage de son son : quand on monte
dans une machine moteur allumé (ou qu'on y passe avec Tab), ou après un changement de curseur,
le mod relance une fois le son du moteur (petit bruit d'arrêt puis de démarrage).

## Tablette Leica iCON alpine
Une tablette MCP80 à taille réelle (262 × 167 mm, écran 8") est posée au sol, à gauche
de la pédale d'accélérateur, dans la Leitwolf, la Leitwolf W, la Bison X et la Bison X W.
Elle affiche en direct, d'après le moteur de neige du jeu (mise à jour chaque seconde) :
- en haut : l'épaisseur de neige sous la lame, la pente et le dévers de la machine
  (icônes qui suivent l'angle), l'épaisseur de neige sous les chenilles.
  La couleur des cases suit l'échelle de la carte ;
- au centre : une vue 3D du terrain autour de la dameuse (environ 40 × 44 m), colorée selon
  l'épaisseur de neige : gris = pas de neige, puis rouge (peu), orange, jaune, vert,
  cyan, bleu, violet (plus de 2 m) ;
- en bas : l'altitude et le cap.

L'écran de la tablette ne s'allume que si l'on est dans la machine, moteur en marche.
Deux antennes GNSS CGA100 (jaune et noire) sont fixées sur le toit, derrière les gyrophares.
La tablette et les antennes sont décoratives : pas de touches, rien à régler.

## Limites
- Solo ou hôte uniquement.
- Les réglages de la fraise ne sont pas sauvegardés.
- L'écran de la tablette n'est pas tactile, et les boutons de sa façade ne font rien.
- Les compteurs d'heures et de kilomètres partent de zéro sur les machines jamais conduites
  avec la v1.2.0.

## Langue
Les textes affichés en jeu sont en français si le jeu est en français, en anglais sinon
(choix automatique, suit la langue sélectionnée dans les options).

Mod de fan, sans lien avec PRINOTH ni Leica Geosystems.

---

# Prinoth Extended Controls (WRS3) — English — v1.3.0

Extra settings for **PRINOTH** groomers (Bison X, Leitwolf, Husky):
parallel tiller offset, depth, down pressure, rotation speed,
winch information, a **live dashboard display** in the cab and a
**Leica iCON alpine** snow-depth tablet. The mod does not affect other groomers.

## New in v1.3.0
- Reworked Prinoth sound: stronger engine, louder tracks, beeps and horn
  (see "Sound").
- Three sliders in Settings > Audio: Prinoth engine, tracks, beeps and horn.
- The mod keys have a translated title in the controls menu.
- Lighter log (log.txt): only errors and loading are written.

## New in v1.2.0
- Live Prinoth cab dashboard display (see "Dashboard display").
- Engine hours and kilometres for each machine, kept in the savegame.
- The Leica tablet turns off when the engine is stopped or when you leave the machine.
- The tool panel gauges are only shown in exterior view
  (in cab view, they are on the dashboard display).
- Game fix: after loading a save made inside a machine, the blade / tiller panel stayed
  empty until you left and re-entered. It now fills in by itself.
- Fix: after reloading a game without quitting, the mod panel is rebuilt correctly.

## Installation
With the game closed, copy the `PrinothExtendedControls` folder into
`Documents\My Games\Winter Resort Simulator 3\Mods\`
(`enableLocalMods = true` must be present in `config.lua`).
When updating from a previous version, replace the whole folder.

## Keys
| Key | Effect |
|---|---|
| Numpad 7 / 9 | Shifts the tiller 5 cm left / right (max 45 cm, Bison X and Leitwolf) |
| Numpad 8 | Centers the tiller |
| Numpad `*` / `/` | Depth: deeper / shallower (50 % = default setting) |
| I / M | Down pressure: more / less (0 % = default setting) |
| Numpad `.` | Rotation speed: 100 → 75 → 50 → 25 → 0 % |
| U / J | Winch force: +10 % / −10 % (0 to 100 %) |

Keys can be changed in the game's key settings (vehicle category),
where they are shown with "(Prinoth Extended Controls mod)".
The offset only works with the tiller lowered and locked; it is reset when the
tiller is raised. No offset on the Husky.

## Panel (exterior view)
In exterior view, the values are shown in the blurred frame of the tool panel, with gauges:
- tiller: depth, rotation speed, down pressure, articulation (locked + offset, or floating),
  snow chamber (50 %, no setting in the game);
- winch: set force, cable length (full circle = 1200 m), arm turns
  (+1 right, −1 left, out of 14), mode A (default settings) / M and working hours.

In cab view, these gauges are hidden: the same information is on the dashboard display.

## Dashboard display
The Prinoth screen on the cab dashboard shows live:
- **top bar**: temperature of the current weather, game date and time, player name;
- **winch** (top left): force, cable and turns gauges with their values,
  the winch hour counter and the A / M mode;
- **tiller** (bottom right): depth, rotation speed, down pressure, articulation
  and snow chamber (gauges at 0 % if the machine has no tiller);
- **machine view**: lowered tiller flaps in green (left and right separately),
  position lights, work lights 1 / 2 / 3, beacons and indicators / hazards lit
  according to the machine's actual state, whatever key they are bound to;
- **indicator icons**: beacons, position lights and high beams;
- **inclinometer**: roll and pitch in degrees, tilting silhouettes and blue cursors following the angle;
- **tachometer**: blue band and needle following engine rpm, green indicator
  arrows; in the center, engine hours, kilometres, speed in km/h, red P (parking brake on)
  and yellow N (machine stopped);
- **fuel gauge** following the tank level (orange below 20 %).

The screen is updated 10 times per second; only the changed areas are redrawn.

## Counters
Engine hours and kilometres of each machine are counted by the mod (the game has none)
and kept in the savegame, like the winch working hours, turns and force.
Engine hours advance while the engine runs, kilometres while the machine moves.

## Sound
Three sliders are added in Settings > Audio (100 % = original game volume,
0 to 600 %); they only affect Prinoth groomers:
- **Prinoth engine** (400 % by default): idle, high rpm, load and driving;
- **Prinoth tracks** (200 % by default): tracks and snow;
- **Prinoth beeps and horn** (400 % by default): reverse beep, forward beep and horn.

The game only applies a new engine volume when the engine sound restarts: when you enter
a machine with the engine running (or switch to it with Tab), or after moving a slider,
the mod restarts the engine sound once (short stop and start sound).

## Leica iCON alpine tablet
A full-size MCP80 tablet (262 × 167 mm, 8" screen) sits on the floor, left
of the accelerator pedal, in the Leitwolf, Leitwolf W, Bison X and Bison X W.
It shows live, from the game's snow system (updated every second):
- top: snow depth under the blade, machine pitch and roll
  (icons following the angle), snow depth under the tracks.
  Tile colors follow the map scale;
- center: a 3D view of the terrain around the groomer (about 40 × 44 m), colored by
  snow depth: grey = no snow, then red (little), orange, yellow, green,
  cyan, blue, purple (more than 2 m);
- bottom: altitude and heading.

The tablet screen is only on while you are in the machine with the engine running.
Two CGA100 GNSS antennas (yellow and black) are mounted on the roof, behind the beacons.
The tablet and antennas are decorative: no keys, nothing to set up.

## Limitations
- Single player or host only.
- Tiller settings are not saved.
- The tablet screen is not touch-enabled, and the buttons on its front do nothing.
- Hour and kilometre counters start at zero on machines never driven
  with v1.2.0.

## Language
In-game texts are in French if the game is in French, in English otherwise
(automatic, follows the language selected in the options).

Fan-made mod, not affiliated with PRINOTH or Leica Geosystems.

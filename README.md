# Prinoth Extended Controls (WRS3) — v1.6.2

Réglages supplémentaires pour les dameuses **PRINOTH** (Bison X, Leitwolf, Husky) :
décalage parallèle de la fraise, profondeur, pression d'appui, vitesse de rotation,
informations sur le treuil, un **écran de bord dynamique** avec **caméra de recul** dans la cabine et une tablette
**Leica iCON alpine** de mesure de hauteur de neige. Les touches et le réglage du son
fonctionnent aussi sur les **Kässbohrer PistenBully** (voir « PistenBully »).
Le mod n'agit pas sur les autres machines.

## Nouveautés v1.6.2
Corrections après le hotfix du jeu du 22/12/2026 :
- Les curseurs de volume du son (Paramètres > Audio) agissent de nouveau sur le son.
- Les heures moteur et les kilomètres sont de nouveau gardés dans la sauvegarde. Les valeurs
  comptées depuis le hotfix et jamais sauvegardées sont perdues : les compteurs reprennent
  à la dernière valeur bien sauvegardée.

Autres changements :
- Tablette Leica : l'épaisseur de neige sous la lame et sous les chenilles s'écrit en blanc
  sur les cases foncées (gris, rouge, bleu, violet) et en noir sur les cases claires.
- Caméra de recul : une seule caméra sert pour toute la partie. Avant, une nouvelle caméra
  était créée à chaque redémarrage (par exemple en changeant de machine) et l'ancienne
  restait dans la partie.

## Nouveautés v1.6.1
Caméra de recul :
- La caméra est placée exactement à l'emplacement de la caméra de recul modélisée sur
  chaque machine : sous la barre arrière du toit de la cabine, ou sous l'arceau du treuil
  sur les modèles à treuil. Elle regarde dans la direction de l'objectif modélisé.
- Elle est attachée à la machine : elle ne bouge plus d'avant en arrière quand la machine
  avance ou recule.
- Angles de champ réglés pour chaque machine, en plein écran et dans la vignette
  (plus de grand-angle commun).

## Nouveautés v1.6.0
Caméra de recul sur l'écran de bord (Bison X, Leitwolf, Husky) :
- En marche avant, l'image de la caméra s'affiche dans la case en haut à droite de l'écran de bord.
- En marche arrière, elle passe en plein écran, en grand-angle, pour voir la fraise sur
  toute sa largeur. Elle reste affichée à l'arrêt et laisse la place aux jauges dès que
  la machine repart en avant.
- La caméra est fixée à l'arrière de la cabine : elle suit la pente et le dévers de la machine.

Tablette Leica iCON alpine :
- Rafraîchissement en continu, par tranches : plus de bande verticale qui défile quand on
  zoome sur l'écran, et vue nettement plus fluide pour le même coût.
- Tablette moins lumineuse et fond de la vue 3D moins blanc, pour ne plus éblouir dans la cabine.
- Épaisseurs de neige sous la lame et les chenilles toujours écrites en noir (en blanc
  seulement sur fond gris, quand il n'y a pas de neige).

## Nouveautés v1.5.0
Tablette Leica iCON alpine :
- Relief du terrain dans la vue 3D : bosses, creux, falaises, cassures et descentes,
  affichés par rapport au sol sous la machine.
- La dameuse de la vue 3D s'incline quand elle n'est pas parallèle au sol (bosse,
  rebord, sortie de tranchée), d'après l'inclinomètre.
- Vue plus fluide : la neige est mesurée deux fois par seconde et la vue suit la
  machine en continu (environ quatre images par seconde), sans coût supplémentaire par image.
- Quadrillage fixé au sol et régulier (plus de lignes horizontales parasites).
- Épaisseur de neige lissée sur environ 2 m dans la vue 3D : plus de couleurs arc-en-ciel,
  de pointes ni de bandes irrégulières hors piste. Les valeurs sous la lame et les
  chenilles restent les valeurs mesurées.

## Nouveautés v1.4.0
- Touches du mod sur les PistenBully 100, 600, 600 W, 800 et 800 W : décalage de la fraise,
  profondeur, rotation, pression d'appui et force du treuil (versions W).
- Son des PistenBully réglable avec trois curseurs dans Paramètres > Audio.
- Écran de bord : température du mod « Temperature » s'il est installé (« -- » si aucune
  température n'est disponible) ; lame en vert quand le niveau automatique de lame est actif.
- Compatibilité avec le mod « Auto Blade Leveling ».
- Compatibilité avec le mod « PistenBully Main Dashboard Display » : il peut afficher les réglages de la
  fraise et la force du treuil des PistenBully.
- Correction : les icônes du HUD ne s'affichaient pas chez certains joueurs (icône de lame
  du jeu à la place).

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
| U / J | Force du treuil : +10 % / −10 % (0 à 100 %, proportionnelle : 0 % = aucune force) |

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
- **jauge de carburant** qui suit le niveau du réservoir (orange sous 20 %) ;
- **caméra de recul** : image en direct dans la case en haut à droite, en plein écran en
  marche arrière (voir « Caméra de recul »).

L'écran est mis à jour 10 fois par seconde ; seules les zones qui changent sont redessinées.

## Caméra de recul
Nécessite WRS3 Hotfix #3 ou plus récent ; sur une version plus ancienne, le reste du mod
fonctionne normalement, sans la caméra.

Une caméra filme derrière la machine depuis l'emplacement de sa caméra de recul modélisée :
sous la barre arrière du toit de la cabine (Bison X, Leitwolf, Husky), ou sous l'arceau du
treuil sur les modèles à treuil. Elle est attachée à la machine et suit sa pente et son dévers.
- Marche avant : son image s'affiche dans la case en haut à droite de l'écran de bord.
- Marche arrière : dès que la machine est commandée en arrière, l'image passe en plein écran.
  Elle reste en plein écran à l'arrêt et laisse la place aux jauges quand la machine repart en avant.

L'angle de champ est réglé pour chaque machine, en plein écran et dans la vignette.

Une seule caméra sert pour toute la partie : elle passe d'une Prinoth à l'autre et se met
en pause quand on n'est pas dans une Prinoth.

## Compteurs
Les heures moteur et les kilomètres de chaque machine sont comptés par le mod (le jeu n'en a pas)
et gardés dans la sauvegarde, comme les heures de travail, les tours et la force du treuil.
Les heures moteur avancent quand le moteur tourne, les kilomètres quand la machine roule.

## Son
Six curseurs sont ajoutés dans Paramètres > Audio (100 % = volume d'origine du jeu,
de 0 à 600 %), trois pour les Prinoth et trois pour les PistenBully :
- **Moteur** (Prinoth 400 %, PistenBully 100 % par défaut) : ralenti, haut régime, charge et roulage ;
- **Chenilles** (Prinoth 200 %, PistenBully 100 % par défaut) : chenilles et neige ;
- **Bips et klaxon** (Prinoth 400 %, PistenBully 100 % par défaut) : bip de recul, bip de
  marche avant et klaxon.

Les autres machines ne sont pas concernées.

Le jeu n'applique un nouveau volume du moteur qu'au redémarrage de son son : quand on monte
dans une machine moteur allumé (ou qu'on y passe avec Tab), ou après un changement de curseur,
le mod relance une fois le son du moteur (petit bruit d'arrêt puis de démarrage).

## Tablette Leica iCON alpine
Une tablette MCP80 à taille réelle (262 × 167 mm, écran 8") est posée au sol, à gauche
de la pédale d'accélérateur, dans la Leitwolf, la Leitwolf W, la Bison X et la Bison X W.
Elle affiche en direct, d'après le moteur de neige du jeu (neige mesurée deux fois par
seconde, vue renouvelée en continu par tranches, qui suit la machine) :
- en haut : l'épaisseur de neige sous la lame, la pente et le dévers de la machine
  (icônes qui suivent l'angle), l'épaisseur de neige sous les chenilles.
  La couleur des cases suit l'échelle de la carte ; la valeur est écrite en blanc sur
  les cases foncées et en noir sur les cases claires ;
- au centre : une vue 3D du terrain autour de la dameuse (environ 40 × 44 m), avec son
  relief par rapport au sol sous la machine, colorée selon l'épaisseur de neige :
  gris = pas de neige, puis rouge (peu), orange, jaune, vert, cyan, bleu, violet
  (plus de 2 m). La dameuse s'y incline quand elle n'est pas parallèle au sol ;
- en bas : l'altitude et le cap.

L'écran de la tablette ne s'allume que si l'on est dans la machine, moteur en marche.
Deux antennes GNSS CGA100 (jaune et noire) sont fixées sur le toit, derrière les gyrophares.
La tablette et les antennes sont décoratives : pas de touches, rien à régler.

## PistenBully
Sur les Kässbohrer PistenBully 100, 600, 600 W, 800 et 800 W :
- les touches du mod fonctionnent comme sur les Prinoth : décalage de la fraise (pavé 7 / 8 / 9),
  profondeur, vitesse de rotation, pression d'appui, et force du treuil (U / J) sur les versions W ;
- le décalage de la fraise utilise une géométrie estimée (longueur du bras d'après le jeu,
  entre 1 et 2,5 m) : le résultat est approché ;
- le son se règle avec ses propres curseurs (voir « Son »).

Le panneau HUD, l'écran de bord et la tablette Leica restent réservés aux Prinoth.
Le mod « PistenBully Main Dashboard Display » (facultatif) peut afficher les réglages de la fraise et la
force du treuil des PistenBully : le mod les lui fournit en lecture seule.

## Mods compatibles
- **[PistenBully Main Dashboard Display](https://discord.com/channels/619085287263305748/1582229467571425331)** (par Redshock) : affichage des réglages
  des PistenBully (voir ci-dessus).
- **[Temperature](https://discord.com/channels/619085287263305748/1581073705914859672)** (par Ejč) : s'il est installé, le bandeau du haut de l'écran de bord
  affiche sa température locale (selon l'altitude) à la place de celle de la météo.
- **[Auto Blade Leveling](https://discord.com/channels/619085287263305748/1581637240042299392)** (par Redshock) : quand le niveau automatique est actif,
  la lame apparaît en vert sur l'écran de bord.

Les liens mènent au serveur Discord où ces mods sont publiés.

## Limites
- Solo ou hôte uniquement.
- Les réglages de la fraise ne sont pas sauvegardés.
- Sur les PistenBully, le décalage de la fraise est approché (géométrie estimée).
- L'écran de la tablette n'est pas tactile, et les boutons de sa façade ne font rien.
- Sur les rochers, la tablette affiche une épaisseur de neige : c'est la valeur renvoyée
  par la mesure de neige du jeu à ces endroits.
- Les compteurs d'heures et de kilomètres partent de zéro sur les machines jamais conduites
  avec la v1.2.0.
- La caméra de recul fait calculer l'image de la scène une deuxième fois : selon la carte
  graphique, elle peut coûter quelques images par seconde quand on est dans une Prinoth.

## Langue
Les textes affichés en jeu sont en français si le jeu est en français, en anglais sinon
(choix automatique, suit la langue sélectionnée dans les options).

Mod de fan, sans lien avec PRINOTH ni Leica Geosystems.

---

# Prinoth Extended Controls (WRS3) — English — v1.6.2

Extra settings for **PRINOTH** groomers (Bison X, Leitwolf, Husky):
parallel tiller offset, depth, down pressure, rotation speed,
winch information, a **live dashboard display** with a **rear-view camera** in the cab and a
**Leica iCON alpine** snow-depth tablet. The keys and sound settings also work
on **Kässbohrer PistenBully** groomers (see "PistenBully").
The mod does not affect other machines.

## New in v1.6.2
Fixes after the game hotfix of 22/12/2026:
- The sound volume sliders (Settings > Audio) change the sound again.
- Engine hours and kilometres are kept in the savegame again. Values counted since the
  hotfix and never saved are lost: the counters resume from the last properly saved value.

Other changes:
- Leica tablet: the snow depth under the blade and under the tracks is written in white
  on dark tiles (grey, red, blue, purple) and in black on light tiles.
- Rear-view camera: a single camera is used for the whole game session. Before, a new camera
  was created on each restart (for example when switching machines) and the old one
  stayed in the game.

## New in v1.6.1
Rear-view camera:
- The camera sits exactly where the rear-view camera is modelled on each machine: under the
  rear bar of the cab roof, or under the winch frame on winch models. It looks in the
  direction of the modelled lens.
- It is attached to the machine: it no longer drifts back and forth when the machine
  drives forward or backward.
- Fields of view tuned for each machine, in full screen and in the inset
  (no more shared wide angle).

## New in v1.6.0
Rear-view camera on the dashboard display (Bison X, Leitwolf, Husky):
- When driving forward, the camera image is shown in the top-right box of the dashboard display.
- When reversing, it switches to full screen, with a wide angle to see the whole width of
  the tiller. It stays on while stopped and gives way to the gauges as soon as the
  machine moves forward again.
- The camera is fixed to the back of the cab: it follows the machine's pitch and roll.

Leica iCON alpine tablet:
- Continuous refresh, slice by slice: no more vertical band sweeping across the screen
  when zooming in, and a much smoother view for the same cost.
- Dimmer tablet and less white 3D view background, so it no longer dazzles in the cab.
- Snow depths under the blade and the tracks always written in black (white only
  on a grey background, when there is no snow).

## New in v1.5.0
Leica iCON alpine tablet:
- Terrain relief in the 3D view: bumps, hollows, cliffs, slope breaks and descents,
  shown relative to the ground under the machine.
- The groomer in the 3D view tilts when it is not parallel to the ground (bump,
  edge, climbing out of a trench), based on the inclinometer.
- Smoother view: snow is measured twice per second and the view follows the
  machine continuously (about four frames per second), with no extra cost per frame.
- Grid anchored to the ground and regular (no more stray horizontal lines).
- Snow depth smoothed over about 2 m in the 3D view: no more rainbow colors,
  spikes or irregular bands off-piste. The values under the blade and the
  tracks remain the measured values.

## New in v1.4.0
- Mod keys on the PistenBully 100, 600, 600 W, 800 and 800 W: tiller offset, depth,
  rotation, down pressure and winch force (W versions).
- PistenBully sound adjustable with three sliders in Settings > Audio.
- Dashboard display: temperature from the "Temperature" mod if installed ("--" when no
  temperature is available); blade shown in green when automatic blade levelling is active.
- Compatibility with the "Auto Blade Leveling" mod.
- Compatibility with the "PistenBully Main Dashboard Display" mod: it can show the PistenBully
  tiller settings and winch force.
- Fix: HUD icons were not displayed for some players (game blade icon shown instead).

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
| U / J | Winch force: +10 % / −10 % (0 to 100 %, proportional: 0 % = no force) |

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
- **fuel gauge** following the tank level (orange below 20 %);
- **rear-view camera**: live image in the top-right box, full screen when reversing
  (see "Rear-view camera").

The screen is updated 10 times per second; only the changed areas are redrawn.

## Rear-view camera
Requires WRS3 Hotfix #3 or later; on an older version, the rest of the mod works normally,
without the camera.

A camera films behind the machine from where its rear-view camera is modelled: under the
rear bar of the cab roof (Bison X, Leitwolf, Husky), or under the winch frame on winch
models. It is attached to the machine and follows its pitch and roll.
- Driving forward: its image is shown in the top-right box of the dashboard display.
- Reversing: as soon as the machine is driven backwards, the image switches to full screen.
  It stays full screen while stopped and gives way to the gauges when the machine moves forward again.

The field of view is tuned for each machine, in full screen and in the inset.

A single camera is used for the whole game: it moves from one Prinoth to another and is
paused when you are not in a Prinoth.

## Counters
Engine hours and kilometres of each machine are counted by the mod (the game has none)
and kept in the savegame, like the winch working hours, turns and force.
Engine hours advance while the engine runs, kilometres while the machine moves.

## Sound
Six sliders are added in Settings > Audio (100 % = original game volume,
0 to 600 %), three for Prinoth and three for PistenBully groomers:
- **Engine** (Prinoth 400 %, PistenBully 100 % by default): idle, high rpm, load and driving;
- **Tracks** (Prinoth 200 %, PistenBully 100 % by default): tracks and snow;
- **Beeps and horn** (Prinoth 400 %, PistenBully 100 % by default): reverse beep,
  forward beep and horn.

Other machines are not affected.

The game only applies a new engine volume when the engine sound restarts: when you enter
a machine with the engine running (or switch to it with Tab), or after moving a slider,
the mod restarts the engine sound once (short stop and start sound).

## Leica iCON alpine tablet
A full-size MCP80 tablet (262 × 167 mm, 8" screen) sits on the floor, left
of the accelerator pedal, in the Leitwolf, Leitwolf W, Bison X and Bison X W.
It shows live, from the game's snow system (snow measured twice per second, view
refreshed continuously slice by slice, following the machine):
- top: snow depth under the blade, machine pitch and roll
  (icons following the angle), snow depth under the tracks.
  Tile colors follow the map scale; the value is written in white on dark tiles
  and in black on light tiles;
- center: a 3D view of the terrain around the groomer (about 40 × 44 m), with its
  relief relative to the ground under the machine, colored by snow depth:
  grey = no snow, then red (little), orange, yellow, green, cyan, blue, purple
  (more than 2 m). The groomer tilts when it is not parallel to the ground;
- bottom: altitude and heading.

The tablet screen is only on while you are in the machine with the engine running.
Two CGA100 GNSS antennas (yellow and black) are mounted on the roof, behind the beacons.
The tablet and antennas are decorative: no keys, nothing to set up.

## PistenBully
On the Kässbohrer PistenBully 100, 600, 600 W, 800 and 800 W:
- the mod keys work as on Prinoth groomers: tiller offset (Numpad 7 / 8 / 9), depth,
  rotation speed, down pressure, and winch force (U / J) on W versions;
- the tiller offset uses an estimated geometry (arm length from the game,
  between 1 and 2.5 m): the result is approximate;
- the sound has its own sliders (see "Sound").

The HUD panel, dashboard display and Leica tablet remain specific to Prinoth groomers.
The "PistenBully Main Dashboard Display" mod (optional) can show the PistenBully tiller settings and
winch force: the mod provides them read-only.

## Compatible mods
- **[PistenBully Main Dashboard Display](https://discord.com/channels/619085287263305748/1582229467571425331)** (by Redshock): shows the PistenBully
  settings (see above).
- **[Temperature](https://discord.com/channels/619085287263305748/1581073705914859672)** (by Ejč): if installed, the top bar of the dashboard display
  shows its local temperature (depending on altitude) instead of the weather temperature.
- **[Auto Blade Leveling](https://discord.com/channels/619085287263305748/1581637240042299392)** (by Redshock): when automatic levelling is active,
  the blade is shown in green on the dashboard display.

The links lead to the Discord server where these mods are published.

## Limitations
- Single player or host only.
- Tiller settings are not saved.
- On PistenBully groomers, the tiller offset is approximate (estimated geometry).
- The tablet screen is not touch-enabled, and the buttons on its front do nothing.
- On rocks, the tablet shows a snow depth: this is the value returned by the
  game's snow measurement at those spots.
- Hour and kilometre counters start at zero on machines never driven
  with v1.2.0.
- The rear-view camera makes the game render the scene a second time: depending on the
  graphics card, it may cost a few frames per second while you are in a Prinoth.

## Language
In-game texts are in French if the game is in French, in English otherwise
(automatic, follows the language selected in the options).

Fan-made mod, not affiliated with PRINOTH or Leica Geosystems.

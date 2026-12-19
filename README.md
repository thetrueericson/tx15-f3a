# Widget F3A pour RadioMaster TX15 (EdgeTX 480×320)

Widget Lua tout-en-un conçu pour l'écran tactile **480×320** de la **RadioMaster TX15** sous **EdgeTX** (2.10 et 2.11+).

Il réunit sur un même écran lisible en plein soleil :
- **Un annonceur de programme F3A (Caller)** mains libres + tactile, incluant les **5 programmes 2026–2027** :
  1. **FFAM Promotion** (9 figures, K = 23)
  2. **FFAM Nationale A** (13 figures, K = 42)
  3. **FFAM Nationale B / FAI A-27** (17 figures, K = 55)
  4. **FAI Préliminaire P-27** (17 figures, K = 61)
  5. **FAI Finales F-27** (17 figures, K = 72)
- **Un tableau de bord électrique simple** :
  - **Chrono de vol** (Timer 1 principal + Timer 2 secondaire, alerte orange < 1 min, alerte rouge dépassement 8:00)
  - **Batterie de propulsion** (tension totale, tension par élément `V/c`, tension minimale enregistrée en vol, jauge visuelle LiPo, auto-détection 2S–12S et support `VFAS` / `Cels` / `A2`)
  - **Réception & Liaison** (`RxBt` + `RQly` ELRS ou `RSSI` ou tension radio `TX`)
  - **Armement moteur (`SE`)** : badge bien visible `SE ARME` (rouge) / `SE SAFE` (vert) avec filet d'alerte rouge en haut d'écran quand le moteur est armé
  - **Phase de vol active** (`NORMAL`, `VRILLE`, `DECL.`, `ATTERR.`, etc.)

---

## 1. Installation sur la carte SD de la TX15

1. Connectez votre **RadioMaster TX15** au PC en mode **Stockage USB (SD)** (ou insérez la carte microSD).
2. Copiez le contenu du dossier `SD_CARD/` directement à la racine de la carte SD :
   - `SD_CARD/WIDGETS/F3A/main.lua` → `/WIDGETS/F3A/main.lua`
   - `SD_CARD/WIDGETS/F3A/schedules.lua` → `/WIDGETS/F3A/schedules.lua`
   - `SD_CARD/WIDGETS/F3A/aresti.lua` → `/WIDGETS/F3A/aresti.lua` *(dessin Aresti vectoriel des 73 figures)*
   - `SD_CARD/SOUNDS/fr/f3a/*.wav` → `/SOUNDS/fr/f3a/*.wav` *(optionnel : sans ces fichiers, le widget fonctionne quand même en annonçant le numéro de figure avec la voix intégrée d'EdgeTX)*

> **Annonces vocales françaises (.wav 32 kHz 16-bit mono) :**
> Les **78 fichiers `.wav`** en français sont déjà générés dans `SD_CARD\SOUNDS\fr\f3a\`.
> Pour les regénérer après modification, double-cliquez simplement sur `tools\generer_voix.bat` *(ou exécutez `powershell -ExecutionPolicy Bypass -File .\tools\generate_voices.ps1`)*.

---

## 2. Ajout et réglage du widget sur la TX15

1. Sur l'écran principal EdgeTX, appuyez sur le bouton **TELE** / icône **Configuration des écrans** (`Ecran 1` ou créez un nouvel écran dédié F3A).
2. Choisissez une mise en page **Plein écran (1 zone)** (recommandé) ou **1/2 écran** (le widget s'adapte automatiquement).
3. Touchez la zone → **Sélectionner un widget** → choisissez **`F3A TX15`**.
4. Ouvrez **Réglages du widget** :

| Option | Rôle | Exemple recommandé |
| :--- | :--- | :--- |
| **`Prog`** | Programme par défaut au démarrage (`1`=Promo, `2`=Nat A, `3`=Nat B/A-27, `4`=P-27, `5`=F-27) | `2` ou `4` |
| **`SwFig`** | Inter 3 positions des figures (**`0` = `SB` automatique** : milieu = rien, tiré = suivante, poussé = précédente) | Laisser `0` (ou `SB`) |
| **`SwArm`** | Inter d'armement moteur (**`0` = `SE` automatique** : enfoncé/bas = `SE ARME`, relâché/haut = `SE SAFE`) | Laisser `0` (ou `SE`) |
| **`BattSrc`** | Capteur tension propulsion (`0` = auto-détection `VFAS` → `Cels` → `Batt` → `A2`) | `VFAS` ou `Cels` (ou laisser `0`) |
| **`Cells`** | Nombre d'éléments LiPo (`0` = auto-détection 2S–12S à la mise sous tension) | `10` (10S F3A) ou `6` (6S) ou `0` |

---

## 3. Utilisation en vol (mains libres & tactile)

### Commandes physiques sur la TX15 (actives par défaut)
- **`SB` (inter 3 positions) — Figures F3A** :
  - **Milieu (`SB-`)** : rien (position de repos).
  - **Tiré vers soi (`SB↓`)** : passe immédiatement à la **figure suivante** et lance l'annonce vocale *(revenir au milieu avant le prochain appel)*.
  - **Poussé vers l'avant (`SB↑`)** : revient immédiatement à la **figure précédente** et lance l'annonce vocale *(revenir au milieu avant le prochain appel)*.
- **`SE` — Armement moteur** :
  - **Enfoncé / Bas (`SE↓`)** : affiche **`SE ARME`** en rouge + filet rouge sous le bandeau.
  - **Relâché / Haut (`SE↑`)** : affiche **`SE SAFE`** en vert.
  - *(Si votre modèle arme dans le sens inverse sur `SE↑`, passez simplement `ARM_INVERTED = true` en haut de `main.lua`.)*

### Mode Plein Écran Tactile (480×320)
Double-tapez sur le widget (ou menu contextuel → *Plein écran*) pour afficher les 5 grands boutons tactiles en bas d'écran :
- **`<< PREC`** / **`SUIV >>`** *(ou glissement gauche/droite sur l'écran, ou molette)* : naviguer entre les figures.
- **`REPETER`** *(ou tap sur la carte de figure, ou bouton ENTER)* : réécouter l'annonce vocale.
- **`PROG`** *(ou tap sur le badge programme en haut à gauche, ou boutons PAGE)* : changer de programme instantanément.
- **`RAZ`** : revenir à la figure 01.
- **Badge `SON` / `MUET`** en haut à droite : couper ou réactiver la voix.

---

## 4. Personnaliser les figures

Toutes les figures sont stockées en clair dans `SD_CARD/WIDGETS/F3A/schedules.lua`.
Vous pouvez modifier un libellé, ajuster un coefficient `k` ou ajouter votre propre programme d'entraînement en suivant la même structure.

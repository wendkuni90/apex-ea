# Changelog — Project APEX

Le projet avance par versions clairement identifiées. On ne passe pas à la phase
suivante tant que les critères de validation ne sont pas satisfaits.

## [Non publié] — 2026-12-03
### Modifié
- Rapport technique v0.1 actualisé : compte Exness **confirmé** (Standard Cent, MT5,
  **levier 1:100**, 100 USD, EUR/USD) ; nouvel addendum §0.1, §2 (confirmé vs à vérifier),
  §5.4 (marge & levier 1:100), feuille de route et questions mises à jour.
- `docs/PLAN-v0.2.md` **révisé (révision 2)** suite à la revue stratégique : risque en devise
  réelle (`ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY`/`OrderCalcProfit`), régimes séparés
  structure+volatilité, journalisation des coûts (brut/observé/estimé), anti-look-ahead M1,
  détection symbole hors Market Watch + saisie explicite, conversion pips↔points, seuils
  configurables journalisés, interfaces des modules, règles exactes risque/marge, **preuve
  architecturale « 0 ordre »**, critères de validation mis à jour.
- `docs/CONFIGURATION.md` : nouveaux seuils (structure, volatilité, slippage estimé) + note pips.
- `docs/PLAN-v0.2.md` **révision 3** : risque brut vs total estimé (`riskGross`/`commissionEst`/
  `slippageEst`/`riskTotalEst`), commission jamais supposée nulle, conditions du SignalEngine
  **formalisées** (retracement/structure/rejet/RSI), liste anti-trading étendue + mécanisme réel
  (hook pré-commit via `core.hooksPath`), levier configurable `InpExpectedLeverage`, validation
  de cohérence des paramètres (`BLOCKED_CONFIG`), décisions ouvertes listées.
- `docs/CONFIGURATION.md` : `InpExpectedLeverage`, `InpRiskPercentCap`, `InpEnforceTotalRiskBudget`,
  `InpCommissionPerLotPerSide`, paramètres des conditions formelles du signal.
### Ajouté
- `docs/CONTEXTE-PROJET.md` : document de contexte autonome à coller dans une nouvelle discussion ChatGPT.
- (planifié, non implémenté) `tools/check_no_trading.ps1` / `.sh` + `tools/githooks/pre-commit` :
  garde-fou « 0 ordre », activé via `git config core.hooksPath tools/githooks`.

#### Révision 4 (revue stratégique #3)
- Contrôle « 0 ordre » reformulé en **défense en profondeur** (pas d'impossibilité absolue) :
  blacklist étendue (`#import`, inclusions hors projet), **limites documentées**.
- Coûts **sans double comptage** du spread (inclus dans `riskGross` via prix côté exécution) ;
  commission & slippage **aller-retour** ; tout en devise du compte.
- ADX explicite (`RangeMax=18`, `TrendMin=20`, zone [18,20[ ⇒ TRANSITION).
- Dimensionnement : arrondi **vers le bas**, risque recalculé, refus si volume min > budget,
  **jamais** de volume min forcé.
- SignalEngine : 4 conditions formalisées + **fractales anti-look-ahead** (index `≥ 1 + FractalDepth`).
- **Dashboard graphique reporté en v0.3** (v0.2 = fichiers/compteurs/états).
- `CONFIGURATION.md` : conventions coûts (spread inclus, aller-retour, devise du compte).
- `CONTEXTE-PROJET.md` mis à jour (révision 4, décisions arrêtées, transmission du plan complet).
#### Révision 5 (revue stratégique #4)
- Retracement EMA20 **symétrique** (±δ) + journalisation des retracements trop profonds.
- **Vérification numérique BUY/SELL** du spread (exemples chiffrés) : inclus une seule fois dans `riskGross`.
- **Scoring /100 entièrement formalisé** (6 composantes, poids `Σ=100` contrôlés, formules, normalisation, donnée indisponible).
- **Canal ATR du LATERAL** formalisé + **priorité des règles** de classification.
- Valeurs par défaut documentées + **historique insuffisant ⇒ 0 signal**.
- **Robustesse RiskManager** (calculs finis/valides, MIN/MAX/STEP, flottants, `REFUS_CALC_INVALIDE`) ;
  limite journalière 1 % notée **non opérationnelle en v0.2**.
- **`stopsLevel` BUY/SELL** ⇒ `REFUS_INVALID_STOPS_DISTANCE` (pas de déplacement) ; snapshot Bid/Ask unique ;
  `freezeLevel` distinct, journalisé.
- `CONFIGURATION.md` : poids & références de scoring, canal du range, `InpWarmupMargin`.
#### Révision 6 (revue stratégique #5) — 2026-12-04
Révision **uniquement documentaire** (aucun fichier de code créé/modifié). 10 corrections :
- **Scoring** : composante RR **retirée** (`rrBrut = InpTP_RR` constant, non discriminant), 15 pts
  redistribués (Align 30 / Struct 25 / Pullback 20) ; gate `rrBrut ≥ InpMinRR` conservé (`InpTP_RR ≥ InpMinRR`).
- **Invalidation fractale** : cas **structure menacée** (`ABST_STRUCT_MENACEE`) + miroir ; sélection du
  dernier swing confirmé ; **absence de fractale** (`ABST_STRUCT_ABSENTE`).
- **Alignement du volume ancré sur `volMin`** (+ `volMaxGrid`, tolérances, revalidation, **recalcul du risque**).
- **Suppression du `NaN` financier** : `riskTotalAvailable` seul état ; CSV `NA` sinon ; aucun montant `NaN`/`Inf`.
- **`barsRequis`** : chaîne volatilité **ATR→MM sommée** ; besoins réels par indicateur/TF ; 0 signal si buffer invalide.
- **Tableau des indicateurs** (nom/TF/période/méthode/shift/barres) ; « à confirmer » si non décidé.
- **`room = d×(entry−swingRef)`** défini avec le sens ; `room ≤ 0 ⇒ 0` + abstention.
- **`Configuration::Validate` renforcé** + préconditions financières runtime (equity/spread/prix/budget/marge
  finis, `entry−SL>0`, faisabilité des ratios de rejet `body+wick ≤ 1`).
- **Filtre de session** : heures serveur, fuseau de référence, DST/offset non présumés ; session **jamais**
  présentée comme filtrée tant que l'offset n'est pas vérifié (`ABST_SESSION_UNVERIFIED` optionnel).
- Livrable : `PLAN-v0.2.md` complet en R6 + traçabilité R5→R6 (§2) + déclaration « aucune implémentation ».
- `CONFIGURATION.md` : poids de scoring (5 composantes), paramètres de session, faisabilité des ratios de rejet.
#### Révision 6.1 (précisions ciblées — révision 6 acceptée, revue #5) — 2026-12-04
Révision 6 **acceptée sur le plan architectural**. 3 précisions ciblées (ni stratégie, ni poids, ni
formules, ni périmètre modifiés) :
- **ATR M15** ajouté au tableau des indicateurs (§5.6) — référence de normalisation du sous-score
  d'alignement M15 — et intégré à `barsRequis(M15)` (§5.4).
- **Contrôles runtime ATR > 0** : `ATR_M15`, `ATR_M5`, `ATR_M1`, `MM(ATR)_M1` exigés finis et strictement
  positifs avant tout usage en dénominateur/référence ⇒ `DATA_INVALIDE` sinon (§5.4).
- **Heures de session** interprétées **directement en heure serveur**, sans conversion ; l'offset GMT est
  une information de correspondance/vérification, jamais appliquée implicitement (§5.5).
- `CONFIGURATION.md` : note de conversion des heures de session / rôle de l'offset.
#### Collecte des specs réelles Exness via MT5 — 2026-12-04
Consultation seule (aucun EA, 0 ordre). Nouveau document [`docs/SPECS-EXNESS.md`](docs/SPECS-EXNESS.md) :
- Symbole réel **EURUSDc** ; digits 5 ; contrat 1000 EUR ; volumes 0.01 / 200 / 0.01 ; `stopsLevel` 0 ;
  trade « Accès complet » ; levier 1:100 ; devise compte **USC** ; mode marge Hedge.
- Spread flottant (~0,6 pip observé) ; swaps long −5.8 / short 0 / triple mercredi ; sessions en heure serveur.
- À lire au runtime : tick value/size, freeze level. À confirmer : commission, offset GMT serveur, approvisionnement.
- `CONFIGURATION.md` : `InpSymbol` par défaut `EURUSDc` + bloc « valeurs confirmées » + renvoi vers `SPECS-EXNESS.md`.
#### Compléments de collecte + confidentialité — 2026-12-04
- **Offset serveur ↔ UTC = +00:00 provisoire** (relevé serveur 07:01 / UTC 07:01:12 ; minute seulement) ⇒
  `offsetVerified=false`, `sessionBasis=SERVER_RAW` ; 2e relevé à la seconde près + DST requis.
- **Commission documentée à 0** (Exness Standard Cent sans commission ; source Centre d'aide Exness, 2026-12-04) ;
  **non figée** : `InpCommissionPerLotPerSide` reste `-1` (UNAVAILABLE). Coût total ≠ 0 (spread+swap).
- **Pas de démo Standard Cent** : compte réel laissé à **zéro**, dimensionnement sur équité réelle, tests du
  RiskManager à **équités fictives** identifiées (jamais d'équité inventée ni de volume min forcé).
- **Confidentialité** : numéro de compte complet **retiré** des fichiers du dépôt (subsiste dans le message
  du commit `d58be0d`, historique local jamais poussé).
- `CONFIGURATION.md` : offset observé (provisoire), note commission ; `SPECS-EXNESS.md` enrichi (offset, démo, précautions).
#### Relevé runtime `APEX_ReadSpecs` — 2026-12-04 : collecte terminée
Script MQL5 de **consultation seule** (lecture `SymbolInfo*`, aucun ordre). Valeurs runtime **confirmées** :
- Tick size **0.00001**, tick value **1.00 USC** (profit=loss), **freeze level 0**, point 0.00001.
- Trade mode **4 (FULL)**, exécution **2 (MARKET)**, remplissage **3 (FOK|IOC)**.
- **Offset serveur confirmé à la seconde** : 07:55:10 serveur = 07:55:10 UTC ⇒ **UTC+00:00**,
  `offsetVerified=true` (DST à re-vérifier).
- Spread observé **~0,6 pip** (3 relevés ~08:00 serveur) ; relevés LDN/NY + fin de journée à compléter.
- `CONFIGURATION.md` / `SPECS-EXNESS.md` : valeurs runtime confirmées, offset vérifié, spread observé.
#### APEX v0.2 — Lot 0 : garde-fous « 0 ordre » + squelette inerte — 2026-12-04
**Autorisation d'implémentation v0.2 accordée par ChatGPT** (réf. PLAN §6.1) ; **Lot 0 validé puis livré**.
Analyse seule, **0 ordre** — premières lignes de code MQL5 du projet.
- `tools/check_no_trading.{sh,ps1}` (créés) : scan statique « 0 ordre » (PLAN §12) ; blacklist des primitives
  d'exécution + **liste blanche** de calcul pur (`OrderCalcProfit`, `OrderCalcMargin`).
- `tools/githooks/pre-commit` (créé) : refuse le commit si le scan échoue (activé via `core.hooksPath` ; testé end-to-end).
- `src/Include/APEX/Types.mqh` (créé) : `ENUM_APEX_MODE`, `ENUM_APEX_STATE`, `APEX_VERSION`.
- `src/Include/APEX/Logger.mqh` (créé) : `CApexLogger` (console + fichier optionnel), utilitaire pur.
- `src/Experts/APEX/APEX.mq5` (créé) : squelette **inerte** (`OnTick()` vide ; aucune primitive d'exécution).
- `docs/CONFIGURATION.md` (modifié) : `barsRequis` corrigé → formules **par TF** (PLAN §5.4, chaîne ATR→MM sommée).
- **Contrôles 6/6** : scan propre + violation détectée + hook bloquant (testé) ; compilation MetaEditor **0/0**
  (après retrait de `#property version "0.20"` → *warning 68* MQL5 Market ; versioning via `APEX_VERSION`) ;
  Strategy Tester EURUSDc M1 (26→30 nov. 2026, 16 919 ticks) **0 transaction** (solde 10 000→10 000 USD).
- Décisions complémentaires (non câblées au Lot 0) : session **00–24**, `start==end` = fenêtre complète, commission **`-1`**.
- Commits : `4e9bcf7` (Lot 0) + `443b38c` (correctif 0/0).

#### APEX v0.2 — Durcissement du dispositif « 0 ordre » (revue de sécurité) — 2026-12-04
Micro-lot **exclusivement dédié au garde-fou** (aucun fichier fonctionnel modifié ; aucun module démarré ;
liste blanche strictement `OrderCalcProfit`/`OrderCalcMargin`). Suite à la lacune **T7** (le hook analysait
le working-tree, pas l'index) :
- **Scan de l'index git** : le scanner lit le **contenu réel de l'index** (`--staged` ; `git ls-files` +
  `git show :path`) = ce qui sera committé. Le hook appelle `--staged`. Mode `--worktree` conservé par défaut.
- **Couverture** : **toutes** les sources MQL5 de l'index sous `src/` (et `tests/` dès son introduction).
- **Casse harmonisée** : détection **insensible à la casse** en Shell **et** PowerShell (ex. `ordersend` capturé).
- **`#include` renforcé** : interdits = `<…>`, chemins absolus (`/…`, `X:\…`), antislash/slash hors projet ;
  autorisés = nom simple `*.mqh/.mq5` ou chemin se terminant par `Include/APEX/<fichier>` (antislash normalisé).
- **Échec sécurisé** : `src/` absent ⇒ code 2 ; aucune source MQL5 ⇒ code 1 ; hors dépôt en `--staged` ⇒ code 2 ;
  toute erreur de lecture/énumération ⇒ code ≠ 0 (**jamais** un succès).
- **Tests** : T1–T7 rejoués + antislash + chemins absolus + staged-puis-supprimé (désormais **capturé**) +
  fichier modifié-staged + non-staged + `src/` vide/absent + parité Shell/PowerShell. Compilation **0/0** (inchangée).
- Fichiers : `tools/check_no_trading.sh`, `tools/check_no_trading.ps1`, `tools/githooks/pre-commit`.

#### APEX v0.2 — Lot 0.1.1 : corrections complémentaires du garde-fou « 0 ordre » — 2026-12-04
Micro-lot **exclusivement garde-fou** (aucun `.mq5/.mqh` touché ; aucun module démarré ; liste blanche
strictement `OrderCalcProfit`/`OrderCalcMargin`). Trois défauts corrigés :
- **Confinement RÉEL des `#include`** : le chemin est **résolu relativement au fichier** qui le contient
  (normalisation lexicale `.`/`..`), puis l'appartenance **réelle** à `src/Include/APEX/` est vérifiée —
  plus de simple test de suffixe. `../../repertoire_externe/Include/APEX/Types.mqh` (même suffixe, hors
  dossier) est désormais **refusé** ; en `--staged`, la cible doit exister dans l'index.
- **Portabilité shell** : scanner **déclaré et exécuté en bash explicite** (`#!/usr/bin/env bash`) ; le hook
  invoque `bash` (plus de `sh`) avec **garde fail-closed** si `bash` est introuvable. Même interprète dans
  les tests et le hook réel.
- **Erreurs de lecture jamais = succès** : codes retour `grep` vérifiés (`≥2` ⇒ échec), `git show/ls-files`
  contrôlés, lecture illisible ⇒ code 2 — des deux côtés (bash **et** PowerShell).
- Extensions `.MQH/.MQ5` **insensibles à la casse** ; **noms avec espaces** gérés ; **tab/newline refusés** ;
  **liens symboliques refusés** (worktree `find -type l` ; index mode `120000`).
- **Tests** : batterie T1–T7 + INC-TRAV-1/2/3 + INC-SYM + READ-1/2 + PATH-1 + EXT-1 + SRC/IDX/OPT, **parité
  bash↔PowerShell** (21/21), + HOOK-1/2 (propre autorisé / interdit refusé, HEAD inchangé) + SH-1/2. Compilation
  MetaEditor **0/0** (inchangée, `src/` intact).
- Fichiers : `tools/check_no_trading.sh`, `tools/check_no_trading.ps1`, `tools/githooks/pre-commit`.

#### APEX v0.2 — Lot 0.1.2 : corrections complémentaires du garde-fou « 0 ordre » — 2026-12-04
Micro-lot **exclusivement garde-fou** (aucun `.mq5/.mqh`, aucun module ; liste blanche inchangée). Quatre points :
- **`find` fail-closed (bash)** : sortie NUL capturée en fichier, **code retour de `find` contrôlé** ; une
  énumération partielle ou en échec ⇒ **code 2** (jamais un succès). Test FIND-1 (stub `find` KO).
- **`lexnorm()` sans expansion de motifs** : découpage par `read -ra` (plus `for seg in $p`) ; `*`, `?`, `[]`
  traités **littéralement** (aucun glob système). Politique identique bash/PowerShell. Tests PATH-2.
- **Noms TAB/LF/CR** : énumération **NUL-terminée partout** (git `ls-files -s -z` ; PowerShell lit la sortie
  brute via un process pour ne pas découper sur les newlines) ; rejet **avant** tout filtrage (aucune source
  silencieusement ignorée). git refuse d'ailleurs ces noms à l'entrée de l'index (état inatteignable) ; la garde
  reste une défense en profondeur (tests PATH-3/PATH-4).
- **Cohérence scanner exécuté ↔ committé** : le hook refuse le commit si l'un des 3 fichiers de sécurité
  (`check_no_trading.sh/.ps1`, `githooks/pre-commit`) **diffère entre l'index et le working tree**, garantissant
  que le scanner qui valide est bien celui qui sera committé. Tests HOOK-3 (autorisé) / HOOK-4/5/6 (refusés).
- **Tests** : non-régression 0.1/0.1.1 (21/21 parité) + FIND-1, PATH-2/3/4, HOOK-3..6. Compilation **0/0**,
  `src/` intact.
- Fichiers : `tools/check_no_trading.sh`, `tools/check_no_trading.ps1`, `tools/githooks/pre-commit`.

#### APEX v0.2 — Lot 0.1.3 : parser staged PowerShell fail-closed — 2026-12-04
Correction ciblée (périmètre : **`tools/check_no_trading.ps1`** uniquement + journaux).
- Le parsing de `git ls-files -s -z` **n'ignore plus silencieusement** un enregistrement inattendu : TAB absent,
  métadonnées incomplètes ou mode/sha/stage invalides ⇒ **`Fail-Op` / code 2** (fail-closed). Validation
  structurelle complète (`^[0-7]{6} (40|64 hex) [0-3]$`) **avant** extraction du mode.
- Tests (bloc de parsing réel extrait du fichier) : sans TAB ⇒ 2 ; méta incomplète ⇒ 2 ; mode invalide ⇒ 2 ;
  stage invalide ⇒ 2 ; enregistrement normal ⇒ inchangé ; index vide ⇒ 1 (refus ultérieur). Non-régression
  bash+PowerShell **21/21 parité** (dont mode staged) + cas 0.1.2. Compilation **0/0**, `src/` intact.
- Fichier : `tools/check_no_trading.ps1`.

#### APEX v0.2 — Lot 0.1.4 : parser staged PowerShell — tolérance stricte du NUL terminal — 2026-12-04
Correction ciblée (périmètre : **`tools/check_no_trading.ps1`** + journaux).
- Le `continue` sur **tout** enregistrement vide tolérait des NUL parasites. Désormais **seul le NUL terminal
  final** (ou l'unique élément vide d'un index vide) est toléré ; tout élément vide **initial ou intermédiaire**
  ⇒ **`Fail-Op` / code 2**. Boucle indexée distinguant la position du vide.
- Tests (bloc réel) : flux vide ⇒ 0 item (refus code 1 ultérieur) ; valide + NUL final ⇒ accepté ; double NUL
  intermédiaire ⇒ 2 ; NUL initial ⇒ 2 ; NUL seul ⇒ 2. Non-régression parser 0.1.3 (sans TAB/mode invalide ⇒ 2)
  + batterie 0.1/0.1.1 **21/21 parité** + cas 0.1.2. Compilation **0/0**, `src/` intact.
- Fichier : `tools/check_no_trading.ps1`.

#### APEX v0.2 — Lot 0.1.5 : parité structurelle du parser Bash — 2026-12-04
Correction ciblée (périmètre : **`tools/check_no_trading.sh`** + tests + journaux). Le parser staged bash
applique désormais la **même validation structurelle** que PowerShell (0.1.3/0.1.4) :
- TAB obligatoire ; métadonnées validées **intégralement** (`^[0-7]{6} (40|64 hex) [0-3]$`) avant extraction du
  mode ; enregistrement vide intermédiaire/initial (NUL en trop) ⇒ **code 2** ; NUL terminal final toléré
  (non compté comme enregistrement avec `read -d ''`) ; rejet TAB/LF/CR des noms conservé.
- Tests (via stub `git` injectant un flux fabriqué) : sans TAB / méta incomplète / mode / sha / stage invalides
  ⇒ 2 ; enregistrement normal ⇒ 0 ; flux vide ⇒ 1 ; NUL initial / intermédiaire ⇒ 2 ; NUL terminal ⇒ 0.
  Non-régression batterie **21/21 parité** + cas 0.1.2 + parsers PS 0.1.3/0.1.4. Compilation **0/0**, `src/` intact.
- Fichier : `tools/check_no_trading.sh`.

#### APEX v0.2 — Lot 1 : module de configuration & `Validate` — 2026-12-04
**Autorisation d'implémentation du Lot 1 accordée par ChatGPT.** Analyse seule, **0 ordre** ; périmètre
strict : **configuration + validation**, aucun autre module (SpecGuard/RiskManager/MarketAnalyzer/… non
démarrés), **aucune** primitive d'exécution. Commit **local** sur `main`, **non poussé**.
- `src/Include/APEX/Configuration.mqh` (créé) : **tous** les paramètres `input` (surface de configuration,
  cf. `docs/CONFIGURATION.md`), structure d'instantané `SApexConfig`, et `CApexConfiguration` :
  - `Load(cfg)` : copie les `input` dans le snapshot + **finitude** de toutes les valeurs numériques
    (`CheckFinite`, `MathIsValidNumber` — PLAN §5.1).
  - `Validate(cfg)` : **fonction pure** de cohérence (PLAN §5.1) ⇒ `ST_READY` ou `ST_BLOCKED_CONFIG`
    (risque, ADX, volatilité, périodes EMA, ratios de rejet + faisabilité `corps+mèche ≤ 1`, RSI pullback,
    structure, sorties avec **`InpTP_RR ≥ InpMinRR`**, canal range, filtres/coûts, levier, **Σpoids = 100**
    sur 5 composantes, références de normalisation `> 0`, `InpADX_RefHigh > InpADX_TrendMin`, warm-up).
  - `LogSnapshot(cfg)` : aperçu journalisé au démarrage (reproductibilité).
- `src/Experts/APEX/APEX.mq5` (modifié) : `OnInit` enchaîne `Load` → `Validate` ; config invalide ⇒
  journal + `INIT_PARAMETERS_INCORRECT` (état `ST_BLOCKED_CONFIG`). `OnTick` reste **inerte** (aucune
  évaluation au Lot 1). Les `input` `InpMode`/`InpTradingEnabled` déménagent dans `Configuration.mqh`.
- `src/Include/APEX/Types.mqh` (modifié) : `APEX_VERSION` → `0.2.0-lot1`.
- Heures de session `Inp*SessionHour` : **placeholder `0/0`** (= fenêtre complète selon la décision
  `start==end`), **non validées** au Lot 1 (filtre de session = Lot 5).
- **Contrôles** : compilation MetaEditor **0/0** ; scan « 0 ordre » (bash + PowerShell, worktree + staged)
  **propre** (4 sources) ; hook pré-commit **bloquant** ; **40/40** tests `Validate`/`CheckFinite`
  (1 valide + 34 règles cassées + 3 cas valides-limites + finitude NaN), exécutés via Strategy Tester
  (mode calculs mathématiques) sur un harnais **hors dépôt**.

#### APEX v0.2 — Lot 1 (revue ChatGPT) : durcissement de `Validate` — 2026-12-05
Deux corrections ciblées demandées à la revue du commit `70ff83f` (périmètre inchangé : Configuration +
Validate ; aucune autre modification ; 0 ordre ; scanner inchangé ; valeurs par défaut inchangées).
- **Poids de scoring — bornes individuelles** : `Validate` exige désormais **chaque** poids `≥ 0`
  (`InpW_Align/Struct/Momentum/Pullback/Exec`) **en plus** de `Σ = 100`. Une config avec un poids négatif
  compensé pour garder une somme de 100 est **refusée**.
- **Mode analyse seule — contrôle strict** : `Validate` impose `InpMode == MODE_ANALYSE_SEULE` **et**
  `InpTradingEnabled == false` ⇒ sinon `ST_BLOCKED_CONFIG` (motif explicite). `OnInit` ne se contente plus
  d'un simple avertissement : le refus est **dur** (les `Warn` redondants retirés).
- **Tests** : **45/45** (ajout de `mode_non_analyse`, `mode_demo`, `trading_active`,
  `poids_negatif_somme100` ⇒ bloqués ; `poids_zero_somme100_OK` ⇒ `ST_READY`). Compil **0/0** ;
  scan bash+PowerShell (worktree+staged) propre ; hook bloquant.

#### APEX v0.2 — Lot 2 : `SpecGuard` + `Validate` — 2026-12-05
**Autorisation d'implémentation du Lot 2 accordée par ChatGPT** (Lot 1 validé/clos, commit `40dd400`
accepté). Analyse seule, **0 ordre** ; périmètre strict : SpecGuard + son intégration + tests ; aucun autre
module (RiskManager L3 / MarketAnalyzer L4 / SessionFilter-SignalEngine L5 non démarrés) ; **aucune**
primitive d'exécution ; scanner « 0 ordre » **inchangé**. Commit **local** sur `main`, **non poussé**.
- `src/Include/APEX/SpecGuard.mqh` (créé) : structures `SymbolSpecs`/`AccountSpecs` (PLAN §11, + champs de
  gating `tradeMode`/`execMode`/`fillingFlags` lus au runtime) et `CApexSpecGuard` :
  - `ResolveSymbol` (PLAN §5.2) : `InpSymbol` renseigné ⇒ existence via **`SymbolExist`** (autorité) +
    `SymbolSelect` *best-effort* ; vide ⇒ énumération des candidats `EURUSD` (1 ⇒ ok ; 0 ou >1 ⇒ `BLOCKED_SPECS`).
  - `ReadSymbolSpecs` / `ReadAccountSpecs` : **lecture dynamique** (`SymbolInfo*` overloads booléens,
    `AccountInfo*`), jamais de valeur codée en dur ; calcule `pip` (pipFactor 3/5⇒10) et `volMaxGrid` (§5.3).
  - `Validate` : **fonction pure** (PLAN §5.3 + attentes projet) ⇒ `ST_READY` / `ST_BLOCKED_SPECS` : symbole
    exact = `InpSymbol`, digits/point/tickSize/tickValue/contractSize `> 0`, volMin/volStep `> 0`,
    `volMin ≤ volMax`, `volMaxGrid ≥ volMin`, stops/freeze `≥ 0`, **`TRADE_MODE == FULL`**, exec mode connu,
    masque de remplissage `≠ 0`, **`ACCOUNT_LEVERAGE == InpExpectedLeverage`**, équité **finie & > 0**, devise lisible.
  - `Run` (resolve→read→validate) + `LogSpecs`.
- `src/Experts/APEX/APEX.mq5` (modifié) : `OnInit` enchaîne config `Validate` puis `SpecGuard.Run` ; specs
  incohérentes ⇒ journal + `INIT_FAILED` (`ST_BLOCKED_SPECS`). `OnTick` reste **inerte**.
- `src/Include/APEX/Types.mqh` (modifié) : `APEX_VERSION` → `0.2.0-lot2`.
- **Résolution du symbole (commit initial `a69f107`)** : `ResolveSymbol` s'appuyait sur `SymbolExist` +
  `SymbolSelect` best-effort. **Revu au Lot 2-revue (entrée suivante)** : retour au comportement littéral du plan §5.2.
- **Commission** : `SpecGuard` ne calcule aucun coût ; `InpCommissionPerLotPerSide = -1` reste **UNAVAILABLE**
  (jamais assimilé à 0).
- **Contrôles** : compilation MetaEditor **0/0** ; scan « 0 ordre » (bash + PowerShell, worktree + staged)
  **propre** (5 sources) ; hook pré-commit **bloquant** ; **31/31** tests (30 logique pure `Validate`/
  `VolMaxGrid` : baseline + 21 incohérences bloquées + 5 valides-limites + 3 grille ; **+1 intégration**
  lecture dynamique réelle EURUSDc via Strategy Tester ⇒ `ST_READY`).

#### APEX v0.2 — Lot 2 (revue ChatGPT) : finitude + robustesse lecture compte + §5.2 confirmée — 2026-12-06
Corrections ciblées demandées à la revue du commit `a69f107` (périmètre Lot 2 inchangé ; 0 ordre ; scanner
& valeurs par défaut inchangés).
- **Finitude stricte** : `Validate` ajoute `MathIsValidNumber()` sur `point`, `tickSize`, `tickValue`,
  `contractSize`, `volMin`, `volMax`, `volStep`, `volMaxGrid` (le test `value > 0` seul **ne rejette pas**
  `+inf`). Le résultat de `VolMaxGrid()` est ainsi contrôlé fini.
- **`ReadAccountSpecs` durci** : `ResetLastError()` avant lectures + contrôle `GetLastError()` ⇒ une lecture
  en échec n'est plus présumée valide ; les **valeurs** restent validées par `Validate` **avant tout usage**.
  `marginMode` : **lu & journalisé**, **non bloquant** (le PLAN n'impose aucune contrainte — aucune contrainte
  stratégique ajoutée).
- **Résolution §5.2 — retour au littéral du plan** : `SymbolSelect(…, true)` ; échec ⇒ `BLOCKED_SPECS`.
  **Preuve reproductible (Strategy Tester)** : en barres/prix d'ouverture (env. valide) `SymbolExist=true`,
  `SymbolSelect=true (err=0)`, `SymbolInfo*` lisible ⇒ `Run` ⇒ `ST_READY`. En « calculs mathématiques »
  `SymbolExist=true` mais `SymbolSelect=false (4305)` **ET** `SymbolInfo*=false (4301)` : le symbole n'y est
  pas chargé (lectures impossibles) ⇒ bloquer est **correct**. L'adaptation `SymbolExist` du commit `a69f107`
  **n'était donc pas justifiée** (l'échec de `SymbolSelect` coïncide avec l'échec des lectures) ⇒ **revert**.
- **Tests** : **41/41** (ajout de 8 cas `+inf` ⇒ bloqués, `equite_+inf` ⇒ bloqué, `VMG_fini`, + bloc de
  preuve `SymbolExist`/`SymbolSelect`/`SymbolInfo*` en 2 modèles). Compil **0/0** ; scan bash+PowerShell
  (worktree+staged) propre (5 sources) ; hook bloquant.

#### APEX v0.2 — Lot 2 (correction finale ChatGPT) : finitude de `pip` + cohérence du harnais — 2026-12-06
Correction ciblée demandée à la revue du commit `5053a75` (rien d'autre modifié ; 0 ordre ; scanner, valeurs
par défaut et formules inchangés ; aucun Lot 3).
- **`Validate`** : `pip` contrôlé **fini et strictement positif** (`MathIsValidNumber(s.pip)` + `> 0`), juste
  après `point` ⇒ sinon `ST_BLOCKED_SPECS`. Tests ajoutés : `pip_+inf`, `pip_NaN`, `pip<=0` ⇒ bloqués.
- **Harnais (hors dépôt) rendu cohérent**, deux scénarios distincts via `InpScenario` :
  **1 — barres/ticks (tests positifs)** : logique pure + preuve « select OK & lecture OK » + intégration
  attendue `ST_READY` ⇒ **45/45** ; **2 — calculs mathématiques (preuve négative)** : `SymbolSelect` échoue
  (4305) **et** lecture `SymbolInfo*` échoue (4301) ⇒ intégration **attendue** `ST_BLOCKED_SPECS`, comptée
  comme réussite ⇒ **2/2**. Libellé erroné « lecture possible malgré SymbolSelect » remplacé par un libellé
  conditionnel (« lecture SymbolInfo* IMPOSSIBLE (symbole non chargé) » quand la lecture échoue).
- Compil **0/0** ; scan bash+PowerShell (worktree+staged) propre (5 sources) ; hook pré-commit exécuté.

#### Garde-fou « 0 ordre » — parité de la règle `Order*()` (option A, autorisée par ChatGPT) — 2026-12-06
Défaut révélé au Lot 3 : la règle « `Order*` hors liste blanche » différait entre scanners — bash = **appels**
`Order…(` ; PowerShell = **tout jeton** `Order…`, même sans parenthèse et en sous-chaîne (`ENUM_ORDER_TYPE`,
`ORDER_TYPE_BUY`). Le PowerShell refusait donc l'appel licite `OrderCalcProfit(ORDER_TYPE_BUY, …)` alors que le
hook (bash) l'acceptait.
- **Correctif** : les deux scanners détectent désormais les **appels de fonction** `\bOrder[A-Za-z0-9_]+\s*\(`
  (limite de mot, expressions alignées). **Liste blanche inchangée** (`OrderCalcProfit`, `OrderCalcMargin`) ;
  **liste noire et autres règles inchangées**.
- **Banc de parité** (dépôt git temporaire, vrais scanners + vrai hook ; worktree **et** staged) : **28/28** —
  `ENUM_ORDER_TYPE`/`ORDER_TYPE_BUY`/`ORDER_TYPE_SELL`/`OrderCalcProfit(`/`OrderCalcMargin(` acceptés ;
  `OrderSend(`, `OrderSend (`, `OrderGetTicket(`, `OrderSelect(`, `OrderSendAsync(`, `CTrade`, `CExpertTrade`,
  `MqlTrade*`, `TRADE_ACTION_DEAL`, `#include <Trade/…>`, `#import` refusés ; résultats identiques bash ↔ PowerShell ;
  hook : commit propre accepté, commit interdit refusé. Avant correctif : **19/28** (parité rompue).
- Conséquence assumée de la limite de mot : un identifiant **utilisateur** contenant `Order` en milieu de nom
  (`ApexOrderGetX(`) n'est plus signalé ; les fonctions MQL5 `Order*` (toujours en début de mot) restent détectées.

#### APEX v0.2 — Lot 3 : `RiskManager` + tests à équités fictives — 2026-12-06
Autorisé par ChatGPT. Périmètre strict : `src/Include/APEX/RiskManager.mqh` (nouveau) ; aucun autre module
modifié (`APEX.mq5`, `Types.mqh`, `Configuration.mqh`, `SpecGuard.mqh` inchangés) ; 0 ordre.
- **PLAN §8.0** : préconditions finies/cohérentes (équité > 0, Bid/Ask > 0, spread ≥ 0, SL/TP finis,
  `|entry − SL| > 0`, SL côté perte et TP côté gain, marge libre ≥ 0, budget > 0, direction ±1, specs
  dénominateurs ; règles §5.1 de risque/coûts ré-appliquées en défense) ⇒ sinon `REFUS_CALC_INVALIDE`.
- **§8.1** : budget → perte à `volMin` (`OrderCalcProfit`) → `REFUS_RISQUE_MIN_LOT` (jamais de volume forcé) →
  `volCand` → alignement **ancré sur `volMin`** (vers le bas) → plafond `volMaxGrid` → validation MIN/MAX/STEP →
  **recalcul obligatoire** → `REFUS_RISQUE` si `riskGross > budget`.
- **§8.2** : `pipMoney`, slippage aller-retour ; commission `< 0` ⇒ `UNAVAILABLE`, total **non calculé**, rendu
  **`NA`** ; `≥ 0` ⇒ `MANUAL` ; total non fini ⇒ refus ; flag seul en v0.2, refus si `InpEnforceTotalRiskBudget`.
- **§8.3** : `OrderCalcMargin` invalide ⇒ `REFUS_CALC_INVALIDE` ; marge > marge libre ⇒ `REFUS_MARGE`.
- **§8.4** : `entryFill` = Ask (BUY) / Bid (SELL), `close = SL` ⇒ spread compté une seule fois.
- **Équité et marge libre injectées** (aucune lecture `AccountInfo*`, aucun `input`) ; calculateur injecté
  `IApexCalc` (production : `CApexMt5Calc` = `OrderCalcProfit`/`OrderCalcMargin`).
- **Tests : 104/104** (harnais hors dépôt, testeur en barres, dépôt **USC**, équités **fictives** 100/500/1000 USC
  + équité réelle 0 ⇒ refus ; recalcul, plafond, marge, §8.4, coûts, convention commission, NaN/±Inf, retours
  MT5 invalides, grille de volume). Compil **0/0** ; scans bash+PowerShell (worktree+staged) propres (6 sources).

#### APEX v0.2 — Lot 4 : `MarketAnalyzer` (structure & volatilité, journal seul) — 2026-12-07
Autorisé par ChatGPT avec les arbitrages Q1–Q6. Fichiers : `src/Include/APEX/MarketAnalyzer.mqh` (nouveau) et
branchement minimal de `src/Experts/APEX/APEX.mq5` (Q6 a). Aucun autre module modifié ; 0 ordre ; aucun signal.
- **PLAN §6** : structure HAUSSIER/BAISSIER/LATERAL/TRANSITION (priorités 2→4), canal LATERAL `EMA20_M5[i]`,
  `w = InpRangeChannelATR × ATR_M5[1]`, `i ∈ [1,N]` (Q2) ; désaccord M15/M5 (Q1) ; volatilité
  `atrRatio = ATR_M1[1] / SMA(série ATR, InpVol_ATR_MA_Period)` ⇒ FAIBLE/NORMALE/ELEVEE/EXTREME (EXTREME
  laisse la structure classée).
- **PLAN §5.4** : `barsRequis` (3 formules littérales) + `Bars(M5) ≥ reqEMA(Mid) + N` (Q3) ⇒ `DATA_INSUFFISANTE` ;
  copie incomplète ou valeur non finie ⇒ `DATA_INVALIDE` ; `ATR_M5[1]`, `ATR_M1[1]`, `MM(ATR)_M1[1]` > 0.
- TF lus dans le snapshot (Q4) ; pas de module `MarketData`, uniquement les 9 handles du §6 (Q5) ; fournisseur
  injecté `IApexMarketData` (production `CApexMt5MarketData`). Aucune lecture à l'index 0.
- **`APEX.mq5`** : `Init` dans `OnInit`, classification + journal à chaque nouvelle bougie M1 dans `OnTick`,
  `Release` dans `OnDeinit`.
- **Tests : 143/143** (harnais hors dépôt : logique pure, fournisseur simulé, intégration testeur EURUSDc
  2 754 bougies avec recalcul indépendant ATR/MM/containment, 0 transaction) ; deux exécutions identiques.
- **Revue ChatGPT (C1–C3)** : nouvelle bougie détectée même si les handles sont indisponibles ⇒ `DATA_INVALIDE`
  journalisé (structure/volatilité `NA`) ; `Read1` et lecture de l'heure exigent nombre copié **et** taille = 1 ;
  texte du journal extrait dans `StateText` (testable). ATR `iATR` (SMA du TR, §6) et ADX `iADXWilder` confirmés.

#### APEX v0.2 — Lot 5 : `SessionFilter` (journal seul) — 2026-12-07
Autorisé par ChatGPT (A1(b) : SessionFilter uniquement ; arbitrages S1–S6, U1–U5). Fichiers :
`src/Include/APEX/SessionFilter.mqh` (nouveau), branchement minimal de `src/Experts/APEX/APEX.mq5`,
`docs/CONFIGURATION.md`, `docs/DECISIONS.md`. Aucun autre module modifié ; 0 ordre ; aucun signal, aucun CSV.
- **PLAN §5.5** : fenêtre `[start, end[` en heures entières, passage de minuit (`start > end`), `start == end` =
  fenêtre complète ; heures **serveur brutes**, offset jamais appliqué, `sessionBasis = SERVER_RAW` partout.
- **Heure de session (S1)** : horodatage d'**ouverture** de la bougie courante `[0]` du TF d'entrée
  (`CopyTime(symbol, tfEntry, 0, 1)`), et non l'heure d'arrivée du tick ; lecture contrôlée a→g (`barTime > 0`,
  copie = 1, taille = 1, `tDecision > 0`, `tDecision > barTime`, `TimeToStruct` réussi, heure ∈ [0,23]).
- **États** : `DANS_FENETRE` (OK) / `HORS_FENETRE` (`ABST_SESSION`) / `NON_VERIFIEE` (`ABST_SESSION_UNVERIFIED`)
  en INFO ; `HEURES_INVALIDES` (`ABST_SESSION`), `HEURE_ILLISIBLE` et `NON_INITIALISE` (`DATA_INVALIDE`) en WARN.
  Priorité stricte ; **aucune erreur ne peut produire `DANS_FENETRE`**. Heures 0–23 contrôlées par `Init` (Lot 1
  inchangé) ; échec d'`Init` ⇒ `INIT_SUCCEEDED` conservé + état d'erreur à chaque bougie (S2).
- **`APEX.mq5`** : `Init` + `LogConfig` (étape 6 d'`OnInit`) ; `Evaluate` + `LogState` après le journal du
  MarketAnalyzer, une ligne par nouvelle bougie M1 (S4). Le MarketAnalyzer n'est pas filtré par la session (S3).
- **Tests** : 50/50 (harnais hors dépôt : 13 824 cas `InWindow` exhaustifs, contrôles a→g, priorités, `Init`,
  aucune valeur résiduelle) ; intégration EA réel 5 configurations, 26/11→02/12/2026 (5 745 bougies) : 0 écart au
  recalcul indépendant, `bar0` = successeur réel de `bar1` (week-end et pauses quotidiennes) ; 0 transaction ;
  lignes « Marche | » identiques à `0af42d8` ; non-régression Lots 3 (104/104) et 4 (198/198).

#### APEX v0.2 — Lot 6 : `SignalEngine` + scoring (journal seul) — 2026-12-11
Contrat Lot 6 **v3.5 rév. 4 approuvé** (SHA-256 `55b04603…a152df`), plan d'implémentation accepté. Fichiers :
`src/Include/APEX/SignalEngine.mqh` (nouveau), `src/Experts/APEX/APEX.mq5` (cinq blocs A-14 uniquement),
`CHANGELOG.md`, `docs/DECISIONS.md`, `docs/CONFIGURATION.md`. Aucun autre module modifié ; 0 ordre ; journal seul.
- **Moteur** : `Init` E0–E5 (9 handles via un fournisseur propre `IApexSignalData`, `denAdx` et `minDist` contrôlés),
  `Run` (portes 1–6, copies contrôlées en nombre et taille, snapshot `SymbolInfoTick` unique, `Evaluate`), contrôles
  7 / 7b / 7c, synchronisation T1–T6, conditions (A)–(D), SL/TP/`rrBrut`, `room`, `stopsLevel`, score /100 à
  5 composantes, 19 codes et priorité des rangs 1 à 10 ; compteur de setup ; `LogConfig`, `LogResult`, `LogSummary`.
- **Finitude** : uniquement `MathIsValidNumber` ; aucune valeur non finie écrite au journal (`NA`) ; nombres au
  format `%.17g` (aller-retour exact).
- **`APEX.mq5`** : inclusion + `g_signalData` / `g_signal` ; `Init` + `LogConfig` (étape 7 d'`OnInit`) ;
  `Run` + `LogResult` après le journal de session ; `LogSummary` + `Release` au début d'`OnDeinit` ; textes l.15 et
  l.51. `APEX_VERSION` intouché.
- **Tests** : harnais hors dépôt **256/256**, deux exécutions identiques ; verdict FTZ/DAZ du harnais `off/off`
  cohérent ; U19/U20 contre la référence Python v4 gelée : **882 valeurs, 0 écart** (bit à bit). Intégration EA
  26/11→02/12/2026 (5 745 bougies, 6 configurations) : 0 transaction, lignes « Marche » et « Session » identiques à
  `141f745`, recalcul indépendant **2 440 évaluations, 0 écart** (RSI de Wilder, fractales, SL/TP/score/code).
- **Validé le 2026-12-11** (Eliel) : amendement documentaire r4a approuvé (SHA-256 `705531af…`) ; U18 satisfait en
  build 6380 (FTZ/DAZ off) ⇒ U19c7+ satisfait ; tests R déterministes (deux exécutions identiques) ; arbitrage
  du §15 (liste limitée aux fonctions d'accès au marché, au terminal et aux opérations) ; 8/8 critères du §14.4.

#### APEX v0.2 — Lot 7 : `ExecutionEngine` papier + `PerformanceTracker` (0 ordre) — 2026-12-11
Contrat Lot 7 **v5.1 approuvé** (SHA-256 `1947464b…`), modifié par les deltas **v5.2b** (`ce70edb1…`) et **v5.3**
(`f40823c4…`), approuvés par Eliel. Fichiers : `src/Include/APEX/ExecutionEngine.mqh` (nouveau),
`src/Include/APEX/PerformanceTracker.mqh` (nouveau), `src/Experts/APEX/APEX.mq5` (six blocs délimités), `CHANGELOG.md`,
`docs/DECISIONS.md`. Aucun module gelé modifié ; 0 ordre ; aucune action marché.
- **`ExecutionEngine`** : `Process` (A1–A3) appelle `RiskManager::Size` seulement pour `SIG_EMIS`, avec le compte
  (`ACCOUNT_EQUITY`, `ACCOUNT_MARGIN_FREE`) lu une fois par un fournisseur injecté ; aucune nouvelle cotation ; compte
  illisible ⇒ étape `COMPTE_ILLISIBLE`. Enregistreur papier : `apex_specs_AAAAMMJJ_HHMMSS.csv` (104 lignes : META,
  SYMBOLE, COMPTE, CONFIG, BARS) et `apex_paper_….csv` (59 colonnes, une ligne par évaluation), suffixe `_001`…`_999`,
  jamais d'écrasement d'un fichier connu, ANSI 1252 / ASCII imprimable, aucune valeur non finie (`NA`).
- **`PerformanceTracker`** : compteurs par code et par étape, ligne `Perf |` en fin d'exécution ; aucun P&L.
- **`APEX.mq5`** : inclusion, initialisation des fichiers (étape 8 d'`OnInit`), traitement après chaque `Run`, bilan et
  fermeture dans `OnDeinit` ; textes l.15 et l.56 → « Lot 7 ». `APEX_VERSION` intouché.
- **Tests** (hors dépôt, scripts archivés avec SHA-256 avant exécution) : harnais **129/129**, exécutions identiques ;
  U19/U21 selon v5.2b (P3 décimale, 0 écart sur le domaine normatif) ; intégration 26/11→02/12/2026 (12 essais) :
  0 transaction, journaux identiques au Lot 6, paper ↔ journal 0 écart, **98 contrôles réussis, 0 échoué** ;
  non-régression Lots 3–6 identique (deux fois) ; scanners propres ; inventaire natif conforme.
- **Arrêts R5** : U19 (P3 binaire réfutée ⇒ v5.2b) et I5 (le Strategy Tester vide son bac à sable ⇒ v5.3, qui
  redéfinit aussi la porte 12 d'I2). Limites (10) et (11) ajoutées au contrat.
- **Validé le 2026-12-13** (Eliel), commit `6fa6cbe` : revue ChatGPT favorable (« validation recommandée »),
  réserves PT-1, EE-1, EE-2 et EE-3 levées sans modification du code. Livré : `ExecutionEngine` en mode papier,
  sans aucun ordre réel ni simulé ; `PerformanceTracker` (évaluations, émissions, comptes par code de signal, par
  étape et par code de risque, acceptations, lot et `riskGross` min/max/moyenne, `riskTotalEst = NA`, CSV
  écrits/échoués ; aucun P&L) ; six blocs d'intégration dans `APEX.mq5` ; compilation 0/0 ; 12 essais Strategy
  Tester, 0 transaction ; CSV `apex_specs` et `apex_paper` produits et recoupés avec le journal. Limites
  maintenues : `riskTotalEst = NA` quand la commission est indisponible ; O1, le niveau 2 reste indicatif ;
  aucun refus lié à `stopsLevel` observé en conditions réelles (`stopsLevel` EURUSDc = 0) ; la période simulée ne
  suffit pas à valider la porte 12 (réserve DST maintenue) ; une seule instance APEX par bac à sable ; suffixe
  `_001` entre deux essais non vérifiable dans le Strategy Tester (limite 11).

#### APEX v0.2 — Version 0.2.0 et cartouche — 2026-12-13
Intervention séparée autorisée par Eliel (prérequis de traçabilité du Lot 8, revue ChatGPT de la Mission 0).
- `src/Include/APEX/Types.mqh` : `APEX_VERSION` = `"0.2.0"` (au lieu de `"0.2.0-lot2"`) ; convention SemVer sans
  suffixe de lot (voir DECISIONS).
- `src/Experts/APEX/APEX.mq5` : cartouche de commentaires mis à jour (EA complet, Lots 0 à 7) ; aucun code modifié.
- Compilation 0/0 ; aucun changement de comportement.

#### APEX v0.2 — Lot 8 : campagne de clôture restreinte (lot non clôturé) — 2026-12-13
Validation intégrée aux 13 portes du plan §13, sans modification du code (`57cfb30`, binaire `6a73ef7c…`), 0 ordre.
- Essais PASS : T2, T4, T6, S6 v3, T9/T10, T11, T12a, T13. T1 initial réfuté (compilateur non reproductible),
  provenance du binaire acceptée avec limites.
- Matrice : 9 portes vérifiées, 3 vérifiées avec limites acceptées par Eliel (P1, P5, P8), **P12 non validée et
  bloquante** : le Lot 8 reste ouvert jusqu'à un contrat séparé sur l'offset serveur (option B d'Eliel).
- Aucun fichier de code ni de configuration modifié ; preuves et outillage d'essai hors dépôt. Détail : DECISIONS.

#### APEX v0.2 — Lot 8 clôturé avec limite acceptée (P12) — 2026-12-13
Décision d'Eliel (« Oui, j'approuve »), revue par ChatGPT ; remplace l'option B. Mise à jour documentaire seule.
- P12 non validée empiriquement : P12-A NON PASS (H0 compatible 98/99 semaines classables 2023-2024, seule
  incompatibilité : reprise du lundi 25/12/2023 ; alternatives réfutées selon les critères préétablis du contrat v4),
  P12-B' C1 ECHEC (prévision confondant état et code de session), P12-H v2 INTERROMPU avant l'étape 0 (historique de
  conversion `USDUSCc` indisponible pour la période demandée ; inventaire historique modifié par le téléchargement
  préliminaire). Statut : **limite acceptée, offset non
  validé empiriquement** ; ni validation de H0, ni de l'offset, ni du défaut `InpServerGmtOffsetVerified=true`.
- Filtre de session neutre ; toute fenêtre horaire réelle exigera une vérification distincte sous contrat.
- Portes §13 traitées avec leurs statuts (pas toutes validées). Ni validation de rentabilité, ni autorisation de
  trading réel. Suite : Lot 9, mesure de la performance papier. Détail : DECISIONS.

#### APEX v0.2 — Lots 9 et 9b clôturés : performance papier NÉGATIVE — 2026-12-14
Décision d'Eliel (« Oui, j'approuve »), sur proposition revue par ChatGPT. Mise à jour documentaire seule ; code gelé
`57cfb30` inchangé, 0 ordre.
- **Lot 9 v4 : ARRÊT R8 à l'étape F**. Le serveur ne fournit des ticks réels qu'à partir du 2026-01-01 ; aucune issue
  n'a été calculée. Le Lot 9 v4 n'a produit aucune mesure de performance.
- **Faisabilité d'une source de ticks historique** : archive Exness EURUSDc (référence indicative de l'éditeur).
  P1 (janvier et mai 2026, contre les ticks réels MT5) : PARTIELLEMENT CONCLUANT (décalage 0 h, 95-97 % de ticks
  identiques). P2 (ancrages des 64 décisions 2024-2025 ; calibration sur 35 décisions 2026) : CONCLUANT (64/64 appariées,
  écart d'entrée ≤ 4 points). L'exhaustivité des trajectoires entre les ancres n'est pas démontrée.
- **Lot 9b r5 : exécuté, verdict NÉGATIF.** 76 signaux acceptés de T6 (49 sur archive Exness 2024-2025, « performance
  reconstruite » ; 27 sur ticks réels MT5 2026). Contrôle N2 (net estimé, commission 0, glissement 0,2 pip/côté) :
  36 trades, espérance −0,638 R, PF 0,33, IC90 [−0,958 ; −0,260], taux de réussite 16,7 %. Résultat négatif dans
  chaque source, dans les traitements A et B des sorties ambiguës, sans aucun coût (−0,529 R), et en développement.
- **Portée** : reconstruction historique, pas un résultat de trading réel. Le verdict porte sur cette implémentation de
  Trend Pullback et ses paramètres actuels, sur les données évaluées ; il ne se généralise pas à toute stratégie.
- Stratégie actuelle **non retenue pour un déploiement** ; EA maintenu en analyse seule. Détail : DECISIONS.

### Notes
- v0.2 en **analyse seule, 0 ordre**. Plan **révision 6.1** (acceptée), specs collectées. **Autorisation
  d'implémentation accordée** ; **Lot 0 livré** puis **dispositif « 0 ordre » durci** (lacune T7 fermée).
  **Lots 1 (Configuration), 2 (SpecGuard), 3 (RiskManager), 4 (MarketAnalyzer) et 5 (SessionFilter)** poussés ;
  **Lot 6 (SignalEngine) validé** le 2026-12-11 ; **Lot 7 (ExecutionEngine papier) validé** le 2026-12-13 (commit `6fa6cbe`) ;
  **Lot 8 (validation intégrée)** : clôturé le 2026-12-13 avec limite acceptée (P12, offset non validé) ;
  **Lots 9 et 9b** (mesure de performance papier) : clôturés le 2026-12-14, verdict **NÉGATIF** (Lot 9b r5) ; stratégie
  actuelle non retenue pour un déploiement, EA en analyse seule.

## [v0.1] — 2026-12-01
### Ajouté
- Initialisation du dépôt Git et de la structure de projet.
- `docs/RAPPORT-TECHNIQUE-v0.1.md` : analyse du cahier des charges, architecture
  détaillée, deux stratégies candidates, risques techniques & statistiques,
  protocole de recherche et de validation, structure du dépôt, questions broker.
- `docs/DECISIONS.md` : journal des décisions techniques (config v0.1).
- `docs/CONFIGURATION.md` : spécification des paramètres `input` de l'EA.

### Notes
- Aucune ligne de code de trading n'est écrite à ce stade. Le livrable v0.1 est
  le rapport et les spécifications, soumis à validation stratégique avant implémentation.

# PLAN TECHNIQUE — APEX v0.2 (révision 6.1)

**Statut : révision 6 acceptée sur le plan architectural (revue #5).** Révision **6.1 = 3 précisions ciblées**
(pas une nouvelle revue complète). Prochaine étape : **collecte des specs réelles Exness via MT5**, puis
autorisation explicite. Aucune implémentation — **aucune autorisation de développement**.
Cette révision est **uniquement documentaire** : aucun fichier de code n'a été créé ni modifié.
**Révisé le 2026-12-04** (révision 6 : revue stratégique #5 ; 6.1 : précisions ATR M15 / contrôles ATR runtime / heures de session).
**Contrainte absolue :** mode **analyse seule** — **0 ordre** (réel, démo, ou simulé dans le
Strategy Tester). Dispositif de contrôle et **ses limites** au §12.

> **À transmettre intégralement à ChatGPT** — formules complètes : §5 (données & validations),
> §6 (classification), §7 (signaux + scoring), §8 (risque + vérification BUY/SELL du spread).
> Envoyer le fichier **entier**.

---

## 1. Périmètre de la v0.2

EA **compilable** en **analyse seule**, qui prouve, sans jamais passer d'ordre :
1. **Auto-vérifications au démarrage** : cohérence des paramètres, résolution/validation du
   symbole, specs, **levier attendu**, et **suffisance des données historiques** (§5).
2. Classification du marché sur **deux dimensions séparées** : structure **et** volatilité (§6).
3. **Signaux « papier »** déterministes (Trend Pullback, §7) + **dimensionnement du risque**
   robuste dans la devise réelle du compte (§8).

Sorties : logs, CSV, compteurs, états. **Pas d'interface graphique** (dashboard → v0.3). Le
Strategy Tester = moteur de rejeu ; `ExecutionEngine` neutralisé ⇒ trades Tester = 0 (§13).

---

## 2. Traçabilité des révisions

**R2 :** risque en devise réelle · régimes séparés · coûts journalisés · anti-look-ahead M1 ·
détection symbole · pips↔points · seuils journalisés.
**R3 :** riskGross/commission/slippage/riskTotal · commission non supposée · conditions signal ·
anti-trading étendu + hook · levier configurable · cohérence des params.
**R4 :** contrôle 0 ordre = défense en profondeur (limites) · coûts sans double comptage ·
ADX 18/20 + TRANSITION · dimensionnement arrondi bas/jamais forcé · fractales anti-look-ahead · dashboard → v0.3.
**R5 :** retracement EMA20 symétrique · vérification BUY/SELL du spread (exemples) · scoring /100
formalisé · canal ATR du LATERAL + priorité des règles · valeurs par défaut + 0 signal si historique
insuffisant · robustesse RiskManager · `stopsLevel` BUY/SELL + snapshot Bid/Ask + `freezeLevel`.

**R6 (cette version) — traçabilité R5 → R6 :**
| # | Problème R5 | Correction R6 | Section |
|---|---|---|---|
| 1 | Composante RR du scoring **non discriminante** (`rrBrut = InpTP_RR` constant) | Composante RR **retirée** du scoring, **15 pts redistribués** ; gate RR conservé (contrôlé au démarrage) ; RR sur objectif de marché = décision **en attente** | §7.6, §5.1, §15 |
| 2 | Invalidation fractale **incomplète** (cas `low ≤ swing ≤ close` absent) | Cas **structure menacée** ajouté (`ABST_STRUCT_MENACEE`) + miroir ; sélection du dernier swing + **absence de fractale** (`ABST_STRUCT_ABSENTE`) | §7B, §4 |
| 3 | Alignement du volume **ancré sur 0** puis contrôlé | Formule **ancrée sur `volMin`** + bornes `volMax` sur grille + tolérances + revalidation + **recalcul du risque** | §8.1, §5.3 |
| 4 | **`NaN` financier** affecté à `riskTotalEst` (contradiction) | `riskTotalAvailable` seul indicateur d'état ; **aucun montant `NaN`/`Inf`** ; comportement CSV & aval défini | §8.2, §8.3, §9, §11 |
| 5 | `barsRequis` = **max des périodes** (sous-estime la chaîne ATR→MM) | Chaîne **ATR→MM sommée** ; besoins réels par indicateur & par index ; formules par TF | §5.4 |
| 6 | Périodes/méthodes **pas toutes explicites** | **Tableau** nom/TF/période/méthode/shift/barres ; « à confirmer » si non décidé | §5.6 |
| 7 | `room` du scoring **non défini avec le sens** | `room = d × (entry − swingRef)` ; comportement si `room ≤ 0` ; cohérent deux sens | §7.6 |
| 8 | `Configuration::Validate` & contrôles financiers **incomplets** | Contrôles ajoutés (params > 0, finitude, equity/spread/prix/budget/marge finis, `entry−SL > 0`, faisabilité des ratios de rejet) | §5.1, §8.0 |
| 9 | Filtre de session **sous-spécifié** (offset serveur non vérifié) | Heures, **fuseau de référence (serveur)**, DST, comportement **tant que l'offset n'est pas vérifié** (jamais « filtré » par défaut) | §5.5, §4 |
| 10 | — | Fichier complet R6 + traçabilité + changelog + points en attente + déclaration | ce doc, §2, CHANGELOG |

**R6.1 (précisions ciblées, post-acceptation — ni stratégie, ni poids, ni formules, ni périmètre modifiés) :**
| # | Précision | Section |
|---|---|---|
| a | **ATR M15** ajouté au tableau des indicateurs (réf. de `a_M15`) + intégré à `barsRequis(M15)` | §5.6, §5.4 |
| b | Contrôles **runtime ATR > 0** (ATR M15/M5/M1, MM(ATR) M1) avant tout usage en dénominateur/référence ⇒ `DATA_INVALIDE` sinon | §5.4 |
| c | Heures de session **interprétées en heure serveur**, sans conversion ; l'offset GMT = correspondance/vérification, jamais appliqué implicitement | §5.5 |

---

## 3. Fichiers créés / modifiés en v0.2 (planifiés — **non créés**)

**Créés (code) :** `APEX.mq5`, `Types.mqh`, `Configuration.mqh`, `Logger.mqh`, `SpecGuard.mqh`,
`SessionFilter.mqh`, `MarketAnalyzer.mqh`, `SignalEngine.mqh`, `RiskManager.mqh`,
`ExecutionEngine.mqh` (stub no-op), `PerformanceTracker.mqh` (sous `src/Experts/APEX/` et `src/Include/APEX/`).
**Créés (contrôle « 0 ordre ») :** `tools/check_no_trading.ps1` / `.sh`, `tools/githooks/pre-commit`.
**Modifiés (docs) :** `CONFIGURATION.md`, `DECISIONS.md`, `CHANGELOG.md`.
**Hors périmètre :** `ExitManager.mqh` ; dashboard graphique (→ v0.3).

> Ces fichiers sont **planifiés uniquement**. Aucun n'existe à ce stade (voir la déclaration finale).

---

## 4. Interfaces & codes de résultat

Structs : voir §11. Les fonctions clés sont inchangées depuis R4 (`Configuration::Load/Validate`,
`SpecGuard::Resolve/Validate`, `MarketAnalyzer::Classify`, `SignalEngine::Evaluate`,
`RiskManager::Size`, `ExecutionEngine::RecordPaper` [no-op], `PerformanceTracker::OnPaper`,
`SessionFilter::IsTradingWindow`).

**États :** `ST_READY`, `ST_BLOCKED_CONFIG`, `ST_BLOCKED_SPECS`, `ST_SUSPENDED`.
**Codes d'abstention (journalisés) :** `ABST_SESSION`, `ABST_SESSION_UNVERIFIED`, `ABST_STRUCTURE`,
`ABST_VOL_EXTREME`, `ABST_RETRACEMENT`, `REJET_RETRACEMENT_PROFOND`, `ABST_STRUCT_CASSEE`,
`ABST_STRUCT_MENACEE`, `ABST_STRUCT_ABSENTE`, `ABST_REJET`, `ABST_RSI`, `ABST_SCORE`, `ABST_RR`,
`ABST_SPREAD`, `DATA_INSUFFISANTE`, `DATA_INVALIDE`.
**Codes de refus risque :** `REFUS_RISQUE_MIN_LOT`, `REFUS_RISQUE`, `REFUS_MARGE`,
`REFUS_CALC_INVALIDE`, `REFUS_INVALID_STOPS_DISTANCE`.

> **Principe transversal :** tout calcul invalide (non fini, incohérent) ⇒ **refus** (risque/marge)
> ou **abstention** (signal) explicite + journal. **Jamais** de valeur financière arbitraire en aval.

---

## 5. Auto-vérifications au démarrage

### 5.1 Cohérence des paramètres — `Configuration::Validate` → `BLOCKED_CONFIG`
- **Risque :** `0 < InpRiskPercent ≤ InpRiskPercentCap` ; `InpRiskPercentCap > 0` ;
  `InpMaxDailyLossPercent ≥ InpRiskPercent`.
- **ADX :** `InpADX_RangeMax < InpADX_TrendMin` ; `InpADX_Period > 0`.
- **Volatilité :** `0 < InpVol_FaibleMax < InpVol_NormaleMax < InpVol_ExtremeMin` ; `InpVol_ATR_MA_Period ≥ 1`.
- **Périodes :** `0 < InpEMA_Fast < InpEMA_Mid < InpEMA_Slow` ; `InpATR_Period > 0` ; `InpRSI_Period > 0`.
- **Signal — rejet :** `0 < InpRejWickMinRatio ≤ 1` ; `0 < InpRejBodyMinRatio ≤ 1` ;
  **faisabilité** : `InpRejBodyMinRatio + InpRejWickMinRatio ≤ 1` (sinon la bougie recherchée est
  mathématiquement impossible — corps + mèche requise ne peuvent excéder le range) ; `InpRejMinRangeATR > 0`.
- **Signal — autres :** `0 < InpRSI_PullbackMax < 50 < InpRSI_PullbackMin < 100` ; `InpStruct_FractalDepth ≥ 1` ;
  `InpStruct_LookbackBars > 2×InpStruct_FractalDepth` ; `InpPullbackTolATR > 0`.
- **Sorties / stops :** `InpSL_ATR_Mult > 0` ; `InpTP_RR > 0` ; `InpMinRR > 0` ; **`InpTP_RR ≥ InpMinRR`**
  (le gate RR, constant par construction, est ainsi garanti au démarrage — voir §7.6).
- **Canal range :** `InpRangeChannelATR > 0` ; `0 < InpRangeContainment ≤ 1`.
- **Filtres & coûts :** `InpMaxSpreadPips > 0` ; `InpSlippageEstPips ≥ 0` ;
  `InpCommissionPerLotPerSide` **fini** (`< 0` = indisponible ; `≥ 0` = valeur manuelle — les deux sont cohérents).
- **Levier :** `InpExpectedLeverage > 0`.
- **Scoring :** **`ΣInpW_* = 100`** (±1e-6, sur les **5** composantes — voir §7.6) ; références de
  normalisation strictement positives (`InpAlignRefATR`, `InpADX_RefHigh > InpADX_TrendMin`,
  `InpSwingRefATR`, `InpRSI_SlopeRef`) ; `InpScoreMin ∈ [0,100]`.
- **Warm-up :** `InpWarmupMargin ≥ 0`.
- Toute valeur `input` numérique est contrôlée **finie** (`MathIsValidNumber`) avant usage.

### 5.2 Résolution du symbole
1. `InpSymbol` renseigné → `SymbolSelect(..., true)` ; échec → `BLOCKED_SPECS`.
2. sinon énumération de **tous** les symboles (`SymbolsTotal(false)`), candidats contenant `EURUSD` :
   1 → sélectionné ; plusieurs → exiger `InpSymbol` → `BLOCKED_SPECS`.
Conversion : `pipFactor = (digits==3||digits==5) ? 10 : 1` ; `pip = point × pipFactor`.

### 5.3 Specs & levier
`tickValue>0`, `point>0`, `volStep>0`, `volMin>0`, **`volMin ≤ volMax`**, `stopsLevel`/`freezeLevel`
lisibles, `SYMBOL_TRADE_MODE == SYMBOL_TRADE_MODE_FULL`.
**Compatibilité de la grille de volume :** `(volMax − volMin) ≥ 0` ; si `volMax` **n'est pas aligné**
sur la grille `volMin + k×volStep`, on calcule et on journalise `volMaxGrid = volMin +
floor((volMax − volMin)/volStep + EPS)×volStep` (le plafond opérationnel devient `volMaxGrid`, voir §8.1).
**Levier :** `ACCOUNT_LEVERAGE` comparé à `InpExpectedLeverage` (défaut 100) → écart ⇒ `BLOCKED_SPECS`.
`ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY` lus & journalisés ; **`ACCOUNT_EQUITY` fini & strictement positif**
sinon `BLOCKED_SPECS`.

### 5.4 Suffisance des données historiques (correction 5)
Les indicateurs lissés de Wilder (**ATR, ADX, RSI**) sont **récursifs** : ils convergent et exigent un
amorçage > à leur seule période. La **chaîne volatilité** `MM(ATR)` lit une **série ATR** puis en fait
la moyenne mobile : son besoin **se somme** (il ne se réduit pas au max des périodes).

**Besoins par indicateur** (barres, hors index de lecture) :
```
reqEMA(p)  = p + InpWarmupMargin
reqADX(p)  = 2*p + InpWarmupMargin                              // lissage DI+ puis ADX
reqRSI(p)  = p + InpWarmupMargin + 2                            // index 1 ET 2 utilisés (§7D)
reqATR(p)  = p + InpWarmupMargin
reqATRMA   = InpATR_Period + InpVol_ATR_MA_Period + InpWarmupMargin   // série ATR puis SMA (§6)
reqFract   = InpStruct_LookbackBars + InpStruct_FractalDepth + 1      // fenêtre + voisins + index 1
```
**Besoin par unité de temps** (selon les indicateurs réellement lus sur chaque TF) :
```
barsRequis(M15) = max( reqEMA(InpEMA_Slow), reqADX(InpADX_Period), reqATR(InpATR_Period) )  // ATR M15 = réf. a_M15 (§7.6)
barsRequis(M5)  = max( reqEMA(InpEMA_Slow), reqATR(InpATR_Period), reqFract )
barsRequis(M1)  = max( reqRSI(InpRSI_Period), reqATR(InpATR_Period), reqATRMA )
```
- Au démarrage **et** à chaque évaluation : chaque TF doit disposer d'au moins `barsRequis(TF)` barres
  (`Bars(symbol,TF)`), sinon **aucun signal** (`DATA_INSUFFISANTE`).
- Chaque `CopyBuffer`/`CopyRates` est contrôlé : **nombre d'éléments copiés = demandé** et **toutes**
  les valeurs lues finies (`MathIsValidNumber`). Un buffer incomplet ou une valeur non finie ⇒
  **aucun signal** (`DATA_INVALIDE`). **Jamais de signal sur données manquantes/invalides.**
- **Références ATR runtime (précision) :** avant tout calcul qui les emploie comme **dénominateur** ou
  **référence** de normalisation — `ATR_M15[1]`, `ATR_M5[1]`, `ATR_M1[1]` et `MM(ATR)_M1[1]` — on exige
  chacune **finie et strictement positive** (`> 0`). Si l'une est `≤ 0` ou non finie ⇒ **aucun signal**
  (`DATA_INVALIDE`). Cela protège : canal LATERAL et `atrRatio` (§6), `delta` du retracement (§7A), SL (§7.5),
  `a_M15`/`a_M5` et `room` du scoring (§7.6). **Aucune division par une référence nulle ou invalide.**

### 5.5 Filtre de session (correction 9)
Objectif : n'évaluer que dans une **fenêtre horaire** configurable, sans **présumer** le fuseau du
serveur Exness.
- **Heures configurables :** `InpSessionStartHour` / `InpSessionEndHour` (entiers 0–23) ; fenêtre
  passant minuit gérée (`start > end` ⇒ fenêtre `[start,24[ ∪ [0,end[`).
- **Fuseau de référence = heure du serveur** (`TimeTradeServer()` / horodatage des barres). MT5 raisonne
  en heure serveur ; c'est l'unique base **certaine**. **`InpSessionStartHour`/`InpSessionEndHour` sont
  interprétées directement en heure serveur** : elles ne subissent **aucune conversion**. `InpServerGmtOffsetHours`
  est une information de **correspondance et de vérification** (pour situer la fenêtre serveur par rapport à
  GMT/Londres/NY) — il n'est **jamais** appliqué pour décaler implicitement les heures configurées.
- **Offset & DST :** `InpServerGmtOffsetHours` (défaut `0`, **à confirmer**) et
  `InpServerGmtOffsetVerified` (défaut **`false`**). Exness peut appliquer un **changement d'heure
  saisonnier** (DST) → l'offset n'est pas une constante tant qu'il n'est pas vérifié empiriquement.
- **Comportement tant que l'offset n'est pas vérifié :**
  - Si `InpRequireVerifiedSession = true` (défaut **`false`** en v0.2) ⇒ **abstention totale**
    `ABST_SESSION_UNVERIFIED` (rien n'est évalué tant que l'offset n'est pas confirmé).
  - Sinon la fenêtre est appliquée **en heure serveur brute**, mais **chaque** décision de session est
    journalisée avec `offsetVerified=false` et `sessionBasis=SERVER_RAW`. La session n'est **jamais**
    présentée comme « correctement filtrée » ni étiquetée « Londres/NY » tant que l'offset n'est pas vérifié.
- Hors fenêtre (quand appliquée) ⇒ `ABST_SESSION`. Les paramètres de session et le statut de
  vérification figurent dans `apex_specs_*.csv` et dans chaque ligne `apex_paper_*.csv`.

### 5.6 Périodes, méthodes et historique par indicateur (correction 6)
Valeurs **par défaut = hypothèses expérimentales à confirmer** (§15) ; elles ne sont pas des réglages définitifs.

| Indicateur | TF | Période déf. | Méthode | Shift lu | Barres requises (hors `InpWarmupMargin`) |
|---|---|---:|---|---|---|
| EMA rapide | M15, M5 | 9 | EMA (exponentielle) | `[1]` (et `[i]` en fenêtre alignement) | `InpEMA_Fast` |
| EMA moyenne | M15, M5 | 20 | EMA | `[1]` | `InpEMA_Mid` |
| EMA lente | M15, M5 | 50 | EMA | `[1]` | `InpEMA_Slow` |
| ADX | M15 | 14 | Wilder (DI⁺/DI⁻ lissés, ADX lissé) | `[1]` | `2×InpADX_Period` |
| RSI | M1 | 14 | Wilder | `[1]` et `[2]` | `InpRSI_Period + 2` |
| ATR | **M15**, M5, M1 | 14 | Wilder | `[1]` (et `[i]` pour le canal M5) | `InpATR_Period` |

> **ATR M15** sert de référence de normalisation au sous-score d'alignement M15 (`a_M15`, §7.6). Son
> besoin historique est intégré à `barsRequis(M15)` (§5.4) et sa valeur est contrôlée `> 0` au runtime (§5.4).
| MM(ATR) | M1 | 50 (`InpVol_ATR_MA_Period`) | **SMA sur la série ATR** (`iATR` → moyenne) | `[1]` | `InpATR_Period + InpVol_ATR_MA_Period` |
| Fractales | M5 | profondeur 2, fenêtre 20 | fractale N-barres (`low[i] < low[i±k]`, `k∈[1,depth]`) | `i ≥ 1 + InpStruct_FractalDepth` | `InpStruct_LookbackBars + InpStruct_FractalDepth + 1` |

> **Paramètres « à confirmer » (ne pas inventer de valeur finale) :** périodes ci-dessus (hypothèses),
> `InpVol_ExtremeMin` et seuils de volatilité (dépendent des données réelles), `InpMaxSpreadPips`
> (dépend du spread Exness observé), heures et offset de session (§5.5), commission (§9). Voir §15.

---

## 6. `MarketAnalyzer` — structure & volatilité

**Deux dimensions indépendantes.** Lectures sur bougies **clôturées** (`shift ≥ 1`) ; classification à chaque nouvelle bougie M1.

### Structure (ADX sur M15 ; seuils journalisés)
**Canal ATR du LATERAL (formalisé) :**
- Période d'observation : `N = InpStruct_LookbackBars` (M5).
- EMA de référence (centre) : `EMA20_M5`.
- ATR de référence : `ATR(InpATR_Period)` sur M5.
- Demi-largeur : `w = InpRangeChannelATR × ATR_M5[1]` ; canal = `[EMA20 − w, EMA20 + w]`.
- Position du prix : pour `i ∈ [1, N]`, `dedans_i = (|close_M5[i] − EMA20_M5[i]| ≤ w)`.
  `containment = count(dedans_i) / N`.
- **LATERAL ⇔** `ADX_M15 ≤ InpADX_RangeMax` **et** `containment ≥ InpRangeContainment` (défaut 0,80).

**Règles de structure :**
- `HAUSSIER` : `EMA9>EMA20>EMA50` (M15 **et** M5) **et** `ADX_M15 ≥ InpADX_TrendMin` (20). `BAISSIER` : miroir.
- `LATERAL` : condition canal ci-dessus.
- `STRUCT_TRANSITION` : tout le reste (zone ADX `]18,20[`, EMA entremêlées, désaccord M15/M5).

**Priorité des règles (en cas de conflit) :**
1. **Volatilité `EXTREME`** ⇒ interdit l'émission de signal (la structure reste classée).
2. **Tendance prioritaire sur range** : si les conditions `HAUSSIER`/`BAISSIER` sont vraies ⇒ tendance
   (même si `containment` élevé). `ADX_M15 ≥ TrendMin` tranche en faveur de la tendance.
3. **Désaccord M15/M5** sur l'alignement EMA ⇒ `TRANSITION` (jamais tendance).
4. Sinon, `LATERAL` si son critère est satisfait ; sinon `TRANSITION`.

### Volatilité
`atrRatio = ATR(M1)[1] / MM(ATR, InpVol_ATR_MA_Period)[1]`, où `MM(ATR)` est la **moyenne mobile simple
des `InpVol_ATR_MA_Period` dernières valeurs de la série `ATR(InpATR_Period)` sur M1** (handle `iATR`,
pas une valeur unique). Classes : `FAIBLE` `< InpVol_FaibleMax` · `NORMALE` `< InpVol_NormaleMax` ·
`ELEVEE` `< InpVol_ExtremeMin` · `EXTREME` `≥ InpVol_ExtremeMin`.
**EXTREME bloque** ; **ELEVEE autorisée** (journalisée). Historique requis : voir `reqATRMA` (§5.4).

---

## 7. `SignalEngine` (Trend Pullback) — conditions formelles

Lectures sur bougies **clôturées** (`shift ≥ 1`) ; déclencheur M1 : `shift = 1`.
**Snapshot cotation :** au moment de l'évaluation, un **unique** `SymbolInfoTick` fournit `Bid`/`Ask`
réutilisés pour **tous** les calculs du signal (spread, entrée, risque, qualité d'exécution).
On exige `Bid>0`, `Ask>0`, `Ask≥Bid`, **spread fini et non négatif** ; sinon `DATA_INVALIDE`.
Soit `d = +1` (HAUSSIER) ou `d = -1` (BAISSIER).

### (A) Retracement vers l'EMA20 — M5, index 1 — **tolérance symétrique**
`delta = InpPullbackTolATR × ATR_M5[1]`.
- **Haussier :** `EMA20_M5[1] − delta ≤ low_M5[1] ≤ EMA20_M5[1] + delta` **et** `close_M5[1] ≥ EMA20_M5[1]`.
- **Baissier :** `EMA20_M5[1] − delta ≤ high_M5[1] ≤ EMA20_M5[1] + delta` **et** `close_M5[1] ≤ EMA20_M5[1]`.
- Si l'extrême dépasse la borne basse (haussier `low < EMA20 − delta`) ou haute (baissier `high > EMA20 + delta`)
  ⇒ **retracement trop profond**, rejeté et **journalisé** (`REJET_RETRACEMENT_PROFOND`).
- Journalisé : `pullbackDist = (extrême − EMA20_M5[1]) / ATR_M5[1]`.

### (B) Structure / invalidation — M5, fractales **confirmées** (anti-look-ahead) — (correction 2)
**Candidates** uniquement d'index **`i ≥ 1 + InpStruct_FractalDepth`** (bougies voisines déjà clôturées),
dans la fenêtre `i ∈ [1 + InpStruct_FractalDepth, InpStruct_LookbackBars]`.
Une fractale basse confirmée vérifie `low[i] < low[i±k]` pour tout `k ∈ [1, InpStruct_FractalDepth]` ; miroir pour une fractale haute.

**Sélection du swing de référence :** parmi les fractales confirmées de la fenêtre, on retient la
**plus récente** (plus petit index `i`). En cas d'égalité d'index impossible (un seul extrême par index),
aucun départage n'est requis. `swingLow*` = fractale basse la plus récente (haussier) ;
`swingHigh*` = fractale haute la plus récente (baissier). `swingRef` est journalisé.

**Absence de fractale valide :** si aucune fractale confirmée n'existe dans la fenêtre ⇒ **aucun signal**
`ABST_STRUCT_ABSENTE` (la structure n'est **pas** réputée intacte par défaut).

**Classification de l'état de structure (haussier ; `close`/`low` = M5 index 1) :**
- **intacte** : `low_M5[1] > swingLow*`.
- **cassée** (⇒ `ABST_STRUCT_CASSEE`) : `close_M5[1] < swingLow*`.
- **menacée / indéterminée** (⇒ `ABST_STRUCT_MENACEE`) : `low_M5[1] ≤ swingLow*` **et** `close_M5[1] ≥ swingLow*`
  (le plus-bas a percé le swing mais la clôture est revenue au-dessus). **Ce cas n'est jamais traité comme intact.**
- **Baissier — miroir :** intacte `high_M5[1] < swingHigh*` ; cassée (`ABST_STRUCT_CASSEE`) `close_M5[1] > swingHigh*` ;
  menacée (`ABST_STRUCT_MENACEE`) `high_M5[1] ≥ swingHigh*` **et** `close_M5[1] ≤ swingHigh*`.

Seule une structure **intacte** autorise la suite ; `menacée`, `cassée`, `absente` ⇒ abstention (code dédié).

### (C) Bougie de rejet — M1, index 1
`range = high[1]−low[1]` (exiger `≥ InpRejMinRangeATR×ATR_M1[1]`) ; `body=|close[1]−open[1]|` (exiger `≥ InpRejBodyMinRatio×range`).
`lowerWick = min(open,close)−low` ; `upperWick = high−max(open,close)`.
- Haussier : `close[1]>open[1]` **et** `lowerWick ≥ InpRejWickMinRatio×range`.
- Baissier : `close[1]<open[1]` **et** `upperWick ≥ InpRejWickMinRatio×range`.

> Faisabilité garantie au démarrage : `InpRejBodyMinRatio + InpRejWickMinRatio ≤ 1` (§5.1), car
> `body + lowerWick + upperWick = range`.

### (D) Retournement RSI — M1, index 1 & 2
- Haussier : `RSI_M1[2] ≤ InpRSI_PullbackMax` **et** `RSI_M1[1] > RSI_M1[2]`.
- Baissier : `RSI_M1[2] ≥ InpRSI_PullbackMin` **et** `RSI_M1[1] < RSI_M1[2]`.

### 7.5 Stop Loss, `stopsLevel`/`freezeLevel`
`SL` (haussier) `= min(low_M1[1], low_M5[1]) − InpSL_ATR_Mult×ATR_M1[1]` ; baissier miroir avec les hauts.
`entry = (d>0 ? Ask : Bid)` (snapshot) ; **on exige `|entry − SL| > 0`** (fini) sinon `REFUS_CALC_INVALIDE`.
`TP = entry + d×InpTP_RR×|entry − SL|` (objectif d'exécution à **R fixe** ⇒ `rrBrut = InpTP_RR`, voir §7.6).
**Distance minimale (`stopsLevel`, en points → `minDist = stopsLevel×point`), déclenchement MT5 :**
- **BUY** (SL/TP déclenchés par le **Bid**) : exiger `Bid − SL ≥ minDist` **et** `TP − Bid ≥ minDist`.
- **SELL** (SL/TP déclenchés par l'**Ask**) : exiger `SL − Ask ≥ minDist` **et** `Ask − TP ≥ minDist`.
- Si violé ⇒ **rejet du signal** `REFUS_INVALID_STOPS_DISTANCE` — **on ne déplace jamais le SL automatiquement**.
- **`freezeLevel`** (distinct) : zone de gel des **modifications/clôtures** d'ordres proches du marché ;
  pertinent pour la gestion d'ordres (v0.4+). En v0.2 : **lu et journalisé**, non utilisé comme filtre
  (aucun ordre). À ne pas confondre avec `stopsLevel`.

### 7.6 Scoring /100 — formalisé (corrections 1 & 7)
Chaque composante produit un **sous-score ∈ [0,1]** ; `score = Σ InpW_i × sousscore_i` avec
**`Σ InpW_i = 100`** (contrôlé au démarrage) ⇒ `score ∈ [0,100]`. Poids = **hypothèses, non optimisés**.

**Correction 1 — composante RR retirée.** Avec un `TP` à **R fixe** (`TP = entry + d·InpTP_RR·|entry−SL|`),
`rrBrut = InpTP_RR` pour **tout** signal : une composante de scoring fondée dessus donnerait toujours la
**même** valeur et ne **discrimine pas** les signaux. Elle est donc **supprimée** du scoring et ses **15 points
redistribués** vers les composantes qui discriminent réellement la qualité du setup (alignement, structure,
retracement). Le **gate** `rrBrut ≥ InpMinRR` **reste** : étant constant, il est garanti au démarrage par
`InpTP_RR ≥ InpMinRR` (§5.1) et `rrBrut` reste **journalisé** par signal. *(Un RR fondé sur un objectif de
marché indépendant — qui redeviendrait discriminant — est une décision stratégique **en attente**, §15.)*

**Correction 7 — `room` défini avec le sens de la position :** `room = d × (entry − swingRef)` où
`swingRef = swingLow*` (haussier) ou `swingHigh*` (baissier). `room > 0` lorsque l'entrée est du bon côté
du dernier swing (structure saine). Si **`room ≤ 0`** : incohérent avec une structure intacte ⇒ la
sous-composante vaut `0` **et** le signal est écarté (`ABST_STRUCT_MENACEE`), jamais complété par une valeur
arbitraire. La formule est symétrique : pour `d=+1`, `entry > swingLow* ⇒ room>0` ; pour `d=−1`,
`entry < swingHigh* ⇒ room>0`.

| Composante | Poids déf. | Formule du sous-score (clampé [0,1]) | Si donnée indisponible |
|---|---:|---|---|
| Alignement structurel | **30** | `min(a_M15, a_M5)`, `a_TF = clamp(d·(EMA9_TF−EMA50_TF)/(InpAlignRefATR·ATR_TF),0,1)` | abstention (data gate §5.4) |
| Qualité de structure | **25** | `0.5·clamp((ADX_M15−InpADX_TrendMin)/(InpADX_RefHigh−InpADX_TrendMin),0,1) + 0.5·clamp(room/(InpSwingRefATR·ATR_M5),0,1)` ; `room = d·(entry−swingRef)`, `room ≤ 0 ⇒ 0` + abstention | abstention |
| Momentum RSI | 15 | haussier `clamp((RSI1−RSI2)/InpRSI_SlopeRef,0,1)` ; baissier `clamp((RSI2−RSI1)/InpRSI_SlopeRef,0,1)` | abstention |
| Qualité du retracement | **20** | `clamp(1 − |extrême−EMA20_M5|/delta, 0,1)` (delta = §7A) | abstention |
| Qualité d'exécution | 10 | `clamp((InpMaxSpreadPips−spreadPips)/InpMaxSpreadPips,0,1)` | abstention |
| **Total** | **100** | `Σ` | — |

**Min/max :** chaque composante ∈ `[0, InpW_i]` ; total ∈ `[0, 100]`. **Donnée indisponible :**
aucune composante n'est calculée sur une donnée manquante/invalide — dans ce cas le signal n'est **pas émis**
(`DATA_INVALIDE`), on ne « complète » jamais par une valeur arbitraire.

### Émission
Signal émis **ssi** : session OK (§5.5) · structure ∈ {HAUSSIER,BAISSIER} **et intacte** (§7B) ·
volatilité ≠ EXTREME · (A) · (C) · (D) · `stopsLevel` OK (§7.5) · `score ≥ InpScoreMin` ·
`rrBrut ≥ InpMinRR` · `spreadPips ≤ InpMaxSpreadPips`.
Toutes les conditions et valeurs intermédiaires sont journalisées, **y compris en abstention/rejet**.

### 7.7 Historique insuffisant
Voir §5.4 : sans `barsRequis` barres sur chaque TF, ou sur buffer invalide ⇒ **aucun signal**.

---

## 8. Risque & marge — règles exactes & robustesse

Composantes **en `ACCOUNT_CURRENCY`** ; budget = fraction de l'équité ⇒ **invariant** USD/cent.
Snapshot Bid/Ask commun (§7). `entryFill = (dir>0 ? Ask : Bid)`.

### 8.0 Préconditions financières runtime (correction 8)
Avant tout dimensionnement, on vérifie **finies et cohérentes** (sinon `REFUS_CALC_INVALIDE`) :
`ACCOUNT_EQUITY > 0`, `spread ≥ 0`, `entry`, `SL`, `TP`, `|entry − SL| > 0`, `budget > 0`,
`ACCOUNT_MARGIN_FREE ≥ 0`. Toute précondition fausse ⇒ refus explicite + journal, **jamais** de montant arbitraire.

### 8.1 Dimensionnement — alignement **ancré sur `volMin`** (correction 3)
`EPS` = tolérance flottante sur volume (`1e-9`, relative si nécessaire au pas).
```
budget = (InpRiskPercent/100) * ACCOUNT_EQUITY;              // > 0 (§8.0)
OrderCalcProfit(type, symbol, volMin, entryFill, sl, pnlMin);
if (!ok || !MathIsValidNumber(pnlMin))                 -> REFUS_CALC_INVALIDE;
lossMin = MathAbs(pnlMin);
if (!(lossMin > 0.0) || !MathIsValidNumber(lossMin))   -> REFUS_CALC_INVALIDE;  // fini & > 0
if (lossMin > budget)                                  -> REFUS_RISQUE_MIN_LOT; // volMin dépasse le budget

volCand = budget * volMin / lossMin;                        // volume théorique au budget
if (volCand < volMin - EPS)                            -> REFUS_RISQUE_MIN_LOT; // jamais forcé à volMin

// alignement ANCRÉ sur volMin (ne s'applique que si volCand >= volMin) :
steps = MathFloor((volCand - volMin)/volStep + EPS);
V     = volMin + steps * volStep;

// borne haute alignée sur la grille (volMax éventuellement non aligné, cf. §5.3) :
volMaxGrid = volMin + MathFloor((volMax - volMin)/volStep + EPS) * volStep;
if (V > volMaxGrid) V = volMaxGrid;                         // réduction seule ⇒ ne hausse pas le risque

V = NormalizeDouble(V, VolumeDigits(volStep));
// validation finale MIN/MAX/STEP après normalisation :
if (V < volMin - EPS || V > volMax + EPS)              -> REFUS_RISQUE;
r = MathAbs(MathMod(V - volMin, volStep));
if (r > EPS && MathAbs(volStep - r) > EPS)             -> REFUS_RISQUE;          // non aligné sur la grille

// recalcul OBLIGATOIRE du risque au volume final :
OrderCalcProfit(type, symbol, V, entryFill, sl, pnl);
if (!ok || !MathIsValidNumber(pnl))                    -> REFUS_CALC_INVALIDE;
riskGross = MathAbs(pnl);
if (riskGross > budget)                                -> REFUS_RISQUE;          // aucune correction ne dépasse le budget
lot = V;
```
Garanties : volume **jamais** forcé à `volMin` ; arrondi **vers le bas** et plafonnement ⇒ le risque **ne
peut qu'être ≤** au risque au budget ; respect exact MIN/MAX/STEP revalidé ; risque **recalculé** au volume
final et re-comparé au budget.

### 8.2 Coûts (aller-retour ; voir §9) — **sans `NaN` financier** (correction 4)
```
OrderCalcProfit(type, symbol, lot, entryFill, entryFill + pip, pnlPip);
if (!ok || !MathIsValidNumber(pnlPip))                 -> REFUS_CALC_INVALIDE;
pipMoney    = MathAbs(pnlPip);
slippageEst = InpSlippageEstPips * 2 * pipMoney;            // per-side × 2

if (InpCommissionPerLotPerSide < 0) {                       // indisponible
    commissionSrc      = UNAVAILABLE;
    riskTotalAvailable = false;
    // riskTotalEst N'EST PAS calculé ni affecté comme montant (ni 0, ni NaN)
} else {
    commissionSrc      = MANUAL;
    commissionEst      = InpCommissionPerLotPerSide * lot * 2;
    riskTotalEst       = riskGross + commissionEst + slippageEst;
    if (!MathIsValidNumber(riskTotalEst))              -> REFUS_CALC_INVALIDE;   // jamais NaN/Inf
    riskTotalAvailable = true;
}
flagTotalOverBudget = (riskTotalAvailable && riskTotalEst > budget);   // v0.2 : FLAG seul
```
**`riskTotalAvailable` est l'unique indicateur d'état.** Quand le total est indisponible, **aucune valeur
n'est présentée ni exploitée** comme montant financier.
**CSV & aval :** le champ `riskTotalEst` est écrit comme **nombre uniquement si `riskTotalAvailable`** ;
sinon la cellule vaut littéralement **`NA`** (jamais `nan`/`inf`/`0`). Aucun calcul en aval (comparaison au
budget, agrégats) ne lit `riskTotalEst` si `riskTotalAvailable == false`.

### 8.3 Marge
```
OrderCalcMargin(type, symbol, lot, entryFill, marge);
if (!ok || !MathIsValidNumber(marge) || marge < 0)     -> REFUS_CALC_INVALIDE;
if (marge > AccountInfoDouble(ACCOUNT_MARGIN_FREE))    -> REFUS_MARGE;
```
**Règle de robustesse :** aucune valeur indisponible/`NaN`/`Inf` n'est jamais enregistrée comme montant
valide ; tout résultat financier invalide ⇒ `REFUS_CALC_INVALIDE` + journal.

### 8.4 Vérification BUY/SELL du spread — **pas de double comptage ni sous-estimation**

Conventions MT5 : **BUY** entrée **Ask**, SL/TP déclenchés par **Bid** (clôture au Bid) ; **SELL**
entrée **Bid**, SL/TP déclenchés par **Ask** (clôture à l'Ask). On distingue **prix de cotation**
(Bid/Ask), **niveau de déclenchement** (le prix du SL) et **prix d'exécution** (le fill ≈ SL).

**Exemple BUY** (spread `s = 1 pip = 0,00010`) : au signal `Bid=1,10000`, `Ask=1,10010`.
SL (dérivé de plus-bas, base Bid) = `1,09900`.
- `entryFill = Ask = 1,10010`. Déclenchement : `Bid ≤ 1,09900` ⇒ exécution de sortie ≈ `1,09900` (Bid).
- Perte réalisée (prix) = `entryFill − exit = 1,10010 − 1,09900 = 0,00110 = 11 pips`.
- `OrderCalcProfit(BUY, lot, open=1,10010, close=1,09900)` ⇒ |Δprix| = `0,00110`.
- Décomposition : mouvement « chart » Bid→Bid = `1,10000 − 1,09900 = 10 pips` ; **+ spread 1 pip** = 11 pips.
  ⇒ le spread est inclus **une seule fois**, via l'entrée à l'Ask. Pas de double comptage.

**Exemple SELL** (même `s`) : `Bid=1,10000`, `Ask=1,10010`. SL (dérivé de plus-haut, base Bid) = `1,10100`.
- `entryFill = Bid = 1,10000`. Déclenchement : `Ask ≥ 1,10100` ⇒ exécution de sortie ≈ `1,10100` (Ask).
- Perte réalisée = `exit − entryFill = 1,10100 − 1,10000 = 0,00100 = 10 pips`.
- `OrderCalcProfit(SELL, lot, open=1,10000, close=1,10100)` ⇒ |Δprix| = `0,00100`.
- Décomposition : au déclenchement `Ask=1,10100` ⇒ `Bid=1,10090` ; mouvement chart Bid→Bid = `9 pips`
  **+ spread 1 pip** = 10 pips. ⇒ spread inclus **une seule fois**, via la sortie côté Ask.

**Conclusion :** en passant `open = entryFill` (Ask pour BUY / Bid pour SELL) et `close = SL` (niveau de
déclenchement), `riskGross` contient le spread **exactement une fois** dans les deux sens. Le `spreadPips`
reste journalisé pour l'observabilité **mais n'est pas rajouté** à `riskTotalEst`. Le slippage (aller-retour,
estimé) et la commission (aller-retour) sont les seuls ajouts.

### 8.5 Limite journalière 1 % — **non opérationnelle en v0.2**
Tant que les **résultats des positions papier ne sont pas suivis jusqu'à clôture** (pas d'ExitManager en
v0.2), la limite de perte journalière de 1 % **n'est pas réellement appliquée** : elle est **documentée et
journalisée comme garde-fou de conception**, et deviendra opérationnelle lorsque le suivi des résultats
(papier puis réel) sera implémenté (v0.4+).

---

## 9. Modèle de coûts v0.2 — journalisation
| Champ | Nature | Règle |
|---|---|---|
| `rrBrut` | déterministe | `InpTP_RR` (constant, TP à R fixe) ; **non utilisé** par le scoring (§7.6) ; gate `≥ InpMinRR` |
| `spreadPips` | **observé** | `(Ask−Bid)/pip` (snapshot) ; **déjà dans `riskGross`**, non rajouté |
| `commissionEst`/`commissionSrc` | selon source | `UNAVAILABLE` (défaut) / `MANUAL` / `VERIFIED` ; jamais « observée » si supposée ; **aller-retour** |
| `slippageEst` | **estimé** | `InpSlippageEstPips` (par côté) × 2 ; devise du compte |
| `riskGross` | **déterministe** | `OrderCalcProfit`, prix côté exécution (spread inclus, §8.4) |
| `riskTotalAvailable` | **état** | `true` ssi `commissionSrc != UNAVAILABLE` et calcul fini |
| `riskTotalEst` | **estimé** | `riskGross + commissionEst + slippageEst` **si** `riskTotalAvailable` ; sinon **`NA`** (jamais nombre) |

---

## 10. Journalisation & reproductibilité (fichiers, pas d'UI)
- `apex_specs_AAAAMMJJ.csv` : symbole, specs (dont `stopsLevel`/`freezeLevel`, `volMin/step/max`,
  `volMaxGrid`), devise, équité, levier, **tous les seuils et poids de scoring**, `barsRequis` par TF,
  **paramètres & statut de session** (`offsetVerified`, `sessionBasis`).
- `apex_paper_AAAAMMJJ.csv` : par signal/abstention/rejet — horodatage serveur + statut offset, structure,
  volatilité, état de structure (intacte/menacée/cassée/absente), conditions (A,C,D) + valeurs,
  `pullbackDist`, `swingRef`, `room`, score (+ détail par composante), `rrBrut`, bloc coûts
  (`riskTotalEst` = nombre ou `NA`), bloc risque, **code** (émission / abstention / refus).
- **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 11. Structures de données
```mql5
struct SymbolSpecs { string name; int digits; double point, pip, tickValue, tickSize,
                     contractSize, volMin, volMax, volStep, volMaxGrid; long stopsLevel, freezeLevel; };
struct AccountSpecs{ string currency; double equity; long leverage; int marginMode; };
struct MarketState { StructRegime structure; VolRegime volatility; double adxM15, atrRatioM1,
                     containment; datetime barTime; };
// scoreRR retiré (R6) ; rrBrut conservé pour journal & gate.
struct Signal      { int direction; double score, scoreAlign, scoreStruct, scoreMom, scorePull,
                     scoreExec; double entry, sl, tp, rrBrut, pullbackDist, swingRef, room,
                     rejWickRatio, rejBodyRatio, rsiPrev, rsiCurr, spreadPips; string code; };
// riskTotalEst valable UNIQUEMENT si riskTotalAvailable ; sinon écrit "NA".
struct RiskResult  { double lot, riskBudget, riskGross; double commissionEst; CostSource commissionSrc;
                     double slippageEst, riskTotalEst; bool riskTotalAvailable, flagTotalOverBudget,
                     calcValide; double margeRequise, margeLibre; bool accepte; string motif; };
```

---

## 12. Contrôle « 0 ordre » — défense en profondeur **et ses limites**
Garantie primaire : **aucun code de trading n'est écrit** (revue de code). Défenses complémentaires :
**(1)** scan statique `src/` — interdits : `OrderSend`, `OrderSendAsync`, `MqlTradeRequest/Result/CheckResult/Transaction`,
`CTrade`, `CExpertTrade`, `#include <Trade/`, `TRADE_ACTION_DEAL/PENDING/SLTP/MODIFY/REMOVE/CLOSE_BY`,
`#import`, tout `#include` hors `src/Include/APEX/` ; **liste blanche** `OrderCalcProfit`, `OrderCalcMargin`.
**(2)** hook Git pré-commit (`tools/githooks/pre-commit`), **activé une fois** : `git config core.hooksPath tools/githooks`
(⚠️ ne bloque qu'après activation). **(3)** flags runtime (`ANALYSE_SEULE`, `InpTradingEnabled=false`).
**(4)** empirique : trades Tester = 0.
**Limites :** un scan textuel ne couvre pas l'obfuscation, les appels indirects (`#import` DLL/`.ex5`,
bibliothèque tierce), le dispatch dynamique, ni le binaire compilé. La garantie repose **d'abord** sur
la revue de code et l'absence de code de trading.

---

## 13. Critères de validation (portes Go → v0.3)
1. Compilation **0/0**.
2. Contrôle « 0 ordre » : scan propre, hook activé & testé, trades Tester = 0, revue de code.
3. `BLOCKED_CONFIG` sur config incohérente (dont `ΣInpW_* ≠ 100`, `InpTP_RR < InpMinRR`,
   `InpRejBodyMinRatio + InpRejWickMinRatio > 1`, paramètre non fini).
4. Specs & levier : specs exactes ; symbole faux ⇒ `BLOCKED_SPECS` ; deux voies ; levier ≠ attendu ⇒ `BLOCKED_SPECS` ;
   `volMin ≤ volMax`, `volMaxGrid` calculé.
5. **Données** : `barsRequis` (chaîne ATR→MM sommée) respecté ; historique insuffisant ou buffer invalide
   ⇒ **0 signal** (`DATA_INSUFFISANTE`/`DATA_INVALIDE`).
6. Dimensionnement : alignement **ancré sur `volMin`**, plafond `volMaxGrid`, revalidation MIN/MAX/STEP,
   **risque recalculé**, `riskGross ≤ budget`, refus si min>budget ou `volCand < volMin` (**jamais forcé**),
   résultats finis, `REFUS_CALC_INVALIDE` opérationnel.
7. **Spread BUY/SELL** : les exemples §8.4 reproduits (pas de double comptage ni sous-estimation).
8. `stopsLevel` : SL/TP trop proches ⇒ `REFUS_INVALID_STOPS_DISTANCE` (pas de déplacement) ; `freezeLevel` distinct, journalisé.
9. Régimes : canal LATERAL conforme (§6), priorité des règles respectée, EXTREME bloque/ELEVEE non.
10. Signaux : (A) symétrique + retracements profonds journalisés ; **structure** intacte/menacée/cassée/absente
    traitée (§7B) ; fractales sans look-ahead ; **scoring /100 conforme** (5 composantes, `Σ=100`, 0–100) ;
    `room` défini avec le sens ; RR **hors scoring** mais gate conservé.
11. **Coûts** : `riskTotalAvailable` pilote tout ; `riskTotalEst = NA` (jamais `NaN`) si commission indisponible.
12. **Session** : non vérifiée ⇒ jamais présentée comme filtrée (`offsetVerified=false` journalisé ;
    `ABST_SESSION_UNVERIFIED` si `InpRequireVerifiedSession`).
13. Déterminisme ; snapshot Bid/Ask unique par signal.

---

## 14. Hors périmètre v0.2
Exécution (même simulée), break-even/trailing, **dashboard (→ v0.3)**, limite journalière opérationnelle,
RR sur objectif de marché, métriques de backtest & portes PF/expectancy, walk-forward/Monte Carlo,
Range Mean Reversion, filtre news, modèle de coûts complet, CI distante. → v0.4+.

---

## 15. Décisions

### Arrêtées (conservées — inchangées en R6)
- Analyse seule, **0 ordre** ; **aucune primitive d'exécution d'ordre** dans `src/`.
- Commission `UNAVAILABLE` par défaut jusqu'à vérification.
- Risque total estimé > budget : **flag seul** en v0.2 (`InpEnforceTotalRiskBudget=false`).
- `VOL_ELEVEE` autorisée/journalisée ; `VOL_EXTREME` bloque.
- `riskGross > budget` : **refus**. Volume min incompatible : **refus** (jamais forcé).
- SL violant `stopsLevel` : **refus** (`REFUS_INVALID_STOPS_DISTANCE`), pas de déplacement.
- Limite journalière 1 % : **non opérationnelle en v0.2** (sera active au suivi des résultats).
- Dashboard graphique : **v0.3**. Levier attendu **100** (blocage si différent).
- Aucun changement de stratégie sans justification.

### Nouvelles décisions R6 (signalées)
- **Scoring = 5 composantes**, `Σ poids = 100` contrôlé au démarrage (Align 30 / Struct 25 / Mom 15 /
  Pullback 20 / Exec 10). La composante RR est **retirée** (non discriminante avec un TP à R fixe) ;
  le **gate** `rrBrut ≥ InpMinRR` est conservé et garanti par `InpTP_RR ≥ InpMinRR`.
- Cas de structure **menacée** (`ABST_STRUCT_MENACEE`) et **absence de fractale** (`ABST_STRUCT_ABSENTE`)
  formalisés ; une structure percée en mèche mais refermée **n'est pas** réputée intacte.
- Alignement du volume **ancré sur `volMin`** ; `volMaxGrid` pour un `volMax` non aligné.
- **Aucun montant `NaN`/`Inf`** : `riskTotalAvailable` est l'indicateur d'état ; CSV `NA` sinon.
- Session **jamais présentée comme filtrée** tant que l'offset serveur n'est pas vérifié.

### En attente (dépendances de données / décision stratégique)
- **RR sur objectif de marché** (Option B de la correction 1) : définir un objectif structurel
  indépendant du SL/`InpTP_RR` qui rendrait le RR **discriminant** (scoring + éventuel TP) — **décision stratégique**.
- Valeurs par défaut des **périodes** (EMA/ADX/RSI/ATR/MM/fractales) & **seuils** de volatilité — à confirmer.
- **Commission réelle** Exness Standard Cent (ou confirmer indisponible).
- **Fenêtre de session** : heures + **fuseau/offset GMT du serveur** Exness + comportement DST — à vérifier.
- Nom **exact** du symbole + specs réelles (dont `stopsLevel`/`freezeLevel`, grille de volume) — via MT5.
- Profondeur des **ticks réels** et disponibilité d'un **compte démo** Standard Cent.

---

## 16. Prochaine action
Dernière revue stratégique de la **révision 6**. Si concluante : (1) connexion Exness/MT5 + nom exact du
symbole & specs réelles → (2) vérification des paramètres réels → (3) **autorisation** d'implémentation.
Ensuite seulement j'écris le code, en analyse seule, **0 ordre**.

---

## Déclaration
**Aucune implémentation n'a commencé.** Aucun fichier de code (`.mq5`/`.mqh`), aucun script de contrôle
et aucun hook n'ont été créés ou modifiés par cette révision. Seuls des documents (`PLAN-v0.2.md`,
`CONFIGURATION.md`, `DECISIONS.md`, `CHANGELOG.md`, `CONTEXTE-PROJET.md`) sont concernés. Le statut reste :
**proposition à valider — aucune autorisation de développement.**

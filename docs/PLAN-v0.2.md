# PLAN TECHNIQUE — APEX v0.2 (révision 3)

**Statut : proposition révisée, à valider.** Aucune implémentation n'est commencée.
**Révisé le 2026-12-03** (révision 3 — 6 ajustements supplémentaires intégrés).
**Contrainte absolue :** mode **analyse seule** — **0 ordre** (réel, démo, ou simulé dans le
Strategy Tester). Voir la **preuve architecturale au §12**.

---

## 1. Périmètre de la v0.2

Premier EA **compilable** tournant en **analyse seule**, qui prouve, sans jamais passer d'ordre :
1. **Auto-vérifications au démarrage** : cohérence des paramètres **et** résolution/validation
   du symbole et du compte (`§5`). Toute incohérence **empêche** le fonctionnement.
2. Classification du marché sur **deux dimensions séparées** — structure **et** volatilité (`§6`).
3. Journalisation de **signaux « papier »** déterministes (Trend Pullback, `§7`), avec un
   **dimensionnement de risque** calculé dans la devise réelle du compte et une distinction
   claire risque brut / risque total estimé (`§8`).

Le Strategy Tester sert de **moteur de rejeu historique** ; `ExecutionEngine` étant
neutralisé, **aucun ordre n'y est passé** (liste des trades du Tester vide — critère §13).

---

## 2. Corrections de la revue intégrées (traçabilité)

**Révision 2 (rappel) :** risque en devise réelle · régimes séparés · coûts journalisés ·
anti-look-ahead M1 · détection symbole hors Market Watch · conversion pips↔points · seuils
configurables journalisés.

**Révision 3 (cette version) :**
| # | Ajustement demandé | Traité en |
|---|---|---|
| 1 | Distinguer `riskGross` / `commissionEst` / `slippageEst` / `riskTotalEst` ; ne pas présenter le brut comme total | §8, §9 |
| 2 | Ne pas supposer la commission nulle : vérifiée, indisponible, ou configurée (jamais « observée » si supposée) | §9 |
| 3 | Formaliser mathématiquement les conditions du `SignalEngine` (déterministes, paramétrables, journalisées) | §7 |
| 4 | Renforcer la liste anti-trading + préciser le **mécanisme** d'exécution des contrôles (sans sur-promesse) | §12 |
| 5 | Levier configurable `InpExpectedLeverage` ; blocage si le compte ne correspond pas | §5 |
| 6 | Validation de **cohérence des paramètres** au démarrage ; config incohérente ⇒ EA bloqué | §5 |

---

## 3. Fichiers créés / modifiés en v0.2

**Créés (code) :**
```
src/Experts/APEX/APEX.mq5                 point d'entrée & orchestration
src/Include/APEX/Types.mqh                enums & structs partagés
src/Include/APEX/Configuration.mqh        inputs + specs résolues + Validate() (cohérence)
src/Include/APEX/Logger.mqh               journalisation technique + CSV
src/Include/APEX/SpecGuard.mqh            résolution symbole + validation specs + levier
src/Include/APEX/SessionFilter.mqh        fenêtre horaire (heure serveur)
src/Include/APEX/MarketAnalyzer.mqh       structure + volatilité
src/Include/APEX/SignalEngine.mqh         Trend Pullback (conditions formelles) + scoring
src/Include/APEX/RiskManager.mqh          risque (brut/total est.) + marge (dry-run)
src/Include/APEX/ExecutionEngine.mqh      STUB no-op (journal papier, 0 API trading)
src/Include/APEX/PerformanceTracker.mqh   journal papier + compteurs + dashboard
```
**Créés (garde-fou + mécanisme, §12) :**
```
tools/check_no_trading.ps1                scanne src/, échoue si jeton de trading interdit
tools/check_no_trading.sh                 équivalent POSIX (CI future)
tools/githooks/pre-commit                 exécute le check ; activé via core.hooksPath
```
**Modifiés (docs) :** `docs/CONFIGURATION.md`, `docs/DECISIONS.md`, `CHANGELOG.md`.
**Hors périmètre v0.2 :** `ExitManager.mqh` — non créé.

---

## 4. Interfaces entre modules

```mql5
// Types.mqh
enum StructRegime { STRUCT_HAUSSIER, STRUCT_BAISSIER, STRUCT_LATERAL, STRUCT_TRANSITION };
enum VolRegime    { VOL_FAIBLE, VOL_NORMALE, VOL_ELEVEE, VOL_EXTREME };
enum CostSource   { COST_UNAVAILABLE, COST_MANUAL, COST_VERIFIED };
enum EaState      { ST_READY, ST_BLOCKED_CONFIG, ST_BLOCKED_SPECS, ST_SUSPENDED };

struct SymbolSpecs { string name; int digits; double point, pip, tickValue, tickSize,
                     contractSize, volMin, volMax, volStep; long stopsLevel, freezeLevel; };
struct AccountSpecs{ string currency; double equity; long leverage; int marginMode; };

struct MarketState { StructRegime structure; VolRegime volatility;
                     double adxM15, atrRatioM1, emaAlignM15, emaAlignM5; datetime barTime; };

struct Signal      { int direction;             // +1 / -1 / 0
                     double score;               // 0..100
                     double entry, sl, tp, rrBrut;
                     // valeurs intermédiaires journalisées (conditions §7)
                     double pullbackDist, swingRef, rejWickRatio, rejBodyRatio,
                            rsiPrev, rsiCurr;
                     string reasonCode; };

struct RiskResult  { double lot, riskBudget;
                     double riskGross;           // OrderCalcProfit (déterministe)
                     double commissionEst; CostSource commissionSrc;
                     double slippageEst;         // ESTIMÉ (hypothèse)
                     double riskTotalEst; bool riskTotalAvailable;
                     bool   flagTotalOverBudget; // riskTotalEst > budget (si dispo)
                     double margeRequise, margeLibre;
                     bool   accepte; string motifRefus; };

// Modules (méthodes clés)
bool Configuration::Load();                                // lit inputs + specs
bool Configuration::Validate(string &reason);              // §5 cohérence -> BLOCKED_CONFIG
bool SpecGuard::Resolve(const string inp, string &out);    // §5
bool SpecGuard::Validate(const AccountSpecs &a, string &reason); // §5 (dont levier)
MarketState MarketAnalyzer::Classify();                    // §6, bougies clôturées
bool SignalEngine::Evaluate(const MarketState &st, Signal &out); // §7
bool RiskManager::Size(const Signal &s, RiskResult &out);  // §8
void ExecutionEngine::RecordPaper(const Signal&, const RiskResult&, const MarketState&); // no-op trading
void PerformanceTracker::OnPaper(const Signal&, const RiskResult&);
bool SessionFilter::IsTradingWindow(datetime serverTime);
```

**Flux (`APEX.mq5`) :** `OnInit` → `Configuration.Load` → `Configuration.Validate`
(sinon `BLOCKED_CONFIG`) → `SpecGuard.Resolve`+`Validate` (sinon `BLOCKED_SPECS`).
`OnTick` → nouvelle bougie M1 → `SessionFilter` → `MarketAnalyzer.Classify` → si
`structure ∈ {HAUSSIER,BAISSIER}` **et** `volatility != VOL_EXTREME` → `SignalEngine.Evaluate`
→ `RiskManager.Size` → `ExecutionEngine.RecordPaper` → `PerformanceTracker.OnPaper`.
**Aucune branche n'atteint une fonction de trading.**

---

## 5. Auto-vérifications au démarrage

### 5.1 Cohérence des paramètres — `Configuration::Validate` (ajustement 6)
Config incohérente ⇒ état **`BLOCKED_CONFIG`**, message nommant la règle violée, **0 signal**.
Règles (toutes vérifiées, échec = blocage) :
- `0 < InpRiskPercent ≤ InpRiskPercentCap` (cap de garde, défaut 2 %).
- `InpMaxDailyLossPercent ≥ InpRiskPercent`.
- `InpADX_RangeMax < InpADX_TrendMin`.
- `0 < InpVol_FaibleMax < InpVol_NormaleMax < InpVol_ExtremeMin`.
- `InpATR_Period > 0` ; `InpVol_ATR_MA_Period ≥ InpATR_Period`.
- `0 ≤ InpScoreMin ≤ 100` ; `InpMinRR > 0` ; `InpTP_RR > 0`.
- `0 < InpRejWickMinRatio ≤ 1` ; `0 < InpRejBodyMinRatio ≤ 1` ; `InpRejMinRangeATR > 0`.
- `0 < InpRSI_PullbackMax < 50 < InpRSI_PullbackMin < 100`.
- `InpStruct_FractalDepth ≥ 1` ; `InpStruct_LookbackBars > 2×InpStruct_FractalDepth`.
- périodes EMA strictement croissantes : `InpEMA_Fast < InpEMA_Mid < InpEMA_Slow`.

### 5.2 Résolution du symbole (révision 2, rappel)
1. `InpSymbol` renseigné → l'utiliser (`SymbolSelect(..., true)`) ; échec → `BLOCKED_SPECS`.
2. sinon énumération de **tous** les symboles (`SymbolsTotal(false)`/`SymbolName(i,false)`),
   candidats contenant `EURUSD` : 1 → sélectionné ; plusieurs → exiger `InpSymbol` → `BLOCKED_SPECS`.
Conversion pips↔points : `pipFactor = (digits==3||digits==5)?10:1` ; `pip = point*pipFactor`.

### 5.3 Validation des specs & du levier (ajustement 5)
Lecture dynamique de toutes les specs. Contrôles : `tickValue>0`, `volStep>0`, `volMin>0`,
`stopsLevel`/`freezeLevel` lisibles, `SYMBOL_TRADE_MODE == SYMBOL_TRADE_MODE_FULL`.
**Levier :** comparer `ACCOUNT_LEVERAGE` à **`InpExpectedLeverage` (défaut 100)** → si différent,
**`BLOCKED_SPECS`** avec message explicite. `ACCOUNT_CURRENCY` et `ACCOUNT_EQUITY` lues et journalisées.

---

## 6. `MarketAnalyzer` — structure & volatilité (deux dimensions)

**Sorties indépendantes :** `StructRegime` (HAUSSIER/BAISSIER/LATERAL/TRANSITION) et
`VolRegime` (FAIBLE/NORMALE/ELEVEE/EXTREME). Jamais fusionnées.
**Anti-look-ahead :** M15, M5 **et M1** sur bougies **clôturées** (`shift ≥ 1`). Classification
à chaque **nouvelle bougie M1**.

**Structure** (seuils journalisés) :
- `HAUSSIER` : EMA9>EMA20>EMA50 (M15 & M5) **et** `ADX_M15 ≥ InpADX_TrendMin`. `BAISSIER` : miroir.
- `LATERAL` : `ADX_M15 ≤ InpADX_RangeMax` **et** prix borné autour de l'EMA20 (canal ATR, `InpStruct_LookbackBars`).
- `TRANSITION` : aucune des conditions ne tranche (EMA entremêlées, désaccord M15/M5, ADX entre les deux seuils).

**Volatilité** via `atrRatio = ATR(M1) / MM(ATR, InpVol_ATR_MA_Period)` :
`FAIBLE` si `< InpVol_FaibleMax` ; `NORMALE` si `< InpVol_NormaleMax` ; `ELEVEE` si `< InpVol_ExtremeMin` ;
`EXTREME` si `≥ InpVol_ExtremeMin`. **EXTREME bloque** l'émission ; **ELEVEE ne bloque pas** (journalisée).

---

## 7. `SignalEngine` (Trend Pullback) — conditions formelles (ajustement 3)

Toutes les conditions sont **déterministes, paramétrables et journalisées**. Évaluées sur
bougies **clôturées** ; le déclencheur M1 utilise `shift = 1` (dernière bougie close).
Soit `d = +1` si `HAUSSIER`, `d = -1` si `BAISSIER` (sinon abstention).

**(A) Retracement vers l'EMA20 (M5, index 1) :**
- Haussier : `low_M5[1] ≤ EMA20_M5[1] + InpPullbackTolATR·ATR_M5[1]` **et** `close_M5[1] ≥ EMA20_M5[1]`.
- Baissier : `high_M5[1] ≥ EMA20_M5[1] − InpPullbackTolATR·ATR_M5[1]` **et** `close_M5[1] ≤ EMA20_M5[1]`.

**(B) Cassure de structure (invalidation)** — swings par fractales (`InpStruct_FractalDepth`
de chaque côté) sur `InpStruct_LookbackBars` (M5) :
- `swingLow*` = dernier creux fractal ; `swingHigh*` = dernier sommet fractal.
- Haussier : structure **intacte** si `low_M5[1] > swingLow*` ; **cassée** (⇒ rejet du signal) si `close_M5[1] < swingLow*`.
- Baissier : miroir avec `swingHigh*`.

**(C) Bougie de rejet (M1, index 1) :**
- `range = high[1]−low[1]`, exiger `range ≥ InpRejMinRangeATR·ATR_M1[1]`.
- `body = |close[1]−open[1]|`, exiger `body ≥ InpRejBodyMinRatio·range`.
- `lowerWick = min(open[1],close[1])−low[1]` ; `upperWick = high[1]−max(open[1],close[1])`.
- Haussier : `close[1] > open[1]` **et** `lowerWick ≥ InpRejWickMinRatio·range`.
- Baissier : `close[1] < open[1]` **et** `upperWick ≥ InpRejWickMinRatio·range`.

**(D) RSI repart du bon côté (M1, index 1 & 2) :**
- Haussier : `RSI_M1[2] ≤ InpRSI_PullbackMax` **et** `RSI_M1[1] > RSI_M1[2]`.
- Baissier : `RSI_M1[2] ≥ InpRSI_PullbackMin` **et** `RSI_M1[1] < RSI_M1[2]`.

**Émission du signal** si et seulement si : structure ∈ {HAUSSIER,BAISSIER} · volatilité ≠ EXTREME ·
(A) · (B intacte) · (C) · (D). Puis :
- `SL` = (haussier) `min(low_M1[1], low_M5[1]) − InpSL_ATR_Mult·ATR_M1[1]`, respectant `stopsLevel` ;
  baissier : miroir. `entry` = `close_M1[1]` (référence ; **aucun ordre**). `TP = entry + d·InpTP_RR·|entry−SL|`.
- `rrBrut = |TP−entry| / |entry−SL|`.
- **Score /100** = somme pondérée (poids `InpW_*` configurables et journalisés) de : alignement
  de structure, qualité de structure (distance au swing, ADX), momentum (pente RSI), qualité du
  retracement (proximité EMA20), **rrBrut**, qualité d'exécution (marge de spread).
- **Accepté** si `score ≥ InpScoreMin` **et** `rrBrut ≥ InpMinRR` **et** `spreadPips ≤ InpMaxSpreadPips`.

Chaque condition (A–D) et chaque valeur intermédiaire sont écrites au journal, y compris en cas d'abstention.

---

## 8. Risque & marge — règles exactes (ajustements 1 & 2)

Tout est calculé **dans `ACCOUNT_CURRENCY`** ; budget = fraction de l'équité ⇒ **invariant** USD/cent.

```
equity  = AccountInfoDouble(ACCOUNT_EQUITY);
budget  = (InpRiskPercent/100.0) * equity;          // devise du compte
type    = (dir>0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

// --- 1) RISQUE BRUT (déterministe) ---
OrderCalcProfit(type, symbol, volMin, entry, sl, pnlMin);
lossMin = MathAbs(pnlMin);
if (lossMin > budget)            -> accepte=false; motif="REFUS_RISQUE_MIN_LOT";

volCand = budget * volMin / lossMin;
vol = clamp(MathFloor(volCand/volStep)*volStep, volMin, volMax);
OrderCalcProfit(type, symbol, vol, entry, sl, pnl);
riskGross = MathAbs(pnl);
while (riskGross > budget && vol-volStep >= volMin) { vol-=volStep; recalc riskGross; }
if (riskGross > budget)          -> accepte=false; motif="REFUS_RISQUE";

// --- 2) COMMISSION (jamais supposée — ajustement 2) ---
if (InpCommissionPerLotPerSide <  0) { commissionSrc=COST_UNAVAILABLE; commissionEst=0; }
else                                 { commissionSrc=COST_MANUAL;
                                       commissionEst = InpCommissionPerLotPerSide * vol * 2; } // 2 côtés
// (COST_VERIFIED seulement si lu de conditions broker vérifiées)

// --- 3) SLIPPAGE (toujours ESTIMÉ) ---
slippageEst = InpSlippageEstPips * pip_value_per_lot * vol;   // hypothèse étiquetée

// --- 4) RISQUE TOTAL ESTIMÉ (si données dispo) ---
riskTotalAvailable = (commissionSrc != COST_UNAVAILABLE);
riskTotalEst = riskTotalAvailable ? (riskGross + commissionEst + slippageEst) : NaN;
flagTotalOverBudget = (riskTotalAvailable && riskTotalEst > budget);
if (InpEnforceTotalRiskBudget && flagTotalOverBudget)  -> accepte=false; motif="REFUS_RISQUE_TOTAL";

// --- 5) MARGE (obligatoire) ---
OrderCalcMargin(type, symbol, vol, entryPrice, marge);
if (marge > AccountInfoDouble(ACCOUNT_MARGIN_FREE)) -> accepte=false; motif="REFUS_MARGE";
```
- **`riskGross` n'est pas présenté comme le risque réel total.** Le risque total réel inclut
  commission et slippage, estimés et étiquetés comme tels.
- **Dimensionnement** : sur `riskGross ≤ budget` (déterministe). `riskTotalEst > budget` ⇒ **flag
  journalisé** ; refus seulement si `InpEnforceTotalRiskBudget = true` (défaut **false** en v0.2,
  le modèle de coûts étant incomplet — voir §15, décision ouverte).
- `OrderCalcProfit`/`OrderCalcMargin` = fonctions de **calcul**, sur liste blanche (§12).

---

## 9. Modèle de coûts v0.2 — journalisation (ajustements 1 & 2)

| Champ | Nature | Source / règle |
|---|---|---|
| `rrBrut` | mesuré | SL/TP du signal |
| `spreadPips` | **observé** | `(Ask−Bid)/pip` à l'instant du signal |
| `commissionEst` + `commissionSrc` | **selon source** | `UNAVAILABLE` si `InpCommissionPerLotPerSide<0` ; `MANUAL` si configurée ; `VERIFIED` si lue de conditions broker vérifiées. **Jamais « observée » si supposée.** |
| `slippageEst` | **estimé** | hypothèse `InpSlippageEstPips` (étiquetée « hypothèse ») |
| `riskGross` | **déterministe** | `OrderCalcProfit` |
| `riskTotalEst` | **estimé** | `riskGross + commissionEst + slippageEst`, **seulement si** `commissionSrc != UNAVAILABLE` |

La commission **n'est pas supposée nulle** : par défaut `InpCommissionPerLotPerSide = -1`
(⇒ `UNAVAILABLE`) tant que les conditions réelles d'Exness Standard Cent ne sont pas vérifiées.

---

## 10. Journalisation & reproductibilité
- `apex_specs_AAAAMMJJ.csv` : symbole résolu, specs, devise, équité, levier (réel vs attendu),
  **+ tous les seuils** (structure, volatilité, scoring, risque, conditions signal) — reproductibilité.
- `apex_paper_AAAAMMJJ.csv` : une ligne par signal/abstention — horodatage serveur + GMT, structure,
  volatilité (`adx`, `atrRatio`), conditions (A–D) + valeurs, signal, score, `rrBrut`, bloc coûts,
  bloc risque (`riskGross`, `commissionSrc`, `slippageEst`, `riskTotalEst`, flags), motif.
- **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 11. Structures de données
Voir §4 (`MarketState`, `Signal`, `RiskResult`, enums). Les valeurs intermédiaires des conditions
(A–D) et les composantes de coût/risque sont toutes persistées.

---

## 12. Preuve architecturale « 0 ordre » + mécanisme d'exécution des contrôles (ajustement 4)

**Impossibilité structurelle, pas un simple flag.**

**Jetons interdits dans `src/` (le check échoue si l'un apparaît) :**
- Inclusions : `#include <Trade/` (toute la bibliothèque de trading), `CTrade`, `CExpertTrade`.
- Structures : `MqlTradeRequest`, `MqlTradeResult`, `MqlTradeCheckResult`, `MqlTradeTransaction`.
- Fonctions : `OrderSend`, `OrderSendAsync`.
- Actions : `TRADE_ACTION_DEAL`, `TRADE_ACTION_PENDING`, `TRADE_ACTION_SLTP`,
  `TRADE_ACTION_MODIFY`, `TRADE_ACTION_REMOVE`, `TRADE_ACTION_CLOSE_BY`.

**Liste blanche (calcul pur, autorisé) :** `OrderCalcProfit`, `OrderCalcMargin`.

**Mécanisme réel d'exécution des contrôles (sans sur-promesse) :**
- `tools/check_no_trading.ps1` / `.sh` : scanne **uniquement `src/`** (donc la liste de jetons
  vivant dans `tools/` ne se déclenche pas elle-même), renvoie un code d'erreur + `fichier:ligne`
  si un jeton interdit est trouvé.
- **Pré-commit Git** : `tools/githooks/pre-commit` exécute le check. Il faut l'**activer une fois** :
  ```powershell
  git config core.hooksPath tools/githooks
  ```
  ⚠️ **Tant que cette commande n'a pas été exécutée, le hook ne bloque pas les commits.** Je ne
  prétends donc pas qu'il bloque « automatiquement » : l'activation est une étape explicite, livrée
  avec la v0.2 et documentée.
- **Avant chaque compilation** : exécuter le check manuellement (commande fournie au README).
- **CI** : il n'existe **pas encore** de CI (dépôt local, sans remote). Le `.sh` est prêt à être
  branché le jour où une CI/un remote sera ajouté ; d'ici là, le hook + l'exécution manuelle sont
  les mécanismes effectifs.

**Défense en profondeur (secondaire) :** `InpMode = ANALYSE_SEULE`, `InpTradingEnabled = false`
— mais le point 1 (absence de code) reste la garantie primaire.

---

## 13. Critères de validation de la v0.2 (portes Go → v0.3)
1. **Compilation** : MetaEditor **0 erreur / 0 warning** (log joint).
2. **Preuve « 0 ordre »** : `check_no_trading` passe sur `src/` (liste étendue §12) ; hook pré-commit
   **activé et testé** (un commit introduisant un jeton interdit est refusé) ; trades Tester = **0**.
3. **Cohérence des paramètres** : une config incohérente (ex. `ADX_RangeMax ≥ ADX_TrendMin`)
   déclenche `BLOCKED_CONFIG` + 0 signal.
4. **Specs & levier** : specs exactes ; `InpSymbol` faux ⇒ `BLOCKED_SPECS` ; résolution testée dans
   les **deux voies** ; `ACCOUNT_LEVERAGE ≠ InpExpectedLeverage` ⇒ `BLOCKED_SPECS` ; devise/équité journalisées.
5. **Risque** : pour tout signal accepté `riskGross ≤ budget` ; `REFUS_RISQUE_MIN_LOT`/`REFUS_MARGE`
   opérationnels ; `commissionSrc` correct (jamais « observé » si supposé) ; `riskTotalEst` calculé
   seulement si dispo ; `flagTotalOverBudget` correct ; conversion pips↔points vérifiée (5 digits).
6. **Régimes** : recoupement visuel sur ≥ 3 segments typés ; EXTREME bloque, ELEVEE non ; seuils au journal.
7. **Signaux formels** : conditions (A–D) reproductibles et journalisées ; signaux seulement en
   structure directionnelle et hors EXTREME ; scoring sur `rrBrut`.
8. **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 14. Hors périmètre v0.2
Exécution d'ordres (même simulée), break-even/trailing, métriques de backtest & portes
PF/expectancy, walk-forward/Monte Carlo, Range Mean Reversion, filtre news, modèle de coûts complet,
CI distante. → **v0.4 et au-delà.**

---

## 15. Décisions restant à prendre (avant validation finale)
1. **Commission Exness Standard Cent** : valeur réelle à vérifier, ou confirmer « indisponible »,
   ou fixer manuellement `InpCommissionPerLotPerSide`. (Par défaut : `UNAVAILABLE`.)
2. **`InpEnforceTotalRiskBudget`** : en v0.2, refuser si `riskTotalEst > budget`, ou seulement
   flaguer ? (Proposition : flaguer en v0.2, activer le refus en v0.5 quand le modèle de coûts sera complet.)
3. **Valeurs par défaut des seuils** à valider : ADX (20 / 18), ratios ATR volatilité (0,70 / 1,30 / 2,00),
   rejet (`WickMinRatio` 0,50 · `BodyMinRatio` 0,20 · `MinRangeATR` 0,5), RSI (`PullbackMax` 45 / `PullbackMin` 55),
   `PullbackTolATR` 0,10, `FractalDepth` 2, `LookbackBars` 20, `SlippageEstPips` 0,5.
4. **Fenêtre de session** (heures serveur) : dépend du **fuseau serveur** à récupérer (étape 2 du workflow).
5. **Politique `VOL_ELEVEE`** : journaliser seulement (v0.2), ou moduler la taille/score plus tard ?
6. **Dashboard** : champs exacts, ou le reporter en v0.3 ?
7. **Nom exact du symbole + specs réelles** : à récupérer via MT5 (étapes 2–3 du workflow) avant implémentation.

---

## 16. Prochaine action
À ta **validation finale** de cette révision 3, on suit l'ordre convenu : (1) plan validé →
(2) connexion Exness/MT5 + récupération du nom exact du symbole et des specs → (3) vérification des
paramètres réels (devise, équité, levier, contrat, tick value, volumes, spread) → (4) **autorisation**
de l'implémentation. Ensuite seulement j'écris le code, en analyse seule, **0 ordre**.

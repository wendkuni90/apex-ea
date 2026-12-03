# PLAN TECHNIQUE — APEX v0.2 (révision 4)

**Statut : proposition révisée, à valider.** Aucune implémentation n'est commencée.
**Révisé le 2026-12-03** (révision 4 — revue stratégique #3).
**Contrainte absolue :** mode **analyse seule** — **0 ordre** (réel, démo, ou simulé dans le
Strategy Tester). Dispositif de contrôle et **ses limites** au §12.

> **À transmettre intégralement à ChatGPT** : ce document contient les formules détaillées
> de classification (§6), de génération des signaux (§7) et de dimensionnement du risque (§8).
> Envoyer le fichier **complet** (pas seulement un résumé).

---

## 1. Périmètre de la v0.2

Premier EA **compilable** tournant en **analyse seule**, qui prouve, sans jamais passer d'ordre :
1. **Auto-vérifications au démarrage** : cohérence des paramètres **et** résolution/validation
   du symbole, des specs et du **levier attendu** (§5). Toute incohérence **empêche** le fonctionnement.
2. Classification du marché sur **deux dimensions séparées** : structure **et** volatilité (§6).
3. Journalisation de **signaux « papier »** déterministes (Trend Pullback, §7), avec
   **dimensionnement du risque** dans la devise réelle du compte et distinction risque brut /
   risque total estimé (§8).

**Sorties v0.2 :** logs, CSV, compteurs et états uniquement. **Pas d'interface graphique**
(dashboard reporté en v0.3). Le Strategy Tester sert de **moteur de rejeu** ; `ExecutionEngine`
étant neutralisé, **aucun ordre n'y est passé** (trades Tester = 0, critère §13).

---

## 2. Traçabilité des révisions

**Rév. 2 :** risque en devise réelle · régimes séparés · coûts journalisés · anti-look-ahead M1 ·
détection symbole hors Market Watch · conversion pips↔points · seuils configurables journalisés.
**Rév. 3 :** riskGross/commissionEst/slippageEst/riskTotalEst · commission non supposée · conditions
signal formalisées · liste anti-trading étendue + hook · levier configurable · cohérence des params.

**Rév. 4 (cette version) :**
| # | Ajustement demandé | Traité en |
|---|---|---|
| 1 | Contrôle 0 ordre : garder blacklist + hook mais **ne pas prétendre à l'impossibilité absolue** ; étendre aux dépendances/inclusions/primitives indirectes ; **documenter les limites** | §12 |
| 2 | Coûts : clarifier l'intégration du spread dans `riskTotalEst` (**pas de double comptage**) ; tout en devise du compte ; convention **aller-retour** commission & slippage | §8, §9 |
| 3 | ADX : `ADX_RangeMax = 18`, `ADX_TrendMin = 20`, zone intermédiaire [18,20[ ⇒ `STRUCT_TRANSITION` (configurables) | §6 |
| 4 | Dimensionnement : arrondi **vers le bas** au pas, risque **recalculé** après arrondi, **refus** si volume min > budget, **ne jamais forcer** le volume minimal | §8 |
| 5 | SignalEngine : formaliser les 4 conditions (unités de temps, params, valeurs intermédiaires, bougies clôturées) ; **anti-look-ahead des fractales** | §7 |
| 6 | Dashboard graphique **reporté en v0.3** ; v0.2 = logs/CSV/compteurs/états | §1, §3, §10 |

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
src/Include/APEX/PerformanceTracker.mqh   journal papier + compteurs + états (pas d'UI)
```
**Créés (contrôle « 0 ordre », §12) :**
```
tools/check_no_trading.ps1 / .sh          scanne src/ (+ inclusions/#import), échoue si jeton interdit
tools/githooks/pre-commit                 exécute le check ; activé via core.hooksPath
```
**Modifiés (docs) :** `docs/CONFIGURATION.md`, `docs/DECISIONS.md`, `CHANGELOG.md`.
**Hors périmètre v0.2 :** `ExitManager.mqh` ; **dashboard graphique (→ v0.3)**.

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

struct Signal      { int direction; double score; double entry, sl, tp, rrBrut;
                     double pullbackDist, swingRef, rejWickRatio, rejBodyRatio, rsiPrev, rsiCurr;
                     string reasonCode; };

struct RiskResult  { double lot, riskBudget;
                     double riskGross;                 // OrderCalcProfit, prix côté exécution (spread inclus)
                     double commissionEst; CostSource commissionSrc;
                     double slippageEst;               // ESTIMÉ, aller-retour
                     double riskTotalEst; bool riskTotalAvailable;
                     bool   flagTotalOverBudget;
                     double margeRequise, margeLibre;
                     bool   accepte; string motifRefus; };

bool Configuration::Load();
bool Configuration::Validate(string &reason);              // §5 -> BLOCKED_CONFIG
bool SpecGuard::Resolve(const string inp, string &out);    // §5
bool SpecGuard::Validate(const AccountSpecs &a, string &reason); // §5 (dont levier)
MarketState MarketAnalyzer::Classify();                    // §6, bougies clôturées
bool SignalEngine::Evaluate(const MarketState &st, Signal &out); // §7
bool RiskManager::Size(const Signal &s, RiskResult &out);  // §8
void ExecutionEngine::RecordPaper(const Signal&, const RiskResult&, const MarketState&); // no-op
void PerformanceTracker::OnPaper(const Signal&, const RiskResult&);
bool SessionFilter::IsTradingWindow(datetime serverTime);
```

**Flux (`APEX.mq5`) :** `OnInit` → `Configuration.Load` → `Configuration.Validate`
(`BLOCKED_CONFIG` sinon) → `SpecGuard.Resolve`+`Validate` (`BLOCKED_SPECS` sinon).
`OnTick` → nouvelle bougie M1 → `SessionFilter` → `MarketAnalyzer.Classify` → si
`structure ∈ {HAUSSIER,BAISSIER}` **et** `volatility != VOL_EXTREME` → `SignalEngine.Evaluate`
→ `RiskManager.Size` → `ExecutionEngine.RecordPaper` → `PerformanceTracker.OnPaper`.

---

## 5. Auto-vérifications au démarrage

### 5.1 Cohérence des paramètres — `Configuration::Validate` → `BLOCKED_CONFIG`
- `0 < InpRiskPercent ≤ InpRiskPercentCap` ; `InpMaxDailyLossPercent ≥ InpRiskPercent`.
- `InpADX_RangeMax < InpADX_TrendMin` ; `0 < InpVol_FaibleMax < InpVol_NormaleMax < InpVol_ExtremeMin`.
- `InpATR_Period > 0` ; `InpVol_ATR_MA_Period ≥ InpATR_Period`.
- `0 ≤ InpScoreMin ≤ 100` ; `InpMinRR > 0` ; `InpTP_RR > 0`.
- `0 < InpRejWickMinRatio ≤ 1` ; `0 < InpRejBodyMinRatio ≤ 1` ; `InpRejMinRangeATR > 0`.
- `0 < InpRSI_PullbackMax < 50 < InpRSI_PullbackMin < 100`.
- `InpStruct_FractalDepth ≥ 1` ; `InpStruct_LookbackBars > 2×InpStruct_FractalDepth`.
- `InpEMA_Fast < InpEMA_Mid < InpEMA_Slow`.

### 5.2 Résolution du symbole
1. `InpSymbol` renseigné → `SymbolSelect(..., true)` ; échec → `BLOCKED_SPECS`.
2. sinon énumération de **tous** les symboles (`SymbolsTotal(false)`), candidats contenant `EURUSD` :
   1 → sélectionné ; plusieurs → exiger `InpSymbol` → `BLOCKED_SPECS`.
Conversion : `pipFactor = (digits==3||digits==5) ? 10 : 1` ; `pip = point × pipFactor`.

### 5.3 Specs & levier
`tickValue>0`, `volStep>0`, `volMin>0`, `stopsLevel`/`freezeLevel` lisibles,
`SYMBOL_TRADE_MODE == SYMBOL_TRADE_MODE_FULL`. **Levier :** `ACCOUNT_LEVERAGE` comparé à
`InpExpectedLeverage` (défaut **100**) → écart ⇒ `BLOCKED_SPECS`. `ACCOUNT_CURRENCY` et
`ACCOUNT_EQUITY` lues et journalisées.

---

## 6. `MarketAnalyzer` — structure & volatilité (correction 3)

**Deux dimensions indépendantes.** **Anti-look-ahead :** M15, M5 **et M1** sur bougies
**clôturées** (`shift ≥ 1`) ; classification à chaque nouvelle bougie M1.

**Structure** (seuils journalisés) — ADX sur M15 :
- `HAUSSIER` : EMA9>EMA20>EMA50 (M15 & M5) **et** `ADX_M15 ≥ InpADX_TrendMin` (**défaut 20**).
- `BAISSIER` : EMA9<EMA20<EMA50 (M15 & M5) **et** `ADX_M15 ≥ InpADX_TrendMin`.
- `LATERAL` : `ADX_M15 ≤ InpADX_RangeMax` (**défaut 18**) **et** prix borné autour de l'EMA20
  (canal ATR sur `InpStruct_LookbackBars`).
- `STRUCT_TRANSITION` : **zone intermédiaire** `InpADX_RangeMax < ADX_M15 < InpADX_TrendMin`
  (soit 18–20 par défaut), ou EMA entremêlées, ou désaccord M15/M5. Valeurs configurables.

**Volatilité** via `atrRatio = ATR(M1) / MM(ATR, InpVol_ATR_MA_Period)` :
`FAIBLE` `< InpVol_FaibleMax` · `NORMALE` `< InpVol_NormaleMax` · `ELEVEE` `< InpVol_ExtremeMin` ·
`EXTREME` `≥ InpVol_ExtremeMin`. **EXTREME bloque** l'émission ; **ELEVEE autorisée** (journalisée).

---

## 7. `SignalEngine` (Trend Pullback) — conditions formelles (correction 5)

**Règles d'usage des bougies :** toutes les lectures se font sur **bougies clôturées**
(`shift ≥ 1`). Déclencheur M1 : `shift = 1`. Soit `d = +1` (HAUSSIER) ou `d = -1` (BAISSIER).

### (A) Retracement vers l'EMA20 — **M5**, index 1
- Haussier : `low_M5[1] ≤ EMA20_M5[1] + InpPullbackTolATR·ATR_M5[1]` **et** `close_M5[1] ≥ EMA20_M5[1]`.
- Baissier : `high_M5[1] ≥ EMA20_M5[1] − InpPullbackTolATR·ATR_M5[1]` **et** `close_M5[1] ≤ EMA20_M5[1]`.
- Valeurs journalisées : `pullbackDist = (close_M5[1] − EMA20_M5[1]) / ATR_M5[1]`.

### (B) Structure / invalidation — **M5**, fractales **confirmées** (anti-look-ahead)
- Une fractale exige `InpStruct_FractalDepth` bougies **clôturées de chaque côté**. On ne
  considère donc comme candidates que les bougies d'index **`i ≥ 1 + InpStruct_FractalDepth`**
  (afin que les bougies « à droite », plus récentes, soient elles-mêmes déjà clôturées).
  **Aucune bougie en formation ni future n'est utilisée.**
- `swingLow*` = creux fractal confirmé le plus récent (plus petit `i` éligible) sur `InpStruct_LookbackBars` :
  `low[i] < low[i±k]` ∀ `k ∈ [1, InpStruct_FractalDepth]`. `swingHigh*` = miroir.
- Haussier : structure **intacte** si `low_M5[1] > swingLow*` ; **cassée** (⇒ rejet) si `close_M5[1] < swingLow*`.
- Baissier : miroir avec `swingHigh*`. Journalisé : `swingRef = swingLow*` (ou `swingHigh*`).

### (C) Bougie de rejet — **M1**, index 1
- `range = high[1]−low[1]`, exiger `range ≥ InpRejMinRangeATR·ATR_M1[1]`.
- `body = |close[1]−open[1]|`, exiger `body ≥ InpRejBodyMinRatio·range` (`rejBodyRatio = body/range`).
- `lowerWick = min(open[1],close[1])−low[1]` ; `upperWick = high[1]−max(open[1],close[1])`.
- Haussier : `close[1] > open[1]` **et** `lowerWick ≥ InpRejWickMinRatio·range` (`rejWickRatio = lowerWick/range`).
- Baissier : `close[1] < open[1]` **et** `upperWick ≥ InpRejWickMinRatio·range` (`rejWickRatio = upperWick/range`).

### (D) Retournement RSI — **M1**, index 1 & 2
- Haussier : `RSI_M1[2] ≤ InpRSI_PullbackMax` **et** `RSI_M1[1] > RSI_M1[2]`.
- Baissier : `RSI_M1[2] ≥ InpRSI_PullbackMin` **et** `RSI_M1[1] < RSI_M1[2]`.
- Journalisé : `rsiPrev = RSI_M1[2]`, `rsiCurr = RSI_M1[1]`.

### Émission & sorties
Signal émis **ssi** : structure ∈ {HAUSSIER,BAISSIER} · volatilité ≠ EXTREME · (A) · (B intacte) · (C) · (D).
- `entry = (d>0 ? Ask : Bid)` au moment du signal (prix côté exécution ; **aucun ordre**).
- `SL` (haussier) `= min(low_M1[1], low_M5[1]) − InpSL_ATR_Mult·ATR_M1[1]`, respectant `stopsLevel` ; baissier miroir.
- `TP = entry + d·InpTP_RR·|entry − SL|` ; `rrBrut = |TP−entry| / |entry−SL|`.
- **Score /100** = somme pondérée (poids `InpW_*` configurables & journalisés) : alignement de
  structure, qualité de structure (distance au swing, ADX), momentum (pente RSI), qualité du
  retracement (`pullbackDist`), `rrBrut`, qualité d'exécution (marge de spread).
- **Accepté ssi** `score ≥ InpScoreMin` **et** `rrBrut ≥ InpMinRR` **et** `spreadPips ≤ InpMaxSpreadPips`.

Chaque condition et chaque valeur intermédiaire sont journalisées, **y compris en abstention**.

---

## 8. Risque & marge — règles exactes (corrections 2 & 4)

Toutes les composantes monétaires sont **en `ACCOUNT_CURRENCY`** ; budget = fraction de
l'équité ⇒ **invariant** USD/cent.

```
equity    = AccountInfoDouble(ACCOUNT_EQUITY);           // devise du compte
budget    = (InpRiskPercent/100.0) * equity;
type      = (dir>0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
entryFill = (dir>0) ? Ask : Bid;                         // prix côté exécution

// --- 1) RISQUE BRUT (déterministe ; SPREAD DÉJÀ INCLUS par les prix côté exécution) ---
OrderCalcProfit(type, symbol, volMin, entryFill, sl, pnlMin);
lossMin = MathAbs(pnlMin);
if (lossMin > budget)   -> accepte=false; motif="REFUS_RISQUE_MIN_LOT";  // (refus obligatoire)

// --- 2) VOLUME : arrondi VERS LE BAS au pas, JAMAIS forcé au minimum ---
volCand = budget * volMin / lossMin;                     // la perte est linéaire en volume
vol     = MathFloor(volCand / volStep) * volStep;
if (vol > volMax) vol = volMax;                          // plafonnement (réduit le risque)
if (vol < volMin) -> accepte=false; motif="REFUS_RISQUE"; // on NE force PAS volMin

// --- 3) RISQUE BRUT recalculé APRÈS arrondi ---
OrderCalcProfit(type, symbol, vol, entryFill, sl, pnl);
riskGross = MathAbs(pnl);
if (riskGross > budget) -> accepte=false; motif="REFUS_RISQUE";  // refus obligatoire

// --- 4) COMMISSION (jamais supposée) — ALLER-RETOUR (2 côtés) ---
if (InpCommissionPerLotPerSide < 0) { commissionSrc=COST_UNAVAILABLE; commissionEst=0; }
else { commissionSrc=COST_MANUAL; commissionEst = InpCommissionPerLotPerSide * vol * 2; } // 2 côtés

// --- 5) SLIPPAGE (ESTIMÉ) — ALLER-RETOUR (per-side × 2) ---
pipMoney    = MathAbs(OrderCalcProfit(type, symbol, vol, entryFill, entryFill + pip)); // 1 pip en devise
slippageEst = InpSlippageEstPips * 2 * pipMoney;         // per-side × 2 (aller-retour)

// --- 6) RISQUE TOTAL ESTIMÉ (sans double comptage du spread) ---
// Le spread est DÉJÀ dans riskGross (prix côté exécution) -> on ne le rajoute PAS.
riskTotalAvailable = (commissionSrc != COST_UNAVAILABLE);
riskTotalEst = riskTotalAvailable ? (riskGross + commissionEst + slippageEst) : NaN;
flagTotalOverBudget = (riskTotalAvailable && riskTotalEst > budget);
// v0.2 : FLAG uniquement (décision arrêtée). InpEnforceTotalRiskBudget=false.

// --- 7) MARGE (obligatoire) ---
OrderCalcMargin(type, symbol, vol, entryFill, marge);
if (marge > AccountInfoDouble(ACCOUNT_MARGIN_FREE)) -> accepte=false; motif="REFUS_MARGE";
```

**Points clés :**
- **Pas de double comptage du spread** : il est intégré à `riskGross` via les prix côté
  exécution (`entry = Ask` pour un achat, `SL` côté opposé). `spreadPips` reste journalisé pour
  l'observabilité, **mais n'est pas rajouté** dans `riskTotalEst`.
- **Convention aller-retour** : commission = `perSide × vol × 2` ; slippage = `InpSlippageEstPips
  (par côté) × 2`. Tout converti en devise du compte (`pipMoney` via `OrderCalcProfit`).
- **`riskGross` n'est pas le risque total réel** ; `riskTotalEst` ajoute commission + slippage
  (estimés). `OrderCalcProfit`/`OrderCalcMargin` = calcul pur (liste blanche §12).

---

## 9. Modèle de coûts v0.2 — journalisation

| Champ | Nature | Règle |
|---|---|---|
| `rrBrut` | mesuré | SL/TP du signal |
| `spreadPips` | **observé** | `(Ask−Bid)/pip` ; **déjà inclus dans `riskGross`**, non rajouté |
| `commissionEst` + `commissionSrc` | selon source | `UNAVAILABLE` (défaut, `InpCommissionPerLotPerSide<0`) / `MANUAL` / `VERIFIED` ; **jamais « observée » si supposée** ; **aller-retour** (×2 côtés) |
| `slippageEst` | **estimé** | `InpSlippageEstPips` (par côté) × 2 ; en devise du compte |
| `riskGross` | **déterministe** | `OrderCalcProfit`, prix côté exécution (spread inclus) |
| `riskTotalEst` | **estimé** | `riskGross + commissionEst + slippageEst`, **si** `commissionSrc != UNAVAILABLE` |

---

## 10. Journalisation & reproductibilité (v0.2 = fichiers, pas d'UI)
- `apex_specs_AAAAMMJJ.csv` : symbole, specs, devise, équité, levier (réel vs attendu), **tous les seuils**.
- `apex_paper_AAAAMMJJ.csv` : par signal/abstention — horodatage serveur + GMT, structure, volatilité
  (`adx`, `atrRatio`), conditions (A–D) + valeurs intermédiaires, signal, score, `rrBrut`, bloc coûts,
  bloc risque (`riskGross`, `commissionSrc`, `slippageEst`, `riskTotalEst`, flags), motif.
- Compteurs et états exposés dans les logs. **Dashboard graphique → v0.3.**
- **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 11. Structures de données
Voir §4. Toutes les valeurs intermédiaires des conditions (A–D) et les composantes coût/risque sont persistées.

---

## 12. Contrôle « 0 ordre » — défense en profondeur **et ses limites** (correction 1)

**Garantie primaire :** aucun code de trading n'est écrit en v0.2, et cela est vérifié par
**revue de code**. Les dispositifs ci-dessous sont des **défenses complémentaires** qui
**réduisent le risque** — ce n'est **pas** une preuve d'impossibilité absolue.

**Dispositif 1 — scan statique `src/` (blacklist) :**
- Fonctions : `OrderSend`, `OrderSendAsync`.
- Structures : `MqlTradeRequest`, `MqlTradeResult`, `MqlTradeCheckResult`, `MqlTradeTransaction`.
- Classes/includes : `CTrade`, `CExpertTrade`, `#include <Trade/`.
- Actions : `TRADE_ACTION_DEAL/PENDING/SLTP/MODIFY/REMOVE/CLOSE_BY`.
- **Dépendances / indirection** (étendu) : `#import` (DLL ou `.ex5`), tout `#include` **hors**
  `src/Include/APEX/` (en-tête tiers non revu), appels dynamiques suspects.
- **Liste blanche** (calcul pur) : `OrderCalcProfit`, `OrderCalcMargin`.

**Dispositif 2 — hook Git pré-commit :** `tools/githooks/pre-commit` exécute le scan.
Activation **explicite, une seule fois** : `git config core.hooksPath tools/githooks`.
⚠️ Tant que cette commande n'est pas exécutée, le hook **ne bloque pas**.

**Dispositif 3 — runtime :** `InpMode = ANALYSE_SEULE`, `InpTradingEnabled = false`.

**Dispositif 4 — empirique :** après rejeu Tester, **liste des trades = 0** (vérification de fait).

**Limites documentées (le scan textuel ne garantit pas tout) :** il peut être contourné par
obfuscation (concaténation de chaînes, macros, `#define`), par appel indirect (`#import` d'une
DLL/`.ex5`, bibliothèque tierce incluse qui appelle elle-même une primitive), ou par dispatch
dynamique. Il ne lit pas le code compilé. **C'est pourquoi la garantie repose d'abord sur la
revue de code et l'absence de code de trading**, le scan/hook/flags/Tester venant en renfort.

---

## 13. Critères de validation de la v0.2 (portes Go → v0.3)
1. **Compilation** : MetaEditor **0 erreur / 0 warning**.
2. **Contrôle « 0 ordre »** : scan `src/` (incl. `#import`/inclusions) propre ; hook activé & testé
   (commit introduisant un jeton interdit refusé) ; trades Tester = **0** ; revue de code attestée.
3. **Cohérence des paramètres** : config incohérente ⇒ `BLOCKED_CONFIG` + 0 signal.
4. **Specs & levier** : specs exactes ; `InpSymbol` faux ⇒ `BLOCKED_SPECS` ; deux voies de résolution ;
   `ACCOUNT_LEVERAGE ≠ InpExpectedLeverage` ⇒ `BLOCKED_SPECS` ; devise/équité journalisées.
5. **Dimensionnement** : arrondi **vers le bas** ; risque **recalculé** après arrondi ; `riskGross ≤ budget`
   pour tout signal accepté ; **refus** si volume min > budget ou si volume arrondi < volMin (**jamais forcé**) ;
   `REFUS_MARGE` opérationnel ; conversion pips↔points vérifiée (5 digits).
6. **Coûts** : spread **non doublé** (inclus dans `riskGross`) ; commission jamais « observée » si supposée ;
   conventions **aller-retour** correctes ; `riskTotalEst` seulement si dispo ; tout en devise du compte.
7. **Régimes** : recoupement visuel sur ≥ 3 segments typés ; zone ADX [18,20[ ⇒ TRANSITION ; EXTREME bloque,
   ELEVEE non ; seuils au journal.
8. **Signaux formels** : conditions (A–D) reproductibles & journalisées ; **fractales sans look-ahead**
   (index `≥ 1 + FractalDepth`) ; scoring sur `rrBrut`.
9. **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 14. Hors périmètre v0.2
Exécution d'ordres (même simulée), break-even/trailing, **dashboard graphique (→ v0.3)**, métriques
de backtest & portes PF/expectancy, walk-forward/Monte Carlo, Range Mean Reversion, filtre news,
modèle de coûts complet, CI distante. → v0.4 et au-delà.

---

## 15. Décisions

### Arrêtées (revue stratégique #3)
- Commission : `UNAVAILABLE` par défaut jusqu'à vérification.
- Dépassement du risque total estimé : **flag uniquement** en v0.2 (`InpEnforceTotalRiskBudget=false`).
- `VOL_ELEVEE` : autorisée, journalisée. `VOL_EXTREME` : blocage des signaux.
- `riskGross > budget` : **refus obligatoire**. Volume min incompatible avec le budget : **refus obligatoire** (jamais forcé).
- Dashboard graphique : **v0.3**.
- Levier attendu : **100**, blocage si différent (`InpExpectedLeverage`).

### En attente (dépendances de données)
- Valeurs par défaut des seuils (ADX 20/18, ratios ATR 0,70/1,30/2,00, rejet `Wick` 0,50 / `Body` 0,20 /
  `MinRange` 0,5 ATR, RSI 45/55, `PullbackTolATR` 0,10, `FractalDepth` 2, `LookbackBars` 20,
  `SlippageEstPips` 0,5) — à confirmer.
- Commission réelle Exness Standard Cent (ou confirmer indisponible).
- **Fenêtre de session** — en attente des informations du serveur Exness (fuseau/offset GMT).
- Nom **exact** du symbole + specs réelles — à récupérer via MT5.

---

## 16. Prochaine action
Nouvelle **revue stratégique de la révision 4** avant toute validation du plan. Après validation :
(1) connexion Exness/MT5 + nom exact du symbole et specs → (2) vérification des paramètres réels →
(3) **autorisation** de l'implémentation. Ensuite seulement j'écris le code, en analyse seule, **0 ordre**.

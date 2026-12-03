# PLAN TECHNIQUE — APEX v0.2 (révision 2)

**Statut : proposition révisée, à valider.** Aucune implémentation n'est commencée.
**Révisé le 2026-12-03** suite à la revue stratégique (7 corrections intégrées).
**Contrainte absolue :** mode **analyse seule** — **0 ordre** (réel, démo, ou simulé dans le
Strategy Tester). Voir la **preuve architecturale au §11**.

---

## 1. Périmètre de la v0.2

Premier EA **compilable** tournant en **analyse seule**, qui prouve trois choses sans jamais
passer d'ordre :
1. Il **résout et auto-vérifie** le symbole et les specs du compte (`SpecGuard`).
2. Il classe le marché sur **deux dimensions séparées** — structure **et** volatilité (`MarketAnalyzer`).
3. Il **journalise des signaux « papier »** (1er jet `SignalEngine`, Trend Pullback) avec
   leur score, les deux régimes, les composantes de coût, et un **dimensionnement de risque
   calculé sur les specs réelles du compte** — `ExecutionEngine` restant un **no-op**.

Le Strategy Tester sert de **moteur de rejeu historique** ; `ExecutionEngine` étant
neutralisé, **aucun ordre n'y est passé** (liste des trades du Tester vide — critère §12).

---

## 2. Corrections de la revue intégrées (traçabilité)

| # | Correction demandée | Traitée en |
|---|---|---|
| 1 | Risque en devise réelle du compte (`ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY`, `OrderCalcProfit`) | §8 |
| 2 | Séparer **structure** et **volatilité** (2 enums) ; EXTREME bloque, ELEVEE non | §6 |
| 3 | Modèle de coûts : journaliser brut/spread/commission/slippage estimé/net estimé | §9 |
| 4 | Anti-look-ahead aussi sur **M1** (bougie clôturée, `shift ≥ 1`) | §6, §7 |
| 5 | Détection symbole : pas seulement le Market Watch + saisie explicite possible | §5 |
| 6 | Normalisation spread points↔pips correcte selon la précision ; seuil vraiment en pips | §5 |
| 7 | Seuils ADX/ATR/structure configurables **et journalisés** (reproductibilité) | §6, §10 |

---

## 3. Fichiers créés / modifiés en v0.2

**Créés (code) :**
```
src/Experts/APEX/APEX.mq5                 point d'entrée & orchestration
src/Include/APEX/Types.mqh                enums & structs partagés
src/Include/APEX/Configuration.mqh        inputs + specs résolues
src/Include/APEX/Logger.mqh               journalisation technique + CSV
src/Include/APEX/SpecGuard.mqh            résolution symbole + validation specs
src/Include/APEX/SessionFilter.mqh        fenêtre horaire (heure serveur)
src/Include/APEX/MarketAnalyzer.mqh       structure + volatilité
src/Include/APEX/SignalEngine.mqh         Trend Pullback 1er jet + scoring
src/Include/APEX/RiskManager.mqh          dimensionnement (dry-run) + marge
src/Include/APEX/ExecutionEngine.mqh      STUB no-op (journal papier, 0 API trading)
src/Include/APEX/PerformanceTracker.mqh   journal papier + compteurs + dashboard
```
**Créés (garde-fou, §11) :**
```
tools/check_no_trading.ps1                échoue si une primitive de trading apparaît dans src/
tools/check_no_trading.sh                 équivalent POSIX (CI)
```
**Modifiés (docs) :** `docs/CONFIGURATION.md` (nouveaux seuils), `docs/DECISIONS.md`,
`CHANGELOG.md`.
**Hors périmètre v0.2 :** `ExitManager.mqh` (break-even/trailing) — non créé.

---

## 4. Interfaces entre modules

Contrats publics (signatures MQL5 indicatives) ; les détails internes restent libres.

```mql5
// Types.mqh
enum StructRegime { STRUCT_HAUSSIER, STRUCT_BAISSIER, STRUCT_LATERAL, STRUCT_TRANSITION };
enum VolRegime    { VOL_FAIBLE, VOL_NORMALE, VOL_ELEVEE, VOL_EXTREME };

struct SymbolSpecs { string name; int digits; double point, pip, tickValue, tickSize,
                     contractSize, volMin, volMax, volStep; long stopsLevel, freezeLevel; };
struct AccountSpecs{ string currency; double equity; long leverage; int marginMode; };

struct MarketState { StructRegime structure; VolRegime volatility;
                     double adxM15, adxM5, atrM1, atrRatio; datetime barTime; };

struct Signal      { int direction;            // +1 achat, -1 vente, 0 aucun
                     double score;              // 0..100
                     double entry, sl, tp, rrBrut;
                     string reasonCode; };

struct CostBreakdown { double spreadPips;       // OBSERVÉ
                       double commission;        // OBSERVÉ (0 si non applicable)
                       double slippagePipsEst;   // ESTIMÉ (hypothèse InpSlippageEstPips)
                       double rrNetEst;          // ESTIMÉ, seulement si coûts dispo
                       bool   rrNetAvailable; };

struct RiskResult  { double lot, riskBudget, riskReel, margeRequise, margeLibre;
                     bool accepte; string motifRefus; };

// Modules (méthodes clés)
bool Configuration::Load();                               // lit inputs + specs, remplit SymbolSpecs/AccountSpecs
bool SpecGuard::Resolve(const string inp, string &out);   // §5
bool SpecGuard::Validate(string &reason);                 // true si conforme, sinon BLOCKED
MarketState MarketAnalyzer::Classify();                   // sur bougies clôturées (§6)
bool SignalEngine::Evaluate(const MarketState &st, Signal &out); // true = signal papier (§7)
bool RiskManager::Size(const Signal &s, RiskResult &out); // §8 ; false => motifRefus
void ExecutionEngine::RecordPaper(const Signal&, const RiskResult&, const CostBreakdown&, const MarketState&);
void PerformanceTracker::OnPaper(const Signal&, const RiskResult&, const CostBreakdown&);
bool SessionFilter::IsTradingWindow(datetime serverTime);
```

**Flux d'orchestration (`APEX.mq5`) :**
`OnInit` → `Configuration.Load` → `SpecGuard.Resolve`+`Validate` (sinon `BLOCKED_SPECS`, stop).
`OnTick` → détecte **nouvelle bougie M1** → `SessionFilter` → `MarketAnalyzer.Classify` →
si `structure ∈ {HAUSSIER,BAISSIER}` **et** `volatility != VOL_EXTREME` → `SignalEngine.Evaluate`
→ `RiskManager.Size` → `ExecutionEngine.RecordPaper` → `PerformanceTracker.OnPaper`.
**Aucune branche de ce flux n'atteint une fonction de trading.**

---

## 5. `SpecGuard` — résolution du symbole & specs (corrections 5 & 6)

**Résolution du symbole (ordre de priorité) :**
1. Si `InpSymbol` est renseigné → l'utiliser tel quel ; `SymbolSelect(InpSymbol, true)` pour
   l'ajouter au Market Watch si besoin. Échec → `BLOCKED_SPECS`.
2. Sinon, **énumérer tous les symboles du broker** via `SymbolsTotal(false)` / `SymbolName(i,false)`
   (pas seulement le Market Watch), repérer les candidats dont le nom contient `EURUSD`.
   - 1 candidat → le sélectionner.
   - plusieurs candidats → **exiger `InpSymbol`** (on n'en devine pas un) → `BLOCKED_SPECS`.

**Normalisation pips↔points (correction 6) :**
```
pipFactor = (digits == 3 || digits == 5) ? 10 : 1;   // cotation fractionnaire
pip       = point * pipFactor;                        // valeur d'un pip en prix
spreadPips = (Ask - Bid) / pip;                       // spread réellement en pips
```
`InpMaxSpreadPips` est donc comparé à `spreadPips` — exprimé en **vrais pips**, quel que
soit le nombre de digits. Toutes les distances « en pips » (SL, TP, seuils) passent par `pip`.

**Validation :** `tickValue>0`, `volStep>0`, `volMin>0`, `stopsLevel/freezeLevel` lisibles,
`SYMBOL_TRADE_MODE == SYMBOL_TRADE_MODE_FULL`, `ACCOUNT_LEVERAGE` lu et recoupé (= 100).
Toute anomalie → `BLOCKED_SPECS` + message clair + **0 signal**.

---

## 6. `MarketAnalyzer` — deux dimensions séparées (corrections 2, 4, 7)

**Sorties indépendantes** (jamais fusionnées) :
- `StructRegime` : `HAUSSIER`, `BAISSIER`, `LATERAL`, `TRANSITION`.
- `VolRegime` : `FAIBLE`, `NORMALE`, `ELEVEE`, `EXTREME`.

Un marché peut être `HAUSSIER` + `ELEVEE`, ou `BAISSIER` + `FAIBLE`, etc.

**Anti-look-ahead (correction 4) :** M15, M5 **et M1** sont lus sur **bougies clôturées**
(`shift ≥ 1`). Aucune classification ni aucun signal n'est tiré d'une bougie en formation.
La classification se fait à chaque **nouvelle bougie M1**.

**Structure (seuils configurables & journalisés) :**
- `HAUSSIER` : EMA9 > EMA20 > EMA50 (M15 & M5) **et** `ADX(M15) ≥ InpADX_TrendMin`.
- `BAISSIER` : miroir.
- `LATERAL` : `ADX(M15) ≤ InpADX_RangeMax` **et** prix contenu autour de l'EMA20 dans un
  canal borné par l'ATR sur `InpStruct_LookbackBars`.
- `TRANSITION` : les conditions ci-dessus ne tranchent pas (EMA entremêlées, désaccord M15/M5,
  ADX entre `InpADX_RangeMax` et `InpADX_TrendMin`).

**Volatilité** via `atrRatio = ATR14(M1) / MM(ATR14, InpVol_ATR_MA_Period)` :
- `FAIBLE` : `atrRatio < InpVol_FaibleMax`
- `NORMALE` : `< InpVol_NormaleMax`
- `ELEVEE` : `< InpVol_ExtremeMin`
- `EXTREME` : `≥ InpVol_ExtremeMin`

**Règle d'abstention :** `VOL_EXTREME` **bloque** l'émission de signal ; `VOL_ELEVEE`
**n'empêche pas** l'intervention (elle sera seulement journalisée, et pourra moduler le
dimensionnement dans une version ultérieure). Tous les seuils ci-dessus sont **écrits au
journal au démarrage** (reproductibilité — correction 7).

---

## 7. `SignalEngine` (Trend Pullback, 1er jet) — corrections 3 & 4

Émet un signal **uniquement** si `structure ∈ {HAUSSIER, BAISSIER}` **et** `volatility != EXTREME`.
Sinon : **abstention journalisée** (avec le motif).

**Règles (brouillon, à valider par ChatGPT) :**
- Direction = sens de la structure.
- Retracement vers l'EMA20 (M5) sans cassure de structure.
- **Déclencheur M1 sur bougie clôturée** (`shift ≥ 1`) : bougie de rejet + RSI repartant du bon côté.
- SL = `InpSL_ATR_Mult` × ATR sous le creux (plancher = `stopsLevel`).
- TP = `InpTP_RR` × distance SL → **`rrBrut`**.
- **Score /100** (pondérations configurables) sur : alignement de structure, qualité de
  structure, momentum, qualité du retracement, **R:R brut**, et qualité d'exécution (spread observé).
  → Le scoring utilise le **R:R brut**, pas une estimation nette (correction 3).

**Émission si :** `score ≥ InpScoreMin` **et** `rrBrut ≥ InpMinRR` **et** `spreadPips ≤ InpMaxSpreadPips`.

---

## 8. Règles exactes de calcul du risque et de la marge (correction 1)

Tout est calculé **dans `ACCOUNT_CURRENCY`** ; on ne suppose jamais des USD et on ne convertit
rien « à la main ». En exprimant le budget comme une **fraction de l'équité** et la perte via
`OrderCalcProfit` (toutes deux dans la devise du compte), le calcul est **invariant** au fait
que le compte soit libellé en USD ou en cents.

```
devise  = AccountInfoString(ACCOUNT_CURRENCY);          // lu, journalisé
equity  = AccountInfoDouble(ACCOUNT_EQUITY);            // dans 'devise'
budget  = (InpRiskPercent / 100.0) * equity;            // budget de risque, même devise

type    = (signal.direction > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

// perte théorique pour le volume minimum (OrderCalcProfit renvoie dans ACCOUNT_CURRENCY) :
OrderCalcProfit(type, symbol, volMin, signal.entry, signal.sl, pnlMin);
lossMin = MathAbs(pnlMin);
if (lossMin > budget)               -> REFUS: "REFUS_RISQUE_MIN_LOT";

// volume candidat (la perte est linéaire en volume) :
volCand = budget * volMin / lossMin;

// normalisation VERS LE BAS au pas, puis bornage :
vol = MathFloor(volCand / volStep) * volStep;
vol = clamp(vol, volMin, volMax);

// risque RÉEL après normalisation, revérifié :
OrderCalcProfit(type, symbol, vol, signal.entry, signal.sl, pnlReel);
riskReel = MathAbs(pnlReel);
while (riskReel > budget && vol - volStep >= volMin) { vol -= volStep; recalpnl; }
if (riskReel > budget)              -> REFUS: "REFUS_RISQUE";

// marge OBLIGATOIRE :
OrderCalcMargin(type, symbol, vol, entryPrice, marge);
margeLibre = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
if (marge > margeLibre)             -> REFUS: "REFUS_MARGE";

// sinon : accepté (en v0.2 : journalisé, PAS exécuté)
```
`OrderCalcProfit` et `OrderCalcMargin` sont des fonctions de **calcul** (aucun ordre envoyé) —
autorisées et distinctes des primitives de trading interdites (§11).

---

## 9. Modèle de coûts v0.2 (correction 3)

On **journalise distinctement**, sans présenter une estimation comme une mesure :
| Champ | Nature | Source |
|---|---|---|
| `rrBrut` | mesuré | SL/TP du signal |
| `spreadPips` | **observé** | `(Ask-Bid)/pip` à l'instant du signal |
| `commission` | **observé** | specs du compte (0 si non applicable en Standard Cent) |
| `slippagePipsEst` | **estimé** | hypothèse `InpSlippageEstPips` (étiquetée « hypothèse ») |
| `rrNetEst` | **estimé** | calculé **seulement si** spread (+commission) disponibles ; marqué « estimé » |

Le modèle de coûts **complet** (slippage mesuré, délais) reste reporté à v0.5. En v0.2, aucune
décision n'utilise `rrNetEst` ; le scoring reste sur `rrBrut`.

---

## 10. Journalisation & reproductibilité (correction 7)
- `apex_specs_AAAAMMJJ.csv` : rapport `SpecGuard` (symbole résolu, toutes les specs, devise,
  levier) **+ tous les seuils de configuration** (ADX, ATR, structure, scoring, risque).
- `apex_paper_AAAAMMJJ.csv` : une ligne par signal/abstention — horodatage serveur + offset
  GMT, structure, volatilité (+ `adx`, `atrRatio`), signal, score, `rrBrut`, bloc coûts,
  `RiskResult` (lot, budget, risque réel, marge), motif d'entrée/abstention/refus.
- **Déterminisme :** mêmes entrées ⇒ même journal (aucune source non déterministe dans la décision).

---

## 11. Preuve architecturale : la v0.2 **ne peut pas** envoyer d'ordre

Ce n'est pas qu'un paramètre désactivé — c'est une **impossibilité structurelle**, vérifiable :

1. **Absence de toute primitive de trading dans le code.** La v0.2 n'inclut **pas**
   `<Trade/Trade.mqh>`, ne déclare **aucun** objet `CTrade`, et ne contient **aucun** appel à
   `OrderSend`, `OrderSendAsync`, `PositionOpen`, `PositionClose`, `PositionModify`,
   `PositionClosePartial`. Ces fonctions n'existent **nulle part** dans `src/`. On ne peut pas
   envoyer un ordre avec du code qui n'existe pas.
2. **`ExecutionEngine` = stub.** Ses méthodes n'écrivent que dans le journal papier ; leur corps
   ne référence aucune API de trading.
3. **Garde-fou vérifiable et automatisé.** `tools/check_no_trading.ps1` (et `.sh` pour la CI)
   échoue si l'un des jetons interdits ci-dessus apparaît dans `src/`. Le build/commit est
   rejeté le cas échéant. → **preuve reproductible**, exécutable par n'importe qui, pas une promesse.
   (Les fonctions de **calcul** `OrderCalcProfit`/`OrderCalcMargin` sont explicitement sur liste
   blanche : elles n'envoient rien.)
4. **Secondaire** (défense en profondeur, non suffisant à lui seul) : `InpMode = ANALYSE_SEULE`
   et `InpTradingEnabled = false`. Mais même AutoTrading activé par erreur, **aucun chemin de
   code n'atteint une fonction de trading** (point 1).

---

## 12. Critères de validation de la v0.2 (portes Go → v0.3)

1. **Compilation** — MetaEditor : **0 erreur, 0 warning** (log joint).
2. **Preuve « 0 ordre »** — `tools/check_no_trading` passe (aucune primitive de trading dans `src/`) ;
   après rejeu Tester, **liste des trades du Tester vide**.
3. **Auto-vérification des specs** — specs exactes affichées ; `InpSymbol` volontairement faux ⇒
   `BLOCKED_SPECS` + 0 signal ; résolution testée **dans les deux voies** (explicite *et*
   énumération hors Market Watch) ; `ACCOUNT_LEVERAGE` = 100 ; `ACCOUNT_CURRENCY` journalisée.
4. **Risque correct** — pour tout signal accepté, `riskReel ≤ budget` ; le refus
   `REFUS_RISQUE_MIN_LOT` se déclenche quand attendu ; `REFUS_MARGE` opérationnel ; aucun montant
   codé en USD. Conversion **pips↔points** vérifiée sur une cotation 5 digits.
5. **Régimes (2 dimensions)** — recoupement visuel sur ≥ 3 segments typés ; `VOL_EXTREME` bloque,
   `VOL_ELEVEE` ne bloque pas ; seuils présents dans le journal.
6. **Signaux papier** — CSV bien formé ; signaux seulement en structure `HAUSSIER/BAISSIER` et
   `volatility != EXTREME` ; coûts journalisés avec étiquettes **observé/estimé** ; scoring sur `rrBrut`.
7. **Déterminisme** — mêmes entrées ⇒ même journal.

---

## 13. Hors périmètre v0.2
Exécution d'ordres (même simulée), break-even/trailing, métriques de backtest & portes
PF/expectancy, walk-forward/Monte Carlo, Range Mean Reversion, filtre news, modèle de coûts
complet. → **v0.4 et au-delà.**

---

## 14. Ce qu'il reste à vérifier dans MT5 (procédure)
1. **Nom exact du symbole** (Market Watch → clic droit → *Symboles* → Forex → EUR/USD).
2. **Spécifications** (clic droit → *Spécification*) : contrat, volumes min/max/pas, valeur &
   taille du tick, stops level, freeze level, digits.
3. **Fuseau serveur** (offset GMT). 4. **Ticks réels** (jusqu'où ils remontent).
5. **Compte démo** Standard Cent disponible ?
> Ces valeurs calent `SpecGuard` et le réalisme des tests ; l'EA les relit dynamiquement.

---

## 15. Prochaine action
À ta **validation explicite** de ce plan révisé (idéalement avec le **nom exact du symbole**),
j'implémente la v0.2 dans l'ordre : `Types`/`Configuration`/`Logger` → `SpecGuard` →
`MarketAnalyzer` → `RiskManager` → `SignalEngine` → `ExecutionEngine (stub)` →
`PerformanceTracker`, + `tools/check_no_trading`, compilation **0/0**, puis rejeu Tester en
analyse seule. **Toujours 0 ordre.**

# PLAN TECHNIQUE — APEX v0.2 (révision 5)

**Statut : proposition révisée, à valider.** Aucune implémentation — **aucune autorisation de développement**.
**Révisé le 2026-12-03** (révision 5 — revue stratégique #4, précisions mathématiques).
**Contrainte absolue :** mode **analyse seule** — **0 ordre** (réel, démo, ou simulé dans le
Strategy Tester). Dispositif de contrôle et **ses limites** au §12.

> **À transmettre intégralement à ChatGPT** — formules complètes : §6 (classification), §7
> (signaux + scoring), §8 (risque + vérification BUY/SELL du spread). Envoyer le fichier **entier**.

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

**R5 (cette version) :**
| # | Précision demandée | Traité en |
|---|---|---|
| 1 | Retracement EMA20 : **tolérance symétrique** + journaliser les retracements rejetés (trop profonds) | §7 (A) |
| 2 | **Vérification BUY/SELL** du spread dans `riskGross` + **exemples numériques** (prix cotation / niveaux de déclenchement / prix d'exécution) | §8.4 |
| 3 | **Scoring /100 entièrement formalisé** (poids, formule, normalisation, min/max, donnée indisponible) | §7.6 |
| 4 | **Canal ATR du LATERAL** formalisé + **priorité des règles** en cas de conflit | §6 |
| 5 | Valeurs par défaut de toutes les périodes + **comportement si historique insuffisant** (0 signal) | §5.4, §7.7 |
| 6 | **Robustesse du RiskManager** (calculs finis/valides, MIN/MAX/STEP, flottants) + limite journalière non opérationnelle en v0.2 | §8 |
| 7 | **`stopsLevel` BUY/SELL** (refus `REFUS_INVALID_STOPS_DISTANCE`, pas de déplacement) · **snapshot Bid/Ask** cohérent · `freezeLevel` distinct | §7.5, §8 |

---

## 3. Fichiers créés / modifiés en v0.2

**Créés (code) :** `APEX.mq5`, `Types.mqh`, `Configuration.mqh`, `Logger.mqh`, `SpecGuard.mqh`,
`SessionFilter.mqh`, `MarketAnalyzer.mqh`, `SignalEngine.mqh`, `RiskManager.mqh`,
`ExecutionEngine.mqh` (stub no-op), `PerformanceTracker.mqh` (sous `src/Experts/APEX/` et `src/Include/APEX/`).
**Créés (contrôle « 0 ordre ») :** `tools/check_no_trading.ps1` / `.sh`, `tools/githooks/pre-commit`.
**Modifiés (docs) :** `CONFIGURATION.md`, `DECISIONS.md`, `CHANGELOG.md`.
**Hors périmètre :** `ExitManager.mqh` ; dashboard graphique (→ v0.3).

---

## 4. Interfaces & codes de résultat

Structs : voir §11. Les fonctions clés sont inchangées depuis R4 (`Configuration::Load/Validate`,
`SpecGuard::Resolve/Validate`, `MarketAnalyzer::Classify`, `SignalEngine::Evaluate`,
`RiskManager::Size`, `ExecutionEngine::RecordPaper` [no-op], `PerformanceTracker::OnPaper`,
`SessionFilter::IsTradingWindow`).

**États :** `ST_READY`, `ST_BLOCKED_CONFIG`, `ST_BLOCKED_SPECS`, `ST_SUSPENDED`.
**Codes d'abstention (journalisés) :** `ABST_SESSION`, `ABST_STRUCTURE`, `ABST_VOL_EXTREME`,
`ABST_RETRACEMENT`, `REJET_RETRACEMENT_PROFOND`, `ABST_STRUCT_CASSEE`, `ABST_REJET`, `ABST_RSI`,
`ABST_SCORE`, `ABST_RR`, `ABST_SPREAD`, `DATA_INSUFFISANTE`, `DATA_INVALIDE`.
**Codes de refus risque :** `REFUS_RISQUE_MIN_LOT`, `REFUS_RISQUE`, `REFUS_MARGE`,
`REFUS_CALC_INVALIDE`, `REFUS_INVALID_STOPS_DISTANCE`.

---

## 5. Auto-vérifications au démarrage

### 5.1 Cohérence des paramètres — `Configuration::Validate` → `BLOCKED_CONFIG`
- Risque : `0 < InpRiskPercent ≤ InpRiskPercentCap` ; `InpMaxDailyLossPercent ≥ InpRiskPercent`.
- ADX : `InpADX_RangeMax < InpADX_TrendMin`.
- Volatilité : `0 < InpVol_FaibleMax < InpVol_NormaleMax < InpVol_ExtremeMin`.
- Périodes : `InpEMA_Fast < InpEMA_Mid < InpEMA_Slow` ; `InpATR_Period > 0` ;
  `InpVol_ATR_MA_Period ≥ InpATR_Period` ; `InpRSI_Period > 0` ; `InpADX_Period > 0`.
- Signal : `0 < InpRejWickMinRatio ≤ 1` ; `0 < InpRejBodyMinRatio ≤ 1` ; `InpRejMinRangeATR > 0` ;
  `0 < InpRSI_PullbackMax < 50 < InpRSI_PullbackMin < 100` ; `InpStruct_FractalDepth ≥ 1` ;
  `InpStruct_LookbackBars > 2×InpStruct_FractalDepth` ; `InpPullbackTolATR > 0`.
- Canal range : `InpRangeChannelATR > 0` ; `0 < InpRangeContainment ≤ 1`.
- Scoring : **`ΣInpW_* = 100`** (±1e-6) ; toutes les références de normalisation strictement
  positives (`InpAlignRefATR`, `InpADX_RefHigh > InpADX_TrendMin`, `InpSwingRefATR`,
  `InpRSI_SlopeRef`, `InpRR_RefHigh > InpMinRR`) ; `InpScoreMin ∈ [0,100]` ; `InpMinRR > 0` ; `InpTP_RR > 0`.

### 5.2 Résolution du symbole
1. `InpSymbol` renseigné → `SymbolSelect(..., true)` ; échec → `BLOCKED_SPECS`.
2. sinon énumération de **tous** les symboles (`SymbolsTotal(false)`), candidats contenant `EURUSD` :
   1 → sélectionné ; plusieurs → exiger `InpSymbol` → `BLOCKED_SPECS`.
Conversion : `pipFactor = (digits==3||digits==5) ? 10 : 1` ; `pip = point × pipFactor`.

### 5.3 Specs & levier
`tickValue>0`, `volStep>0`, `volMin>0`, `stopsLevel`/`freezeLevel` lisibles,
`SYMBOL_TRADE_MODE == SYMBOL_TRADE_MODE_FULL`. **Levier :** `ACCOUNT_LEVERAGE` comparé à
`InpExpectedLeverage` (défaut 100) → écart ⇒ `BLOCKED_SPECS`. `ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY` journalisés.

### 5.4 Suffisance des données historiques (précision 5)
Au démarrage **et** à chaque évaluation, barres minimales requises par unité de temps :
`barsRequis(TF) = max(InpEMA_Slow, InpADX_Period, InpRSI_Period, InpVol_ATR_MA_Period,
InpStruct_LookbackBars) + InpStruct_FractalDepth + InpWarmupMargin` (défaut marge = 10).
- M15, M5, M1 doivent chacun disposer d'au moins `barsRequis` barres (`Bars(symbol,TF)`), sinon **aucun signal** (`DATA_INSUFFISANTE`).
- Chaque `CopyBuffer`/`CopyRates` est contrôlé ; un retour incomplet ou une valeur non finie
  (`!MathIsValidNumber`) ⇒ **aucun signal** (`DATA_INVALIDE`). **Jamais de signal sur données manquantes/invalides.**

---

## 6. `MarketAnalyzer` — structure & volatilité (précision 4)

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
`atrRatio = ATR(M1) / MM(ATR, InpVol_ATR_MA_Period)` : `FAIBLE` `< InpVol_FaibleMax` · `NORMALE`
`< InpVol_NormaleMax` · `ELEVEE` `< InpVol_ExtremeMin` · `EXTREME` `≥ InpVol_ExtremeMin`.
**EXTREME bloque** ; **ELEVEE autorisée** (journalisée).

---

## 7. `SignalEngine` (Trend Pullback) — conditions formelles

Lectures sur bougies **clôturées** (`shift ≥ 1`) ; déclencheur M1 : `shift = 1`.
**Snapshot cotation :** au moment de l'évaluation, un **unique** `SymbolInfoTick` fournit `Bid`/`Ask`
réutilisés pour **tous** les calculs du signal (spread, entrée, risque, qualité d'exécution) — précision 7.
Soit `d = +1` (HAUSSIER) ou `d = -1` (BAISSIER).

### (A) Retracement vers l'EMA20 — M5, index 1 — **tolérance symétrique** (précision 1)
`delta = InpPullbackTolATR × ATR_M5[1]`.
- **Haussier :** `EMA20_M5[1] − delta ≤ low_M5[1] ≤ EMA20_M5[1] + delta` **et** `close_M5[1] ≥ EMA20_M5[1]`.
- **Baissier :** `EMA20_M5[1] − delta ≤ high_M5[1] ≤ EMA20_M5[1] + delta` **et** `close_M5[1] ≤ EMA20_M5[1]`.
- Si l'extrême dépasse la borne basse (haussier `low < EMA20 − delta`) ou haute (baissier `high > EMA20 + delta`)
  ⇒ **retracement trop profond**, rejeté et **journalisé** (`REJET_RETRACEMENT_PROFOND`).
- Journalisé : `pullbackDist = (extrême − EMA20_M5[1]) / ATR_M5[1]`.

### (B) Structure / invalidation — M5, fractales **confirmées** (anti-look-ahead)
Candidates uniquement d'index **`i ≥ 1 + InpStruct_FractalDepth`** (bougies voisines déjà clôturées).
`swingLow*` = dernier creux fractal confirmé sur `InpStruct_LookbackBars` (`low[i] < low[i±k]`,
`k∈[1,FractalDepth]`) ; `swingHigh*` miroir.
- Haussier : intact si `low_M5[1] > swingLow*` ; cassé (⇒ rejet `ABST_STRUCT_CASSEE`) si `close_M5[1] < swingLow*`.
- Baissier : miroir. Journalisé `swingRef`.

### (C) Bougie de rejet — M1, index 1
`range = high[1]−low[1]` (exiger `≥ InpRejMinRangeATR×ATR_M1[1]`) ; `body=|close[1]−open[1]|` (exiger `≥ InpRejBodyMinRatio×range`).
`lowerWick = min(open,close)−low` ; `upperWick = high−max(open,close)`.
- Haussier : `close[1]>open[1]` **et** `lowerWick ≥ InpRejWickMinRatio×range`.
- Baissier : `close[1]<open[1]` **et** `upperWick ≥ InpRejWickMinRatio×range`.

### (D) Retournement RSI — M1, index 1 & 2
- Haussier : `RSI_M1[2] ≤ InpRSI_PullbackMax` **et** `RSI_M1[1] > RSI_M1[2]`.
- Baissier : `RSI_M1[2] ≥ InpRSI_PullbackMin` **et** `RSI_M1[1] < RSI_M1[2]`.

### 7.5 Stop Loss, `stopsLevel`/`freezeLevel` (précision 7)
`SL` (haussier) `= min(low_M1[1], low_M5[1]) − InpSL_ATR_Mult×ATR_M1[1]` ; baissier miroir avec les hauts.
`TP = entry + d×InpTP_RR×|entry − SL|` ; `entry = (d>0 ? Ask : Bid)` (snapshot).
**Distance minimale (`stopsLevel`, en points → `minDist = stopsLevel×point`), déclenchement MT5 :**
- **BUY** (SL/TP déclenchés par le **Bid**) : exiger `Bid − SL ≥ minDist` **et** `TP − Bid ≥ minDist`.
- **SELL** (SL/TP déclenchés par l'**Ask**) : exiger `SL − Ask ≥ minDist` **et** `Ask − TP ≥ minDist`.
- Si violé ⇒ **rejet du signal** `REFUS_INVALID_STOPS_DISTANCE` — **on ne déplace jamais le SL automatiquement**.
- **`freezeLevel`** (distinct) : zone de gel des **modifications/clôtures** d'ordres proches du marché ;
  pertinent pour la gestion d'ordres (v0.4+). En v0.2 : **lu et journalisé**, non utilisé comme filtre
  (aucun ordre). À ne pas confondre avec `stopsLevel`.

### 7.6 Scoring /100 — entièrement formalisé (précision 3)
Chaque composante produit un **sous-score ∈ [0,1]** ; `score = Σ InpW_i × sousscore_i` avec
**`Σ InpW_i = 100`** (contrôlé au démarrage) ⇒ `score ∈ [0,100]`. Poids = **hypothèses, non optimisés**.

| Composante | Poids déf. | Formule du sous-score (clampé [0,1]) | Si donnée indisponible |
|---|---:|---|---|
| Alignement structurel | 25 | `min(a_M15, a_M5)`, `a_TF = clamp(d·(EMA9_TF−EMA50_TF)/(InpAlignRefATR·ATR_TF),0,1)` | abstention (data gate §5.4) |
| Qualité de structure | 20 | `0.5·clamp((ADX_M15−InpADX_TrendMin)/(InpADX_RefHigh−InpADX_TrendMin),0,1) + 0.5·clamp(room/(InpSwingRefATR·ATR_M5),0,1)` ; `room` = distance entry→swingRef | abstention |
| Momentum RSI | 15 | haussier `clamp((RSI1−RSI2)/InpRSI_SlopeRef,0,1)` ; baissier `clamp((RSI2−RSI1)/InpRSI_SlopeRef,0,1)` | abstention |
| Qualité du retracement | 15 | `clamp(1 − |extrême−EMA20_M5|/delta, 0,1)` (delta = §7A) | abstention |
| Ratio risque/rendement | 15 | `clamp((rrBrut−InpMinRR)/(InpRR_RefHigh−InpMinRR),0,1)` | abstention |
| Qualité d'exécution | 10 | `clamp((InpMaxSpreadPips−spreadPips)/InpMaxSpreadPips,0,1)` | abstention |
| **Total** | **100** | `Σ` | — |

**Min/max :** chaque composante ∈ `[0, InpW_i]` ; total ∈ `[0, 100]`. **Donnée indisponible :**
aucune composante n'est calculée sur une donnée manquante/invalide — dans ce cas le signal n'est **pas émis**
(`DATA_INVALIDE`), on ne « complète » jamais par une valeur arbitraire.

### Émission
Signal émis **ssi** : structure ∈ {HAUSSIER,BAISSIER} · volatilité ≠ EXTREME · (A) · (B intacte) · (C) · (D)
· `stopsLevel` OK (§7.5) · `score ≥ InpScoreMin` · `rrBrut ≥ InpMinRR` · `spreadPips ≤ InpMaxSpreadPips`.
Toutes les conditions et valeurs intermédiaires sont journalisées, **y compris en abstention/rejet**.

### 7.7 Historique insuffisant
Voir §5.4 : sans `barsRequis` barres sur chaque TF, ou sur buffer invalide ⇒ **aucun signal**.

---

## 8. Risque & marge — règles exactes & robustesse (précisions 2, 6, 7)

Composantes **en `ACCOUNT_CURRENCY`** ; budget = fraction de l'équité ⇒ **invariant** USD/cent.
Snapshot Bid/Ask commun (§7). `entryFill = (dir>0 ? Ask : Bid)`.

### 8.1 Dimensionnement (rappel R4, robustesse R5)
```
budget = (InpRiskPercent/100) * ACCOUNT_EQUITY;
ok = OrderCalcProfit(type, symbol, volMin, entryFill, sl, pnlMin);
if (!ok || !MathIsValidNumber(pnlMin)) -> REFUS_CALC_INVALIDE;
lossMin = MathAbs(pnlMin);
if (!(lossMin > 0.0) || !MathIsValidNumber(lossMin)) -> REFUS_CALC_INVALIDE; // strictement positif & fini
if (lossMin > budget)                                 -> REFUS_RISQUE_MIN_LOT;

volCand = budget * volMin / lossMin;
vol = MathFloor(volCand/volStep + 1e-9) * volStep;    // arrondi BAS, tolérance flottante
vol = NormalizeDouble(vol, VolumeDigits(volStep));
if (vol > volMax) vol = volMax;
if (vol < volMin - 1e-9)                               -> REFUS_RISQUE;   // jamais forcé à volMin
// respect exact MIN/MAX/STEP :
if (fmod(vol - volMin, volStep) non ~0) -> réaligner au step ; si invalide -> REFUS_RISQUE;

ok = OrderCalcProfit(type, symbol, vol, entryFill, sl, pnl);
if (!ok || !MathIsValidNumber(pnl))                   -> REFUS_CALC_INVALIDE;
riskGross = MathAbs(pnl);
if (riskGross > budget)                               -> REFUS_RISQUE;    // refus obligatoire
```

### 8.2 Coûts (aller-retour ; voir §9)
```
if (InpCommissionPerLotPerSide < 0) { commissionSrc=UNAVAILABLE; commissionEst=0; }
else { commissionSrc=MANUAL; commissionEst = InpCommissionPerLotPerSide * vol * 2; }
ok = OrderCalcProfit(type, symbol, vol, entryFill, entryFill + pip, pnlPip);
if (!ok || !MathIsValidNumber(pnlPip)) -> REFUS_CALC_INVALIDE;
pipMoney    = MathAbs(pnlPip);
slippageEst = InpSlippageEstPips * 2 * pipMoney;                 // per-side × 2
riskTotalAvailable = (commissionSrc != UNAVAILABLE);
riskTotalEst = riskTotalAvailable ? riskGross + commissionEst + slippageEst : NaN;
flagTotalOverBudget = (riskTotalAvailable && riskTotalEst > budget);   // v0.2 : FLAG seul
```

### 8.3 Marge
```
ok = OrderCalcMargin(type, symbol, vol, entryFill, marge);
if (!ok || !MathIsValidNumber(marge) || marge < 0) -> REFUS_CALC_INVALIDE;
if (marge > AccountInfoDouble(ACCOUNT_MARGIN_FREE)) -> REFUS_MARGE;
```
**Règle de robustesse :** aucune valeur indisponible/`NaN`/`Inf` n'est jamais enregistrée comme montant
valide ; tout résultat financier invalide ⇒ `REFUS_CALC_INVALIDE` + journal.

### 8.4 Vérification BUY/SELL du spread (précision 2) — **pas de double comptage ni sous-estimation**

Conventions MT5 : **BUY** entrée **Ask**, SL/TP déclenchés par **Bid** (clôture au Bid) ; **SELL**
entrée **Bid**, SL/TP déclenchés par **Ask** (clôture à l'Ask). On distingue **prix de cotation**
(Bid/Ask), **niveau de déclenchement** (le prix du SL) et **prix d'exécution** (le fill ≈ SL).

**Exemple BUY** (spread `s = 1 pip = 0,00010`) : au signal `Bid=1,10000`, `Ask=1,10010`.
SL (dérivé de plus-bas, base Bid) = `1,09900`.
- `entryFill = Ask = 1,10010`. Déclenchement : `Bid ≤ 1,09900` ⇒ exécution de sortie ≈ `1,09900` (Bid).
- Perte réalisée (prix) = `entryFill − exit = 1,10010 − 1,09900 = 0,00110 = 11 pips`.
- `OrderCalcProfit(BUY, vol, open=1,10010, close=1,09900)` ⇒ |Δprix| = `0,00110`.
- Décomposition : mouvement « chart » Bid→Bid = `1,10000 − 1,09900 = 10 pips` ; **+ spread 1 pip** = 11 pips.
  ⇒ le spread est inclus **une seule fois**, via l'entrée à l'Ask. Pas de double comptage.

**Exemple SELL** (même `s`) : `Bid=1,10000`, `Ask=1,10010`. SL (dérivé de plus-haut, base Bid) = `1,10100`.
- `entryFill = Bid = 1,10000`. Déclenchement : `Ask ≥ 1,10100` ⇒ exécution de sortie ≈ `1,10100` (Ask).
- Perte réalisée = `exit − entryFill = 1,10100 − 1,10000 = 0,00100 = 10 pips`.
- `OrderCalcProfit(SELL, vol, open=1,10000, close=1,10100)` ⇒ |Δprix| = `0,00100`.
- Décomposition : au déclenchement `Ask=1,10100` ⇒ `Bid=1,10090` ; mouvement chart Bid→Bid = `9 pips`
  **+ spread 1 pip** = 10 pips. ⇒ spread inclus **une seule fois**, via la sortie côté Ask.

**Conclusion :** en passant `open = entryFill` (Ask pour BUY / Bid pour SELL) et `close = SL` (niveau de
déclenchement), `riskGross` contient le spread **exactement une fois** dans les deux sens. Le `spreadPips`
reste journalisé pour l'observabilité **mais n'est pas rajouté** à `riskTotalEst`. Le slippage (aller-retour,
estimé) et la commission (aller-retour) sont les seuls ajouts. *(Le modèle n'est pas ajusté pour « faire
joli » : ces exemples sont la vérification exigée.)*

### 8.5 Limite journalière 1 % — **non opérationnelle en v0.2** (précision 6)
Tant que les **résultats des positions papier ne sont pas suivis jusqu'à clôture** (pas d'ExitManager en
v0.2), la limite de perte journalière de 1 % **n'est pas réellement appliquée** : elle est **documentée et
journalisée comme garde-fou de conception**, et deviendra opérationnelle lorsque le suivi des résultats
(papier puis réel) sera implémenté (v0.4+).

---

## 9. Modèle de coûts v0.2 — journalisation
| Champ | Nature | Règle |
|---|---|---|
| `rrBrut` | mesuré | SL/TP |
| `spreadPips` | **observé** | `(Ask−Bid)/pip` (snapshot) ; **déjà dans `riskGross`**, non rajouté |
| `commissionEst`/`commissionSrc` | selon source | `UNAVAILABLE` (défaut) / `MANUAL` / `VERIFIED` ; jamais « observée » si supposée ; **aller-retour** |
| `slippageEst` | **estimé** | `InpSlippageEstPips` (par côté) × 2 ; devise du compte |
| `riskGross` | **déterministe** | `OrderCalcProfit`, prix côté exécution (spread inclus, §8.4) |
| `riskTotalEst` | **estimé** | `riskGross + commissionEst + slippageEst`, **si** `commissionSrc != UNAVAILABLE` |

---

## 10. Journalisation & reproductibilité (fichiers, pas d'UI)
- `apex_specs_AAAAMMJJ.csv` : symbole, specs (dont `stopsLevel`/`freezeLevel`), devise, équité, levier,
  **tous les seuils et poids de scoring**, `barsRequis` par TF.
- `apex_paper_AAAAMMJJ.csv` : par signal/abstention/rejet — horodatage serveur + GMT, structure,
  volatilité, conditions (A–D) + valeurs, `pullbackDist`, `swingRef`, score (+ détail par composante),
  `rrBrut`, bloc coûts, bloc risque, **code** (émission / abstention / refus).
- **Déterminisme** : mêmes entrées ⇒ même journal.

---

## 11. Structures de données
```mql5
struct SymbolSpecs { string name; int digits; double point, pip, tickValue, tickSize,
                     contractSize, volMin, volMax, volStep; long stopsLevel, freezeLevel; };
struct AccountSpecs{ string currency; double equity; long leverage; int marginMode; };
struct MarketState { StructRegime structure; VolRegime volatility; double adxM15, atrRatioM1,
                     containment; datetime barTime; };
struct Signal      { int direction; double score, scoreAlign, scoreStruct, scoreMom, scorePull,
                     scoreRR, scoreExec; double entry, sl, tp, rrBrut, pullbackDist, swingRef,
                     rejWickRatio, rejBodyRatio, rsiPrev, rsiCurr, spreadPips; string code; };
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
3. `BLOCKED_CONFIG` sur config incohérente (dont `ΣInpW_* ≠ 100`).
4. Specs & levier : specs exactes ; symbole faux ⇒ `BLOCKED_SPECS` ; deux voies ; levier ≠ attendu ⇒ `BLOCKED_SPECS`.
5. **Données** : historique insuffisant ou buffer invalide ⇒ **0 signal** (`DATA_INSUFFISANTE`/`DATA_INVALIDE`).
6. Dimensionnement : arrondi bas, risque recalculé, `riskGross ≤ budget`, refus si min>budget ou arrondi<volMin
   (**jamais forcé**), respect MIN/MAX/STEP, résultats finis/valides, `REFUS_CALC_INVALIDE` opérationnel.
7. **Spread BUY/SELL** : les exemples §8.4 reproduits (pas de double comptage ni sous-estimation).
8. `stopsLevel` : SL/TP trop proches ⇒ `REFUS_INVALID_STOPS_DISTANCE` (pas de déplacement) ; `freezeLevel` distinct, journalisé.
9. Régimes : canal LATERAL conforme (§6), priorité des règles respectée, EXTREME bloque/ELEVEE non.
10. Signaux : (A) symétrique + retracements profonds journalisés ; fractales sans look-ahead ; **scoring /100 conforme** (poids, normalisation, 0–100) ; scoring sur `rrBrut`.
11. Déterminisme ; snapshot Bid/Ask unique par signal.

---

## 14. Hors périmètre v0.2
Exécution (même simulée), break-even/trailing, **dashboard (→ v0.3)**, limite journalière opérationnelle,
métriques de backtest & portes PF/expectancy, walk-forward/Monte Carlo, Range Mean Reversion, filtre news,
modèle de coûts complet, CI distante. → v0.4+.

---

## 15. Décisions

### Arrêtées
- Commission `UNAVAILABLE` par défaut jusqu'à vérification.
- Risque total estimé > budget : **flag seul** en v0.2 (`InpEnforceTotalRiskBudget=false`).
- `VOL_ELEVEE` autorisée/journalisée ; `VOL_EXTREME` bloque.
- `riskGross > budget` : **refus**. Volume min incompatible : **refus** (jamais forcé).
- SL violant `stopsLevel` : **refus** (`REFUS_INVALID_STOPS_DISTANCE`), pas de déplacement.
- Limite journalière 1 % : **non opérationnelle en v0.2** (sera active au suivi des résultats).
- Dashboard graphique : **v0.3**. Levier attendu **100** (blocage si différent).
- Scoring : 6 composantes, `Σ poids = 100` contrôlé au démarrage (poids = hypothèses).

### En attente (dépendances de données)
- Valeurs par défaut des seuils & références de scoring — à confirmer.
- Commission réelle Exness Standard Cent.
- Fenêtre de session — fuseau/offset GMT du serveur Exness.
- Nom **exact** du symbole + specs réelles (dont `stopsLevel`/`freezeLevel`) — via MT5.

---

## 16. Prochaine action
Dernière revue stratégique de la **révision 5**. Si concluante : (1) connexion Exness/MT5 + nom exact du
symbole & specs réelles → (2) vérification des paramètres réels → (3) **autorisation** d'implémentation.
Ensuite seulement j'écris le code, en analyse seule, **0 ordre**.

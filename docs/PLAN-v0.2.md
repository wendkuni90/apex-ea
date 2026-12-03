# PLAN TECHNIQUE — APEX v0.2

**Statut : proposition, à valider.** Aucune implémentation n'est commencée.
**Contrainte absolue :** mode **analyse seule** — **0 ordre** envoyé (réel, démo, ou même
simulé dans le Strategy Tester).
**Date :** 2026-12-03.

---

## 1. Périmètre de la v0.2

Premier EA **compilable** qui tourne en **analyse seule** et prouve trois choses sans
jamais passer d'ordre :

1. Il lit et **auto-vérifie** les spécifications réelles du symbole et du compte (`SpecGuard`).
2. Il **classe le régime** de marché en multi-timeframe (`MarketAnalyzer`).
3. Il **journalise des signaux « papier »** (1er jet `SignalEngine`, Trend Pullback) avec
   score, régime, spread, SL/TP *théoriques* et lot *théorique* dimensionné sur les specs
   réelles du compte — mais `ExecutionEngine` reste un **no-op**.

> **Note sur le Strategy Tester.** On s'en sert comme **moteur de rejeu historique** pour
> générer les signaux papier sur l'historique. Comme `ExecutionEngine` est neutralisé,
> **aucun ordre n'est passé dans le Tester non plus** : la liste des trades du Tester doit
> rester **vide**. C'est un critère de validation (§8).

---

## 2. Modifications architecturales vs v0.1

### 2.1 Nouveau module — `SpecGuard` (auto-vérification au démarrage)
- **Résolution du symbole :** si `InpSymbol` est vide, détecte le symbole EUR/USD en
  balayant le Market Watch (`SymbolsTotal` / `SymbolName`, correspondance du préfixe
  `EURUSD`). Si plusieurs candidats (ex. suffixes multiples), exige `InpSymbol` explicite
  et **bloque** sinon. On ne présume jamais `EURUSDc`.
- **Lecture des specs :** toutes les propriétés listées au §2 du rapport, + recoupe
  `ACCOUNT_LEVERAGE` avec l'attendu (**100**).
- **Contrôles de cohérence :** `digits`/`point` cohérents, `tick value > 0`,
  `volume step`/`min` valides, `stops level`/`freeze level` lisibles, mode de trading
  = `SYMBOL_TRADE_MODE_FULL`.
- **Sur incompatibilité :** état `BLOCKED_SPECS`, message explicite, **aucun signal produit**.
- **Sortie :** un **rapport de conformité** (Print + CSV) à chaque démarrage.

### 2.2 `RiskManager` « à sec » (dry-run) avec conscience de la marge — **nouveau en v0.2**
Même sans exécution, pour chaque signal papier le RiskManager calcule et journalise :
- **Lot** = f(risque monétaire 0,25 %, distance SL, tick value) → normalisé au `VOLUME_STEP`,
  borné `VOLUME_MIN/MAX`.
- **Marge** via `OrderCalcMargin`, comparée à `ACCOUNT_MARGIN_FREE`.
- **Motif de refus** le cas échéant : `REFUS_MARGE`, `REFUS_RISQUE_MIN_LOT`, `REFUS_VOLUME`.

Objectif : **valider toute la chaîne money-management sur les vraies specs du compte 1:100,
sans trader.**

### 2.3 `ExecutionEngine` — stub no-op
Interface définie (`OpenPosition` / `ClosePosition` / `Modify`) mais implémentation **vide**
en v0.2 : elle se contente d'écrire un enregistrement « papier ». L'exécution réelle arrive
en **v0.4**, et dans le Tester uniquement.

### 2.4 Intégration du levier 1:100
`ACCOUNT_LEVERAGE` lu et recoupé par `SpecGuard`, utilisé **uniquement** via `OrderCalcMargin`.
Aucun calcul de marge codé en dur.

---

## 3. Modules livrés en v0.2

| Module | Rôle en v0.2 | Statut |
|---|---|---|
| `Configuration` | charge/valide les `input`, expose les specs lues | plein |
| `Logger` | journalisation technique + CSV | plein |
| `SpecGuard` *(nouveau)* | auto-vérification specs symbole/compte | plein |
| `SessionFilter` | fenêtre horaire (heure serveur) | plein |
| `MarketAnalyzer` | classification de régime multi-TF | plein |
| `SignalEngine` | 1er jet Trend Pullback + scoring | partiel |
| `RiskManager` | dimensionnement **à sec** + marge | dry-run |
| `ExecutionEngine` | stub no-op (journal papier) | stub |
| `PerformanceTracker` | journal « papier » + stats | papier |
| `ExitManager` | — | **hors périmètre v0.2** |

---

## 4. `MarketAnalyzer` — spécification de la classification des régimes

**Entrées :** EMA 9/20/50, ADX14, ATR14, RSI14, structure (sommets/creux), spread instantané.
**TF :** M15 (contexte), M5 (confirmation), M1 (lecture fine).
**Anti-look-ahead :** lecture des **bougies clôturées uniquement** (`shift ≥ 1`) sur M15/M5.

**Sortie — `enum Regime` :** `HAUSSIER`, `BAISSIER`, `LATERAL`, `FORTE_VOLATILITE`,
`FAIBLE_VOLATILITE`, `TRANSITION`.

**Logique (brouillon, seuils configurables, à valider par ChatGPT) :**
- **Tendance** : alignement EMA (9 > 20 > 50 ou inverse) **et** ADX ≥ `InpADX_TrendMin`.
- **Range** : ADX bas **et** prix oscillant autour de l'EMA20 dans un canal borné par l'ATR.
- **Volatilité** : ATR courant vs sa moyenne (ex. ATR14 vs sa MM50) → `FORTE` si > seuil haut,
  `FAIBLE` si < seuil bas.
- **Transition** : signaux contradictoires entre TF, EMA entremêlées, ou bascule très récente.
- **Priorité** : `FORTE_VOLATILITE` anormale prime sur tout ⇒ **abstention**.

Journalisé à **chaque nouvelle bougie M1**, avec les valeurs sous-jacentes (ADX, ratio ATR,
état EMA) pour audit.

---

## 5. `SignalEngine` (Trend Pullback, 1er jet) — spécification

Ne génère un signal que si régime ∈ {`HAUSSIER`, `BAISSIER`} (sinon **abstention journalisée**).

**Règles (brouillon, à valider par ChatGPT) :**
- Direction = sens de la tendance M15/M5.
- Retracement du prix vers l'EMA20 (M5) **sans** cassure de structure.
- Déclencheur M1 : bougie de rejet + RSI qui repart du bon côté.
- SL = `InpSL_ATR_Mult` × ATR sous le creux de retracement (plancher = stops level broker).
- TP = `InpTP_RR` × distance SL.
- **Score /100** (pondérations configurables) : alignement de tendance, qualité de
  structure, momentum, qualité du retracement, R:R **net de coûts**, conditions d'exécution
  (spread).

**Émission d'un signal papier uniquement si :** score ≥ `InpScoreMin` **et** R:R net ≥
`InpMinRR` **et** spread ≤ `InpMaxSpreadPips`.

---

## 6. Structures de données
- `Regime { type, adx, atrRatio, emaState, timestamp }`
- `Signal { direction, score, slPrice, tpPrice, rr, regime, reasonCode }`
- `PaperTrade { ts, symbol, direction, entry, sl, tp, lotTheorique, margeRequise,
  margeLibre, risqueUSD, spread, score, regime, motifEntree, motifRefus }`

---

## 7. Journalisation (`PerformanceTracker`, mode papier)
- Deux CSV : `apex_specs_AAAAMMJJ.csv` (rapport `SpecGuard`) et
  `apex_paper_AAAAMMJJ.csv` (signaux + refus).
- Horodatage serveur + offset GMT.
- **Dashboard** minimal sur le graphique (état EA, régime courant, dernier signal/score,
  spread, compteur de signaux, motif d'abstention). *Optionnel en v0.2 — peut glisser en v0.3.*

---

## 8. Critères de validation de la v0.2 (portes Go → v0.3)

Les 4 critères demandés + leur protocole de test :

1. **Compilation** — MetaEditor : **0 erreur, 0 warning** (log de build joint au rapport).
2. **Auto-vérification des specs** — sur le symbole live (graphique démo) **et** en Tester :
   `SpecGuard` affiche des specs exactes ; un `InpSymbol` volontairement faux déclenche
   `BLOCKED_SPECS` et **0 signal** ; `ACCOUNT_LEVERAGE` lu = **100**.
3. **Classification des régimes** — recoupement visuel sur **≥ 3 segments** historiques typés
   (tendance claire, range, pic de volatilité/news) : l'étiquette correspond à la lecture
   manuelle ; pas d'oscillation erratique bougie-à-bougie (anti-bruit).
4. **Journalisation des signaux (analyse seule)** — rejeu Tester sur une fenêtre historique :
   CSV papier bien formé ; signaux présents **uniquement** dans les régimes pertinents ;
   distribution des scores plausible ; **liste des trades du Tester vide (0 ordre)** ; le
   RiskManager journalise lots/marges cohérents et refuse correctement les cas limites.

**Plus — déterminisme :** mêmes entrées ⇒ même journal.

---

## 9. Hors périmètre v0.2 (explicite)
Exécution d'ordres (même simulée), break-even/trailing actifs, métriques de backtest et
portes PF/expectancy, walk-forward / Monte Carlo, stratégie Range Mean Reversion, filtre
news. → **v0.4 et au-delà.**

---

## 10. Ce qu'il reste à vérifier dans MT5 (procédure pour toi, Eliel)

1. **Nom exact du symbole** : Market Watch → clic droit → *Symboles* → dossier Forex →
   repère EUR/USD → note le **nom exact** (ex. `EURUSD`, `EURUSDm`, `EURUSDc`…).
2. **Spécifications** : clic droit sur le symbole → *Spécification*. Note : *Taille du
   contrat, Volume min, Volume max, Pas du volume, Valeur du tick, Taille du tick, Niveau
   de stop (stops level), Niveau de gel (freeze level), Digits*.
3. **Fuseau du serveur** : compare l'heure des bougies à ton heure locale → offset GMT
   (ou demande au support Exness).
4. **Ticks réels** : clic droit symbole → *Barres/Ticks* (ou onglet Historique) pour voir
   jusqu'où remontent les **vrais ticks**.
5. **Compte démo** : confirme qu'un démo **Standard Cent** est disponible pour y charger l'EA.

> Ces valeurs me servent à caler `SpecGuard` et le réalisme des tests ; l'EA les relira de
> toute façon dynamiquement et ne suppose rien.

---

## 11. Prochaine action
À ta validation de ce plan (idéalement avec le **nom exact du symbole** + les specs du §10),
j'implémente la v0.2 dans l'ordre : `SpecGuard` → `MarketAnalyzer` → `RiskManager` (dry-run)
→ `SignalEngine` → `PerformanceTracker`, compilation **0/0**, puis rejeu Tester en analyse
seule. **Toujours 0 ordre.**

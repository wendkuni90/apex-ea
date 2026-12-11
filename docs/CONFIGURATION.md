# CONFIGURATION — Paramètres de l'EA APEX

Spécification des paramètres `input` prévus. **Valeurs par défaut = hypothèses
expérimentales**, pas des garanties. Tout ce qui est marqué *dynamique* est lu depuis
les propriétés du symbole/compte au démarrage et **jamais codé en dur**.

> **Specs réelles du compte Exness relevées le 2026-12-04** → voir [`SPECS-EXNESS.md`](SPECS-EXNESS.md).
> Confirmé : symbole **EURUSDc**, digits **5**, contrat **1 000 EUR**, volumes **0.01 / 200 / 0.01**,
> `stopsLevel` **0**, levier **1:100**, devise compte **USC**, trade **Accès complet**. Ces valeurs restent
> **lues dynamiquement** au runtime (elles priment sur toute valeur documentée ici).

## Général
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpSymbol` | string | "EURUSDc" | **symbole réel confirmé** (Exness Standard Cent) ; "" = symbole du graphique. SpecGuard résout/valide dynamiquement |
| `InpMagicNumber` | ulong | 20260101 | identifiant des positions de l'EA |
| `InpMode` | enum | `ANALYSE_SEULE` | `ANALYSE_SEULE` / `BACKTEST` / `DEMO` / `REEL` |
| `InpTradingEnabled` | bool | false | garde-fou réel (doit être explicitement activé) |
| `InpExpectedLeverage` | long | 100 | levier attendu ; si `ACCOUNT_LEVERAGE` diffère ⇒ `BLOCKED_SPECS` |

## Unités de temps (multi-timeframe)
| Paramètre | Type | Défaut | Rôle |
|---|---|---|---|
| `InpTF_Context` | timeframe | M15 | contexte général |
| `InpTF_Trend` | timeframe | M5 | confirmation de tendance / structure |
| `InpTF_Entry` | timeframe | M1 | recherche du point d'entrée |

## Gestion du risque
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpRiskPercent` | double | 0.25 | % du capital risqué par trade |
| `InpMaxDailyLossPercent` | double | 1.0 | arrêt de la journée si atteint |
| `InpMaxDrawdownPercent` | double | 10.0 | suspension si DD global dépassé |
| `InpMaxOpenPositions` | int | 1 | v0.1 : une seule position |
| `InpMaxConsecutiveLosses` | int | 4 | suspension après N pertes d'affilée |
| `InpMaxTradesPerDay` | int | 6 | plafond de fréquence |
| `InpLotCapManual` | double | 0 | 0 = pas de plafond manuel (specs dynamiques) |
| `InpRiskPercentCap` | double | 2.0 | plafond de garde : `InpRiskPercent` > ce cap ⇒ `BLOCKED_CONFIG` |
| `InpEnforceTotalRiskBudget` | bool | false | si true, refuse quand `riskTotalEst > budget` ; sinon flag journalisé (v0.2 : false) |

## MarketAnalyzer — indicateurs
| Paramètre | Type | Défaut |
|---|---|---|
| `InpEMA_Fast` / `InpEMA_Mid` / `InpEMA_Slow` | int | 9 / 20 / 50 |
| `InpRSI_Period` | int | 14 |
| `InpATR_Period` | int | 14 |
| `InpADX_Period` | int | 14 |

## MarketAnalyzer — structure (enum : HAUSSIER / BAISSIER / LATERAL / TRANSITION)
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpADX_TrendMin` | double | 20.0 | ADX ≥ ⇒ candidat tendance |
| `InpADX_RangeMax` | double | 18.0 | ADX ≤ ⇒ candidat range ; zone ]18,20[ ⇒ TRANSITION |
| `InpStruct_LookbackBars` | int | 20 | fenêtre d'analyse des sommets/creux et du canal ATR |
| `InpRangeChannelATR` | double | 1.5 | demi-largeur du canal LATERAL = k × ATR(M5) autour de l'EMA20 |
| `InpRangeContainment` | double | 0.80 | fraction min de clôtures dans le canal pour classer LATERAL |

## MarketAnalyzer — volatilité (enum : FAIBLE / NORMALE / ELEVEE / EXTREME)
`atrRatio = ATR14(M1) / MM(ATR14, période)`. Dimension **séparée** de la structure.
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpVol_ATR_MA_Period` | int | 50 | moyenne de référence de l'ATR |
| `InpVol_FaibleMax` | double | 0.70 | ratio < ⇒ FAIBLE |
| `InpVol_NormaleMax` | double | 1.30 | ratio < ⇒ NORMALE |
| `InpVol_ExtremeMin` | double | 2.00 | ratio ≥ ⇒ EXTREME (bloque) ; entre `NormaleMax` et ce seuil ⇒ ELEVEE (ne bloque pas) |

> Tous ces seuils sont **écrits au journal au démarrage** (reproductibilité des tests).

## Stratégie — Trend Pullback (sorties)
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpPullbackAnchorEMA` | int | 20 | hérité de v0.1, sans effet en v0.2 révision 6.1 (le retracement (A) utilise l'EMA `InpEMA_Mid` du M5 ; vérifié au Lot 6, U16) |
| `InpSL_ATR_Mult` | double | 1.5 | SL = k × ATR (plancher = stops level broker) |
| `InpTP_RR` | double | 2.0 | TP à **R fixe** (ratio risque/rendement) ⇒ `rrBrut = InpTP_RR` (constant) ; `InpTP_RR ≥ InpMinRR` vérifié au démarrage |
| `InpMinRR` | double | 1.5 | R:R **brut** minimum pour accepter l'entrée (**gate**, plus utilisé par le scoring — R6) |
| `InpScoreMin` | int | 60 | score minimal /100 pour émettre un signal |

## Stratégie — conditions formelles du signal (déterministes, §7 du plan)
| Paramètre | Type | Défaut | Condition |
|---|---|---|---|
| `InpPullbackTolATR` | double | 0.10 | tolérance autour de l'EMA20 (en ATR M5) — retracement (A) |
| `InpStruct_FractalDepth` | int | 2 | profondeur fractale des swings — cassure de structure (B) |
| `InpStruct_LookbackBars` | int | 20 | fenêtre de recherche des swings / canal (B, LATERAL) |
| `InpRejMinRangeATR` | double | 0.5 | range min de la bougie de rejet (en ATR M1) — (C) |
| `InpRejBodyMinRatio` | double | 0.20 | corps min / range — (C) |
| `InpRejWickMinRatio` | double | 0.50 | mèche min / range — (C) |

> **Faisabilité (R6, §5.1) :** `InpRejBodyMinRatio + InpRejWickMinRatio ≤ 1` est **vérifié au démarrage**
> (`BLOCKED_CONFIG` sinon), car `corps + mèche_basse + mèche_haute = range` : au-delà de 1, la bougie
> recherchée serait mathématiquement impossible.
| `InpRSI_PullbackMax` | double | 45.0 | RSI replié sous ce niveau (haussier) — (D) |
| `InpRSI_PullbackMin` | double | 55.0 | RSI replié au-dessus de ce niveau (baissier) — (D) |

## Scoring du signal (sur 100 ; §7.6 du plan) — **5 composantes depuis R6**
`score = Σ InpW_i × sousscore_i`, avec `Σ InpW_i = 100` (contrôlé au démarrage). Poids = **hypothèses, non optimisées**.
| Poids | Type | Défaut | Référence de normalisation (défaut) |
|---|---|---|---|
| `InpW_Align` | double | **30** | `InpAlignRefATR` = 1.0 |
| `InpW_Struct` | double | **25** | `InpADX_RefHigh` = 35 ; `InpSwingRefATR` = 3.0 |
| `InpW_Momentum` | double | 15 | `InpRSI_SlopeRef` = 10 |
| `InpW_Pullback` | double | **20** | (utilise `InpPullbackTolATR`) |
| `InpW_Exec` | double | 10 | (utilise `InpMaxSpreadPips`) |

> **R6 — composante RR retirée.** Avec un TP à R fixe, `rrBrut = InpTP_RR` est **constant** et ne
> discrimine pas les signaux : la composante `InpW_RR` (et sa référence `InpRR_RefHigh`) est **supprimée**,
> ses 15 points redistribués (Align +5, Struct +5, Pullback +5). Le **gate** `rrBrut ≥ InpMinRR` subsiste,
> garanti par `InpTP_RR ≥ InpMinRR`. Un RR fondé sur un objectif de marché (redevenant discriminant) est
> une **décision stratégique en attente** (§15 du plan).
>
> Chaque sous-score ∈ [0,1] (clampé) ; composante ∈ [0, poids] ; total ∈ [0,100]. Donnée
> indisponible ⇒ **aucun signal** (jamais de valeur arbitraire). `InpAlignRefATR`, `InpADX_RefHigh`
> (> `InpADX_TrendMin`), `InpSwingRefATR`, `InpRSI_SlopeRef` strictement positifs, vérifiés au démarrage.

## Données / warm-up (§5.4 du plan)
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpWarmupMargin` | int | 10 | barres de marge ajoutées au minimum requis par TF |

> **`barsRequis` est calculé par unité de temps** (PLAN §5.4), avec la **chaîne volatilité `ATR→MM` sommée**
> (et **non** le simple `max` des périodes, qui la sous-estimerait). Avec `marge = InpWarmupMargin` :
> `reqEMA(p)=p+marge` · `reqADX(p)=2p+marge` · `reqRSI(p)=p+marge+2` · `reqATR(p)=p+marge` ·
> `reqATRMA=InpATR_Period+InpVol_ATR_MA_Period+marge` · `reqFract=InpStruct_LookbackBars+InpStruct_FractalDepth+1`.
> - `barsRequis(M15) = max( reqEMA(InpEMA_Slow), reqADX(InpADX_Period), reqATR(InpATR_Period) )`  *(ATR M15 = réf. `a_M15`)*
> - `barsRequis(M5)  = max( reqEMA(InpEMA_Slow), reqATR(InpATR_Period), reqFract )`
> - `barsRequis(M1)  = max( reqRSI(InpRSI_Period), reqATR(InpATR_Period), reqATRMA )`
> Historique insuffisant (M15/M5/M1) ou buffer invalide ⇒ **aucun signal** (`DATA_INSUFFISANTE` / `DATA_INVALIDE`).

## Modèle de coûts (journalisation seule en v0.2)
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpSlippageEstPips` | double | 0.5 | **hypothèse** de slippage **par côté** (étiquetée « estimé », jamais « mesuré ») ; aller-retour = ×2 |
| `InpCommissionPerLotPerSide` | double | -1 | **< 0 = indisponible** (jamais supposée nulle) ; ≥ 0 = valeur **configurée manuellement**, par côté par lot, **en devise du compte** ; aller-retour = ×2. *Exness Standard Cent documenté **sans commission** (Centre d'aide Exness, 2026-12-04) ; `-1` conservé tant que non confirmé sur le compte — peut être mis à `0`.* |

> **Conventions coûts :** le spread est **déjà inclus** dans `riskGross` (prix côté exécution :
> entrée = Ask pour un achat / Bid pour une vente, SL côté opposé) et **n'est pas rajouté** dans
> `riskTotalEst`. Commission et slippage sont comptés **aller-retour**. Tout est exprimé en
> `ACCOUNT_CURRENCY`.

> v0.2 journalise séparément : R:R brut, spread observé, commission observée, slippage estimé,
> et R:R net estimé (**seulement si** `riskTotalAvailable`, sinon `NA` — jamais `NaN`/`Inf`, R6).
> Le scoring **n'utilise plus** le R:R (R6) ; le R:R brut reste journalisé et sert de gate.

## Filtres de sécurité
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpMaxSpreadPips` | double | 1.5 | abstention si spread > seuil ; comparé au spread **en pips réels** (conversion points↔pips selon les digits). EURUSDc observé ~**0,6 pip** (flottant, 2026-12-04) |
| `InpMaxSlippagePips` | double | 1.0 | déviation max tolérée |
| `InpSessionStartHour` / `InpSessionEndHour` | int | 0 / 0 (**à confirmer**) | fenêtre `[start, end[` en **heure serveur** (0–23), **interprétées directement, sans conversion** ; `start > end` ⇒ fenêtre passant minuit ; `start == end` ⇒ fenêtre **complète** (défaut 0/0 = 00h–24h) ; heure hors 0–23 ⇒ échec de `SessionFilter.Init` et état `HEURES_INVALIDES` (`ABST_SESSION`) à chaque bougie (Lot 5) |
| `InpServerGmtOffsetHours` | int | 0 (**+00:00 confirmé à la seconde, 2026-12-04**) | serveur Exness en **UTC** ; information de **correspondance** serveur↔UTC, **jamais appliquée comme conversion** des heures configurées |
| `InpServerGmtOffsetVerified` | bool | **true** (saison en cours ; **DST à re-vérifier**) | confirmé par 2 relevés (07:55:10 serveur = 07:55:10 UTC) ; re-contrôle requis après un changement saisonnier |
| `InpRequireVerifiedSession` | bool | false | si `true` et offset non vérifié ⇒ **abstention totale** `ABST_SESSION_UNVERIFIED` ; v0.2 : `false` (fenêtre serveur brute, statut journalisé) |
| `InpUseNewsFilter` | bool | false | activé en version ultérieure (source CSV) |

> **Session (R6, §5.5 du plan ; base horaire précisée au Lot 5, arbitrage S1) :** l'heure de session est
> l'**horodatage d'ouverture de la bougie courante `[0]` du TF d'entrée** (`CopyTime(symbol, InpTF_Entry, 0, 1)`),
> en **heure serveur brute** — et non l'heure d'arrivée du tick qui déclenche `OnTick()` (ni `TimeTradeServer`).
> Lecture contrôlée : copie = 1, taille = 1, `tDecision > 0`, `barTime > 0` et `tDecision > barTime` (bougie
> précédente), `TimeToStruct` réussi, heure ∈ [0,23] ; sinon `HEURE_ILLISIBLE` (`DATA_INVALIDE`). Aucune
> conversion par l'offset : `sessionBasis=SERVER_RAW` **dans tous les cas** ; `offsetVerified` est journalisé tel
> quel. La correspondance serveur→GMT et l'éventuel **DST** dépendent du broker : ne pas présumer le fuseau Exness.
> Comportement vérifié en Strategy Tester **Model 2 uniquement** (contrôle U4) ; non prouvé par exécution en
> ticks réels ni en réel. Au Lot 5, le filtre **journalise seulement** (une ligne par nouvelle bougie M1).

## Gestion des positions
| Paramètre | Type | Défaut |
|---|---|---|
| `InpUseBreakEven` | bool | true |
| `InpBE_TriggerR` | double | 1.0 (passe à BE à +1R) |
| `InpUseTrailing` | bool | true |
| `InpTrail_ATR_Mult` | double | 1.0 |
| `InpMaxRetries` | int | 3 (requotes / price changed) |

## Journalisation & tableau de bord
| Paramètre | Type | Défaut |
|---|---|---|
| `InpVerboseLog` | bool | true |
| `InpDashboard` | bool | true |

## Propriétés lues dynamiquement (jamais codées en dur)
`SYMBOL_TRADE_TICK_VALUE`, `SYMBOL_TRADE_TICK_SIZE`, `SYMBOL_POINT`, `SYMBOL_DIGITS`,
`SYMBOL_VOLUME_MIN`, `SYMBOL_VOLUME_MAX`, `SYMBOL_VOLUME_STEP`,
`SYMBOL_TRADE_STOPS_LEVEL`, `SYMBOL_TRADE_FREEZE_LEVEL`, `SYMBOL_TRADE_CONTRACT_SIZE`,
`ACCOUNT_CURRENCY`, `ACCOUNT_LEVERAGE`, `ACCOUNT_MARGIN_MODE`.

> **Valeurs confirmées (2026-12-04, EURUSDc / Standard Cent — relevé runtime `APEX_ReadSpecs`, voir
> [`SPECS-EXNESS.md`](SPECS-EXNESS.md)) :** `DIGITS=5`, `POINT=0.00001`, `CONTRACT_SIZE=1000` EUR,
> `VOLUME_MIN=0.01`, `VOLUME_MAX=200`, `VOLUME_STEP=0.01`, `STOPS_LEVEL=0`, **`FREEZE_LEVEL=0`**,
> **`TICK_SIZE=0.00001`**, **`TICK_VALUE=1.00 USC`** (profit=loss), **trade=FULL(4)**, **exec=MARKET(2)**,
> **filling=FOK|IOC(3)**, `ACCOUNT_CURRENCY=USC`, `ACCOUNT_LEVERAGE=100`, `ACCOUNT_MARGIN_MODE=Hedge`.
> Toutes les inconnues runtime sont **levées**. Ces valeurs restent **lues dynamiquement** (priment sur le doc).

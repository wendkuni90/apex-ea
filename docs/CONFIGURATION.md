# CONFIGURATION — Paramètres de l'EA APEX

Spécification des paramètres `input` prévus. **Valeurs par défaut = hypothèses
expérimentales**, pas des garanties. Tout ce qui est marqué *dynamique* est lu depuis
les propriétés du symbole/compte au démarrage et **jamais codé en dur**.

## Général
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpSymbol` | string | "" | "" = symbole du graphique ; sinon ex. `EURUSDc` |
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
| `InpADX_RangeMax` | double | 18.0 | ADX ≤ ⇒ candidat range ; entre les deux ⇒ TRANSITION |
| `InpStruct_LookbackBars` | int | 20 | fenêtre d'analyse des sommets/creux et du canal ATR |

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
| `InpPullbackAnchorEMA` | int | 20 | zone dynamique de retracement (EMA M5) |
| `InpSL_ATR_Mult` | double | 1.5 | SL = k × ATR (plancher = stops level broker) |
| `InpTP_RR` | double | 2.0 | TP exprimé en R (ratio risque/rendement) |
| `InpMinRR` | double | 1.5 | R:R **brut** minimum pour accepter l'entrée |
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
| `InpRSI_PullbackMax` | double | 45.0 | RSI replié sous ce niveau (haussier) — (D) |
| `InpRSI_PullbackMin` | double | 55.0 | RSI replié au-dessus de ce niveau (baissier) — (D) |
| `InpW_*` | double | configurable | pondérations du score (alignement, structure, momentum, retracement, rrBrut, exécution) — journalisées |

## Modèle de coûts (journalisation seule en v0.2)
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpSlippageEstPips` | double | 0.5 | **hypothèse** de slippage **par côté** (étiquetée « estimé », jamais « mesuré ») ; aller-retour = ×2 |
| `InpCommissionPerLotPerSide` | double | -1 | **< 0 = indisponible** (jamais supposée nulle) ; ≥ 0 = valeur **configurée manuellement**, par côté par lot, **en devise du compte** ; aller-retour = ×2 |

> **Conventions coûts :** le spread est **déjà inclus** dans `riskGross` (prix côté exécution :
> entrée = Ask pour un achat / Bid pour une vente, SL côté opposé) et **n'est pas rajouté** dans
> `riskTotalEst`. Commission et slippage sont comptés **aller-retour**. Tout est exprimé en
> `ACCOUNT_CURRENCY`.

> v0.2 journalise séparément : R:R brut, spread observé, commission observée, slippage estimé,
> et R:R net estimé (seulement si les coûts nécessaires sont disponibles). Le scoring utilise
> le **R:R brut**.

## Filtres de sécurité
| Paramètre | Type | Défaut | Note |
|---|---|---|---|
| `InpMaxSpreadPips` | double | 1.5 | abstention si spread > seuil ; comparé au spread **en pips réels** (conversion points↔pips selon les digits) |
| `InpMaxSlippagePips` | double | 1.0 | déviation max tolérée |
| `InpSessionStartHour` / `InpSessionEndHour` | int | fenêtre Londres↔NY | **heure serveur** |
| `InpUseNewsFilter` | bool | false | activé en version ultérieure (source CSV) |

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

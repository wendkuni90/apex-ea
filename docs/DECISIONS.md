# Journal des décisions techniques — APEX

Format : **décision · justification · statut**. Toute évolution stratégique passe par
le protocole ChatGPT → Claude (proposition → faisabilité → implémentation → tests →
analyse), en ne modifiant qu'**une** composante à la fois.

## 2026-12-01 — v0.1

- **Marché = EUR/USD** · liquidité élevée, coûts compétitifs, laboratoire propre pour
  mesurer un edge avec un petit capital (vs XAU/USD, plus volatil mais bien plus coûteux
  au scalping). · ✅ validé
- **Compte = Exness Standard Cent** · la granularité du volume (lots cent) rend le
  risque de 0,25 % sur 100 $ réellement atteignable avec des stops réalistes
  (démonstration au §5 du rapport). · ✅ validé
- **Stratégie 1 = Trend Pullback Scalping**, avant Range Mean Reversion · développées et
  évaluées séparément, pas de fusion prématurée. · ✅ validé
- **Symbole configurable** (suffixe broker possible, ex. `EURUSDc`) · jamais codé en dur. · ✅ validé
- **Toutes les specs contractuelles lues dynamiquement depuis MT5** (tick value/size,
  volume min/step/max, stops level, freeze level). · ✅ validé
- **Mode « analyse seule » = premier jalon exécutable** (pipeline complet, aucun ordre). · ✅ validé
- **Pas de LLM dans la boucle d'exécution** · cœur déterministe, rapide, prévisible. · ✅ validé
- **Interdits absolus** : martingale, grid sans limite, moyenne à la baisse,
  suppression de SL, ouverture pour récupérer une perte. · ✅ validé
- **Trading réel désactivé par défaut** · activation progressive Tester → démo → (audit) → réel. · ✅ validé

## 2026-12-03 — compte confirmé & cadrage v0.2
- **Compte Exness créé** : Standard Cent, MT5, **levier 1:100**, capital cible 100 USD, EUR/USD. · ✅ confirmé
- **Levier 1:100 figé** → le `RiskManager` vérifie la marge libre (`OrderCalcMargin`) et refuse
  toute position excédant la marge ou le budget de risque. · ✅ validé
- **Garde-fous de risque maintenus** : 0,25 % / trade, 1 % / jour (configurables). · ✅ confirmé
- **Nom du symbole non présumé** (pas `EURUSDc` par défaut) → résolution/validation par `SpecGuard`. · ✅ validé
- **Ajustement de périmètre** : le 1er jet de `SignalEngine` (signaux journalisés, non exécutés)
  passe de v0.3 à **v0.2**, car la journalisation des signaux fait partie des critères demandés
  et rien n'est exécuté. · ✅ validé
- **v0.2 reste strictement analyse seule** : 0 ordre réel/démo, et 0 ordre simulé dans le Tester
  (`ExecutionEngine` neutralisé). Exécution repoussée à v0.4. · ✅ validé
- Plan détaillé : `docs/PLAN-v0.2.md` — **en attente de validation** avant implémentation.

## 2026-12-03 — revue stratégique du plan v0.2 (révision 2)
Structure validée par ChatGPT ; 7 corrections intégrées dans `PLAN-v0.2.md` :
- **Risque en devise réelle** : lire `ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY`, perte via
  `OrderCalcProfit`, budget = fraction de l'équité ⇒ calcul **invariant** USD/cent ; refus si
  lot min > budget ; `OrderCalcMargin` reste obligatoire. · ✅
- **Régimes dédoublés** : enum *structure* (HAUSSIER/BAISSIER/LATERAL/TRANSITION) **et** enum
  *volatilité* (FAIBLE/NORMALE/ELEVEE/EXTREME), non fusionnés. EXTREME bloque ; ELEVEE non. · ✅
- **Coûts v0.2 = journalisation** : brut/spread observé/commission/slippage **estimé**/net
  **estimé** ; scoring sur **R:R brut** ; une estimation n'est jamais présentée comme une mesure. · ✅
- **Anti-look-ahead sur M1** aussi : déclencheur sur bougie clôturée (`shift ≥ 1`). · ✅
- **Détection symbole** : énumération de tous les symboles (`SymbolsTotal(false)`), pas que le
  Market Watch, + saisie explicite `InpSymbol` possible. · ✅
- **Spread pips↔points** : conversion selon digits (`pipFactor = 10` si 3/5 digits) ; seuil en vrais pips. · ✅
- **Seuils ADX/ATR/structure** configurables **et journalisés** au démarrage. · ✅
- **Preuve architecturale « 0 ordre »** : absence de toute primitive de trading dans `src/`
  + garde-fou `tools/check_no_trading` (échoue si présence) ; pas seulement un flag. · ✅
- Plan révisé : `docs/PLAN-v0.2.md` (révision 2) — **en attente de validation explicite**.

## 2026-12-03 — revue stratégique #2 (plan v0.2 révision 3)
6 ajustements supplémentaires intégrés dans `PLAN-v0.2.md` :
- **Risque brut vs total estimé** : `riskGross` (OrderCalcProfit) distinct de `commissionEst`,
  `slippageEst`, `riskTotalEst` ; le brut n'est jamais présenté comme le risque total réel. · ✅
- **Commission non supposée** : `InpCommissionPerLotPerSide = -1` (indisponible) par défaut ;
  jamais étiquetée « observée » si supposée. · ✅
- **Conditions du SignalEngine formalisées** (déterministes, paramétrables, journalisées) :
  retracement EMA20 (A), cassure de structure par fractales (B), bougie de rejet (C), RSI (D). · ✅
- **Anti-trading renforcé** : + `MqlTradeRequest/Result`, `CTrade`, includes `<Trade/>`,
  `OrderSend(Async)`, `TRADE_ACTION_*` ; mécanisme réel = script + hook pré-commit activé via
  `core.hooksPath` (sans prétendre qu'il bloque avant activation). · ✅
- **Levier configurable** `InpExpectedLeverage = 100` ; blocage si le compte diffère. · ✅
- **Validation de cohérence des paramètres** au démarrage (`BLOCKED_CONFIG`). · ✅
- Ajout d'un **document de contexte** (`docs/CONTEXTE-PROJET.md`) pour réamorcer une discussion ChatGPT.
- Plan `docs/PLAN-v0.2.md` **révision 3** — en attente de **validation finale**.

## 2026-12-03 — revue stratégique #3 (plan v0.2 révision 4)
6 corrections intégrées + décisions arrêtées :
- **Contrôle « 0 ordre » reformulé en défense en profondeur** (pas une impossibilité absolue) :
  blacklist étendue (`#import`, inclusions hors projet, primitives indirectes), **limites documentées**,
  garantie primaire = revue de code + absence de code de trading. · ✅
- **Coûts sans double comptage** : le spread est inclus dans `riskGross` (prix côté exécution),
  non rajouté dans `riskTotalEst` ; commission & slippage comptés **aller-retour** ; tout en devise du compte. · ✅
- **ADX explicite** : `ADX_RangeMax=18`, `ADX_TrendMin=20`, zone [18,20[ ⇒ `STRUCT_TRANSITION` (configurables). · ✅
- **Dimensionnement** : arrondi **vers le bas** au pas, risque **recalculé** après arrondi, refus si
  volume min > budget, **jamais** de volume minimal forcé. · ✅
- **SignalEngine** : 4 conditions formalisées (unités de temps, params, valeurs intermédiaires, bougies
  clôturées) ; **fractales anti-look-ahead** (candidates d'index `≥ 1 + FractalDepth`). · ✅
- **Dashboard graphique reporté en v0.3** ; v0.2 = logs/CSV/compteurs/états. · ✅
- **Décisions arrêtées** : commission UNAVAILABLE par défaut ; risque total > budget = flag seul en v0.2 ;
  ELEVEE autorisée/journalisée, EXTREME bloque ; riskGross>budget = refus ; volume min incompatible = refus ;
  levier attendu 100 (blocage si écart). · ✅
- `docs/CONTEXTE-PROJET.md` mis à jour (révision 4, décisions, transmission du plan complet).
- Plan `docs/PLAN-v0.2.md` **révision 4** — en attente d'une **nouvelle revue** avant validation.

## 2026-12-03 — revue stratégique #4 (plan v0.2 révision 5)
7 précisions mathématiques/techniques intégrées :
- **Retracement EMA20 symétrique** (`EMA20−δ ≤ extrême ≤ EMA20+δ`) + journalisation des retracements trop profonds. · ✅
- **Vérification BUY/SELL du spread** avec exemples numériques : spread inclus **une seule fois** dans
  `riskGross` (entrée Ask pour BUY / Bid pour SELL, SL = niveau de déclenchement) ; ni double comptage ni sous-estimation. · ✅
- **Scoring /100 entièrement formalisé** : 6 composantes, poids configurables (`Σ=100` contrôlé),
  formules, normalisation [0,1]→[0,100], comportement si donnée indisponible (abstention). · ✅
- **Canal ATR du LATERAL formalisé** (EMA20 ± k·ATR, containment ≥ seuil) + **priorité des règles**. · ✅
- **Valeurs par défaut** documentées + **historique insuffisant ⇒ 0 signal** (`DATA_INSUFFISANTE`/`DATA_INVALIDE`). · ✅
- **Robustesse RiskManager** : `lossMin` fini & > 0, retours `OrderCalc*` valides, MIN/MAX/STEP, flottants,
  rejet de tout résultat invalide (`REFUS_CALC_INVALIDE`) ; limite journalière **non opérationnelle en v0.2**. · ✅
- **`stopsLevel` BUY/SELL** ⇒ refus (`REFUS_INVALID_STOPS_DISTANCE`, pas de déplacement) ; snapshot Bid/Ask
  unique par signal ; `freezeLevel` documenté comme distinct. · ✅
- Plan `docs/PLAN-v0.2.md` **révision 5** — en attente d'une dernière revue avant validation.

## Décisions en attente (voir §15 du plan v0.2)
- Dernière revue stratégique (ChatGPT) de la révision 5, puis validation du plan.
- Valeurs par défaut des seuils & références de scoring à confirmer.
- Commission réelle Exness Standard Cent (ou confirmer indisponible).
- Nom **exact** du symbole + specs réelles (dont `stopsLevel`/`freezeLevel`) + **fuseau serveur** — via MT5.
- Profondeur des **ticks réels** et disponibilité d'un **compte démo** Standard Cent.

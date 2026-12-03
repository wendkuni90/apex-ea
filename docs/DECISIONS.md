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

## Décisions en attente
- Nom **exact** du symbole EUR/USD et **fuseau serveur** (offset GMT) — à relever dans MT5.
- Profondeur réelle des **ticks réels** Exness (impacte les fenêtres de backtest).
- Disponibilité d'un **compte démo** Standard Cent.
- Validation explicite (ChatGPT) du `PLAN-v0.2.md` révisé avant implémentation.

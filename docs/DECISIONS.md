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

## Décisions en attente (voir §11 du rapport)
- Suffixe exact du symbole et fuseau serveur du broker.
- Profondeur réelle des ticks réels Exness (impacte les fenêtres de backtest).
- Confirmation des garde-fous de risque (0,25 % / 1 %) et du type de compte démo.

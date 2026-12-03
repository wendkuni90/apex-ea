# Changelog — Project APEX

Le projet avance par versions clairement identifiées. On ne passe pas à la phase
suivante tant que les critères de validation ne sont pas satisfaits.

## [Non publié] — 2026-12-03
### Modifié
- Rapport technique v0.1 actualisé : compte Exness **confirmé** (Standard Cent, MT5,
  **levier 1:100**, 100 USD, EUR/USD) ; nouvel addendum §0.1, §2 (confirmé vs à vérifier),
  §5.4 (marge & levier 1:100), feuille de route et questions mises à jour.
- `docs/PLAN-v0.2.md` **révisé (révision 2)** suite à la revue stratégique : risque en devise
  réelle (`ACCOUNT_CURRENCY`/`ACCOUNT_EQUITY`/`OrderCalcProfit`), régimes séparés
  structure+volatilité, journalisation des coûts (brut/observé/estimé), anti-look-ahead M1,
  détection symbole hors Market Watch + saisie explicite, conversion pips↔points, seuils
  configurables journalisés, interfaces des modules, règles exactes risque/marge, **preuve
  architecturale « 0 ordre »**, critères de validation mis à jour.
- `docs/CONFIGURATION.md` : nouveaux seuils (structure, volatilité, slippage estimé) + note pips.
- `docs/PLAN-v0.2.md` **révision 3** : risque brut vs total estimé (`riskGross`/`commissionEst`/
  `slippageEst`/`riskTotalEst`), commission jamais supposée nulle, conditions du SignalEngine
  **formalisées** (retracement/structure/rejet/RSI), liste anti-trading étendue + mécanisme réel
  (hook pré-commit via `core.hooksPath`), levier configurable `InpExpectedLeverage`, validation
  de cohérence des paramètres (`BLOCKED_CONFIG`), décisions ouvertes listées.
- `docs/CONFIGURATION.md` : `InpExpectedLeverage`, `InpRiskPercentCap`, `InpEnforceTotalRiskBudget`,
  `InpCommissionPerLotPerSide`, paramètres des conditions formelles du signal.
### Ajouté
- `docs/CONTEXTE-PROJET.md` : document de contexte autonome à coller dans une nouvelle discussion ChatGPT.
- (planifié, non implémenté) `tools/check_no_trading.ps1` / `.sh` + `tools/githooks/pre-commit` :
  garde-fou « 0 ordre », activé via `git config core.hooksPath tools/githooks`.
### Notes
- Toujours aucune ligne de code. v0.2 reste en **analyse seule, 0 ordre**. Plan en révision 3,
  en attente de **validation finale** avant implémentation.

## [v0.1] — 2026-12-01
### Ajouté
- Initialisation du dépôt Git et de la structure de projet.
- `docs/RAPPORT-TECHNIQUE-v0.1.md` : analyse du cahier des charges, architecture
  détaillée, deux stratégies candidates, risques techniques & statistiques,
  protocole de recherche et de validation, structure du dépôt, questions broker.
- `docs/DECISIONS.md` : journal des décisions techniques (config v0.1).
- `docs/CONFIGURATION.md` : spécification des paramètres `input` de l'EA.

### Notes
- Aucune ligne de code de trading n'est écrite à ce stade. Le livrable v0.1 est
  le rapport et les spécifications, soumis à validation stratégique avant implémentation.

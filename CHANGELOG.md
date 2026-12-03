# Changelog — Project APEX

Le projet avance par versions clairement identifiées. On ne passe pas à la phase
suivante tant que les critères de validation ne sont pas satisfaits.

## [Non publié] — 2026-12-03
### Modifié
- Rapport technique v0.1 actualisé : compte Exness **confirmé** (Standard Cent, MT5,
  **levier 1:100**, 100 USD, EUR/USD) ; nouvel addendum §0.1, §2 (confirmé vs à vérifier),
  §5.4 (marge & levier 1:100), feuille de route et questions mises à jour.
### Ajouté
- `docs/PLAN-v0.2.md` : plan technique détaillé de la v0.2 (SpecGuard, MarketAnalyzer,
  RiskManager dry-run, 1er SignalEngine, journalisation papier) + critères de validation.
### Notes
- Toujours aucune ligne de code de trading. v0.2 reste en **analyse seule, 0 ordre**.
  Plan en attente de validation avant implémentation.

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

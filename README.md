# Project APEX — Adaptive Precision Expert Advisor

Expert Advisor de scalping adaptatif pour **MetaTrader 5** (MQL5 natif).

## Objectif

Construire un système de trading algorithmique qui possède un **avantage statistique
démontrable, net de frais, sur données hors échantillon** — et qui sait surtout
**ne pas trader** quand les conditions sont défavorables.

> Aucune rentabilité ni aucun taux de réussite ne sont présumés. La priorité est la
> robustesse statistique, la maîtrise du risque et la rentabilité **nette des coûts**.

## Configuration v0.1

| Élément | Valeur |
|---|---|
| Marché | EUR/USD |
| Plateforme | MetaTrader 5 / MQL5 |
| Broker candidat | Exness — compte **Standard Cent** |
| Capital de référence | 100 USD |
| Risque / trade | 0,25 % |
| Perte journalière max | 1 % |
| Positions simultanées | 1 |
| Stratégie initiale | Trend Pullback Scalping |
| Trading réel | **Désactivé par défaut** (Strategy Tester + démo d'abord) |

## Rôles

- **ChatGPT** — direction stratégique : règles de trading, analyse des résultats, validation conceptuelle.
- **Claude Code** — architecture logicielle, implémentation MQL5, tests, documentation.

Le cœur décisionnel est **déterministe** : aucun modèle de langage dans la boucle d'exécution des ordres.

## État du projet

**Phase 1 — Architecture & spécifications.**
Livrable actuel : [`docs/RAPPORT-TECHNIQUE-v0.1.md`](docs/RAPPORT-TECHNIQUE-v0.1.md).

## Structure du dépôt

```
TRADING-EA/
├─ README.md
├─ CHANGELOG.md
├─ .gitignore
├─ docs/
│  ├─ RAPPORT-TECHNIQUE-v0.1.md   ← rapport de lancement
│  ├─ DECISIONS.md                ← journal des décisions techniques
│  ├─ CONFIGURATION.md            ← paramètres (input) de l'EA
│  └─ rapports/{backtest,validation}/
├─ src/
│  ├─ Experts/APEX/APEX.mq5       (à venir)
│  └─ Include/APEX/*.mqh          (à venir)
└─ backtest/{configs,results}/
```

## Avertissement

Système **expérimental**. Ceci n'est pas un conseil en investissement. Ne jamais engager
de capital réel avant l'audit de robustesse (Phase 9). Le risque réel peut dépasser le
risque prévu en cas de gap, d'élargissement de spread ou de slippage.

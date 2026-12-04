# CONTEXTE — Project APEX (à coller en tête d'une nouvelle discussion)

> **Comment utiliser ce document :** colle-le intégralement au début d'une nouvelle
> conversation avec ChatGPT. Il contient tout le nécessaire pour reprendre le projet sans
> l'historique précédent. Dernière mise à jour : **2026-12-04**.

---

## 1. Qui fait quoi

- **Toi (ChatGPT)** = **direction stratégique** : règles de trading, conception des
  stratégies, analyse des résultats, validation conceptuelle, arbitrages.
- **Claude Code (Opus)** = **réalisation technique** : architecture logicielle, code MQL5,
  tests, documentation. Déterministe ; aucun LLM dans la boucle d'exécution des ordres.
- **Eliel** = porteur du projet, fait le relais entre vous deux et exécute les étapes dans MT5.

**Protocole de travail :** une proposition stratégique à la fois → Claude analyse la
faisabilité → implémente après validation → teste → renvoie les résultats → tu analyses.
On ne modifie jamais plusieurs composantes stratégiques en même temps. Rien n'est implémenté
sans **validation explicite** du plan.

## 2. Objectif et cadrage honnête

Construire un Expert Advisor (EA) de **scalping** pour **MetaTrader 5** (MQL5 natif), nommé
**APEX (Adaptive Precision Expert Advisor)**.

- **Pas de promesse de gain.** Aucun win rate élevé n'est visé ; un « 98 % de trades gagnants »
  est justement le profil le plus dangereux (une perte efface des dizaines de gains).
- **Objectif réel :** une **espérance mathématique positive, nette de coûts, démontrée hors
  échantillon**, à drawdown maîtrisé. Système expérimental ; pas de conseil en investissement.
- Règle directrice : **un EA qui sait quand trader — et surtout quand *ne pas* trader.**

## 3. Configuration figée (compte réel créé)

| Élément | Valeur |
|---|---|
| Marché | EUR/USD (un seul instrument au départ) |
| Plateforme | MetaTrader 5 / MQL5 |
| Broker | **Exness — Standard Cent** (compte réel créé) |
| Levier | **1:100** |
| Capital cible | 100 USD (aucun ordre réel pour l'instant) |
| Risque / trade | 0,25 % (configurable) |
| Perte journalière max | 1 % (configurable) |
| Positions simultanées | 1 |
| Stratégie initiale | **Trend Pullback Scalping** (Range Mean Reversion plus tard, séparément) |
| Interdits | martingale, grid, moyenne à la baisse, suppression de SL, récupération de perte |

Toutes les specs du symbole/compte sont **lues dynamiquement** dans MT5 (jamais codées en
dur) : nom exact du symbole (on ne présume **pas** `EURUSDc`), taille de contrat, volumes
min/step/max, valeur/taille du tick, stops level, freeze level, devise, équité, levier.

## 4. La contrainte d'ingénierie centrale : le coût

Sur EUR/USD à 100 $, le **spread + slippage** domine tout. Win rate de seuil de rentabilité :

> **p\* = (SL + coût) / (TP + SL)** (en pips)

Exemples (coût ≈ 2 pips) : un scalp 10/10 pips exige **60 %** de réussite juste pour ne pas
perdre ; à un R:R de 2:1, le seuil tombe à **40 %**. → On privilégie des R:R ≥ 1,5 et on
intègre les coûts dès les premiers tests. Le compte **Cent** est choisi parce que la
granularité du lot rend 0,25 % de risque réellement atteignable sur 100 $ (impossible sur un
compte Standard classique).

## 5. Où en est le projet (état actuel)

- **Aucune ligne de code de trading n'est encore écrite.** On est en phase d'architecture.
- **Livrables produits :** un **rapport technique v0.1** (architecture, stratégies, risques,
  protocole de validation) et un **plan technique v0.2** en **révision 6.1** (**révision 6 acceptée** sur le plan architectural)
  (formules détaillées : §5 données/validations + tableau des indicateurs, §6 classification + canal ATR,
  §7 signaux + scoring /100 à **5 composantes** + invalidation fractale complète, §8 risque + alignement
  volume ancré sur volMin + vérification numérique BUY/SELL du spread — **à transmettre en entier**, pas en résumé).
- **v0.2 sera strictement en « mode analyse seule » : 0 ordre** (ni réel, ni démo, ni même
  simulé dans le Strategy Tester). Le Tester sert seulement de moteur de rejeu historique.
- **Contrôle « 0 ordre » = défense en profondeur, pas une impossibilité absolue.** La garantie
  primaire est qu'**aucun code de trading n'est écrit** (revue de code). En renfort : scan
  statique de `src/` (blacklist `OrderSend(Async)`, `CTrade`, `MqlTradeRequest/Result`,
  includes `<Trade/…>`, `TRADE_ACTION_*`, `#import`, inclusions hors projet) + hook Git
  pré-commit (à activer via `core.hooksPath`) + flags runtime + vérification empirique (trades
  Tester = 0). Limites documentées (le scan ne couvre pas l'obfuscation / les appels indirects).
  `OrderCalcProfit` / `OrderCalcMargin` sont sur liste blanche (calcul pur).

### Ce que fera la v0.2 (analyse seule)
1. **Auto-vérifications au démarrage** : cohérence des paramètres (seuils ADX/ATR/volatilité/
   scoring) **et** résolution/validation du symbole + specs + **levier attendu** configurable
   (`InpExpectedLeverage = 100`, blocage si écart). Toute incohérence empêche le fonctionnement.
2. **Classification du marché sur deux dimensions séparées :** *structure* (HAUSSIER / BAISSIER
   / LATERAL / TRANSITION) **et** *volatilité* (FAIBLE / NORMALE / ELEVEE / EXTREME). EXTREME
   bloque les signaux ; ELEVEE ne bloque pas.
3. **Signaux « papier » déterministes** (Trend Pullback) avec des conditions formalisées
   (retracement EMA20, cassure de structure par fractales, bougie de rejet, retournement RSI),
   un **dimensionnement de risque** dans la devise réelle du compte (`ACCOUNT_CURRENCY`/`EQUITY`,
   `OrderCalcProfit`, marge via `OrderCalcMargin`), et une distinction **risque brut** vs
   **risque total estimé** (commission + slippage, étiquetés « estimé », jamais « observé » si
   supposés). Tout est journalisé en CSV.

## 6. Le workflow convenu (ordre des étapes)

1. **Plan v0.2 (révision 6) accepté** sur le plan architectural ; révision 6.1 = 3 précisions ciblées intégrées. ✅
2. **Connecter Exness à MT5** (**étape en cours**) → récupérer le **nom exact** du symbole EUR/USD et les specs du
   compte Standard Cent.
3. **Vérifier les paramètres réels** : devise du compte, équité, levier, taille du contrat,
   valeur du tick, volume min, pas de volume, spread, conditions de négociation.
4. **Autoriser l'implémentation v0.2** → Claude code seulement après ces vérifications.

## 7. Décisions

**Arrêtées :** commission `UNAVAILABLE` par défaut jusqu'à vérification · dépassement du risque
total estimé = **flag seulement** en v0.2 · `VOL_ELEVEE` autorisée (journalisée), `VOL_EXTREME`
bloque · `riskGross > budget` = **refus** · volume min incompatible avec le budget = **refus**
(jamais forcé) · dashboard graphique = **v0.3** · levier attendu **100**, blocage si différent.

**En attente (dépendances de données) :**
1. Valeurs par défaut des seuils (ADX 20/18, ratios ATR volatilité, ratios bougie de rejet,
   niveaux RSI, tolérance de retracement, profondeur fractale) — à valider.
2. Commission réelle Exness Standard Cent.
3. Fenêtre de session (heures serveur) — dépend du fuseau serveur Exness.
4. Nom exact du symbole + specs réelles — à récupérer via MT5.

## 8. Feuille de route des versions

v0.1 archi/specs (fait) · **v0.2 analyse seule (plan en validation)** · v0.3 EntryManager +
scoring affiné · v0.4 exécution (Tester uniquement) · v0.5 backtest + modèle de coûts complet ·
v0.6 walk-forward/OOS/Monte Carlo · v0.7 Range Mean Reversion · v0.8 démo temps réel ·
v0.9 audit de robustesse → décision. On ne passe pas à la version suivante sans franchir ses
critères de validation.

## 9. Ce que j'attends de toi maintenant (ChatGPT)

Reprends ton rôle de **direction stratégique**. La révision 6 est **acceptée** (révision 6.1 = précisions
ciblées). La prochaine étape est la **collecte des specs réelles du compte Exness via MT5**, puis ton
**autorisation explicite** de développer. Après validation, on passe
à la connexion MT5 et à la récupération des specs réelles, puis à l'autorisation d'implémenter.

*(Claude Code conserve l'ensemble du détail dans le dépôt du projet : `RAPPORT-TECHNIQUE-v0.1.md`,
`PLAN-v0.2.md` révision 6.1, `CONFIGURATION.md`, `DECISIONS.md`, `CHANGELOG.md`.)*

# CONTEXTE — Project APEX (à coller en tête d'une nouvelle discussion)

> **Comment utiliser ce document :** colle-le intégralement au début d'une nouvelle
> conversation avec ChatGPT. Il contient tout le nécessaire pour reprendre le projet sans
> l'historique précédent. Dernière mise à jour : **2026-12-04** (R6.1 acceptée, specs MT5 collectées).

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

- **Aucune ligne de code de trading n'est encore écrite.** Conception **figée** + **collecte des specs MT5 terminée**.
- **Plan v0.2 en révision 6.1 — révision 6 ACCEPTÉE** sur le plan architectural (revue stratégique #5).
  Formules détaillées dans `PLAN-v0.2.md` : §5 données/validations + tableau des indicateurs (dont ATR M15),
  §6 classification + canal ATR, §7 signaux + scoring /100 à **5 composantes** (RR retiré car non discriminant)
  + invalidation fractale complète, §8 risque + alignement volume ancré sur volMin + vérification BUY/SELL du spread.
- **Specs réelles du compte Exness Standard Cent — relevées et confirmées via MT5 le 2026-12-04** (consultation
  seule, 0 ordre ; détail dans `SPECS-EXNESS.md`) :
  - Symbole **EURUSDc** · digits **5** · point/tick size **0.00001** · **tick value 1.00 USC** (profit=loss) ·
    contrat **1 000 EUR** · volumes **0.01 / 200 / 0.01** · **stops level 0** · **freeze level 0** ·
    trade **FULL** · exécution **MARKET** · remplissage **FOK|IOC**.
  - Compte : devise **USC**, levier **1:100**, mode **Hedge**, **équité 0** (non approvisionné — volontaire).
  - **Offset serveur = UTC+00:00 confirmé à la seconde** (`offsetVerified=true` ; DST à re-vérifier).
  - **Commission documentée à 0** (Standard Cent ; source Centre d'aide Exness) — **gardée `UNAVAILABLE`** en config
    (coût total ≠ 0 : spread + swap). Spread flottant observé **~0,6 pip**.
  - **Pas de démo Standard Cent** chez Exness ⇒ compte réel **laissé à zéro**, RiskManager testé avec des
    **équités fictives** identifiées (jamais d'équité inventée ni de volume min forcé).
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

1. **Plan v0.2 (révision 6) accepté** ; révision 6.1 = 3 précisions ciblées intégrées. ✅
2. **Connexion Exness à MT5 + récupération du nom exact du symbole et des specs.** ✅ (fait le 2026-12-04)
3. **Vérification des paramètres réels** (devise, équité, levier, contrat, tick size/value, volumes, stops/freeze,
   spread, conditions de négociation). ✅ (fait — voir `SPECS-EXNESS.md`)
4. **Autoriser l'implémentation v0.2** → **étape suivante** : Claude ne code qu'après ton **autorisation explicite**.

## 7. Décisions

**Arrêtées :** commission `UNAVAILABLE` par défaut jusqu'à vérification · dépassement du risque
total estimé = **flag seulement** en v0.2 · `VOL_ELEVEE` autorisée (journalisée), `VOL_EXTREME`
bloque · `riskGross > budget` = **refus** · volume min incompatible avec le budget = **refus**
(jamais forcé) · dashboard graphique = **v0.3** · levier attendu **100**, blocage si différent.

**Résolu le 2026-12-04 :** nom du symbole (EURUSDc) · toutes les specs runtime (tick size/value, freeze level,
trade/exec/filling) · levier/devise · commission (documentée 0, gardée UNAVAILABLE) · offset serveur (UTC+00:00
confirmé) · démo Cent (n'existe pas → compte réel à zéro + tests à équités fictives).

**En attente :**
1. **Autorisation explicite de développer** (il ne reste que ça pour démarrer v0.2).
2. Valeurs par défaut des seuils (ADX 20/18, ratios ATR volatilité, ratios bougie de rejet, niveaux RSI,
   tolérance de retracement, profondeur fractale) — **hypothèses** à affiner avec les données.
3. Re-contrôle **DST** de l'offset serveur + relevés de **spread** à d'autres sessions (non bloquants).

## 8. Feuille de route des versions

v0.1 archi/specs (fait) · **v0.2 analyse seule (plan R6.1 accepté, specs collectées — en attente d'autorisation)** · v0.3 EntryManager +
scoring affiné · v0.4 exécution (Tester uniquement) · v0.5 backtest + modèle de coûts complet ·
v0.6 walk-forward/OOS/Monte Carlo · v0.7 Range Mean Reversion · v0.8 démo temps réel ·
v0.9 audit de robustesse → décision. On ne passe pas à la version suivante sans franchir ses
critères de validation.

## 9. Ce que j'attends de toi maintenant (ChatGPT)

Reprends ton rôle de **direction stratégique**. **Conception figée (R6.1 acceptée) et collecte des specs MT5
terminée** — toutes les propriétés nécessaires sont confirmées (voir §5 et `SPECS-EXNESS.md`). Il ne reste
**plus qu'une décision : ton autorisation explicite de commencer l'implémentation v0.2** (analyse seule,
0 ordre, premier jalon compilable sans aucune primitive d'exécution). Si tu l'accordes, je souhaite que tu
précises : (a) l'ordre d'implémentation des modules, (b) les valeurs par défaut des seuils que tu veux figer
comme hypothèses de départ, (c) le format de livraison/revue (compilation, scan « 0 ordre », tests du
RiskManager à équités fictives). **Rien n'est codé sans ce feu vert.**

*(Claude Code conserve l'ensemble du détail dans le dépôt du projet : `RAPPORT-TECHNIQUE-v0.1.md`,
`PLAN-v0.2.md` révision 6.1, `SPECS-EXNESS.md`, `CONFIGURATION.md`, `DECISIONS.md`, `CHANGELOG.md`.)*

# RAPPORT TECHNIQUE — PROJECT APEX v0.1

**Rôle :** architecte logiciel & développeur principal (Claude Code).
**Destinataire :** Eliel + direction stratégique (ChatGPT).
**Date :** 2026-12-01 · **mise à jour :** 2026-12-03 (compte Exness confirmé — voir §0.1).
**Statut :** livrable de Phase 1 — à valider **avant** toute implémentation.

---

## 0. Résumé exécutif

J'accepte le cadre proposé : séparation nette entre la **décision stratégique** (ChatGPT)
et la **réalisation technique** (moi). Le cahier des charges est, dans l'ensemble,
rigoureux et sain — en particulier le refus explicite de promettre un taux de réussite,
l'obligation de pouvoir **ne pas trader**, et la priorité donnée à la robustesse nette
de frais.

Je mets d'emblée une mise au point honnête, puis je consacre le reste du rapport à ce que
ChatGPT m'a demandé.

**Mise au point (une fois, puis on avance) :** aucun système ne peut garantir un taux de
réussite élevé sur un marché instable. Pire, un « 98 % de trades gagnants » est le
*profil de risque le plus dangereux* qui soit : il s'obtient trivialement avec des TP
minuscules et des SL énormes (ou absents), et une seule perte efface des dizaines de
gains. Notre cible n'est donc pas le win rate. C'est une **espérance mathématique
positive nette de coûts, à drawdown maîtrisé, vérifiée hors échantillon.** Tout le
rapport découle de ce principe.

Le point le plus important de ce document est le **§5 (le mur des coûts)** : sur EUR/USD
à 100 $, le coût de transaction (spread + slippage) n'est pas un détail, c'est *le*
problème central du scalping. Je le quantifie, car il doit piloter nos choix de
paramètres dès la conception, pas après les premiers mauvais backtests.

---

## 0.1 Addendum — compte Exness confirmé (2026-12-03)

Le compte de trading est désormais **créé** (plus seulement « candidat ») :

| Paramètre | Valeur confirmée |
|---|---|
| Type de compte | Standard **Cent** |
| Plateforme | MetaTrader 5 |
| **Levier** | **1:100** (figé) |
| Capital cible | 100 USD |
| Instrument de départ | EUR/USD |

**Ce que cela change :**
- Le levier **1:100** devient une donnée d'entrée figée. Le `RiskManager` doit vérifier la
  **marge libre** avant toute position (via `OrderCalcMargin`) et **refuser** toute position
  qui dépasse la marge disponible *ou* qui viole le budget de risque. Détail au §5.4.
- Les garde-fous de risque restent **0,25 % / trade** et **1 % / jour**, configurables.
- **Toujours à récupérer dynamiquement / à vérifier dans MT5** (ne rien supposer) : le nom
  **exact** du symbole (pas forcément `EURUSDc`), la taille de contrat, les volumes
  min/step/max, la valeur et la taille du tick, le stops level, le freeze level, le fuseau
  du serveur. Voir §2.

**Rappel impératif :** APEX reste en **mode analyse seule**. Aucun ordre n'est envoyé — ni
sur le compte réel, ni sur un compte démo — à ce stade.

---

## 1. Analyse du cahier des charges

### Ce que je valide sans réserve
- Architecture modulaire à responsabilités séparées.
- Lecture **dynamique** de toutes les specs du symbole/compte (jamais de valeurs en dur).
- Moteur décisionnel **déterministe**, LLM hors de la boucle d'exécution.
- Interdits : martingale, grid, moyenne à la baisse, suppression de SL, « récupération ».
- Backtest sur ticks réels + coûts + délais, séparation développement / validation / OOS.
- Trading réel désactivé par défaut.
- Premier livrable exécutable en **mode analyse seule** (aucun ordre).

### Ce que je précise ou corrige (feedback d'ingénieur)
1. **Le mode « analyse seule » doit être le jalon n°1, pas une option.** On ne peut pas
   valider une logique de signal en même temps qu'une logique d'exécution. On sépare :
   d'abord le pipeline analytique produit un **journal de trades « papier »** ; ensuite
   seulement on branche l'exécution. Détail au §3.
2. **Le scoring ne doit jamais être présenté comme une probabilité.** C'est un filtre de
   qualité ordinal (un seuil d'abstention), pas une proba calibrée. Le CdC le dit ; je le
   rends structurel : le score sert à *rejeter*, pas à *promettre*.
3. **VWAP sur Forex spot = piège.** Le « vrai » VWAP suppose un volume central (bourse).
   En Forex OTC, MT5 n'expose que le *tick volume* (nombre de ticks), pas le volume
   échangé. Un VWAP calculé là-dessus est approximatif et varie d'un broker à l'autre.
   → En v0.1 je **n'utilise pas** le VWAP ; on l'évaluera plus tard, explicitement comme
   indicateur sur tick-volume, avec son biais documenté.
4. **Le calendrier économique n'existe pas dans le Strategy Tester.** Le filtre news ne
   peut pas s'appuyer sur `MarketBookAdd`/calendrier natif en backtest. → architecture
   prévue avec une **source CSV de news** injectable (même code en test et en live).
5. **Multi-timeframe = source classique de look-ahead bias.** La « bougie en cours » du
   M15 est incomplète. On ne lit que des **bougies clôturées** des TF supérieurs
   (`shift ≥ 1`), et on documente chaque accès. Détail au §6.
6. **« Standard Cent » change l'arithmétique, pas la logique.** Le code ne doit jamais
   supposer qu'un lot cent = un lot standard ; il lit `SYMBOL_TRADE_CONTRACT_SIZE` et
   `SYMBOL_TRADE_TICK_VALUE`. Démonstration chiffrée au §5.

---

## 2. État des informations (confirmé vs à vérifier)

**Confirmé (2026-12-03) :** type de compte (Standard Cent), plateforme (MT5),
**levier 1:100**, capital cible (100 USD), instrument (EUR/USD), garde-fous de risque
(0,25 % / 1 %).

**À récupérer dynamiquement au démarrage (le code ne suppose rien) :**
- Nom **exact** du symbole EUR/USD (le suffixe réel reste inconnu — *ne pas* présumer `EURUSDc`).
- `SYMBOL_TRADE_CONTRACT_SIZE`, `SYMBOL_VOLUME_MIN/STEP/MAX`, `SYMBOL_TRADE_TICK_VALUE/SIZE`,
  `SYMBOL_TRADE_STOPS_LEVEL`, `SYMBOL_TRADE_FREEZE_LEVEL`, `SYMBOL_POINT/DIGITS`.
- `ACCOUNT_LEVERAGE` (doit être lu = 100 et recoupé), `ACCOUNT_CURRENCY`, `ACCOUNT_MARGIN_MODE`.

**À vérifier manuellement dans MT5 (à me communiquer) :** nom exact du symbole, fuseau
horaire du serveur (offset GMT), profondeur des **ticks réels** disponibles, spread réel
observé aux heures visées, disponibilité d'un **compte démo** Standard Cent. Procédure au §11.

Ces inconnues ne bloquent pas l'architecture (tout est lu dynamiquement) ; elles
conditionnent le **réalisme du backtest** et l'**auto-vérification** (SpecGuard, v0.2).

---

## 3. Architecture détaillée

### 3.1 Principe
Un pipeline déterministe, déclenché par les événements de marché, où chaque module a une
responsabilité unique et une interface claire. Le cœur ne « décide » de trader qu'après
avoir franchi une série de portes dont **chacune peut dire non**.

### 3.2 Machine à états de l'EA
```
INIT ──▶ SELF-CHECK (specs symbole + compte)
          │  incompatibilité ──▶ BLOCKED (affiche la raison, ne trade pas)
          ▼
        READY
          │  à chaque tick / nouvelle bougie :
          ▼
   ┌─ SessionFilter      (hors fenêtre ? marché fermé ?)        ─┐
   ├─ MarketAnalyzer      (régime non exploitable ?)             ├─ si NON → abstention
   ├─ SignalEngine        (score < seuil ?)                       │  (journalisée)
   ├─ EntryManager        (spread/R:R/stops level insuffisants ?)─┘
          │  tout OK & pas de position ouverte
          ▼
        RiskManager  (calcul du lot ; limites atteintes ? ─▶ SUSPENDED)
          ▼
        ExecutionEngine (envoi ordre ; vérifie le retcode — jamais de supposition)
          ▼
        MANAGING  (ExitManager : break-even, trailing, invalidation)
          ▼
        CLOSED ──▶ PerformanceTracker ──▶ READY
```
États de suspension : `SUSPENDED_DAILY_LOSS`, `SUSPENDED_DD`, `SUSPENDED_CONSEC_LOSS`,
`SUSPENDED_ERRORS` (erreurs broker répétées), `BLOCKED_SPECS`. Chacun a une condition de
sortie explicite (ex. nouvelle journée de trading).

### 3.3 Modules et interfaces
| Module | Responsabilité | Entrée → Sortie |
|---|---|---|
| `Configuration.mqh` | charge/valide les `input`, expose les specs lues | — → struct `Config` |
| `Logger.mqh` | journalisation technique + financière (fichier CSV + Print) | messages → fichiers |
| `SessionFilter.mqh` | fenêtres horaires, jours, marché ouvert | heure serveur → bool |
| `MarketAnalyzer.mqh` | régime de marché multi-TF | prix/indicateurs → `Regime` |
| `SignalEngine.mqh` | génère + score un signal selon la stratégie active | `Regime` → `Signal` |
| `EntryManager.mqh` | valide les conditions d'exécution d'un signal | `Signal` → bool + prix |
| `RiskManager.mqh` | dimensionne le lot, applique les limites | `Signal` → lot ou refus |
| `ExecutionEngine.mqh` | envoie/gère les ordres, gère retcodes & requotes | ordre → `Result` |
| `ExitManager.mqh` | SL/TP, break-even, trailing, sortie sur invalidation | position → actions |
| `PerformanceTracker.mqh` | journal des trades + stats + dashboard | trades → métriques |

**`Signal` (struct) :** `{ direction, score (0..100), entryHint, slPrice, tpPrice, regime,
reasonCode }`. Le `RiskManager` est **indépendant de la stratégie** : il ne connaît que la
distance de SL en prix, le capital et les specs.

### 3.4 Boucle d'exécution
- Les indicateurs sont créés **une fois** dans `OnInit` (handles conservés), lus par
  `CopyBuffer`, libérés dans `OnDeinit`. Jamais de création d'indicateur par tick.
- L'analyse des TF supérieurs se fait **sur nouvelle bougie** (pas à chaque tick) ;
  seule la précision d'entrée/sortie M1 est traitée au tick.
- Toute lecture de prix passe par une normalisation `NormalizeDouble` au `Digits` du symbole.

### 3.5 Mode analyse seule (jalon n°1)
`InpMode = ANALYSE_SEULE` : tout le pipeline tourne, mais `ExecutionEngine` est un **no-op**
qui enregistre le trade *qu'il aurait pris* (entrée, SL, TP, score, régime, spread instantané)
dans un journal « papier ». On y mesure la fréquence des signaux, la distribution des
scores et l'espérance théorique **avant** d'avoir risqué quoi que ce soit. C'est notre
première vérification de bon sens.

---

## 4. Les deux stratégies candidates

### A. Trend Pullback Scalping (priorité v0.1)
**Hypothèse de marché :** dans une tendance établie, les retracements vers une zone
dynamique offrent une entrée à faible risque dans le sens de la tendance.

**Règles (brouillon à affiner avec ChatGPT) :**
1. **Contexte (M15) :** tendance = EMA9 > EMA20 > EMA50 (haussier) ou l'inverse ; ADX ≥ seuil.
2. **Structure (M5) :** confirmation de la direction + séquence de sommets/creux cohérente.
3. **Retracement (M5→M1) :** le prix revient vers l'EMA20 (zone dynamique) sans casser la structure.
4. **Déclencheur (M1) :** reprise du momentum (ex. bougie de rejet + RSI qui repart du bon côté).
5. **SL :** k × ATR sous le creux de retracement (plancher = stops level broker).
6. **TP :** exprimé en R (R:R ≥ `InpMinRR`), choisi pour **survivre au coût** (voir §5).
7. **Abstention :** range, régime incertain, spread/volatilité anormaux, R:R insuffisant.

**Forces :** suit le flux dominant, SL structurel clair. **Faiblesses :** faux signaux en
transition tendance→range ; sensible au timing du retracement.

### B. Range Mean Reversion (version ultérieure, développée séparément)
**Hypothèse :** dans un range stable, les extrêmes offrent un retour vers le centre.
1. Détecter un range **suffisamment stable** (ADX bas, bornes testées plusieurs fois).
2. Entrée sur **rejet confirmé** d'une borne, pas sur simple contact.
3. TP = zone centrale ; SL au-delà de la borne.
4. **Abstention impérative** dès que le prix amorce une sortie de range (le piège classique).

**Règle de projet :** on ne fusionne pas les deux. On développe, teste et évalue A d'abord,
et on ne passe à B que si A franchit ses portes de validation (ou pour comparaison honnête).

---

## 5. Le mur des coûts — la réalité chiffrée du scalping à 100 $

C'est la section que je veux que ChatGPT lise en premier. *(Chiffres illustratifs : les
valeurs réelles seront lues dynamiquement ; 1 pip EUR/USD = 0,0001.)*

### 5.1 L'arithmétique du compte Cent (validation du choix d'Exness)
Sur un compte **Standard Cent**, le solde et les P/L s'affichent en *cents*, et le
contrat est 100× plus petit qu'un lot standard. Conséquence sur EUR/USD :

- Dépôt 100 $ → solde affiché ≈ 10 000 (cents).
- Lot minimum 0,01 (cent) ≈ 10 unités de base → **≈ 0,001 $ par pip**.
- Risque cible 0,25 % × 100 $ = **0,25 $ réel** par trade.

| Distance SL | Lot nécessaire pour risquer 0,25 $ | Respecte le step (0,01) ? |
|---|---|---|
| 5 pips | ≈ 0,50 lot cent | ✅ |
| 10 pips | ≈ 0,25 lot cent | ✅ |
| 20 pips | ≈ 0,12–0,13 lot cent | ✅ |

**Conclusion :** le compte Cent rend le risque de 0,25 % *réellement atteignable* avec des
stops réalistes. Sur un compte **Standard** (lot min 0,01 = ~1 $/pip), un SL de 10 pips
risquerait déjà ~10 $ = 10 % du capital : impossible de respecter 0,25 %. **Le choix
d'Exness Standard Cent est donc techniquement justifié** — à conserver.
Invariant de sécurité à coder malgré tout : *si le lot minimum impose un risque > budget,
on n'ouvre pas la position.*

### 5.2 Le vrai problème : battre le spread
Le spread Standard Cell annoncé « à partir de 0,3 pip » est un plancher ; aux heures
réelles il faut plutôt tabler sur **1,0 à 1,8 pip**, plus le slippage. Posons un **coût
aller-retour `c` ≈ 1,5 à 2,5 pips**. Ce coût se compare directement à la taille de nos
mouvements cibles.

**Win rate de seuil de rentabilité** (TP = `T` pips, SL = `L` pips, coût `c` pips) :

> **p\* = (L + c) / (T + L)**

| R:R | SL (L) | TP (T) | coût c | Win rate requis pour **break-even** |
|---|---|---|---|---|
| 1:1 | 10 | 10 | 2,0 | **60,0 %** |
| 1:1 | 20 | 20 | 2,0 | 55,0 % |
| 1,5:1 | 10 | 15 | 2,0 | 48,0 % |
| 2:1 | 10 | 20 | 2,0 | **40,0 %** |
| 2:1 | 20 | 40 | 2,0 | 36,7 % |

**Lecture pour la stratégie :** le scalping ultra-serré (TP = SL = 10 pips) exige **60 %
de réussite rien que pour ne pas perdre** — hostile. En relevant le R:R et en évitant des
stops trop petits, on abaisse fortement la barre. D'où mes paramètres par défaut
(`InpTP_RR = 2.0`, `InpMinRR = 1.5`, SL ancré sur l'ATR) : **la structure de sortie est
notre première arme contre les coûts.** Ceci doit guider la stratégie que ChatGPT conçoit.

### 5.3 Conséquence directe
Le **modèle de coûts (spread variable + slippage + commission)** doit être présent dès le
**premier** backtest, pas ajouté à la fin. Un edge qui n'existe que spread nul n'existe pas.

### 5.4 Marge et levier 1:100
Avec un levier **1:100**, la marge requise pour nos positions est minuscule et ne sera
quasiment jamais la contrainte limitante — mais le `RiskManager` doit la vérifier malgré tout.

*Illustration (valeurs réelles lues dynamiquement) :* sur un lot cent EUR/USD (~1 000 unités),
la marge ≈ 1 000 × prix / 100 ≈ **~11 $** à 1,08. Pour une taille typique (≈ 0,25 lot cent
sur un stop de 10 pips à 0,25 % de risque), la marge ≈ **~3 $** — négligeable face à 100 $.

**Règles de marge (à coder dans le RiskManager) :**
- Calculer la marge via **`OrderCalcMargin`** (jamais à la main : gère l'échelle « cent » et
  le levier automatiquement) et la valeur monétaire du stop via **`OrderCalcProfit`** ou
  `SYMBOL_TRADE_TICK_VALUE`.
- **Refuser** si la marge requise > marge libre (`ACCOUNT_MARGIN_FREE`).
- **Refuser** si le volume minimum autorisé impose déjà un risque > budget (0,25 %).
- **Refuser** si le lot calculé < `SYMBOL_VOLUME_MIN` après normalisation au `VOLUME_STEP`.

---

## 6. Risques techniques

- **Gestion des handles d'indicateurs** : créer dans `OnInit`, libérer dans `OnDeinit` ;
  vérifier le retour de `CopyBuffer` (données pas encore prêtes au démarrage).
- **Look-ahead / repainting** : ne lire que des bougies **clôturées** (`shift ≥ 1`) sur
  les TF supérieurs ; ne jamais utiliser la bougie 0 en cours comme si elle était fermée.
- **Synchronisation multi-TF** : alignement des bougies, décalages entre M1/M5/M15.
- **Contraintes broker** : `stops level` / `freeze level` (SL/TP trop proches → rejet),
  `volume step/min/max`, normalisation des prix au `tick size`.
- **Exécution** : `OrderSend` peut échouer (requote, price changed, no money, market
  closed). On gère les **retcodes**, on réessaie de façon bornée, on **ne suppose jamais**
  qu'un ordre est passé — on réconcilie l'état interne avec les positions réelles (magic + symbole).
- **Spécificités compte Cent** : contract size et tick value à lire dynamiquement ;
  backtester sur le **symbole/serveur réellement utilisés**.
- **Déterminisme & reproductibilité** : configs de test versionnées, exécutions rejouables.

## 7. Risques statistiques (les plus dangereux)

- **Surajustement (curve-fitting)** : l'optimisation finit toujours par trouver de beaux
  chiffres sur le passé. Antidote : OOS verrouillé, walk-forward, peu de degrés de liberté.
- **Sous-estimation des coûts** : spread/slippage réels > backtest → edge qui s'évapore.
- **Faux positifs de petit échantillon** : un bon backtest sur peu de trades ne prouve rien.
- **Dépendance au régime** : un edge en tendance disparaît en range (et réciproquement).
- **Biais de sélection** : choisir « le meilleur » backtest parmi beaucoup = s'auto-tromper.
- **Non-stationnarité** : le marché change ; tout edge se dégrade — il faut le mesurer.
- **Écart backtest ↔ live** : latence, requotes, fills partiels, gaps, flux propre au broker.
- **Qualité des données** : ticks modélisés (générés depuis M1) ≠ ticks réels pour un scalper.

## 8. Protocole de recherche et de validation

> Règle d'or : **si une stratégie échoue à une étape, on revient à la recherche.** On ne
> re-paramètre pas jusqu'à obtenir une belle courbe. L'OOS ne se touche **qu'une fois**.

### 8.1 Découpage des données (à caler sur la profondeur de ticks réelle — voir §11)
| Jeu | Usage | Fenêtre indicative |
|---|---|---|
| Développement (IS) | conception, réglage | ~24 mois anciens |
| Validation | contrôle de réglage | ~6 mois |
| **Hors échantillon (OOS)** | **verrouillé**, touché une seule fois | ~12–18 mois récents |

*Avertissement data :* les ticks réels Exness ne couvrent qu'une période limitée ; au-delà,
MT5 modélise les ticks depuis le M1 — moins fiable pour un scalper. On privilégie les ticks
réels pour l'OOS et on l'indique dans chaque rapport.

### 8.2 Batterie de tests
1. **Backtest ticks réels** avec spread + commission + délais réalistes.
2. **Walk-forward** glissant (ex. 6 mois d'apprentissage / 2 mois de test, qui roule).
3. **Monte Carlo** : (a) ré-ordonnancement des trades, (b) bootstrap des rendements,
   (c) perturbation de l'entrée (±1 tick / slippage aléatoire) → **distribution** du
   drawdown et de l'espérance, pas un chiffre unique.
4. **Stress des coûts** : spread ×1,5 et ×2 ; +0,5 à 1,0 pip de slippage fixe.
5. **Sensibilité des paramètres** : on cherche un **plateau** de performance (robuste),
   pas un pic isolé (fragile).

### 8.3 Métriques mesurées
Profit Factor **net**, Expectancy (R/trade) + intervalle de confiance, win rate, max
drawdown, Sharpe, Recovery Factor, gain/perte moyens, nombre de trades, perf **par session**
et **par régime**, coûts totaux de transaction.

### 8.4 Portes Go / No-Go (hypothèses initiales, **nettes de coûts, sur OOS**)
- Profit Factor > **1,20**.
- Espérance > 0 avec **IC 95 % ne croisant pas 0**.
- **N ≥ 200** trades sur OOS (idéalement ≥ 500). *Ordre de grandeur :* détecter une
  espérance de 0,1 R (écart-type ~1 R) demande ~400 trades pour une significativité
  raisonnable.
- Max drawdown dans le budget défini **avant** les tests.
- **Stabilité** : performance stable sur paramètres voisins (plateau).
- **Cohérence** : signe de l'edge positif sur ≥ 70 % des sous-périodes.
- **Dégradation OOS limitée** : PF(OOS) ≥ 0,7 × PF(IS).

Un backtest positif isolé ne valide jamais une stratégie.

## 9. Structure du dépôt & workflow MetaEditor

Structure déjà en place (voir `README.md`). Point pratique important : **MetaEditor
compile depuis le dossier de données du terminal** (`.../MQL5/Experts` et `.../MQL5/Include`).
Le dépôt Git vit ailleurs. Workflow recommandé sous Windows : créer des **jonctions de
répertoire** du terminal vers le dépôt, pour développer dans Git et compiler directement :

```powershell
# Depuis le dossier de données MT5 (MetaEditor → Fichier → Ouvrir le dossier de données)
mklink /J "<MT5_DATA>\MQL5\Experts\APEX"  "D:\PLATEFORMES\TRADING-EA\src\Experts\APEX"
mklink /J "<MT5_DATA>\MQL5\Include\APEX"  "D:\PLATEFORMES\TRADING-EA\src\Include\APEX"
```
Ainsi, une seule source de vérité (le dépôt), compilée en place. (On confirmera le chemin
`<MT5_DATA>` une fois MT5 installé.)

## 10. Feuille de route des versions

| Version | Contenu | Porte de passage |
|---|---|---|
| **v0.1** | *(ce rapport)* architecture + specs | validation stratégique |
| v0.2 | squelette compilable + **SpecGuard** (self-check specs) + `MarketAnalyzer` (régimes) + 1er `SignalEngine` Trend Pullback journalisé — **analyse seule, 0 ordre** | voir `PLAN-v0.2.md` : compile 0/0, specs conformes, régimes classés, journal « papier » |
| v0.3 | `EntryManager` + raffinement du scoring (toujours analyse seule) | signaux cohérents, distribution des scores saine |
| v0.4 | `RiskManager` + `ExecutionEngine` + `ExitManager` → trading **dans le Tester uniquement** | exécution correcte, SL/TP/BE/trailing fiables |
| v0.5 | backtest initial + **modèle de coûts réaliste** | premières métriques nettes |
| v0.6 | walk-forward + OOS + Monte Carlo + stress coûts | portes §8.4 |
| v0.7 | Range Mean Reversion (si justifié) | évalué séparément |
| v0.8 | démo temps réel | comportement live ≈ backtest |
| v0.9 | audit de robustesse | décision argumentée |

On ne passe pas automatiquement à la version suivante si les critères ne sont pas remplis.

## 11. Questions à transmettre (broker / instrument / capital / conditions)

**Broker & compte (Exness) :**
1. Quelle **entité** contractuelle t'est assignée depuis le Burkina Faso, et un **compte
   démo Standard Cent** est-il disponible ?
2. Quel est le **suffixe exact** du symbole EUR/USD sur ce compte (`EURUSD`, `EURUSDm`,
   `EURUSDc`…) ?
3. Quel **fuseau horaire** le serveur utilise-t-il (offset GMT) ? *(Crucial pour les
   sessions et l'alignement des news.)*
4. ~~Levier accordé ?~~ → **Répondu : 1:100** (figé, intégré au RiskManager — §5.4).
5. **Spread réel observé** sur EUR/USD pendant le chevauchement Londres/NY (pas le
   chiffre marketing) ? Spread moyen et maximal si tu peux le noter.
6. Y a-t-il des **commissions/swaps** cachés sur Standard Cent (en principe non pour les
   commissions) ?

**Données & environnement :**
7. Quelle **profondeur de ticks réels** MT5 te donne pour EUR/USD (teste : Symboles →
   clic droit → Barres/Ticks) ? Cela fixe nos fenêtres de backtest.
8. Développes-tu sur ton **HP ZBook** (chemin d'installation MT5) ? VPS plus tard ?

**Capital & risque :**
9. Confirmes-tu les garde-fous **0,25 % / trade** et **1 % / jour**, ou veux-tu les ajuster
   (ta tolérance « modérée » autoriserait un cran au-dessus) ?
10. Combien d'heures par jour pourras-tu **superviser** la phase démo ?

---

### Prochaine action proposée
Ce rapport part à ChatGPT pour validation stratégique. Dès l'accord (et idéalement les
réponses aux questions critiques 2, 3, 7), j'implémente **v0.2** : squelette compilable,
auto-vérification des specs, `MarketAnalyzer`, en **mode analyse seule** — aucun ordre,
juste un journal « papier » pour commencer à mesurer un edge sans risquer les 100 $.

**Principe directeur :** un système qui sait quand trader — mais surtout quand **ne pas** trader.

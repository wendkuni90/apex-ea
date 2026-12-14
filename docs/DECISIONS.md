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

## 2026-12-04 — revue stratégique #5 (plan v0.2 révision 6)
10 corrections documentaires intégrées (aucune implémentation) :
- **Composante RR retirée du scoring** : avec un TP à R fixe, `rrBrut = InpTP_RR` est constant et ne
  discrimine pas ; 15 pts redistribués (Align 30 / Struct 25 / Pullback 20) ; **gate** `rrBrut ≥ InpMinRR`
  conservé, garanti par `InpTP_RR ≥ InpMinRR`. RR sur objectif de marché = **décision en attente**. · ✅
- **Invalidation fractale complétée** : cas **structure menacée** (`ABST_STRUCT_MENACEE`, mèche percée mais
  clôture refermée — jamais « intacte ») + miroir ; sélection du **swing le plus récent** ; **absence de
  fractale** (`ABST_STRUCT_ABSENTE`). · ✅
- **Alignement du volume ancré sur `volMin`** : `V = volMin + floor((volCand−volMin)/volStep)×volStep`
  (si `volCand ≥ volMin`) ; `volMaxGrid` pour un `volMax` non aligné ; tolérances flottantes ; revalidation
  MIN/MAX/STEP ; **recalcul obligatoire du risque** ; jamais forcé, jamais au-delà du budget. · ✅
- **Suppression du `NaN` financier** : `riskTotalAvailable` seul indicateur d'état ; aucun `NaN`/`Inf`
  comme montant ; CSV `riskTotalEst = NA` si indisponible ; aucun calcul aval ne le lit alors. · ✅
- **`barsRequis` corrigé** : chaîne volatilité **ATR→MM sommée** (`InpATR_Period + InpVol_ATR_MA_Period`) ;
  besoins réels par indicateur (ADX 2×p, RSI p+2…) et par TF ; buffers incomplets/invalides ⇒ 0 signal. · ✅
- **Tableau des indicateurs** (nom/TF/période/méthode/shift/barres) : EMA9/20/50, ADX, RSI, ATR, MM(ATR),
  fractales ; « à confirmer » pour les valeurs non décidées (pas de valeur inventée). · ✅
- **`room` défini avec le sens** : `room = d×(entry−swingRef)` ; `room ≤ 0 ⇒ 0` + abstention ; cohérent deux sens. · ✅
- **`Configuration::Validate` renforcé** : `InpSL_ATR_Mult>0`, `InpMaxSpreadPips>0`, `InpSlippageEstPips≥0`,
  `InpRiskPercentCap>0`, `InpExpectedLeverage>0`, finitude de tous les paramètres financiers,
  `ACCOUNT_EQUITY>0` & fini, spread/prix/budget/marge finis, `entry−SL>0`, faisabilité des ratios de rejet
  (`body+wick ≤ 1`). Calcul invalide ⇒ refus/abstention, jamais de valeur arbitraire. · ✅
- **Filtre de session clarifié** : heures serveur configurables, fuseau de référence = serveur, DST & offset
  **non présumés** ; tant que l'offset n'est pas vérifié, session **jamais** présentée comme filtrée
  (`offsetVerified=false` journalisé ; `ABST_SESSION_UNVERIFIED` si `InpRequireVerifiedSession`). · ✅
- Livrable : `PLAN-v0.2.md` **complet en révision 6** + tableau de traçabilité R5→R6 (§2) + changelog ;
  décisions arrêtées **conservées** ; déclaration explicite « aucune implémentation ». · ✅
- Plan `docs/PLAN-v0.2.md` **révision 6** — en attente d'une revue avant validation. **Statut : aucune autorisation de développement.**

## 2026-12-04 — revue stratégique #5 : **révision 6 acceptée** + précisions 6.1
- **Révision 6 acceptée sur le plan architectural.** Pas de nouvelle révision complète demandée.
- 3 précisions ciblées intégrées (ni stratégie, ni poids, ni formules, ni périmètre modifiés) :
  (a) **ATR M15** ajouté au tableau des indicateurs (réf. de `a_M15`) + intégré à `barsRequis(M15)` ;
  (b) **contrôles runtime ATR > 0** (ATR M15/M5/M1, MM(ATR) M1) avant tout usage en dénominateur/référence ⇒ `DATA_INVALIDE` ;
  (c) **heures de session interprétées en heure serveur, sans conversion** ; l'offset GMT = correspondance/vérification, jamais appliqué implicitement. · ✅
- Plan `docs/PLAN-v0.2.md` **révision 6.1**. **Prochaine étape = collecte des specs réelles Exness via MT5**,
  puis **autorisation explicite** avant toute implémentation. Contrainte absolue maintenue : **analyse seule, 0 ordre** (y compris Strategy Tester).

## 2026-12-04 — collecte des specs réelles Exness via MT5 (consultation seule, 0 ordre)
Compte Standard Cent connecté (serveur Exness-MT5Real21 ; **login non stocké dans le dépôt**, confidentiel). Relevé consigné dans
[`SPECS-EXNESS.md`](SPECS-EXNESS.md) :
- **Symbole réel = `EURUSDc`** (suffixe `c`) ; `InpSymbol` par défaut → `EURUSDc` (résolu dynamiquement). · ✅
- **Digits 5**, **contrat 1000 EUR**, **volumes 0.01 / 200 / 0.01**, **stopsLevel 0**, trade **Accès complet**. · ✅
- **Levier 1:100** confirmé ; **devise compte USC** ; mode marge **Hedge**. · ✅
- Spread **flottant** (~0,6 pip observé) ; swap long −5.8 / short 0 / triple mercredi. · ✅
- Sessions en **heure serveur** (Dim 22:05→, Lun–Jeu 24h, Ven →21:59) ; **offset GMT non présumé** (à vérifier). · ✅
- **À lire au runtime :** tick value, tick size, freeze level (absents de la fenêtre Spécification). · ⏳
- **Commission** non indiquée → maintenue `UNAVAILABLE` jusqu'à confirmation. · ⏳
- **Compte non approvisionné** (équité 0 USC) : OK en analyse seule. · ⏳

## 2026-12-04 — compléments de collecte (revue #5 bis) + confidentialité
- **Offset serveur ↔ UTC** : relevé simultané serveur MT5 **07:01** / Windows UTC **07:01:12** ⇒ **+00:00**
  **provisoire** (minute seulement) ⇒ `InpServerGmtOffsetHours=0`, **`offsetVerified=false`**, `sessionBasis=SERVER_RAW`.
  2e relevé **à la seconde près** + contrôle **DST** requis avant de valider. · ⏳
- **Commission = 0 documentée** pour Standard Cent (Exness réserve la commission aux comptes Zero/Raw Spread ;
  source : Centre d'aide Exness, 2026-12-04). **Non mesurée** ; coût total ≠ 0 (spread+swap). Config :
  `InpCommissionPerLotPerSide` **reste `-1` (UNAVAILABLE)** — pas de `0` codé en dur avant confirmation du compte. · ✅ (documenté)
- **Pas de démo Standard Cent** chez Exness (source : Centre d'aide Exness). **Décision : compte réel laissé à
  zéro, aucun dépôt.** Dimensionnement **basé sur l'équité réelle** (budget 0 ⇒ refus = comportement attendu) ;
  calculs du RiskManager **testés avec des équités fictives explicitement identifiées** (tests unitaires),
  **jamais** d'équité de référence injectée dans l'EA, **jamais** de volume min forcé. Un démo **Standard**
  (non-Cent) peut servir à observer le marché, sans reproduire les specs Cent. · ✅
- **Confidentialité :** le **numéro de compte complet n'est pas stocké** dans le dépôt (retiré de
  `SPECS-EXNESS.md`/`DECISIONS.md`). Il subsiste dans le message du commit `d58be0d` (historique **local**,
  jamais poussé — aucun remote) ; réécriture possible sur demande. · ✅

## 2026-12-04 — relevé runtime `APEX_ReadSpecs` (script de consultation, 0 ordre) : **collecte terminée**
Script MQL5 de lecture seule (`SymbolInfoInteger`/`SymbolInfoDouble`, aucune primitive d'ordre), journal Experts :
- **Tick size = 0.00001** ; **Tick value = 1.00 USC**/lot/tick (profit=loss=1.00) ; **Freeze level = 0**. · ✅
- **Trade mode = 4 (FULL)** ; **Exec = 2 (MARKET)** ; **Filling = 3 (FOK|IOC)** ; point 0.00001. · ✅
- Confirme digits 5, contrat 1000, volumes 0.01/200/0.01, stops level 0. · ✅
- **Offset serveur confirmé à la seconde** : MT5 **07:55:10** = UTC **07:55:10** ⇒ **UTC+00:00**,
  `InpServerGmtOffsetVerified=true` (saison en cours ; **DST à re-vérifier**). · ✅
- **Spread observé ~0,6 pip** (3 relevés, ~08:00 serveur/UTC) ; haut/bas jour (Bid) 1.08173/1.07975 ;
  relevés LDN/NY + fin de journée à compléter (observationnel). · ⏳
- **Les trois inconnues runtime sont levées.** La collecte des specs est **terminée** (hors spread continu + DST).

## 2026-12-04 — autorisation d'implémentation v0.2 + **Lot 0 livré** (analyse seule, 0 ordre)
**ChatGPT a accordé l'autorisation d'implémenter la v0.2** (réf. `PLAN-v0.2.md` §6.1), périmètre strict
**analyse seule**. Audit de cohérence + architecture d'implémentation présentés, puis **Lot 0 validé et livré** :
- **Garde-fous « 0 ordre »** : `tools/check_no_trading.{sh,ps1}` (scan statique, blacklist PLAN §12 +
  **liste blanche** `OrderCalcProfit`/`OrderCalcMargin`) + `tools/githooks/pre-commit` (activé via
  `core.hooksPath`, **testé end-to-end** : commit violant **refusé**, `HEAD` inchangé). · ✅
- **Code inerte** : `Types.mqh` (enums état/mode + `APEX_VERSION`), `Logger.mqh` (`CApexLogger`, utilitaire pur),
  `APEX.mq5` (squelette, `OnTick()` **vide**, aucune primitive d'exécution). · ✅
- **Correction documentaire** `barsRequis` dans `CONFIGURATION.md` → formules par TF (PLAN §5.4). · ✅
- **Vérifications 6/6** : scan propre ; violation détectée ; hook bloquant ; **compilation MetaEditor 0/0**
  (`metaeditor64 /compile`, EURUSDc/Exness-MT5Real21 ; `#property version` retiré → *warning 68* levé) ;
  **Strategy Tester 0 transaction** (EURUSDc M1, 26→30 nov. 2026 ; solde 10 000→10 000 USD ; journal = 3 lignes `APEX|INFO`). · ✅
- **Décisions complémentaires** (ChatGPT) : session par défaut **00h–24h** ; `start == end` ⇒ fenêtre complète ;
  commission **`-1` (UNAVAILABLE)** — **non câblées au Lot 0**, réservées aux lots SessionFilter/coûts. · ✅
- **Convention technique** : includes relatifs `"../../Include/APEX/…"` + mapping du dépôt dans MT5 par
  **jonctions** (`Experts/APEX`, `Include/APEX`) ; le dépôt reste la source unique. · ✅
- Commits : `4e9bcf7` (Lot 0) + `443b38c` (correctif 0/0). **Lot suivant (Lot 1 = Configuration + Validate)
  uniquement sur autorisation explicite.** · ✅

## 2026-12-04 — durcissement du dispositif « 0 ordre » (revue de sécurité, micro-lot)
Revue technique ChatGPT du garde-fou → lacune **T7** identifiée (le hook analysait le working-tree et non
l'index). Durcissement autorisé, **strictement limité au dispositif** (aucun fichier fonctionnel, aucun module) :
- **Scan de l'index git** (`--staged` : `git ls-files` + `git show :path`) = contenu réellement committé ;
  le hook l'utilise. Mode `--worktree` conservé par défaut (manuel/CI). · ✅
- **Couverture** : toutes les sources MQL5 de l'index sous `src/` (et `tests/` dès son introduction). · ✅
- **Casse harmonisée** (insensible) entre Shell et PowerShell. · ✅
- **`#include` renforcé** : `<…>`, absolus (`/…`, `X:\…`), antislash/slash hors projet **interdits** ;
  autorisés = nom simple ou chemin se terminant par `Include/APEX/<fichier>` (antislash normalisé). · ✅
- **Échec sécurisé** : `src/` absent ⇒ 2 ; aucune source ⇒ 1 ; hors dépôt `--staged` ⇒ 2 ; toute erreur de
  lecture/énumération ⇒ code ≠ 0 (jamais un succès). · ✅
- **Liste blanche inchangée** : `OrderCalcProfit`, `OrderCalcMargin`. · ✅
- Tests T1–T7 + antislash + absolus + staged-supprimé (capturé) + modifié-staged + non-staged + vide/absent +
  parité Shell/PS ; compilation **0/0**, **aucun fichier fonctionnel modifié**. · ✅
- **Limites résiduelles documentées** : scan textuel (pas d'AST) ⇒ obfuscation/dispatch dynamique non couverts ;
  `--no-verify` contourne le hook (limite git) ; `.ex5` binaire non scanné. Garantie primaire = revue de code. · ✅

## 2026-12-04 — Lot 0.1.1 : corrections complémentaires du garde-fou (revue ChatGPT)
Trois défauts bloquants signalés par ChatGPT, corrigés **strictement dans le dispositif** (aucun `.mq5/.mqh`,
aucun module ; liste blanche inchangée) :
- **Confinement RÉEL des `#include`** : résolution **relative au fichier** + normalisation lexicale `.`/`..`,
  puis appartenance **réelle** à `src/Include/APEX/` (fini le test de suffixe). Le cas « même suffixe, hors
  dossier » (`../../repertoire_externe/Include/APEX/Types.mqh`) et l'échappement au-dessus de la racine sont
  **refusés** ; en `--staged`, la cible résolue doit exister dans l'index. · ✅
- **Interprète cohérent** : décision = **bash explicite** (plutôt que POSIX) ; `#!/usr/bin/env bash`, le hook
  invoque `bash` avec **garde fail-closed** si bash absent (SH-2 vérifié). Même interprète tests ↔ hook. · ✅
- **Fail-closed sur lecture** : codes retour `grep`/`git` vérifiés (`grep ≥2` ⇒ échec), source illisible ⇒ 2,
  en **bash et PowerShell** (bug PS corrigé : `Write-Error` sous `Stop` sortait en 1 ⇒ remplacé par stderr
  direct + `exit 2`). · ✅
- Extensions `.MQH/.MQ5` **insensibles à la casse** ; **espaces** gérés ; **tab/newline** et **liens symboliques**
  (worktree `-type l` / index `120000`) **refusés**. · ✅
- **Tests** : 21/21 en **parité bash↔PowerShell** (T1–T7, INC-TRAV-1/2/3, INC-SYM, READ-1/2, PATH-1, EXT-1,
  SRC/IDX/OPT) + HOOK-1/2 + SH-1/2 ; compilation MetaEditor **0/0**, `src/` **intact** (`git diff -- src/` vide). · ✅
- **Non-inviolabilité assumée** : `--no-verify` et un `core.hooksPath` non configuré contournent le hook (limites
  git documentées) ; le scan reste une **défense en profondeur**, pas une preuve formelle. · ✅

## 2026-12-04 — Lot 0.1.2 : corrections complémentaires du garde-fou (revue ChatGPT)
Quatre corrections, **strictement dans le dispositif** (aucun `.mq5/.mqh`, aucun module ; liste blanche inchangée) :
- **`find` contrôlé (bash)** : sortie NUL en fichier + **code retour vérifié** ; énumération partielle/KO ⇒ **2**. · ✅
- **`lexnorm()` littéral** : `read -ra` au lieu de `for seg in $p` ⇒ plus d'expansion `*`/`?`/`[]`. Politique
  **identique** bash/PowerShell (caractères spéciaux traités comme littéraux dans les chemins). · ✅
- **TAB/LF/CR** : énumération **NUL-terminée partout** (git `ls-files -s -z` ; PowerShell lit la sortie brute via
  `System.Diagnostics.Process` pour ne pas se fier à un découpage ligne) ; rejet **avant** filtrage. Constat : git
  **refuse** ces noms à l'entrée de l'index (`update-index` « Ignoring path », `read-tree` « invalid path »), donc
  l'état « staged avec TAB/NEWLINE » est **inatteignable** ; la garde `bad_name`/`Bad-Name` reste une défense en
  profondeur (rejet vérifié unitairement des deux côtés). · ✅
- **Cohérence scanner exécuté ↔ committé** : le hook lance le scanner du working tree mais committe l'index ;
  il **refuse** désormais si l'un des 3 fichiers de sécurité diffère entre index et working tree
  (`git diff --quiet`) ou est absent de l'index ⇒ le scanner validant est **nécessairement** celui committé.
  HOOK-3 (modifié+staged, WT identique ⇒ autorisé) / HOOK-4/6 (WT≠index ⇒ refusé) / HOOK-5 (source interdite ⇒
  refusé). Limite assumée : un hook **modifié localement** ou `--no-verify` restent hors de portée (git). · ✅
- **Non-régression** : batterie 0.1/0.1.1 rejouée (21/21, parité) ; compilation **0/0** ; `src/` intact. · ✅

## 2026-12-04 — Lot 0.1.3 : parser staged PowerShell fail-closed (revue ChatGPT)
Correction unique, périmètre **`tools/check_no_trading.ps1`** (+ journaux) :
- Le `continue` sur enregistrement `git ls-files -s -z` mal formé **ignorait silencieusement** l'entrée — non
  acceptable pour un scanner fail-closed. Désormais : TAB absent, métadonnées incomplètes, mode/sha/stage
  invalides ⇒ **`Fail-Op` (code 2)** ; validation structurelle **complète** avant extraction du mode ; aucun
  enregistrement inattendu n'est ignoré. · ✅
- Tests sur le **bloc de parsing réel** : sans TAB / méta incomplète / mode invalide / stage invalide ⇒ 2 ;
  enregistrement normal ⇒ traverse (pas de faux « malformé ») ; index vide ⇒ 1. · ✅
- Non-régression bash+PowerShell **21/21 en parité** (dont staged) + cas 0.1.2 ; compilation **0/0** ; `src/`
  intact ; liste blanche inchangée. · ✅

## 2026-12-04 — Lot 0.1.4 : parser PowerShell, tolérance stricte du NUL terminal (revue ChatGPT)
Dernier cas fermé, périmètre **`tools/check_no_trading.ps1`** (+ journaux) :
- Un `continue` tolérait **tout** enregistrement vide du flux `-z`. Désormais, boucle **indexée** : seul le
  **dernier** élément vide (terminateur NUL final, ou unique élément d'un index vide) est accepté ; un vide
  **initial ou intermédiaire** (NUL en trop) ⇒ **`Fail-Op` / code 2**. Distinction nette entre « sortie git
  réellement vide » (index sans entrée) et « flux contenant des enregistrements ». · ✅
- Tests (bloc réel) : flux vide (0 item, refus 1 ensuite), valide + NUL final (accepté), double NUL (2),
  NUL initial (2), NUL seul (2) ; non-régression 0.1.3 + batterie 21/21 parité + 0.1.2 ; compil **0/0** ;
  `src/` intact ; liste blanche inchangée. · ✅

## 2026-12-04 — Lot 0.1.5 : parité structurelle du parser Bash (revue ChatGPT)
Dernière correction avant validation globale du garde-fou, périmètre **`tools/check_no_trading.sh`** (+ tests,
journaux) : le parser staged bash reçoit la **validation structurelle équivalente** à PowerShell — TAB
obligatoire, métadonnées complètes (mode octal 6 chiffres / sha 40|64 hex / stage 0-3), vide
intermédiaire/initial ⇒ code 2, NUL terminal toléré, noms TAB/LF/CR refusés. Tests via **stub `git`** (flux
fabriqués) : noTAB/méta/mode/sha/stage ⇒ 2 ; normal ⇒ 0 ; vide ⇒ 1 ; NUL initial/intermédiaire ⇒ 2 ; NUL
terminal ⇒ 0. **Parité bash↔PowerShell en mode staged confirmée.** Non-régression 21/21 + 0.1.2 + parsers PS ;
compil **0/0** ; `src/` intact ; liste blanche inchangée. · ✅

## 2026-12-04 — Lot 1 : module de configuration & `Validate` (autorisé par ChatGPT)
Périmètre **strict** : configuration + validation ; aucun autre module ; **0 ordre**, aucune primitive
d'exécution ; liste blanche inchangée. Commit **local** sur `main`, **non poussé**.
- **Surface de configuration centralisée** dans `src/Include/APEX/Configuration.mqh` : **tous** les `input`
  (y compris `InpMode`/`InpTradingEnabled` déplacés depuis `APEX.mq5`), conformes à `docs/CONFIGURATION.md`. · ✅
- **Instantané `SApexConfig` + `Load`** : les lots suivants liront la config via un **snapshot validé**
  (jamais en relisant les `input` dispersées) ; `Load` contrôle la **finitude** (`MathIsValidNumber`) de
  toute valeur numérique (exposée via `CheckFinite`, testable). · ✅
- **`Validate` = fonction pure** sur le snapshot ⇒ `ST_READY` / `ST_BLOCKED_CONFIG`, implémentant **exactement**
  les règles PLAN §5.1 (dont **Σpoids = 100** ±1e-6 sur 5 composantes, **`InpTP_RR ≥ InpMinRR`**,
  **`corps+mèche ≤ 1`**, `InpADX_RefHigh > InpADX_TrendMin`, bornes & ordres des périodes/seuils). · ✅
- **`OnInit`** : `Load`→`Validate` ; config invalide ⇒ `INIT_PARAMETERS_INCORRECT` (refus explicite,
  journalisé) ; `OnTick` reste inerte. · ✅
- **Heures de session `0/0`** : placeholder = **fenêtre complète** (décision `start==end`) ; **non validées**
  au Lot 1 (filtre de session = Lot 5, aucune règle §5.1). · ⏳ à confirmer au Lot 5
- **Preuves** : compil **0/0** ; scan « 0 ordre » propre (bash+PowerShell, worktree+staged) ; hook bloquant ;
  **40/40** tests `Validate`/`CheckFinite` via Strategy Tester (calculs mathématiques), harnais **hors dépôt**. · ✅

## 2026-12-05 — Lot 1 : corrections de revue ChatGPT
Revue du commit `70ff83f` : conforme au périmètre ; deux durcissements de `Validate` demandés (périmètre
inchangé, 0 ordre, scanner & valeurs par défaut inchangés).
- **Poids de scoring bornés individuellement** : chaque `InpW_* ≥ 0` (contribution maximale d'une
  composante), en plus de `Σ = 100`. · justification : la seule somme n'empêche pas un poids négatif
  compensé ⇒ désormais refusé. · ✅
- **Mode analyse seule strict** : `InpMode == MODE_ANALYSE_SEULE` **et** `InpTradingEnabled == false`
  deviennent des **règles bloquantes** (`ST_BLOCKED_CONFIG`), plus de simple avertissement dans `OnInit`.
  · justification : invariant v0.2 « 0 ordre » non négociable. · ✅
- **Tests 45/45** (3 cas mode/trading + 1 poids négatif compensé ⇒ bloqués ; 1 poids nul compensé ⇒
  `ST_READY`). · ✅

## 2026-12-05 — Lot 2 : SpecGuard + Validate (autorisé par ChatGPT)
Périmètre **strict** : SpecGuard + intégration + tests ; 0 ordre ; scanner & valeurs par défaut inchangés ;
aucun autre module. Commit **local** sur `main`, **non poussé**.
- **Lecture 100 % dynamique** des specs symbole/compte (`SymbolInfo*`/`AccountInfo*`), **jamais** de valeur
  codée en dur ; `pip` et `volMaxGrid` **calculés** à partir des lectures (PLAN §5.2/5.3). · ✅
- **`Validate` pur sur structs** (`SymbolSpecs`/`AccountSpecs`, PLAN §11) ⇒ `ST_READY`/`ST_BLOCKED_SPECS` :
  symbole exact, prix/volumes/contrat `> 0`, `volMin ≤ volMax`, `volMaxGrid ≥ volMin`, **`TRADE_MODE==FULL`**,
  exec mode connu, remplissage `≠ 0`, **levier == attendu**, **équité finie & > 0**, devise lisible. · ✅
- **Résolution du symbole** : d'abord via `SymbolExist` (commit `a69f107`), **puis revert au littéral §5.2**
  (`SymbolSelect` échec ⇒ `BLOCKED_SPECS`) après revue — voir l'entrée 2026-12-06. · ✅
- **Commission inchangée** : `-1` = UNAVAILABLE, jamais 0 ; SpecGuard ne touche pas aux coûts. · ✅
- **Équité réelle 0** ⇒ `BLOCKED_SPECS` au runtime sur le compte réel non approvisionné : **comportement
  attendu** (dimensionnement impossible sans équité ; tests à équités fictives). · ✅
- **Tests 31/31** : 30 logique pure (`Validate` + `VolMaxGrid`) + 1 **intégration** (lecture réelle EURUSDc
  via Strategy Tester ⇒ `ST_READY` ; specs lues conformes à SPECS-EXNESS). · ✅

## 2026-12-06 — Lot 2 : corrections de revue ChatGPT
Revue du commit `a69f107` : positive ; corrections ciblées (périmètre Lot 2 inchangé, 0 ordre, scanner &
valeurs par défaut inchangés).
- **Finitude stricte dans `Validate`** : `MathIsValidNumber()` ajouté sur point/tickSize/tickValue/
  contractSize/volMin/volMax/volStep/volMaxGrid. · justification : `value > 0` seul ne rejette pas `+inf`. · ✅
- **`ReadAccountSpecs` durci** : `ResetLastError()` + `GetLastError()` ⇒ une lecture en échec n'est plus
  présumée valide ; les valeurs restent contrôlées par `Validate` avant tout usage. · ✅
- **`marginMode`** : lu & **journalisé**, **non bloquant** — le PLAN n'impose aucune contrainte dessus ;
  aucune contrainte stratégique ajoutée (conforme à la demande). · ✅
- **Résolution du symbole — retour au littéral §5.2** : `SymbolSelect` échec ⇒ `BLOCKED_SPECS`. · justification :
  la preuve testeur montre que l'échec de `SymbolSelect` (mode « calculs mathématiques », err 4305) coïncide
  avec l'échec de **toutes** les lectures `SymbolInfo*` (err 4301) ⇒ le scénario « select échoue mais lectures
  OK » **n'existe pas** ; en environnement valide (live, testeur barres/ticks) `SymbolSelect` réussit. L'adaptation
  `SymbolExist` du Lot 2 initial n'était pas justifiée ⇒ **revert**. · ✅
- **Tests 41/41** (8 cas `+inf` + `equite_+inf` + `VMG_fini` + preuve 2 modèles + intégration `ST_READY`). · ✅

## 2026-12-06 — Lot 2 : correction finale de revue ChatGPT
Revue du commit `5053a75` : correction ciblée, rien d'autre modifié.
- **`pip` fini et > 0 exigé dans `Validate`** (`MathIsValidNumber`) ⇒ sinon `BLOCKED_SPECS`. · justification :
  `pip` dérive de `point × facteur` et sert aux conversions pips↔points ; une valeur non finie ne doit jamais
  passer. Tests `pip_+inf` / `pip_NaN` / `pip<=0`. · ✅
- **Modèle « calculs mathématiques » ⇒ `BLOCKED_SPECS` est le résultat attendu** (symbole non chargé :
  `SymbolSelect` 4305 et `SymbolInfo*` 4301). Le harnais sépare désormais **scénario 1 barres/ticks**
  (positif, `ST_READY`, 45/45) et **scénario 2 calculs mathématiques** (preuve négative, `ST_BLOCKED_SPECS`
  compté comme réussite, 2/2) ; libellé de preuve rendu conditionnel au résultat réel de la lecture. · ✅

## 2026-12-06 — Garde-fou « 0 ordre » : parité de la règle `Order*()` (option A, ChatGPT)
- **Règle alignée** dans bash et PowerShell : seuls les **appels** `\bOrder…\s*(` hors liste blanche sont
  refusés. · justification : `OrderCalcProfit`/`OrderCalcMargin` (liste blanche, PLAN §8) exigent les enums
  `ENUM_ORDER_TYPE`/`ORDER_TYPE_BUY`/`ORDER_TYPE_SELL`, refusés à tort par le seul PowerShell ; le hook (bash)
  ne voyait pas ce désaccord. Interdit de contourner dans le code (pas d'entiers à la place des enums). · ✅
- **Inchangés** : liste blanche, liste noire, `#include`/`#import`, fail-closed, cohérence index/working tree. · ✅
- **Preuve** : banc de parité 28/28 (worktree + staged + hook réel) ; 19/28 avant correctif. Commit **distinct**
  du Lot 3. · ✅

## 2026-12-06 — Lot 3 : RiskManager (autorisé par ChatGPT) + arbitrages
- **RiskManager = PLAN §8.0–§8.4 littéral** ; équité/marge libre **injectées** (exploitation : `APEX.mq5`
  transmettra `ACCOUNT_EQUITY`/`ACCOUNT_MARGIN_FREE` — câblage au lot du signal) ; tests à équités **fictives**. · ✅
- **`InpLotCapManual`** : **non intégré** au dimensionnement ; §8.1 reste la référence (arbitrage ChatGPT). · ✅
- **Cohérence SL/TP** : SL côté gain ou TP côté perte ⇒ `REFUS_CALC_INVALIDE` (interprétation §8.0 + principe §4
  confirmée). · ✅
- **`stopsLevel` / `REFUS_INVALID_STOPS_DISTANCE`** : réservé au SignalEngine (Lot 5, §7.5) ; code déclaré, non
  émis par le RiskManager. · ✅
- **`InpEnforceTotalRiskBudget=true`** ⇒ `REFUS_RISQUE` si total estimé > budget (CONFIGURATION.md) ; défaut
  `false` = flag seul. · ✅
- **Défense en profondeur** : préconditions et paramètres critiques re-vérifiés dans le RiskManager. · ✅
- **Commission** : convention vérifiée — CONFIGURATION.md (« **< 0 = indisponible** »), PLAN §5.1 et §8.2
  (`< 0`) ⇒ **toute** valeur négative finie = `UNAVAILABLE` (pas seulement `-1`) ; aucun refus ajouté (ce serait
  modifier la convention) ; non finie ⇒ refus. Tests `-1`, `-2` ⇒ `UNAVAILABLE`/`NA` ; `-Inf` ⇒ refus. · ✅
- **Observation testeur** : en dépôt USC, `OrderCalcProfit` applique `TICK_VALUE_LOSS = 1,02` et arrondit au
  centime ; en dépôt USD, l'arrondi au cent sous-estime le risque à `volMin` ⇒ tests du risque en **USC**. · ℹ️

## 2026-12-07 — Lot 4 : MarketAnalyzer (autorisé par ChatGPT) + arbitrages Q1–Q6
- **Q1 désaccord M15/M5** : désaccord ⇔ au moins un TF aligné et alignements différents ; deux TF neutres ⇒ pas
  de désaccord (LATERAL possible). Conséquence littérale : même alignement mais ADX < TrendMin ⇒ LATERAL possible. · ✅
- **Q2 canal** : §6 prévaut — `EMA20_M5[i]`, `w` constant sur `ATR_M5[1]`, `i ∈ [1,N]`. · ✅
- **Q3 historique** : `Bars(M5) ≥ reqEMA(Mid) + N` ⇒ sinon `DATA_INSUFFISANTE` ; formules §5.4 inchangées ;
  copie incomplète ⇒ `DATA_INVALIDE` (§5.4). · ✅
- **Q4 TF** : valeurs du snapshot (`InpTF_*`), sans nouvelle validation ; combinaisons non standard non validées. · ✅
- **Q5** : pas de module `MarketData` ; seuls les handles du §6 (aucun handle du Lot 5). · ✅
- **Q6 (a)** : branchement minimal `APEX.mq5` (init / classification + journal / libération). · ✅
- **ATR — contradiction §5.6 / §6 résolue (revue ChatGPT du Lot 4)** : le tableau §5.6 indique « Wilder », le §6
  nomme le handle `iATR`. **Décision : `iATR` conservé (§6 prévaut).** Dans MT5, `iATR` est une **SMA du true
  range** (non lissée à la Wilder) : confirmé par recalcul indépendant sur 2 754 bougies M1 (écart relatif
  ≤ 3e-13). Périodes, formules et seuils inchangés ; s'applique aussi à l'ATR des lots suivants. · ✅
- **ADX** : `iADXWilder` conservé (« Wilder », §5.6), confirmé par ChatGPT. · ✅
- **Corrections de revue (C1–C3)** : la détection de nouvelle bougie ne dépend plus des handles (fournisseur et
  symbole suffisent) ⇒ après un échec d'initialisation, chaque bougie est journalisée `DATA_INVALIDE`, structure
  et volatilité `NA` (l'échec n'est plus silencieux) ; copies d'une valeur et de l'heure acceptées seulement si
  nombre copié **et** taille du tableau = 1. · ✅
- **Données invalides** : `MarketState.data ≠ DATA_OK` ⇒ structure/volatilité non calculées, valeurs de repli
  `TRANSITION`/`EXTREME` (jamais exploitables), journal `NA`. · ✅
- **Lot 4 validé, poussé et clos** (`0af42d8`). · ✅

## 2026-12-07 — Lot 5 : SessionFilter (autorisé par ChatGPT) + arbitrages
- **A1(b) périmètre** : Lot 5 = **SessionFilter uniquement** ; SignalEngine (A3, A4, A5, A8, A10) reporté à une
  proposition distincte ; RiskManager hors périmètre (A2) ; journal seul, aucun CSV (A9) ; aucune modification de
  `APEX_VERSION` ni des composants gelés (A11). · ✅
- **S1 heure de session** : `tDecision` = horodatage d'**ouverture** de la bougie courante `[0]` du TF d'entrée,
  `CopyTime(symbol, tfEntry, 0, 1)` — **pas** l'heure d'arrivée du tick. `MarketState.barTime` (bougie `[1]`, la
  dernière clôturée) n'est pas l'heure de décision. Contrôles : `barTime > 0`, copie = 1, taille = 1,
  `tDecision > 0`, `tDecision > barTime`, `TimeToStruct` réussi, heure ∈ [0,23]. Contrat **non adaptable**. · ✅
- **U4 (contrôle isolé, sonde hors dépôt, Model 2)** : 4 306 bougies, `tDecision` = successeur réel de `barTime`
  dans 100 % des cas (week-end `27/11 21:58 → 29/11 22:05` et pauses quotidiennes `→ 22:05` compris) ; 34 ticks
  arrivés 30 s après l'ouverture de la bougie (heure inchangée) ; deux exécutions identiques ; 0 transaction.
  **Limite documentée : validé en Model 2 uniquement.** · ✅
- **A7 base** : aucune conversion par l'offset ⇒ `sessionBasis = SERVER_RAW` dans tous les cas (même offset
  vérifié) ; `SERVER_VERIFIED` non retenu. · ✅
- **A6 / S2 heures invalides** : contrôle 0–23 dans `SessionFilter.Init` (Lot 1 inchangé) ; échec ⇒ `INIT_SUCCEEDED`
  conservé, état d'erreur explicite à chaque bougie, **jamais `DANS_FENETRE`**. · ✅
- **U2 `SESS_NON_INITIALISE`** (`DATA_INVALIDE`) : `Evaluate` sans `Init` ; `m_initCalled = true` dès l'appel
  d'`Init`, même en échec. · ✅
- **Priorité stricte** : non initialisé → heures invalides → horloge/symbole absent → heure illisible →
  offset non vérifié exigé → fenêtre. Tous les champs de `SessionState` réinitialisés à chaque appel. · ✅
- **S3** : le MarketAnalyzer n'est pas filtré par la session (comportement du Lot 4 inchangé). **S4** : une ligne
  par nouvelle bougie M1. **S5** : heure illisible ⇒ `DATA_INVALIDE` + motif. **U3** : INFO pour les abstentions
  attendues (`HORS_FENETRE`, `NON_VERIFIEE`), WARN pour les erreurs. · ✅
- **S6 / U5 période d'intégration** : `FromDate=2026.11.26`, `ToDate=2026.12.02` (borne de fin **exclue**, constaté)
  ⇒ couvre le 01/12/2026. · ✅
- **Point de test** : conversion de l'heure via une méthode protégée `ToStruct` (production = `TimeToStruct`) pour
  tester le contrôle « heure ∈ [0,23] », inatteignable avec `TimeToStruct` réel ; sans effet sur le contrat. · ℹ️

## 2026-12-11 — Lot 6 : SignalEngine + scoring (autorisé par ChatGPT)
- **Contrat** : `APEX_Lot6_Contrat_v3.5r4.md` **approuvé**, SHA-256
  `55b0460340457225f9092d375ff24956d1c17d8a81121436a2d9cd12a6a152df` (archive hors dépôt, copie vérifiée avant et
  après). Référence Python v4 et contrat r3 inchangés. Prérequis P0a–P0c réussis (ligne de base `141f745` :
  compilation 0/0, 104/104, 198/198, 50/50, journal identique). · ✅
- **A-14** : `APEX.mq5` modifié dans les cinq blocs seulement ; exactement deux lignes existantes modifiées
  (l.15 et l.51). · ✅
- **Dette documentaire r4-A3** : le cartouche d'`APEX.mq5` (lignes de commentaire 3 et 7 à 12) décrit encore le
  Lot 5 ; périmètre A-14 strict ⇒ **non modifié**. Correction soumise à une décision distincte. · ℹ️
- **Anomalie connue `APEX_VERSION`** : `Types.mqh:12` vaut toujours `"0.2.0-lot2"` et apparaît dans le message de
  démarrage ; `Types.mqh` est interdit au Lot 6 ⇒ **conservé tel quel**. · ℹ️
- **Notes d'interprétation (implémentation, sans changement de règle)** :
  - champ ajouté `SignalResult.calcCauses` : le journal exige `calc=` alors que `LogResult` ne reçoit que le résultat
    (**écart d'interface** déclaré par rapport à « interface inchangée depuis r3 ») ;
  - méthode publique pure `Numerators(...)`, utilisée par `Evaluate` et par le harnais (N1–N7) ;
  - sous-scores, composantes et score indisponibles stockés en NaN et journalisés `NA` ; la décision repose sur les
    indicateurs de disponibilité ;
  - motifs ASCII sans accents, identiques à la référence Python ; « distance nulle » et « SL cote gain » distincts
    (la référence Python, plus générique, n'atteint ce cas dans aucune fixture) ; causes défensives ajoutées
    « sous-score non calculable » et « score non fini » ;
  - motif 7b : première défaillance dans l'ordre delta, denAlignM15, denAlignM5, denSwing ;
  - `Evaluate` recontrôle `denAdx` et `minDist` (mêmes formules qu'`Init`) ; avertissement « Bars indisponible »
    émis par `LogConfig` (pas de journal dans `Init`) ;
  - nombres journalisés au format `%.17g`. · ℹ️
- **Vérification** : harnais hors dépôt 256/256 (U1–U20, journal), deux exécutions identiques ; comparaison U19/U20
  à la référence gelée : 882 valeurs, 0 écart ; verdict FTZ/DAZ du harnais `off/off`, cohérent (U18d, U20g) ;
  intégration I1–I7 (période 26/11→02/12/2026, 5 745 bougies) : 0 transaction, non-régression « Marche »/« Session »,
  session 8–17 et offset non vérifié conformes, `scoreMin` 0/100 ne modifie que EMIS/ABST_SCORE ; tests R : RSI de
  Wilder contre `iRSI` (écart max 3.6e-14), fractales et états, 2 440 recalculs sans écart. · ✅
- *(état au commit `3a5c1c5`, levé depuis)* U18 ouvert ⇒ applicabilité d'U19c7+ non statuée ⇒ Lot 6 non
  validable à ce stade. · ℹ️

## 2026-12-11 — Lot 6 : clôture et validation
- **Amendement r4a** (documentaire, approuvé par Eliel) : contrat `APEX_Lot6_Contrat_v3.5r4a.md`, SHA-256
  `705531af3fcacc07077ee58b90cefee1d7f506fbae8e88f3740953326bda74ed` (archive hors dépôt). Il **ratifie** le champ
  `SignalResult.calcCauses`, la signature de `Numerators(...)`, la table des 19 codes pour `calc=`, les motifs ASCII
  et les causes « sous-score non calculable » / « score non fini ». Les notes d'interprétation ci-dessus ne sont
  plus des écarts. · ✅
- **U18 SATISFAIT** (EA autonome, build 6380) : FTZ off, DAZ off, cohérent (S5A-R16) ⇒ C-U19c7 **applicable**,
  U19c7+ **satisfait**. Les clauses liées au build (§13.3, §14.4-3) n'imposent pas de rejouer le reste. · ✅
- **Déterminisme des tests R** : deux exécutions en build 6380 identiques octet pour octet (et identiques à
  l'exécution archivée en 6230). · ✅
- **Arbitrage du §15** (Eliel) : la liste « fonctions MT5 utilisées », à laquelle renvoie le critère §14.4-6,
  recense les fonctions d'accès au marché, au terminal et aux opérations (plus `MathIsValidNumber`, H3). Les
  utilitaires de langage et le calcul pur (tableaux, chaînes, objets du programme, `MathAbs/Max/Min`) n'en
  relèvent pas. Contrat inchangé. · ✅
- **Lot 6 VALIDÉ** (Eliel, 2026-12-11) : 8 critères du §14.4 sur 8 ; preuves archivées hors dépôt avec leurs
  empreintes SHA-256. · ✅

## 2026-12-11 — Lot 7 : ExecutionEngine papier + PerformanceTracker (autorisé par Eliel)
- **Contrat** : `APEX_Lot7_Contrat_v5.1` **approuvé** par Eliel (SHA-256
  `1947464b5817f183fb38140b461ad816baf18df67c3cb0bf0fcf776e1b409896`), modifié par le **delta v5.2b** (SHA-256
  `ce70edb103edcbfddfb3869e611f7bf93ba20c687474047e918786661d55a5ae`) puis par le **delta v5.3** (SHA-256
  `f40823c46689104da015fb474ab9478c8b23e4ed362c2b7f7f2feb55911565d4`), tous deux approuvés par Eliel ; archives hors
  dépôt. Implémentation autorisée par Eliel le 2026-12-11. · ✅
- **Arbitrages du contrat (tous décidés)** : A1 compte (`ACCOUNT_EQUITY`, `ACCOUNT_MARGIN_FREE`) lu une fois par signal
  émis, juste avant `Size`, via un fournisseur injecté, aucune valeur de remplacement ; A2 `Size` seulement si
  `SIG_EMIS` et compte lisible ; A3 `RiskRequest = {direction, bid, ask, sl, tp}` du `SignalResult`, aucune nouvelle
  cotation ; A4 un enregistrement papier par `Run` ; A5 CSV minimal du PLAN §10 ; A6 tracker = compteurs, aucun P&L ;
  A7 `ST_SUSPENDED` hors périmètre ; A8 une ligne par évaluation ; A9 environnement Tester figé (manifeste), devise
  lue ; A10 liste exhaustive des fonctions MT5 (§11) ; A11 table de correspondance des noms, PLAN non modifié. · ✅
- **B1–B13** : noms `apex_specs_/apex_paper_AAAAMMJJ_HHMMSS[_NNN].csv`, jamais d'écrasement d'un fichier existant
  connu (B1) ; un fichier par exécution (B2) ; compte illisible = étape `COMPTE_ILLISIBLE`, `REFUS_CALC_INVALIDE`
  code de compatibilité seulement (B3) ; colonnes 45-59 `NA` si non accepté (B4) ; pas de ligne de journal par
  évaluation (B5) ; scanner et hook gelés + inventaire natif hors dépôt (B6) ; recalcul indépendant sans tolérance
  (B7) ; `Process` dans `ExecutionEngine` (B8) ; `equityInit` jamais valeur de remplacement (B9) ; `setupCount`
  seulement pour `SIG_EMIS` (B10) ; **59 colonnes** figées (B11) ; ANSI code de page 1252, contenu ASCII imprimable
  (B12) ; seuls les textes l.15 et l.56 d'`APEX.mq5` passent à « Lot 7 » (B13). · ✅
- **N1** : l'invariant « aucune valeur non finie » porte sur les sorties du Lot 7 ; les lignes `Risk |` du module gelé
  n'en relèvent pas. **E2** : **précondition opérationnelle — une seule instance APEX par bac à sable de données
  MT5** ; aucune exclusion atomique entre instances n'est revendiquée (`FileIsExist` puis `FileOpen` n'en fournit
  pas). **E3** : `serverStamp = TimeCurrent()` lu une fois (dernière heure serveur connue ; simulée en Tester), sert
  seulement à nommer les fichiers. **E4** : fournisseur de fichier absent = échec propre et indépendant. · ✅
- **Écart de nommage B1 au PLAN §10** : le PLAN nomme un fichier papier unique ; le Lot 7 produit
  `apex_specs_…` et `apex_paper_…` horodatés avec suffixe. PLAN **non modifié** (A11). · ℹ️
- **Dettes conservées** : `ST_SUSPENDED` hors périmètre (A7) ; cartouche d'`APEX.mq5` (dette r4-A3, seules les lignes
  l.15 et l.56 changent, B13) ; **anomalie `APEX_VERSION`** (`Types.mqh` vaut toujours `"0.2.0-lot2"`, recopiée telle
  quelle dans `META;apexVersion`). Chacune relève d'une décision distincte. · ℹ️
- **Arrêt R5 et delta v5.2b** : U19 a réfuté la prémisse P3 au sens binaire : `NormalizeDouble` (build 6380) renvoie
  pour 129 des 60 000 valeurs de la grille EURUSDc (et voisins) un double à 1 ulp du plus proche, avec le même
  arrondi décimal ; sur des pas construits hors manifeste, 48 chaînes sur 12 000 donnent un arrondi décimal différent.
  P1 tient (12 000 chaînes identiques hors V). Le delta v5.2b (recommandé par ChatGPT, approuvé par Eliel) redéfinit
  P3 au sens **décimal** sur un domaine normatif borné (grille du manifeste, voisins ±1 ulp, chaînes aux paramètres du
  manifeste), référence Python indépendante (`Decimal` exact, `ROUND_HALF_UP`, précision 200, exceptions piégées),
  +0/−0 égaux, P1 conservée bit pour bit hors V (V de MT5 propagé en aval) ; aucun code modifié. · ✅
- **2e arrêt R5 et delta v5.3** : le Strategy Tester (build 6380, agent local) **vide `MQL5\Files` de l'agent au début
  de chaque essai** (constaté avec un fichier témoin) ; la clause I5 « le second lancement prend le suffixe `_001` » était
  donc irréalisable. Ce n'est pas un écrasement par l'EA : le suffixage reste prouvé par U17 (fichier préexistant dans le
  même essai). Le delta v5.3 (recommandé par ChatGPT, approuvé par Eliel) redéfinit I5 (fichiers `apex_paper` et
  `apex_specs` identiques octet pour octet, `paperFile` compris, `serverStamp`, journal et ligne `Perf` identiques,
  0 ordre) et ajoute la limite (11). Il redéfinit aussi la **porte 12** d'I2 : au lieu de « `offsetVerified=false`
  partout », la valeur propagée doit égaler la configuration effective et être cohérente avec les relevés de l'offset
  du 2026-12-04 (MT5 07:55:10 = UTC 07:55:10) ; `offsetVerified` est la recopie de l'input, pas une mesure ; I2 ne prouve
  pas l'offset pendant la période de marché simulée ; réserve DST maintenue. · ✅
- **Limites acceptées (contrat §16)** : (1) recherche de nom non atomique (précondition E2) ; (2) échec de `FileClose`
  non observable (intégrité prouvée hors ligne) ; (3) marge non recalculée indépendamment ; (4) injection d'erreur
  impossible sur le fournisseur de compte réel ; (5) lignes `Risk |` du module gelé hors N1 ; (6) en Tester
  mono-symbole, `serverStamp` vient d'`EURUSDc` ; (7) O1 : justesse d'`OrderCalcProfit`/`OrderCalcMargin` non
  vérifiable rigoureusement (niveau 2 indicatif) ; (8) niveau 1 fondé sur P1-P3, vérifiées par U19-U21 sur
  échantillon ; (9) aller-retour de sérialisation des valeurs réelles non prouvé individuellement (P2 iii) ;
  (10) P3 vérifiée sur le domaine normatif seulement ; un changement de pas de volume exige de refaire U19 ;
  (11) le Strategy Tester vide le bac à sable de l'agent à chaque essai : le suffixe `_001` entre deux essais n'est pas
  vérifiable dans cet environnement (couvert par U17). · ℹ️
- **Vérification** (scripts et harnais hors dépôt archivés avec SHA-256 **avant** chaque série d'essais) :
  compilation 0/0 ; harnais hors dépôt **129/129** (U1–U21), exécutions identiques octet pour octet ; U19 selon v5.2b :
  P1 sur 12 000 chaînes, P3 décimale sur 60 000 valeurs de grille et voisins et 151 chaînes normatives, 0 écart
  (129 écarts binaires d'1 ulp et 48 écarts décimaux de type (b) hors domaine archivés) ; U21 : 2 émissions d'I4a,
  P1 bit pour bit, V décimalement égal ; intégration 26/11→02/12/2026 (12 essais) : **0 transaction, 0 ordre**,
  journaux identiques au Lot 6, paper ↔ journal 0 écart (8 × 5 745 lignes), annexe A 0 écart, niveau 1 réussi
  (2 émissions), niveau 2 indicatif (O1), specs conformes, I5 selon v5.3, I6/I7 init refusée sans fichier, I8
  `DATA_INSUFFISANTE` partout ; vérification **98 réussis, 0 échoué, 0 non vérifié** (6 limites O1) ; quatre erreurs
  du script de contrôle corrigées après essais et archivées avec leur diff ; non-régression Lots 3–6 (104, 198, 50,
  256) identique aux références, deux fois ; scanners propres ; inventaire natif CONFORME (§11). · ✅

## 2026-12-13 — Lot 7 : clôture et validation
- **Revue ChatGPT du commit `6fa6cbe`** : code et documentation favorables, « validation recommandée » ; aucune
  correction bloquante. Réserves levées sans modification : **PT-1** (les quatre invariants du tracker sont énoncés
  au §9 sans contrôle à l'exécution exigé ; ils sont vérifiés par le harnais, U13) ; **EE-1** (atomicité des noms :
  précondition E2, une instance par bac à sable) ; **EE-2** (`offsetVerified` et `sessionBasis` sont des recopies de
  la configuration, porte 12 selon v5.3) ; **EE-3** (prédicat `reached` conforme à l'annexe A). Une précision
  rédactionnelle facultative (les 98 contrôles réussis sont ceux exécutés ; O1 n'est pas une validation rigoureuse du
  niveau 2) n'a pas été appliquée : le contrat n'est pas rouvert. · ✅
- **Limites maintenues** : `riskTotalEst = NA` quand la commission est indisponible ; O1, niveau 2 indicatif ; aucun
  refus lié à `stopsLevel` observé en conditions réelles (`stopsLevel` EURUSDc = 0) ; la période simulée ne suffit pas
  à valider la porte 12 (réserve DST maintenue) ; limites (1) à (11) du contrat §16 inchangées. · ℹ️
- **Lot 7 VALIDÉ** (Eliel, 2026-12-13), commit `6fa6cbe` poussé sur `origin/main`. Cette validation porte sur
  l'implémentation du Lot 7 ; elle ne valide ni la rentabilité de la stratégie ni aucun ordre réel. · ✅

## 2026-12-13 — Version 0.2.0 et cartouche d'`APEX.mq5` (intervention séparée, autorisée par Eliel)
- **Convention de version** : Semantic Versioning. `APEX_VERSION` = version fonctionnelle : `0.2.0` = version
  fonctionnelle actuelle de la branche v0.2 ; `0.2.1` = correction compatible, sans nouvelle fonctionnalité ; `0.3.0` =
  évolution fonctionnelle de la branche pré-1.0, potentiellement incompatible (avant 1.0.0, une version mineure peut
  rompre la compatibilité) ; `1.0.0` = première version déclarée stable, avec engagement de compatibilité publique.
  **Aucun suffixe de lot** : les lots sont des unités de développement, pas des versions. Identité d'un binaire testé = `APEX_VERSION` + commit Git + SHA-256 des preuves +
  date et environnement d'exécution. · ✅
- **`Types.mqh`** : `APEX_VERSION` passe de `"0.2.0-lot2"` (périmée depuis le Lot 3) à `"0.2.0"`. Seule ligne modifiée
  de ce fichier gelé. Effets : première ligne du journal et ligne `META;apexVersion` des CSV ; les références I1 et I5
  seront régénérées pour la campagne finale du Lot 8. · ✅
- **Cartouche d'`APEX.mq5`** (dette r4-A3 levée) : les lignes de commentaire 3 et 7 à 12 décrivent l'EA complet des
  Lots 0 à 7 ; même nombre de lignes, aucun autre changement (la description `#property` et le message de démarrage
  sont inchangés). · ✅
- **Vérification** : compilation 0/0 ; aucun changement de comportement, de paramètre ni de seuil. · ✅

## 2026-12-13 — Lot 8 : campagne de clôture restreinte (Lot 8 NON clôturé, P12 bloquante)
- **Cadre** : validation intégrée de l'EA v0.2 aux 13 portes du plan §13, sans nouveau module. Contrat de clôture
  restreinte v3 approuvé par ChatGPT ; campagne autorisée par Eliel. Code gelé sur `57cfb30`, binaire
  `APEX.ex5` SHA `6a73ef7c…` relevé avant et après chaque essai. Analyse seule : 0 ordre, 0 deal, 0 position partout,
  paramètres effectifs conformes pour tous les essais auxquels le contrôle R4 s'applique. Preuves hors dépôt (`APEX-contrats\Lot8`). · ℹ️
- **Résultats** (verdicts ChatGPT) : T1 initial **réfuté** (MetaEditor 6380 ne compile pas de façon reproductible :
  même source, SHA différents), provenance du binaire acceptée avec 4 limites ; T2 (hook « 0 ordre »), T4 (`InpSymbol`
  vide via `.set` : `EURUSDc` sélectionné), T6 (2024-04-08 → 2026-12-01, deux exécutions identiques octet pour octet,
  76 émissions acceptées vérifiées au niveau 1, 29 refus tous au motif prévu), sonde S6 v3, T9/T10 (non-régressions),
  T11 (commission disponible), T12a (session non vérifiée : `SERVER_RAW`), T13 (déterminisme) : **PASS**. · ✅
- **Matrice P1–P13** : vérifiées P2, P3, P4, P6, P7, P9, P10, P11, P13 ; vérifiées avec limites P1, P5, P8 ;
  **P12 non validée et bloquante**. P6 est validée dans le périmètre du risque brut et du dimensionnement vérifiés par
  T6 ; elle ne démontre ni la cause de l'écart O1 (~2 %), ni la maîtrise du risque total incluant les commissions
  réelles, non évalué quand la commission est indisponible. P4 : le nombre de candidats (1) est déduit de la sélection,
  les branches 0 et >1 ne sont pas exercées. · ℹ️
- **Limites acceptées par Eliel** (2026-12-13, « Option B, accepte VL ») : P1 (git status historique non consigné ;
  SHA non relevé avant chaque essai T11–T13 ; pas de preuve de non-mise à jour de MetaEditor ; assurance non
  cryptographique), P5 (insuffisance « naturelle » et `DATA_INVALIDE` non observables sur l'EA), P8 (symbole
  personnalisé, `stopsLevel` EURUSDc réel = 0), L3 (`COMPTE_ILLISIBLE` non injectable sans code) avec O1. · ✅
- **P12 — option B d'Eliel** : le Lot 8 **n'est pas clôturé** tant que P12 demeure non validée. W12b non PASS ;
  T12a ne valide que le comportement `SERVER_RAW` ; le défaut `InpServerGmtOffsetVerified=true` n'est pas justifié
  empiriquement. Un contrat séparé traitera l'offset serveur, puis la clôture sera réexaminée. « Toutes les portes ont
  été traitées » ne signifie pas « toutes les portes sont validées ». · ⏳
- **Écarts de procédure documentés** : arrêt R8 de T1 ; sonde S6 v2 arrêtée (prédiction S1 réfutée) ; T6 : lanceur
  PowerShell arrêté avant MT5 (journal agent de 2,97 Go chargé en mémoire), remplacé, avec l'accord de ChatGPT, par un
  post-traitement Python dont l'équivalence a été prouvée octet pour octet ; MT5 a recréé le journal agent au
  démarrage de deux essais, post-traitement rejoué selon une procédure approuvée, sans effet sur les données de l'EA. · ℹ️
- **A1** levée pour la voie `ExpertParameters` (`.set`) uniquement ; `[TesterInputs]` ignore toujours une valeur vide. · ℹ️

## 2026-12-13 — Lot 8 clôturé avec limite acceptée (P12) par décision d'Eliel
- **Décision** : Eliel, « Oui, j'approuve » (2026-12-13), sur proposition revue par ChatGPT. Elle remplace l'option B
  (Lot 8 ouvert tant que P12 non validée). Le filtre de session étant neutre (fenêtre 0/0), l'offset serveur n'a aujourd'hui
  aucun effet sur l'admission ou le refus des signaux dans la configuration actuelle. Mise à jour documentaire seule, aucun code modifié. · ✅
- **P12 n'a pas été validée empiriquement** (contrats hors dépôt, `APEX-contrats\Lot8\P12`) :
  - **P12-A : NON PASS** selon les critères du contrat v4. H0 (serveur UTC sans heure d'été) est compatible avec
    98 semaines sur 99 classables (2023-2024) ; l'unique incompatibilité concerne la reprise du lundi 25 décembre 2023.
    Les trois hypothèses alternatives ont été réfutées selon les critères préétablis.
  - **P12-B' C1 : ECHEC** selon le critère contractuel figé ; la prévision relative à la colonne `session` du fichier
    paper confondait l'état de session et son code. C2 et D n'ont pas été exécutés.
  - **P12-H v2 : INTERROMPU** avant l'étape 0 (historique `USDUSCc` requis par le testeur indisponible avant
    2024-04-07 ; inventaire historique modifié par le téléchargement préliminaire). · ℹ️
- **Statut P12 : limite acceptée, offset non validé empiriquement.** Cette acceptation n'est pas une validation de H0,
  de l'offset serveur ou du défaut `InpServerGmtOffsetVerified=true`. Le filtre de session reste neutre dans la
  configuration actuelle ; toute activation d'une fenêtre horaire réelle ou dépendante de l'heure serveur nécessitera
  une vérification distincte de l'offset, selon un contrat préalablement approuvé. L'écart entre le PLAN §5.5 et le
  défaut du code reste inchangé et relève d'une décision stratégique distincte. · ⚠️
- **Portée** : les 13 portes du plan §13 ont été **traitées**, avec leurs statuts respectifs (vérifiées, vérifiées
  avec limites, P12 limite acceptée) ; elles ne sont pas toutes validées. La clôture du Lot 8 ne vaut ni validation
  de la rentabilité de la stratégie (jamais mesurée), ni autorisation de trading réel. · ℹ️
- **Suite** : Lot 9 — mesure de la performance papier hors ligne (analyse seule, 0 ordre, EA inchangé), contrat à
  rédiger puis approuver avant toute exécution. · ⏳

## 2026-12-14 — Lots 9 et 9b clôturés : performance papier NÉGATIVE, par décision d'Eliel
- **Décision** : Eliel, « Oui, j'approuve » (2026-12-14), sur proposition revue par ChatGPT. Mise à jour
  documentaire seule ; code gelé `57cfb30`, `APEX.ex5` inchangé, 0 ordre. Contrats, données, outils, empreintes SHA-256
  et revues hors dépôt (`APEX-contrats\Lot9`). · ✅
- **Lot 9 v4** (contrat `08f2e562…`, approuvé) : **ARRÊT R8 à l'étape F**. Le journal du testeur indique « real ticks
  begin from 2026.01.01 » ; pour 2024-05 → 2025-12, les ticks étaient générés à partir des barres M1. Aucune issue
  calculée ni lue. Effet de bord : synchronisation de 12 fichiers de ticks 2026 dans l'historique local (données seules). · ℹ️
- **Faisabilité** (téléchargements autorisés un à un par Eliel) : archive officielle Exness EURUSDc, que l'éditeur
  présente comme une référence indicative.
  - **P1** (janvier 2026) et **P1 été** (mai 2026), comparés aux ticks réels MT5 : PARTIELLEMENT CONCLUANTS. Décalage
    horaire 0 h ; retard médian ~70 ms ; 95,7 à 96,2 % des ticks MT5 retrouvés.
  - **P2** (contrat `521b9b97…`, 19 mois téléchargés) : CONCLUANT. Calibration 2026 : 35/35 ancres exactes. Test
    2024-2025 : 64/64 appariées, |écart d'entrée| médian 0,5 point, maximum 4 points.
  - P2 valide les ancrages d'entrée, pas l'exhaustivité des trajectoires. Aucune conclusion sur P12. · ℹ️
- **Lot 9b r5** (contrat `e5a7debf…` : quatre révisions antérieures examinées par ChatGPT — v1, v2, v3, r4 — puis
  revue finale de la r5 ; approuvé ; outil `5c0f7b2d…` validé à blanc et haché avant toute issue) : **verdict NÉGATIF**.
  - Données : étape S 76/76 fenêtres conformes, 0 trou ; contrôle d'entrée 76/76 conforme ; 76 sorties observées, dont
    5 AMBIGUËS ; vérification indépendante 76/76 concordante.
  - Contrôle N2, net estimé (c = 0, g = 0,2 pip/côté), traitement A : 36 trades, espérance −0,638 R, PF 0,33,
    DD 23,3 R, IC90 [−0,958 ; −0,260]. Traitement B : −0,683 R.
  - Sous-lignes : archive Exness −0,666 R (12 trades) ; ticks réels MT5 −0,624 R (24 trades).
  - Développement : −0,671 R (31 trades).
  - Sans coût : −0,529 R. Sans spread de sortie (informatif) : −0,29 R sur toute la période.
  - Taux de réussite d'environ 16 %, pour un seuil de rentabilité de 33 % avec un TP à 2 R. · ❌
- **Portée et limites** :
  - Reconstruction historique (archive 2024-2025 = « performance reconstruite » ; MT5 2026 = ticks réels), pas une
    exécution réelle.
  - Le contrôle n'est pas un hors-échantillon vierge : ses signaux avaient déjà été observés lors des Lots 7-8. Les
    résultats sont une évaluation historique selon le protocole r5, pas une validation sur un jeu de contrôle totalement
    indépendant.
  - Le verdict porte sur cette implémentation de Trend Pullback, avec ses paramètres et ses règles actuels. · ⚠️
- **Conséquences recommandées par ChatGPT et approuvées par Eliel** :
  - Trend Pullback actuel non retenu pour un déploiement ; EA maintenu en analyse seule, sans ordre réel.
  - Aucune optimisation a posteriori de ses paramètres (SL, TP, seuils, scoring, filtres) sur ce même jeu de contrôle.
  - APEX reste une infrastructure de recherche (configuration, analyse de marché, garde-fous, journalisation, mesure des
    coûts).
  - Toute nouvelle hypothèse stratégique exigera son propre contrat, des critères figés avant les essais et un contrôle
    indépendant. · ✅

## Décisions en attente (voir §15 du plan v0.2)
- **Orientation après le Lot 9b** (stratégie actuelle non retenue) : nouvelle hypothèse stratégique éventuelle, avec son
  propre contrat et un jeu de contrôle indépendant — décision d'Eliel, non engagée.
- **P12 / offset serveur** (limite acceptée, Lot 8 clôturé) : vérification distincte requise avant toute fenêtre de
  session réelle ; l'option « défaut `offsetVerified=false` hors analyse » serait un changement de code distinct, avec
  ses propres critères et autorisation.
- **Dimensionnement** : assouplissement éventuel des refus prudents l.299–308 — décision stratégique, hors Lot 8.
- **Outillage d'essai** : lanceur détectant un journal agent recréé — hors Lot 8.
- **Re-contrôle DST** de l'offset serveur (à une autre date).
- Relevés de **spread** complémentaires (observationnel, non bloquant).
- RR sur **objectif de marché** (rendrait le RR discriminant) — décision stratégique (v0.3+).
- Valeurs par défaut des seuils & références de scoring — à confirmer.
- **Heures de session réelles** (défaut 0/0 = fenêtre complète, filtre neutre) — à confirmer.
- **`ST_SUSPENDED`** (Lot 7, A7) : hors périmètre, décision distincte.
- **→ Lots 0 à 7 validés** (Lot 7 le 2026-12-13, commit `6fa6cbe`) ; **Lot 8 clôturé avec limite acceptée (P12)**
  le 2026-12-13 ; **Lots 9 et 9b clôturés** le 2026-12-14, verdict **NÉGATIF** (stratégie actuelle non retenue).

*Résolus le 2026-12-04 :* symbole (**EURUSDc**), **toutes** les specs runtime (tick size/value, freeze level,
trade/exec/filling), levier, devise, stops level, commission (documentée 0), offset serveur (UTC+00:00 confirmé),
démo Cent (**n'existe pas** → compte réel à zéro + tests à équités fictives).

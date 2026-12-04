# Spécifications réelles du compte Exness — relevé MT5

**Relevé le 2026-12-04** via MetaTrader 5 (consultation seule — aucun EA lancé, trading algo désactivé,
**0 ordre**). Source : fenêtres *Observation du marché*, *Spécification* du symbole, et carte de compte Exness.

> Ce document **enregistre des faits observés** pour alimenter les auto-vérifications d'APEX (SpecGuard,
> RiskManager, SessionFilter). Les valeurs **lues dynamiquement** au runtime priment toujours sur une
> valeur codée en dur (cf. `PLAN-v0.2.md` §5.3 et `CONFIGURATION.md`). Certaines valeurs restent **à lire
> au runtime** ou **à confirmer** (voir §4).

---

## 1. Compte

| Élément | Valeur | Usage APEX |
|---|---|---|
| Login MT5 | *(non stocké dans le dépôt — confidentiel)* | — |
| Serveur | **Exness-MT5Real21** | reconnexion |
| Type de compte | MT5 **Standard Cent** | granularité du lot (cent) |
| Nom | « Compte Reel - Claude » | — |
| Devise du compte (`ACCOUNT_CURRENCY`) | **USC** (cent de USD) | `OrderCalcProfit`/`OrderCalcMargin` rendent en USC |
| Solde / Équité / Marge libre | **0.00 / 0.00 / 0.00 USC** | ⚠️ compte **non approvisionné** (voir §4) |
| Effet de levier max (`ACCOUNT_LEVERAGE`) | **1:100** | conforme à `InpExpectedLeverage=100` ✅ |
| Mode de marge (`ACCOUNT_MARGIN_MODE`) | **Hedge** (couverture) | journalisé ; v0.2 limite à 1 position |

---

## 2. Symbole EUR/USD — `EURUSDc`

Symbole EUR/USD négociable du compte Cent = **`EURUSDc`** (suffixe `c`, comme tous les symboles du compte).
⚠️ Un graphique `EURUSDm` était aussi ouvert (hérité d'un autre compte du Navigateur) — **à ignorer**. On
fixe `InpSymbol="EURUSDc"` ; SpecGuard le résout de toute façon dynamiquement (`PLAN-v0.2.md` §5.2).

| Spécification | Valeur | Usage APEX |
|---|---|---|
| Nom exact | **EURUSDc** | résolution du symbole |
| Catégorie | Majors | — |
| **Digits** | **5** | ⇒ `Point = 0.00001`, `pip = 0.00010`, `pipFactor = 10` |
| **Taille de contrat** (`SYMBOL_TRADE_CONTRACT_SIZE`) | **1 000 EUR** | calcul financier (lot cent) |
| **Volume min** (`SYMBOL_VOLUME_MIN`) | **0.01** | dimensionnement / refus si min > budget |
| **Volume max** (`SYMBOL_VOLUME_MAX`) | **200** | plafond (`volMaxGrid`) |
| **Volume step** (`SYMBOL_VOLUME_STEP`) | **0.01** | alignement du lot |
| **Niveau des Stops** (`SYMBOL_TRADE_STOPS_LEVEL`) | **0** | `minDist = 0` ⇒ `REFUS_INVALID_STOPS_DISTANCE` **inactif** tant que =0 (géré dynamiquement) |
| Devise de marge | **EUR** | — |
| Devise de profit | **USD** | profit USD, compte USC → invariant via `OrderCalcProfit` |
| Mode de calcul | Marché Forex | — |
| Mode du graphique | Par prix bid | — |
| **Trade mode** (`SYMBOL_TRADE_MODE`) | **Accès complet** | = `SYMBOL_TRADE_MODE_FULL` ✅ (négociable) |
| Exécution | **Marché** | pertinent v0.4 ; journalisé |
| Mode GTC | Valide jusqu'à l'annulation | — |
| Remplissage | **FOK, IOC** (Fill or Kill / Immédiat ou Annuler) | pertinent v0.4 ; journalisé |
| Marge nominale (buy / sell) | **~1081.11 / ~1081.05 USC/lot** | cohérent : 1000 EUR × ~1.081 / 100 ✅ |

---

## 3. Coûts & sessions

### Coûts
| Élément | Valeur observée | Note |
|---|---|---|
| **Spread** | **flottant** ; snapshot **0,6 pip** (Bid 1.08107 / Ask 1.08113 = 6 points) | variable selon liquidité/news ; `InpMaxSpreadPips=1.5` confortable |
| **Commission** | **documentée à 0** | Exness Standard Cent **sans commission de trading** (commission réservée aux comptes Zero / Raw Spread) — **source : Centre d'aide Exness, vérifié 2026-12-04**. Statut : **documenté, non mesuré** sur ce compte. ⚠️ **le coût total n'est pas nul** (spread flottant + swap). Config : `InpCommissionPerLotPerSide` **reste `-1` (UNAVAILABLE) par défaut** (pas de `0` codé en dur avant confirmation runtime/conditions du compte) ; peut être passé à `0` (`commissionSrc=VERIFIED`) sur cette base documentaire |
| **Swap** (en points) | long **−5.8** · short **0** · **triple le mercredi** | peu pertinent intraday ; journalisé |

### Sessions — **heure serveur** (`SYMBOL_SESSION_TRADE`)
| Jour | Session (heure serveur) |
|---|---|
| Dimanche | 22:05 – 24:00 |
| Lundi → Jeudi | 00:00 – 24:00 |
| Vendredi | 00:00 – 21:59 |
| Samedi | fermé |

### Offset serveur ↔ UTC — **provisoire : +00:00** (`offsetVerified = false`)
Relevé simultané du 2026-12-04 :

| Élément | Heure |
|---|---|
| Heure serveur MT5 | **07:01** |
| Heure UTC Windows | **07:01:12** |
| **Offset observé** | **UTC +00:00** (même minute) — le serveur Exness semble fonctionner en UTC à cet instant |

**Réserve :** l'horloge MT5 n'affiche que les heures/minutes (Windows donne les secondes) → décalage non
confirmé à la seconde près. Conformément à `PLAN-v0.2.md` §5.5, on retient **provisoirement** :
`InpServerGmtOffsetHours = 0` (= UTC), **`InpServerGmtOffsetVerified = false`**, `sessionBasis = SERVER_RAW`.
Les heures `InpSessionStartHour/EndHour` restent interprétées **directement en heure serveur** (aucune
conversion). On ne passera `offsetVerified = true` qu'après **un second relevé à la seconde près**, et le
**comportement saisonnier (DST)** reste à vérifier par un relevé à une autre date.

---

## 4. État de la collecte

| Élément | Statut |
|---|---|
| Compte Standard Cent connecté | **Confirmé** |
| Devise USC · Levier 1:100 · Mode Hedge | **Confirmé** |
| Symbole **EURUSDc** · Contrat 1 000 EUR | **Confirmé** |
| Digits 5 · Volumes 0.01 / 200 / 0.01 · Stops level 0 | **Confirmé** |
| **Commission** Standard Cent | **Documentée à 0** (Exness, 2026-12-04) — non mesurée ; `UNAVAILABLE` par défaut en config |
| **Tick size** (`SYMBOL_TRADE_TICK_SIZE`, attendu 0.00001) | **Runtime requis** (pas de valeur supposée) |
| **Tick value** (`SYMBOL_TRADE_TICK_VALUE`) | **Runtime requis** |
| **Freeze level** (`SYMBOL_TRADE_FREEZE_LEVEL`) | **Runtime requis** + journalisation |
| **Offset UTC serveur** | **Provisoire : +00:00** (`offsetVerified=false`) — second relevé à la seconde près requis |
| **DST / changement saisonnier** | **À vérifier** (relevé à une autre date) |
| **Spread selon les sessions** | **À observer** (flottant ; ~0,6 pip au snapshot) |
| **Équité du compte** | **0 USC** (non approvisionné) |

## 5. Approvisionnement & tests du RiskManager
- **Pas de compte démo Standard Cent chez Exness** (la démo n'existe pas pour le type Cent — source : Centre d'aide Exness, 2026-12-04).
- **Décision : ne pas approvisionner le compte réel** à ce stade. Le compte réel **reste à zéro**.
- Le **dimensionnement reste basé sur l'équité réelle** du compte (donc **budget = 0** tant que l'équité = 0 :
  c'est **correct**, le RiskManager refusera simplement — aucun lot forcé).
- Les calculs du RiskManager seront **testés séparément avec des équités fictives explicitement identifiées
  comme telles** (tests unitaires), **sans** approvisionner le compte et **sans** injecter une équité de
  référence dans l'EA en exploitation.
- Un **démo Standard** (non-Cent) peut éventuellement servir à **observer le marché**, **sans** prétendre
  reproduire les spécifications Cent de `EURUSDc` (volumes/contrat différents).

## 6. Précautions impératives (rappel)
1. **Ne jamais inventer d'équité de référence** ni **forcer un volume minimal** pour obtenir des résultats
   papier : si équité = 0 ⇒ budget = 0 ⇒ **refus** (`REFUS_RISQUE_MIN_LOT`), comportement attendu.
2. **Tick size / tick value / freeze level** : **jamais remplacés par des valeurs supposées** — lecture runtime stricte.
3. **Commission = `UNAVAILABLE`** par défaut (documentée 0 mais non figée en dur avant confirmation des
   conditions du compte). Le **coût total ≠ 0** (spread + swap).

---

## 7. Décisions figées confirmées par le relevé
- `InpSymbol="EURUSDc"` (résolu dynamiquement par SpecGuard quoi qu'il arrive).
- `InpExpectedLeverage=100` **confirmé** (levier 1:100).
- Granularité cent confirmée (contrat 1000 EUR, volume min 0.01, step 0.01) ⇒ 0,25 % de risque atteignable.
- `stopsLevel=0` ⇒ pas de contrainte de distance SL/TP actuellement (le code la gère dynamiquement).
- Commission **UNAVAILABLE** maintenue par défaut (documentée 0, non figée en dur).
- Offset serveur **+00:00 provisoire** (`offsetVerified=false`) ; compte réel **à zéro** (pas d'approvisionnement).

> **Statut inchangé : analyse seule, 0 ordre. Aucune autorisation de développement.** Ce relevé fait partie
> de l'étape *collecte des specs réelles* ; l'implémentation reste conditionnée à l'autorisation explicite.

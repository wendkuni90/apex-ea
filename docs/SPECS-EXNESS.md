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
| Login MT5 | **161832341** | identification |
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
| **Commission** | **non indiquée** | Standard Cent *en principe* sans commission (coûts dans le spread) — **à confirmer** ; en attendant `InpCommissionPerLotPerSide=-1` (UNAVAILABLE) |
| **Swap** (en points) | long **−5.8** · short **0** · **triple le mercredi** | peu pertinent intraday ; journalisé |

### Sessions — **heure serveur** (`SYMBOL_SESSION_TRADE`)
| Jour | Session (heure serveur) |
|---|---|
| Dimanche | 22:05 – 24:00 |
| Lundi → Jeudi | 00:00 – 24:00 |
| Vendredi | 00:00 – 21:59 |
| Samedi | fermé |

Horloge serveur au moment des captures : **~06:00**. **Offset GMT non présumé** (cf. `PLAN-v0.2.md` §5.5) :
les heures `InpSessionStartHour/EndHour` sont interprétées **directement en heure serveur** ; l'offset GMT
est une information de **correspondance à vérifier empiriquement** (comparer l'horloge serveur à l'UTC réelle).

---

## 4. À lire au runtime / à confirmer

| Élément | Statut | Action |
|---|---|---|
| **Tick value** (`SYMBOL_TRADE_TICK_VALUE`) | non affiché dans la Spécification | **lecture runtime** (SpecGuard) |
| **Tick size** (`SYMBOL_TRADE_TICK_SIZE`) | non affiché (attendu 0.00001) | **lecture runtime** |
| **Freeze level** (`SYMBOL_TRADE_FREEZE_LEVEL`) | non affiché | **lecture runtime** + journalisation |
| **Commission réelle** | inconnue | confirmer via conditions Exness Standard Cent |
| **Offset GMT serveur + DST** | inconnu | relever horloge serveur vs UTC ; déterminer le comportement saisonnier |
| **Approvisionnement** | équité = **0 USC** | en v0.2 analyse seule, OK pour compiler/vérifier ; mais le **dimensionnement papier** (`budget = 0,25 % × équité = 0`) refuserait tout lot ⇒ approvisionner un petit montant **ou** tester sur un **démo Cent doté d'un solde** |

---

## 5. Décisions figées confirmées par le relevé
- `InpSymbol="EURUSDc"` (résolu dynamiquement par SpecGuard quoi qu'il arrive).
- `InpExpectedLeverage=100` **confirmé** (levier 1:100).
- Granularité cent confirmée (contrat 1000 EUR, volume min 0.01, step 0.01) ⇒ 0,25 % de risque atteignable.
- `stopsLevel=0` ⇒ pas de contrainte de distance SL/TP actuellement (le code la gère dynamiquement).
- Commission **UNAVAILABLE** maintenue par défaut jusqu'à confirmation.

> **Statut inchangé : analyse seule, 0 ordre. Aucune autorisation de développement.** Ce relevé fait partie
> de l'étape *collecte des specs réelles* ; l'implémentation reste conditionnée à l'autorisation explicite.

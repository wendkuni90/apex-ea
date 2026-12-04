#!/usr/bin/env sh
# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# -----------------------------------------------------------------------------
# Analyse UNIQUEMENT le repertoire src/ (code MQL5 du projet) a la recherche de
# primitives d'execution de trading et d'inclusions hors projet.
#
# Liste blanche (fonctions de CALCUL PUR autorisees) :
#     OrderCalcProfit , OrderCalcMargin
#
# Sortie : exit 0 si propre, exit 1 si une interdiction est detectee.
# Ce script ne scanne PAS tools/ (il contient lui-meme les motifs interdits).
# =============================================================================
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/src"
WHITELIST="OrderCalcProfit OrderCalcMargin"

VIOL="$(mktemp 2>/dev/null || echo "/tmp/apex_scan.$$")"
: > "$VIOL"
cleanup() { rm -f "$VIOL"; }
trap cleanup EXIT

if [ ! -d "$SRC" ]; then
  echo "[scan] Aucun repertoire src/ a scanner ($SRC) -> rien a verifier."
  exit 0
fi

FILES=$(find "$SRC" -type f \( -name '*.mq5' -o -name '*.mqh' \) 2>/dev/null)
if [ -z "$FILES" ]; then
  echo "[scan] src/ present mais aucun fichier .mq5/.mqh -> rien a verifier."
  exit 0
fi

echo "[scan] racine         : $SRC"
echo "[scan] liste blanche  : $WHITELIST"

# Primitives d'execution / types de requete / classes de trading / actions.
BLACKLIST='OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'

for f in $FILES; do
  # 1) tokens interdits
  grep -nE "$BLACKLIST" "$f" 2>/dev/null | sed "s#^#  INTERDIT        | $f : #" >> "$VIOL"
  # 2) #import interdit
  grep -nE '^[[:space:]]*#import' "$f" 2>/dev/null | sed "s#^#  IMPORT          | $f : #" >> "$VIOL"
  # 3) #include <...> interdit (inclusions hors projet, dont <Trade/...>)
  grep -nE '^[[:space:]]*#include[[:space:]]*<' "$f" 2>/dev/null | sed "s#^#  INCLUDE <sys>   | $f : #" >> "$VIOL"
  # 4) #include "..." avec chemin (slash) hors Include/APEX/
  grep -nE '^[[:space:]]*#include[[:space:]]*"[^"]*/[^"]*"' "$f" 2>/dev/null \
    | grep -v 'Include/APEX/' \
    | sed "s#^#  INCLUDE hors APEX| $f : #" >> "$VIOL"
  # 5) audit explicite : tout appel Order*() doit etre sur liste blanche
  for c in $(grep -oE 'Order[A-Za-z0-9_]+[[:space:]]*\(' "$f" 2>/dev/null | sed -E 's/[[:space:]]*\(.*//' | sort -u); do
    ok=0
    for w in $WHITELIST; do
      [ "$c" = "$w" ] && ok=1
    done
    [ "$ok" -eq 0 ] && echo "  ORDER*() hors WL | $f : ${c}()" >> "$VIOL"
  done
done

if [ -s "$VIOL" ]; then
  echo "[scan] ECHEC : primitives/inclusions interdites detectees :"
  cat "$VIOL"
  exit 1
fi

echo "[scan] OK : aucune primitive d'execution interdite dans src/."
exit 0

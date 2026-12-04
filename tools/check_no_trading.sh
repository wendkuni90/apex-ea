#!/usr/bin/env sh
# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# -----------------------------------------------------------------------------
# Analyse les sources MQL5 du projet (src/, et tests/ s'il existe) a la
# recherche de primitives d'execution de trading et d'inclusions hors projet.
#
#   --staged    : analyse le CONTENU REEL DE L'INDEX git (tout .mq5/.mqh suivi)
#                 => ce qui sera reellement committe. Utilise par le hook.
#   --worktree  : (defaut) analyse les fichiers du working-tree sur disque.
#
# Liste blanche STRICTE (calcul pur) : OrderCalcProfit , OrderCalcMargin.
# Casse : detection INSENSIBLE A LA CASSE (harmonisee avec la version PowerShell).
#
# Codes de sortie :
#   0 = propre ; 1 = violation detectee OU aucune source (src/ vide) ;
#   2 = erreur operationnelle (hors depot, lecture/enumeration impossible, src/ absent).
# Toute erreur de lecture/enumeration => code != 0 (jamais interpretee comme succes).
# Ce script ne s'analyse pas lui-meme (tools/ exclu : il contient les motifs).
# =============================================================================
set -u

MODE=worktree
for a in "$@"; do
  case "$a" in
    --staged)   MODE=staged ;;
    --worktree) MODE=worktree ;;
    *) echo "[scan] ECHEC: option inconnue '$a'." >&2; exit 2 ;;
  esac
done

# --- Racine du depot ---------------------------------------------------------
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [ -z "${ROOT:-}" ]; then
  if [ "$MODE" = "staged" ]; then
    echo "[scan] ECHEC: pas dans un depot git (mode --staged impossible)." >&2
    exit 2
  fi
  ROOT="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)" || { echo "[scan] ECHEC: racine introuvable." >&2; exit 2; }
fi

SRC="$ROOT/src"
TESTS="$ROOT/tests"

TMPD="$(mktemp -d 2>/dev/null)" || { echo "[scan] ECHEC: mktemp indisponible." >&2; exit 2; }
VIOL="$TMPD/viol"; : > "$VIOL"
LIST="$TMPD/list"; : > "$LIST"
cleanup() { rm -rf "$TMPD"; }
trap cleanup EXIT

WHITELIST="ordercalcprofit ordercalcmargin"   # comparaison en minuscules
BLACKLIST='OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'
TAB="$(printf '\t')"

# --- Construction de la liste (chemin_affiche <TAB> fichier_a_scanner) -------
if [ "$MODE" = "staged" ]; then
  if ! git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "[scan] ECHEC: depot git invalide." >&2; exit 2
  fi
  IDX="$TMPD/idx"
  if ! git -C "$ROOT" ls-files -z -- src tests > "$IDX" 2>/dev/null; then
    echo "[scan] ECHEC: enumeration de l'index impossible (git ls-files)." >&2; exit 2
  fi
  n=0
  while IFS= read -r -d '' p; do
    case "$p" in
      *.mq5|*.mqh) ;;
      *) continue ;;
    esac
    out="$TMPD/blob_$n"
    if ! git -C "$ROOT" show ":$p" > "$out" 2>/dev/null; then
      echo "[scan] ECHEC: lecture de l'index impossible pour '$p' (git show)." >&2; exit 2
    fi
    printf '%s%s%s\n' "$p" "$TAB" "$out" >> "$LIST"
    n=$((n + 1))
  done < "$IDX"
else
  if [ ! -d "$SRC" ]; then
    echo "[scan] ECHEC: src/ absent ou inaccessible ($SRC)." >&2; exit 2
  fi
  ROOTS="$SRC"
  [ -d "$TESTS" ] && ROOTS="$ROOTS $TESTS"
  # shellcheck disable=SC2086
  FILES="$(find $ROOTS -type f \( -name '*.mq5' -o -name '*.mqh' \) 2>/dev/null)" \
    || { echo "[scan] ECHEC: enumeration (find) impossible." >&2; exit 2; }
  for p in $FILES; do
    printf '%s%s%s\n' "$p" "$TAB" "$p" >> "$LIST"
  done
fi

# --- #5 : aucune source MQL5 => ECHEC (jamais un "succes sur vide") ----------
if [ ! -s "$LIST" ]; then
  echo "[scan] ECHEC: aucune source MQL5 (.mq5/.mqh) trouvee (src/ vide ou sans source)." >&2
  echo "[scan]        -> controle en ECHEC par securite (mode=$MODE)." >&2
  exit 1
fi

echo "[scan] mode           : $MODE"
echo "[scan] racine         : $ROOT"
echo "[scan] liste blanche  : OrderCalcProfit OrderCalcMargin (comparaison insensible a la casse)"

# --- Analyse d'un fichier ----------------------------------------------------
scan_one() {
  _p="$1"; _f="$2"

  # 1) tokens interdits (insensible a la casse)
  grep -niE "$BLACKLIST" "$_f" 2>/dev/null | sed "s#^#  INTERDIT         | $_p : #" >> "$VIOL"

  # 2) #import interdit
  grep -niE '^[[:space:]]*#import' "$_f" 2>/dev/null | sed "s#^#  IMPORT           | $_p : #" >> "$VIOL"

  # 3) #include <...> interdit (inclusions systeme / hors projet, dont <Trade/...>)
  grep -niE '^[[:space:]]*#include[[:space:]]*<' "$_f" 2>/dev/null | sed "s#^#  INCLUDE <sys>    | $_p : #" >> "$VIOL"

  # 4) #include "..." : seuls autorises -> nom simple (*.mqh/.mq5) OU chemin se
  #    terminant par Include/APEX/<fichier>. Interdits : absolu (/... ou X:...),
  #    antislash hors projet, slash hors Include/APEX/, remontees d'echappement.
  grep -niE '^[[:space:]]*#include[[:space:]]*"' "$_f" 2>/dev/null | while IFS= read -r L; do
    lineno="$(printf '%s' "$L" | sed -E 's/^([0-9]+):.*/\1/')"
    t="$(printf '%s' "$L" | sed -E 's/.*#include[[:space:]]*"([^"]*)".*/\1/')"
    tn="$(printf '%s' "$t" | tr '\\' '/')"   # antislash -> slash (normalisation)
    ok=0
    case "$tn" in
      /*)          ok=0 ;;                                   # absolu (racine)
      [A-Za-z]:*)  ok=0 ;;                                   # absolu (lettre de lecteur)
      */*)         printf '%s' "$tn" | grep -qiE '(^|/)Include/APEX/[^/]+\.(mqh|mq5)$' && ok=1 ;;
      *)           printf '%s' "$tn" | grep -qiE '^[A-Za-z0-9_]+\.(mqh|mq5)$' && ok=1 ;;
    esac
    [ "$ok" -eq 0 ] && echo "  INCLUDE interdit | $_p : ligne $lineno -> \"$t\"" >> "$VIOL"
  done

  # 5) audit explicite : tout appel Order*() hors liste blanche (insensible a la casse)
  for c in $(grep -oiE 'Order[A-Za-z0-9_]+[[:space:]]*\(' "$_f" 2>/dev/null \
             | sed -E 's/[[:space:]]*\(.*//' | tr 'A-Z' 'a-z' | sort -u); do
    ok=0
    for w in $WHITELIST; do
      [ "$c" = "$w" ] && ok=1
    done
    [ "$ok" -eq 0 ] && echo "  ORDER*() hors WL | $_p : ${c}()" >> "$VIOL"
  done
}

count=0
while IFS="$TAB" read -r p f; do
  scan_one "$p" "$f"
  count=$((count + 1))
done < "$LIST"

if [ -s "$VIOL" ]; then
  echo "[scan] ECHEC : primitives/inclusions interdites detectees ($count source(s) analysee(s)) :"
  cat "$VIOL"
  exit 1
fi

echo "[scan] OK : $count source(s) MQL5 analysee(s), aucune primitive d'execution interdite."
exit 0

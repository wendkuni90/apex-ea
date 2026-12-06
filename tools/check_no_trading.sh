#!/usr/bin/env bash
# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# Lot 0.1.1 : interprete BASH explicite (declare et utilise ; le hook appelle
# `bash`). Confinement reel des #include par resolution lexicale, lecture
# fail-closed, politique liens symboliques / noms de fichiers, extensions
# insensibles a la casse, parite avec la version PowerShell.
# -----------------------------------------------------------------------------
#   --staged    : analyse le CONTENU REEL DE L'INDEX git (tout .mq5/.mqh suivi).
#   --worktree  : (defaut) analyse les fichiers du working-tree.
#
# Liste blanche STRICTE (calcul pur) : OrderCalcProfit , OrderCalcMargin.
# Codes : 0 = propre ; 1 = violation / aucune source ; 2 = erreur operationnelle
#         (hors depot, lecture/enumeration impossible, nom interdit, src/ absent).
# Toute source non controlable => code != 0 (fail-closed). tools/ non analyse.
# =============================================================================
set -u
set -o pipefail

MODE=worktree
for a in "$@"; do
  case "$a" in
    --staged)   MODE=staged ;;
    --worktree) MODE=worktree ;;
    *) echo "[scan] ECHEC: option inconnue '$a'." >&2; exit 2 ;;
  esac
done

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || true
if [ -z "${ROOT:-}" ]; then
  if [ "$MODE" = "staged" ]; then
    echo "[scan] ECHEC: pas dans un depot git (mode --staged impossible)." >&2; exit 2
  fi
  ROOT="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)" || { echo "[scan] ECHEC: racine introuvable." >&2; exit 2; }
fi

AUTH="src/Include/APEX"                       # repertoire d'inclusion autorise (repo-relatif)
WHITELIST="ordercalcprofit ordercalcmargin"   # comparaison en minuscules
BLACKLIST='OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'

TMPD="$(mktemp -d 2>/dev/null)" || { echo "[scan] ECHEC: mktemp indisponible." >&2; exit 2; }
VIOL="$TMPD/viol"; : > "$VIOL"
LIST="$TMPD/list"; : > "$LIST"
trap 'rm -rf "$TMPD"' EXIT
READERR=0

# --- normalisation lexicale (sans toucher au systeme de fichiers) -----------
# Decoupage via `read -ra` (pas `for seg in $p`) : AUCUNE expansion de motifs
# (*, ?, []) ; chaque segment est traite comme une chaine LITTERALE.
lexnorm() {
  local p="$1" seg; local -a parts=() st=()
  case "$p" in /*|[A-Za-z]:*) printf '__ABS__'; return ;; esac
  local IFS='/'
  read -ra parts <<< "$p"
  for seg in "${parts[@]}"; do
    case "$seg" in
      ''|.) ;;
      ..) if [ "${#st[@]}" -eq 0 ]; then printf '__ESCAPE__'; return; fi
          unset 'st[${#st[@]}-1]'; st=("${st[@]}") ;;
      *)  st+=("$seg") ;;
    esac
  done
  local IFS='/'; printf '%s' "${st[*]}"
}

# --- validation d'un #include "..." : 0 = autorise, 1 = refuse --------------
valid_include() {
  local rel="$1" raw="$2" incdir tgt norm low
  if [[ "$rel" == */* ]]; then incdir="${rel%/*}"; else incdir=""; fi
  tgt="${raw//\\//}"                                  # antislash -> slash
  case "$tgt" in /*|[A-Za-z]:*) return 1 ;; esac      # absolu refuse
  if [ -n "$incdir" ]; then norm="$(lexnorm "$incdir/$tgt")"; else norm="$(lexnorm "$tgt")"; fi
  case "$norm" in __ABS__|__ESCAPE__|'') return 1 ;; esac
  case "$norm" in "$AUTH"/*) ;; *) return 1 ;; esac   # doit etre REELLEMENT sous src/Include/APEX/
  low="$(printf '%s' "$norm" | tr 'A-Z' 'a-z')"
  case "$low" in *.mqh|*.mq5) ;; *) return 1 ;; esac
  if [ "$MODE" = "staged" ]; then
    git -C "$ROOT" cat-file -e ":$norm" 2>/dev/null || return 1   # cible presente dans l'index
  else
    [ -e "$ROOT/$norm" ] || return 1
    [ -L "$ROOT/$norm" ] && return 1                              # pas de lien symbolique
  fi
  return 0
}

# --- analyse d'un fichier (rel = chemin repo-relatif ; f = fichier a lire) --
scan_one() {
  local rel="$1" f="$2" out rc L lineno content tgt c ok w
  if [ ! -r "$f" ]; then echo "[scan] ECHEC: source illisible: $rel" >&2; READERR=1; return; fi

  out="$(grep -niE "$BLACKLIST" "$f")"; rc=$?
  if [ "$rc" -ge 2 ]; then echo "[scan] ECHEC: lecture (grep) KO: $rel" >&2; READERR=1; return; fi
  [ "$rc" -eq 0 ] && printf '%s\n' "$out" | sed "s#^#  INTERDIT         | $rel : #" >> "$VIOL"

  out="$(grep -niE '^[[:space:]]*#import' "$f")"; rc=$?
  if [ "$rc" -ge 2 ]; then echo "[scan] ECHEC: lecture KO: $rel" >&2; READERR=1; return; fi
  [ "$rc" -eq 0 ] && printf '%s\n' "$out" | sed "s#^#  IMPORT           | $rel : #" >> "$VIOL"

  out="$(grep -niE '^[[:space:]]*#include' "$f")"; rc=$?
  if [ "$rc" -ge 2 ]; then echo "[scan] ECHEC: lecture KO: $rel" >&2; READERR=1; return; fi
  if [ "$rc" -eq 0 ]; then
    while IFS= read -r L; do
      lineno="${L%%:*}"; content="${L#*:}"
      if printf '%s' "$content" | grep -qiE '^[[:space:]]*#include[[:space:]]*<'; then
        echo "  INCLUDE <sys>    | $rel : ligne $lineno -> $content" >> "$VIOL"
      elif printf '%s' "$content" | grep -qiE '^[[:space:]]*#include[[:space:]]*"[^"]*"'; then
        tgt="$(printf '%s' "$content" | sed -E 's/.*#include[[:space:]]*"([^"]*)".*/\1/')"
        valid_include "$rel" "$tgt" || echo "  INCLUDE interdit | $rel : ligne $lineno -> \"$tgt\"" >> "$VIOL"
      else
        echo "  INCLUDE malforme | $rel : ligne $lineno -> $content" >> "$VIOL"
      fi
    done <<< "$out"
  fi

  # Regle Order*() : APPELS de fonction uniquement (`Order...(`), avec limite de
  # mot \b (parite stricte avec check_no_trading.ps1). Les identifiants non
  # appeles (ENUM_ORDER_TYPE, ORDER_TYPE_BUY...) ne sont pas des appels.
  out="$(grep -oiE '\bOrder[A-Za-z0-9_]+[[:space:]]*\(' "$f")"; rc=$?
  if [ "$rc" -ge 2 ]; then echo "[scan] ECHEC: lecture KO: $rel" >&2; READERR=1; return; fi
  if [ "$rc" -eq 0 ]; then
    while IFS= read -r c; do
      [ -z "$c" ] && continue
      ok=0; for w in $WHITELIST; do [ "$c" = "$w" ] && ok=1; done
      [ "$ok" -eq 0 ] && echo "  ORDER*() hors WL | $rel : ${c}()" >> "$VIOL"
    done <<< "$(printf '%s\n' "$out" | sed -E 's/[[:space:]]*\(.*//' | tr 'A-Z' 'a-z' | sort -u)"
  fi
}

bad_name() { case "$1" in *$'\n'*|*$'\t'*|*$'\r'*) return 0 ;; *) return 1 ;; esac; }

# --- Enumeration + politique liens symboliques ------------------------------
if [ "$MODE" = "staged" ]; then
  git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "[scan] ECHEC: depot git invalide." >&2; exit 2; }
  # Enumeration NUL-terminee (mode + chemin en une passe) : aucun decoupage
  # ligne-a-ligne, les noms avec TAB/LF/CR restent dans un seul enregistrement.
  SIDXF="$TMPD/sidx"
  git -C "$ROOT" ls-files -s -z -- src tests > "$SIDXF" 2>/dev/null
  rc=$?; [ "$rc" -ne 0 ] && { echo "[scan] ECHEC: git ls-files -s -z KO (rc=$rc)." >&2; exit 2; }
  # Validation STRUCTURELLE (parite avec check_no_trading.ps1) : chaque enreg.
  # "<mode> <sha> <stage><TAB><chemin>" -- mode octal 6 chiffres, sha 40/64 hex,
  # stage 0-3. Toute deviation => code 2 (fail-closed). Le NUL terminal final ne
  # produit PAS d'enregistrement (read -d ''), donc tout rec vide = NUL en trop.
  META_RE='^[0-7]{6} ([0-9a-fA-F]{40}|[0-9a-fA-F]{64}) [0-3]$'
  n=0
  while IFS= read -r -d '' rec || [ -n "$rec" ]; do
    [ -z "$rec" ] && { echo "[scan] ECHEC: enregistrement vide inattendu (NUL initial/intermediaire) dans le flux git." >&2; exit 2; }
    case "$rec" in *$'\t'*) ;; *) echo "[scan] ECHEC: enregistrement git sans separateur TAB (malforme): [$rec]" >&2; exit 2 ;; esac
    meta="${rec%%$'\t'*}"; path="${rec#*$'\t'}"
    [[ "$meta" =~ $META_RE ]] || { echo "[scan] ECHEC: metadonnees git invalides (mode/sha/stage): [$meta]" >&2; exit 2; }
    mode="${meta%% *}"
    # rejet TAB/LF/CR AVANT tout filtrage : aucune source ne peut etre ignoree
    # silencieusement a cause de son nom.
    bad_name "$path" && { echo "[scan] ECHEC: nom interdit (tab/lf/cr) dans l'index: $(printf '%q' "$path")" >&2; exit 2; }
    case "$path" in *.[Mm][Qq][Hh]|*.[Mm][Qq]5) ;; *) continue ;; esac
    if [ "$mode" = "120000" ]; then
      echo "  SYMLINK interdit | $path (lien symbolique dans l'index)" >> "$VIOL"; continue
    fi
    out="$TMPD/blob_$n"
    git -C "$ROOT" show ":$path" > "$out" 2>/dev/null || { echo "[scan] ECHEC: git show KO pour '$path'." >&2; exit 2; }
    printf '%s\n%s\n' "$path" "$out" >> "$LIST"; n=$((n + 1))
  done < "$SIDXF"
else
  [ -d "$ROOT/src" ] || { echo "[scan] ECHEC: src/ absent ou inaccessible ($ROOT/src)." >&2; exit 2; }
  roots=("$ROOT/src"); [ -d "$ROOT/tests" ] && roots+=("$ROOT/tests")
  # find : sortie NUL capturee dans un fichier + code retour CONTROLE ; une
  # enumeration partielle ou en echec n'est JAMAIS traitee comme un succes.
  SYMF="$TMPD/syms"
  find "${roots[@]}" -type l -print0 > "$SYMF" 2>/dev/null
  rc=$?; [ "$rc" -ne 0 ] && { echo "[scan] ECHEC: enumeration (find -type l) KO (rc=$rc)." >&2; exit 2; }
  while IFS= read -r -d '' s; do echo "  SYMLINK interdit | ${s#$ROOT/}" >> "$VIOL"; done < "$SYMF"
  FILF="$TMPD/files"
  find "${roots[@]}" -type f \( -iname '*.mqh' -o -iname '*.mq5' \) -print0 > "$FILF" 2>/dev/null
  rc=$?; [ "$rc" -ne 0 ] && { echo "[scan] ECHEC: enumeration (find) KO (rc=$rc)." >&2; exit 2; }
  while IFS= read -r -d '' abs; do
    rel="${abs#$ROOT/}"
    bad_name "$rel" && { echo "[scan] ECHEC: nom interdit (tab/lf/cr): $(printf '%q' "$rel")" >&2; exit 2; }
    printf '%s\n%s\n' "$rel" "$abs" >> "$LIST"
  done < "$FILF"
fi

# --- #5 : aucune source => ECHEC --------------------------------------------
if [ ! -s "$LIST" ]; then
  if [ -s "$VIOL" ]; then
    echo "[scan] ECHEC ($MODE) : aucune source analysable mais violation(s) detectee(s) :"
    cat "$VIOL"; exit 1
  fi
  echo "[scan] ECHEC ($MODE): aucune source MQL5 (.mq5/.mqh) trouvee -- controle en echec par securite." >&2
  exit 1
fi

echo "[scan] mode           : $MODE"
echo "[scan] racine         : $ROOT"
echo "[scan] liste blanche  : OrderCalcProfit OrderCalcMargin (insensible a la casse)"

nfiles=0
while IFS= read -r rel && IFS= read -r f; do
  scan_one "$rel" "$f"
  nfiles=$((nfiles + 1))
done < "$LIST"

if [ "$READERR" -ne 0 ]; then
  echo "[scan] ECHEC ($MODE): une ou plusieurs sources n'ont pas pu etre controlees (lecture)." >&2
  exit 2
fi
if [ -s "$VIOL" ]; then
  echo "[scan] ECHEC ($MODE) : primitives/inclusions/liens interdits ($nfiles source(s) analysee(s)) :"
  cat "$VIOL"; exit 1
fi
echo "[scan] OK ($MODE) : $nfiles source(s) MQL5 analysee(s), aucune primitive d'execution interdite."
exit 0

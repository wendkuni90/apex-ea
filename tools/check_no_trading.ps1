# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# -----------------------------------------------------------------------------
# Equivalent fonctionnel de check_no_trading.sh (comportement harmonise).
#
#   -Staged    : analyse le CONTENU REEL DE L'INDEX git (tout .mq5/.mqh suivi).
#   (defaut)   : analyse les fichiers du working-tree (src/, et tests/ si present).
#
# Liste blanche STRICTE : OrderCalcProfit, OrderCalcMargin.
# Casse : detection INSENSIBLE A LA CASSE (comme la version Shell).
# Codes : 0 = propre ; 1 = violation ou aucune source ; 2 = erreur operationnelle.
# Toute erreur de lecture/enumeration => code != 0 (jamais un succes).
# =============================================================================
param([switch]$Staged)
$ErrorActionPreference = 'Stop'

function Fail-Op([string]$msg) { Write-Host "[scan] ECHEC: $msg"; exit 2 }

# --- Racine du depot ---------------------------------------------------------
$root = $null
try { $root = (& git rev-parse --show-toplevel 2>$null | Select-Object -First 1) } catch { $root = $null }
if ($root) { $root = $root.Trim() }
if (-not $root) {
    if ($Staged) { Fail-Op "pas dans un depot git (mode -Staged impossible)." }
    $root = Split-Path -Parent $PSScriptRoot
}
if (-not $root) { Fail-Op "racine introuvable." }

$whitelist = @('ordercalcprofit','ordercalcmargin')   # comparaison en minuscules
$blacklist = 'OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'
$violations = New-Object System.Collections.Generic.List[string]
$items = New-Object System.Collections.Generic.List[object]   # @{ Path; Lines }

# --- Construction de la liste ------------------------------------------------
if ($Staged) {
    $raw = & git -C $root ls-files -- src tests 2>$null
    if ($LASTEXITCODE -ne 0) { Fail-Op "enumeration de l'index impossible (git ls-files)." }
    $mql = @($raw | Where-Object { $_ -match '\.(mq5|mqh)$' })
    foreach ($p in $mql) {
        $content = & git -C $root show (":" + $p) 2>$null
        if ($LASTEXITCODE -ne 0) { Fail-Op "lecture de l'index impossible pour '$p' (git show)." }
        $items.Add([pscustomobject]@{ Path = $p; Lines = @($content) })
    }
}
else {
    $src = Join-Path $root 'src'
    if (-not (Test-Path $src)) { Fail-Op "src/ absent ou inaccessible ($src)." }
    $roots = @($src)
    $tests = Join-Path $root 'tests'
    if (Test-Path $tests) { $roots += $tests }
    try {
        $fileObjs = Get-ChildItem -Path $roots -Recurse -File -Include *.mq5,*.mqh -ErrorAction Stop
    } catch { Fail-Op "enumeration (Get-ChildItem) impossible: $($_.Exception.Message)" }
    foreach ($fo in $fileObjs) {
        try { $content = Get-Content -Path $fo.FullName -ErrorAction Stop }
        catch { Fail-Op "lecture impossible: $($fo.FullName)" }
        $items.Add([pscustomobject]@{ Path = $fo.FullName; Lines = @($content) })
    }
}

# --- #5 : aucune source => ECHEC --------------------------------------------
if ($items.Count -eq 0) {
    Write-Host "[scan] ECHEC: aucune source MQL5 (.mq5/.mqh) trouvee (src/ vide ou sans source)."
    Write-Host "[scan]        -> controle en ECHEC par securite (mode=$(if($Staged){'staged'}else{'worktree'}))."
    exit 1
}

Write-Host ("[scan] mode           : {0}" -f $(if($Staged){'staged'}else{'worktree'}))
Write-Host "[scan] racine         : $root"
Write-Host "[scan] liste blanche  : OrderCalcProfit OrderCalcMargin (comparaison insensible a la casse)"

foreach ($it in $items) {
    $p = $it.Path
    $ln = 0
    foreach ($line in $it.Lines) {
        $ln++
        if ($null -eq $line) { continue }

        # 1) tokens interdits (insensible a la casse)
        if ($line -match $blacklist) {
            $violations.Add(("  INTERDIT         | {0}:{1} : {2}" -f $p, $ln, $line.Trim()))
        }
        # 2) #import
        if ($line -match '^\s*#import') {
            $violations.Add(("  IMPORT           | {0}:{1} : {2}" -f $p, $ln, $line.Trim()))
        }
        # 3) #include <...>
        if ($line -match '^\s*#include\s*<') {
            $violations.Add(("  INCLUDE <sys>    | {0}:{1} : {2}" -f $p, $ln, $line.Trim()))
        }
        # 4) #include "..."
        if ($line -match '^\s*#include\s*"([^"]*)"') {
            $t  = $matches[1]
            $tn = $t -replace '\\','/'
            $ok = $false
            if ($tn -match '^/' -or $tn -match '^[A-Za-z]:') { $ok = $false }         # absolu
            elseif ($tn -match '/') { $ok = [bool]($tn -match '(^|/)Include/APEX/[^/]+\.(mqh|mq5)$') }
            else { $ok = [bool]($tn -match '^[A-Za-z0-9_]+\.(mqh|mq5)$') }
            if (-not $ok) {
                $violations.Add(("  INCLUDE interdit | {0} : ligne {1} -> ""{2}""" -f $p, $ln, $t))
            }
        }
        # 5) audit Order*() (insensible a la casse)
        foreach ($m in [regex]::Matches($line, 'Order[A-Za-z0-9_]+\s*\(', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
            $name = (($m.Value -replace '\s*\(.*','')).ToLower()
            if ($whitelist -notcontains $name) {
                $violations.Add(("  ORDER*() hors WL | {0} : {1}()" -f $p, $name))
            }
        }
    }
}

if ($violations.Count -gt 0) {
    Write-Host ("[scan] ECHEC : primitives/inclusions interdites detectees ({0} source(s) analysee(s)) :" -f $items.Count)
    $violations | ForEach-Object { Write-Host $_ }
    exit 1
}

Write-Host ("[scan] OK : {0} source(s) MQL5 analysee(s), aucune primitive d'execution interdite." -f $items.Count)
exit 0

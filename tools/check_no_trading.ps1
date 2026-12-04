# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# -----------------------------------------------------------------------------
# Version PowerShell du scan (equivalent fonctionnel de check_no_trading.sh).
# Analyse UNIQUEMENT src/. Liste blanche (calcul pur) : OrderCalcProfit, OrderCalcMargin.
# Exit 0 si propre, 1 si interdiction detectee.
# =============================================================================
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot    # tools/ -> racine du depot
$src  = Join-Path $root 'src'
$whitelist = @('OrderCalcProfit','OrderCalcMargin')
$violations = New-Object System.Collections.Generic.List[string]

if (-not (Test-Path $src)) {
    Write-Host "[scan] Aucun repertoire src/ a scanner ($src) -> rien a verifier."
    exit 0
}

$files = Get-ChildItem -Path $src -Recurse -File -Include *.mq5,*.mqh
if (-not $files) {
    Write-Host "[scan] src/ present mais aucun fichier .mq5/.mqh -> rien a verifier."
    exit 0
}

Write-Host "[scan] racine         : $src"
Write-Host "[scan] liste blanche  : $($whitelist -join ', ')"

$blacklist = 'OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'

foreach ($f in $files) {
    $path = $f.FullName

    # 1) tokens interdits
    Select-String -Path $path -Pattern $blacklist -AllMatches | ForEach-Object {
        $violations.Add(("  INTERDIT         | {0}:{1} : {2}" -f $path, $_.LineNumber, $_.Line.Trim()))
    }
    # 2) #import interdit
    Select-String -Path $path -Pattern '^\s*#import' | ForEach-Object {
        $violations.Add(("  IMPORT           | {0}:{1} : {2}" -f $path, $_.LineNumber, $_.Line.Trim()))
    }
    # 3) #include <...> interdit
    Select-String -Path $path -Pattern '^\s*#include\s*<' | ForEach-Object {
        $violations.Add(("  INCLUDE <sys>    | {0}:{1} : {2}" -f $path, $_.LineNumber, $_.Line.Trim()))
    }
    # 4) #include "..." avec chemin hors Include/APEX/
    Select-String -Path $path -Pattern '^\s*#include\s*"[^"]*/[^"]*"' |
        Where-Object { $_.Line -notmatch 'Include/APEX/' } | ForEach-Object {
            $violations.Add(("  INCLUDE hors APEX| {0}:{1} : {2}" -f $path, $_.LineNumber, $_.Line.Trim()))
        }
    # 5) audit explicite des appels Order*()
    $calls = Select-String -Path $path -Pattern 'Order[A-Za-z0-9_]+\s*\(' -AllMatches |
             ForEach-Object { $_.Matches } |
             ForEach-Object { ($_.Value -replace '\s*\(.*','') } |
             Sort-Object -Unique
    foreach ($c in $calls) {
        if ($whitelist -notcontains $c) {
            $violations.Add(("  ORDER*() hors WL | {0} : {1}()" -f $path, $c))
        }
    }
}

if ($violations.Count -gt 0) {
    Write-Host "[scan] ECHEC : primitives/inclusions interdites detectees :"
    $violations | ForEach-Object { Write-Host $_ }
    exit 1
}

Write-Host "[scan] OK : aucune primitive d'execution interdite dans src/."
exit 0

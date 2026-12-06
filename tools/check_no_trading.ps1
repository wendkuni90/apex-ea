# =============================================================================
# APEX - scan statique "0 ordre" (defense en profondeur, PLAN-v0.2 §12)
# Lot 0.1.1 - parite avec tools/check_no_trading.sh (bash).
# Confinement reel des #include par resolution lexicale, lecture fail-closed,
# politique liens symboliques / noms de fichiers, extensions insensibles casse.
# -----------------------------------------------------------------------------
#   -Staged    : analyse le CONTENU REEL DE L'INDEX git (tout .mq5/.mqh suivi).
#   (defaut)   : analyse les fichiers du working-tree.
#
# Liste blanche STRICTE : OrderCalcProfit , OrderCalcMargin.
# Codes : 0 = propre ; 1 = violation / aucune source ; 2 = erreur operationnelle.
# Toute source non controlable => code != 0 (fail-closed). tools/ non analyse.
# =============================================================================
[CmdletBinding()]
param(
  [switch]$Staged,
  [switch]$Worktree,
  [Parameter(ValueFromRemainingArguments = $true)] $Rest
)

$ErrorActionPreference = 'Stop'
$MODE = if ($Staged) { 'staged' } else { 'worktree' }

# Ecrit sur stderr SANS lever (Write-Error sous ErrorActionPreference=Stop
# leverait une exception terminante et ferait sortir le process en code 1).
function Fail-Op([string]$m) { [Console]::Error.WriteLine("[scan] ECHEC ($MODE): $m"); exit 2 }

if ($null -ne $Rest -and @($Rest).Count -gt 0) { Fail-Op "option inconnue '$($Rest -join ' ')'." }

# Execute git et recupere stdout BRUT (une seule chaine), sans que PowerShell ne
# decoupe sur les retours a la ligne -- indispensable pour une sortie `-z`
# NUL-terminee dont un chemin pourrait contenir LF/CR.
function Invoke-GitZ([string[]]$GitArgs) {
  $q = ($GitArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = 'git'; $psi.Arguments = $q
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($psi)
  $out = $p.StandardOutput.ReadToEnd(); [void]$p.StandardError.ReadToEnd(); $p.WaitForExit()
  return [pscustomobject]@{ Out = $out; Code = $p.ExitCode }
}

# racine depot
$ROOT = $null
try { $ROOT = (& git rev-parse --show-toplevel 2>$null) } catch { $ROOT = $null }
if ([string]::IsNullOrEmpty($ROOT)) {
  if ($MODE -eq 'staged') { Fail-Op "pas dans un depot git (mode -Staged impossible)." }
  $ROOT = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
$ROOT = ($ROOT -replace '\\','/').TrimEnd('/')

$AUTH      = 'src/Include/APEX'
$WHITELIST = @('ordercalcprofit','ordercalcmargin')
$BLACKLIST = 'OrderSend|MqlTradeRequest|MqlTradeResult|MqlTradeCheckResult|MqlTradeTransaction|CTrade|CExpertTrade|TRADE_ACTION_'

$violations = New-Object System.Collections.Generic.List[string]
$items      = New-Object System.Collections.Generic.List[object]
$READERR    = $false

# --- normalisation lexicale (sans toucher au FS) ---------------------------
function Lexnorm([string]$p) {
  if ($p -match '^/' -or $p -match '^[A-Za-z]:') { return '__ABS__' }
  $st = New-Object System.Collections.Generic.List[string]
  foreach ($seg in ($p -split '/')) {
    if ($seg -eq '' -or $seg -eq '.') { continue }
    elseif ($seg -eq '..') {
      if ($st.Count -eq 0) { return '__ESCAPE__' }
      $st.RemoveAt($st.Count - 1)
    } else { $st.Add($seg) }
  }
  return ($st -join '/')
}

# --- validation d'un #include "..." : $true autorise, $false refuse --------
function Test-Include([string]$rel, [string]$raw) {
  $reln = $rel -replace '\\','/'
  if ($reln -match '/') { $incdir = $reln -replace '/[^/]*$','' } else { $incdir = '' }
  $tgt = $raw -replace '\\','/'
  if ($tgt -match '^/' -or $tgt -match '^[A-Za-z]:') { return $false }   # absolu
  $joined = if ($incdir -ne '') { "$incdir/$tgt" } else { $tgt }
  $norm = Lexnorm $joined
  if ($norm -eq '__ABS__' -or $norm -eq '__ESCAPE__' -or $norm -eq '') { return $false }
  if ($norm -notmatch ('^' + [regex]::Escape($AUTH) + '/')) { return $false }  # reellement sous src/Include/APEX/
  if ($norm.ToLower() -notmatch '\.(mqh|mq5)$') { return $false }
  if ($MODE -eq 'staged') {
    & git -C $ROOT cat-file -e (":" + $norm) 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { return $false }                           # cible presente dans l'index
  } else {
    $full = Join-Path $ROOT $norm
    if (-not (Test-Path -LiteralPath $full)) { return $false }
    $it = Get-Item -LiteralPath $full -Force
    if ($it.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }  # pas de lien symbolique
  }
  return $true
}

function Scan-One([string]$rel, [string[]]$lines) {
  $ln = 0
  foreach ($line in $lines) {
    $ln++
    if ($line -imatch $BLACKLIST)                 { $violations.Add("  INTERDIT         | $rel : ligne $ln : $line") }
    if ($line -imatch '^\s*#import')              { $violations.Add("  IMPORT           | $rel : ligne $ln : $line") }
    if ($line -imatch '^\s*#include\s*<')         { $violations.Add("  INCLUDE <sys>    | $rel : ligne $ln -> $line") }
    elseif ($line -imatch '^\s*#include\s*"([^"]*)"') {
      $tgt = $matches[1]
      if (-not (Test-Include $rel $tgt))          { $violations.Add("  INCLUDE interdit | $rel : ligne $ln -> `"$tgt`"") }
    }
    elseif ($line -imatch '^\s*#include')         { $violations.Add("  INCLUDE malforme | $rel : ligne $ln -> $line") }
    # Regle Order*() : APPELS de fonction uniquement (`Order...(`), avec limite de
    # mot \b (parite stricte avec check_no_trading.sh). Les identifiants non
    # appeles (ENUM_ORDER_TYPE, ORDER_TYPE_BUY...) ne sont pas des appels.
    foreach ($m in ([regex]::Matches($line, '\b(Order[A-Za-z0-9_]+)\s*\(', 'IgnoreCase'))) {
      $name = $m.Groups[1].Value
      $tok  = $name.ToLower()
      if ($WHITELIST -notcontains $tok)           { $violations.Add("  ORDER*() hors WL | $rel : ligne $ln : $name") }
    }
  }
}

function Bad-Name([string]$p) { return ($p -match "[`t`n`r]") }

# --- Enumeration + politique liens symboliques -----------------------------
if ($MODE -eq 'staged') {
  & git -C $ROOT rev-parse --is-inside-work-tree 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Fail-Op "depot git invalide." }

  # Enumeration NUL-terminee (mode + chemin), lecture brute : aucun decoupage
  # ligne-a-ligne ; un nom contenant TAB/LF/CR reste dans un seul enregistrement.
  $z = Invoke-GitZ @('-C', $ROOT, 'ls-files', '-s', '-z', '--', 'src', 'tests')
  if ($z.Code -ne 0) { Fail-Op "git ls-files -s -z KO (code $($z.Code))." }
  # `git ls-files -s -z` termine CHAQUE enregistrement par un NUL : le decoupage
  # produit donc un dernier element vide (terminateur). Un index vide donne une
  # sortie vide => un seul element vide. SEUL cet element vide FINAL est tolere ;
  # tout element vide initial ou intermediaire (NUL en trop) = flux malforme => 2.
  $parts = $z.Out -split "`0"
  for ($i = 0; $i -lt $parts.Count; $i++) {
    $rec = $parts[$i]
    if ($rec -eq '') {
      if ($i -eq ($parts.Count - 1)) { continue }   # terminateur NUL final (ou index vide : @(''))
      Fail-Op "enregistrement vide inattendu (NUL initial/intermediaire, position $i) : flux git malforme."
    }
    # Format attendu : "<mode> <sha> <stage><TAB><chemin>". Toute deviation est
    # une anomalie operationnelle -> code 2 (fail-closed). On n'ignore JAMAIS
    # silencieusement un enregistrement inattendu.
    $tab = $rec.IndexOf("`t")
    if ($tab -lt 0) { Fail-Op "enregistrement git sans separateur TAB (malforme) : [$rec]" }
    $meta = $rec.Substring(0, $tab)
    $path = $rec.Substring($tab + 1)
    # Validation STRUCTURELLE complete des metadonnees avant extraction du mode :
    # mode octal (6 chiffres 0-7), sha hex (40=SHA-1 ou 64=SHA-256), stage 0-3.
    if ($meta -notmatch '^([0-7]{6}) ([0-9a-fA-F]{40}|[0-9a-fA-F]{64}) ([0-3])$') {
      Fail-Op "metadonnees git invalides (mode/sha/stage) : [$meta]"
    }
    $gitMode = $matches[1]
    if ($path -eq '') { Fail-Op "chemin git vide dans l'index (malforme)." }
    # rejet TAB/LF/CR AVANT tout filtrage (aucune source ignoree a cause du nom)
    if (Bad-Name $path) { Fail-Op "nom interdit (tab/lf/cr) dans l'index: $path" }
    if ($path -notmatch '\.(mq5|mqh)$') { continue }   # hors perimetre (apres validation structurelle)
    if ($gitMode -eq '120000') { $violations.Add("  SYMLINK interdit | $path (lien symbolique dans l'index)"); continue }
    try { $blob = & git -C $ROOT show (":" + $path) 2>$null } catch { Fail-Op "git show KO pour '$path'." }
    if ($LASTEXITCODE -ne 0) { Fail-Op "git show KO pour '$path'." }
    $items.Add([pscustomobject]@{ Rel = $path; Lines = @($blob) })
  }
} else {
  $src = Join-Path $ROOT 'src'
  if (-not (Test-Path -LiteralPath $src -PathType Container)) { Fail-Op "src/ absent ou inaccessible ($src)." }
  $roots = @($src)
  $testsDir = Join-Path $ROOT 'tests'
  if (Test-Path -LiteralPath $testsDir -PathType Container) { $roots += $testsDir }

  try { $all = Get-ChildItem -LiteralPath $roots -Recurse -Force -ErrorAction Stop } catch { Fail-Op "enumeration KO: $($_.Exception.Message)" }
  foreach ($f in $all) {
    $isLink = ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    $rel = ($f.FullName -replace '\\','/')
    $rel = $rel.Substring($ROOT.Length).TrimStart('/')
    if ($isLink) {
      if ($rel -match '\.(mq5|mqh)$' -or $f.PSIsContainer) { $violations.Add("  SYMLINK interdit | $rel") }
      else { $violations.Add("  SYMLINK interdit | $rel") }
      continue
    }
    if ($f.PSIsContainer) { continue }
    if ($rel -notmatch '\.(mq5|mqh)$') { continue }
    if (Bad-Name $rel) { Fail-Op "nom de fichier interdit (tab/newline): $rel" }
    try { $content = Get-Content -LiteralPath $f.FullName -ErrorAction Stop } catch { Fail-Op "lecture KO: $rel" }
    $items.Add([pscustomobject]@{ Rel = $rel; Lines = @($content) })
  }
}

# --- aucune source => ECHEC ------------------------------------------------
if ($items.Count -eq 0) {
  if ($violations.Count -gt 0) {
    Write-Output "[scan] ECHEC ($MODE) : aucune source analysable mais violation(s) detectee(s) :"
    $violations | ForEach-Object { Write-Output $_ }
    exit 1
  }
  Write-Error "[scan] ECHEC ($MODE): aucune source MQL5 (.mq5/.mqh) trouvee -- controle en echec par securite."
  exit 1
}

Write-Output "[scan] mode           : $MODE"
Write-Output "[scan] racine         : $ROOT"
Write-Output "[scan] liste blanche  : OrderCalcProfit OrderCalcMargin (insensible a la casse)"

foreach ($it in $items) { Scan-One $it.Rel $it.Lines }

if ($READERR) { Fail-Op "une ou plusieurs sources n'ont pas pu etre controlees (lecture)." }
if ($violations.Count -gt 0) {
  Write-Output "[scan] ECHEC ($MODE) : primitives/inclusions/liens interdits ($($items.Count) source(s) analysee(s)) :"
  $violations | ForEach-Object { Write-Output $_ }
  exit 1
}
Write-Output "[scan] OK ($MODE) : $($items.Count) source(s) MQL5 analysee(s), aucune primitive d'execution interdite."
exit 0

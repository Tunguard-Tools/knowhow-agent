<#
.SYNOPSIS
    Instalator knowhow agenta pre OpenCode - Tunguard RAG znalostna baza.

.DESCRIPTION
    Skopiruje plugin, instrukcie a prikaz do globalnej konfiguracie OpenCode.
    Vyzaduje OpenCode nainstalovany a pristup k RAG serveru (192.168.11.108:8100).

.PARAMETER ApiKey
    Bearer token pre RAG API. Ak nie je zadany, skusi ho precitat zo
    suboru knowhow.key v beznym umiestneni, inak vyzve na zadanie.

.PARAMETER SourceDir
    Adresar so zdrojovymi subormi (plugins/, instructions/, commands/).
    Predvolene: adresar tohto skriptu.

.PARAMETER SkipTest
    Skoci test pripojenia na RAG server.

.EXAMPLE
    .\install-knowhow.ps1 -ApiKey "tvoj-token"

.EXAMPLE
    .\install-knowhow.ps1 -SourceDir "\\server\zdielane\knowhow-agent" -ApiKey "token"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$ApiKey = "",

    [Parameter(Mandatory = $false)]
    [string]$SourceDir = $PSScriptRoot,

    [Parameter(Mandatory = $false)]
    [switch]$SkipTest
)

# -- Farby -----------------------------------------------------------
function Write-Info  { param([string]$Msg) Write-Host "  [i] $Msg" -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host "  [OK] $Msg" -ForegroundColor Green }
function Write-Warn  { param([string]$Msg) Write-Host "  [!] $Msg" -ForegroundColor Yellow }
function Write-Err   { param([string]$Msg) Write-Host "  [X] $Msg" -ForegroundColor Red }
function Write-Step  { param([string]$Msg) Write-Host "`n-- $Msg" -ForegroundColor White }

# -- Ciele ------------------------------------------------------------
$OpenCodeDir   = Join-Path $env:USERPROFILE ".config\opencode"
$PluginsDir    = Join-Path $OpenCodeDir "plugins"
$InstrDir      = Join-Path $OpenCodeDir "instructions"
$CmdsDir       = Join-Path $OpenCodeDir "commands"
$KeyFile       = Join-Path $OpenCodeDir "knowhow.key"

$RagServerUrl  = "http://192.168.11.108:8100"

$Files = @{
    "plugins\knowhow-rag.ts"      = Join-Path $SourceDir "plugins\knowhow-rag.ts"
    "instructions\knowhow.md"     = Join-Path $SourceDir "instructions\knowhow.md"
    "commands\knowhow.md"         = Join-Path $SourceDir "commands\knowhow.md"
}

# =====================================================================
Write-Host ""
Write-Host "  =============================================" -ForegroundColor Magenta
Write-Host "    KNOWHOW AGENT - OpenCode instalacia" -ForegroundColor Magenta
Write-Host "    Tunguard RAG - 192.168.11.108:8100" -ForegroundColor Magenta
Write-Host "  =============================================" -ForegroundColor Magenta
Write-Host ""

# -- 1. Kontrola OpenCode ----------------------------------------------
Write-Step "Kontrola predpokladov"

if (-not (Test-Path $OpenCodeDir)) {
    Write-Warn "Adresar $OpenCodeDir neexistuje."
    Write-Info "Vytvaram ho..."
    New-Item -ItemType Directory -Force -Path $OpenCodeDir | Out-Null
    Write-Ok "Vytvoreny: $OpenCodeDir"
} else {
    Write-Ok "OpenCode adresar najdeny: $OpenCodeDir"
}

# -- 2. Kontrola zdrojovych suborov ------------------------------------
Write-Step "Kontrola zdrojovych suborov"

$Missing = @()
foreach ($dest in $Files.Keys) {
    $src = $Files[$dest]
    if (-not (Test-Path $src)) {
        $Missing += $dest
    }
}

if ($Missing.Count -gt 0) {
    Write-Err "Chybajuce zdrojove subory:"
    foreach ($m in $Missing) { Write-Host "      $m" -ForegroundColor DarkRed }
    Write-Host ""
    Write-Info "Uisti sa, ze mas adresar so subormi:"
    Write-Host "      $SourceDir" -ForegroundColor Gray
    Write-Host "      |-- plugins\knowhow-rag.ts"
    Write-Host "      |-- instructions\knowhow.md"
    Write-Host "      +-- commands\knowhow.md"
    exit 1
}
Write-Ok "Vsetky zdrojove subory najdene."

# -- 3. Vytvorenie cielovych adresarov ---------------------------------
Write-Step "Vytvaranie adresarov"

foreach ($dir in @($PluginsDir, $InstrDir, $CmdsDir)) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Write-Info "Vytvoreny: $dir"
    } else {
        Write-Info "Existuje: $dir"
    }
}

# -- 4. Kopirovanie suborov -------------------------------------------
Write-Step "Kopirovanie suborov"

foreach ($dest in $Files.Keys) {
    $src = $Files[$dest]
    $dst = Join-Path $OpenCodeDir $dest

    if (Test-Path $dst) {
        # Zalohuj existujuci subor
        $bak = "$dst.bak"
        Copy-Item $dst $bak -Force
        Write-Warn "Zalohoval existujuci: $dest -> $dest.bak"
    }

    Copy-Item $src $dst -Force
    Write-Ok "$dest"
}

# -- 5. API kluc -------------------------------------------------------
Write-Step "API kluc"

if (-not $ApiKey) {
    # Skus precitat existujuci
    if (Test-Path $KeyFile) {
        $ApiKey = Get-Content $KeyFile -Raw -ErrorAction SilentlyContinue
        $ApiKey = $ApiKey.Trim()
        if ($ApiKey) {
            Write-Info "Pouzijem existujuci kluc zo: $KeyFile"
        }
    }
}

if (-not $ApiKey) {
    Write-Host ""
    Write-Host "  Ziskaj API kluc od administratora RAG servera." -ForegroundColor Yellow
    Write-Host "  Kluc je bearer token (napr. 549f12c698c8...)" -ForegroundColor Gray
    Write-Host ""
    $ApiKey = Read-Host "  Vloz API kluc (alebo Enter pre preskocenie)"
    $ApiKey = $ApiKey.Trim()
}

if ($ApiKey) {
    # Uloz kluc bez BOM
    [System.IO.File]::WriteAllText($KeyFile, $ApiKey, [System.Text.UTF8Encoding]::new($false))
    Write-Ok "Kluc ulozeny: $KeyFile"
} else {
    Write-Warn "Ziadny kluc - plugin bude zlyhat pri volani."
    Write-Info "Kluc mozes pridat neskor do: $KeyFile"
}

# -- 6. Test pripojenia ------------------------------------------------
if (-not $SkipTest -and $ApiKey) {
    Write-Step "Test pripojenia na RAG server"

    try {
        $headers = @{ Authorization = "Bearer $ApiKey" }
        $resp = Invoke-RestMethod -Uri "$RagServerUrl/info" -Headers $headers -TimeoutSec 10 -ErrorAction Stop
        Write-Ok "RAG server odpoveda!"
        if ($resp.collection) {
            Write-Info "Kolekcia: $($resp.collection)"
        }
        if ($resp.points_count) {
            Write-Info "Bodov: $($resp.points_count)"
        }
        if ($resp.status) {
            Write-Info "Stav: $($resp.status)"
        }
    } catch {
        Write-Err "Nepodarilo sa pripojit na RAG server: $_"
        Write-Info "Skontroluj:"
        Write-Info "  1. Si pripojeny na LAN (192.168.11.0/24)?"
        Write-Info "  2. Bezi RAG server? (docker ps na VM 105)"
        Write-Info "  3. Je kluc spravny?"
        Write-Warn "Instalacia bola dokoncena, ale server nie je dosiahnuteLny."
    }
} elseif (-not $ApiKey) {
    Write-Warn "Preskoceny test - chyba API kluc."
} else {
    Write-Info "Test pripojenia preskoceny (-SkipTest)."
}

# -- 7. Overenie instalacie --------------------------------------------
Write-Step "Overenie instalacie"

$AllOk = $true
foreach ($dest in $Files.Keys) {
    $dst = Join-Path $OpenCodeDir $dest
    if (Test-Path $dst) {
        $size = (Get-Item $dst).Length
        Write-Ok "$dest  ($size B)"
    } else {
        Write-Err "$dest  CHYBA"
        $AllOk = $false
    }
}

if (Test-Path $KeyFile) {
    $keyLen = (Get-Content $KeyFile -Raw).Trim().Length
    Write-Ok "knowhow.key  ($keyLen znakov)"
} else {
    Write-Warn "knowhow.key  chyba"
}

# -- 8. Zhrnutie -------------------------------------------------------
Write-Step "Dokoncene!"

if ($AllOk) {
    Write-Host ""
    Write-Host "  >>> Knowhow agent je nainstalovany." -ForegroundColor Green
    Write-Host ""
    Write-Host "  Dalsie kroky:" -ForegroundColor White
    Write-Host "    1. Restartuj OpenCode (alebo /reload)" -ForegroundColor Gray
    Write-Host "    2. Otestuj:  /mcps" -ForegroundColor Gray
    Write-Host "    3. Skus:     /knowhow Co vieme o tuneloch?" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  Dostupne nastroje:" -ForegroundColor White
    Write-Host "    knowhow.search      - rychlé hladanie (~0.5 s)" -ForegroundColor Gray
    Write-Host "    knowhow.ask         - syntetizovana odpoved (5-30 s)" -ForegroundColor Gray
    Write-Host "    knowhow.status      - statistiky indexu" -ForegroundColor Gray
    Write-Host "    knowhow.collections - zoznam kolekcii + predvolena" -ForegroundColor Gray
} else {
    Write-Host ""
    Write-Host "  >>> Instalacia nedokoncena - niektoré subory chybaju." -ForegroundColor Yellow
}

Write-Host ""
#requires -Version 5.1
<#
    Project Zomboid Build 42.23.0 + Project Viewpoint 0.1.7.2 3D build installer.
    Reproduces the 51-mod 3D build: downloads Workshop items with SteamCMD (anonymous),
    installs them into %USERPROFILE%\Zomboid\mods, applies mod.info patches,
    installs ZombieBuddy, patches the launcher, pre-approves Java mods and validates.

    Usage:
        powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install_pz3d.ps1 -GameDir "F:\Project Zomboid 42.23.0"
    Switches:
        -SkipDownload   use already downloaded %TEMP%\pz-steamcmd\steamapps\workshop\content\108600
        -SkipGamePatch  only install mods (do not touch game launcher files)
        -KeepOldMods    do not move existing foreign mods to mods_OLD_backup_*
#>
param(
    [Parameter(Mandatory = $true)][string]$GameDir,
    [string]$SteamCmdDir = (Join-Path $env:TEMP 'pz-steamcmd'),
    [switch]$SkipDownload,
    [switch]$SkipGamePatch,
    [switch]$KeepOldMods
)

$ErrorActionPreference = 'Stop'
$AppId = '108600'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $RepoRoot 'manifest\mods.json'
$defaultTxt = Join-Path $RepoRoot 'manifest\default.txt'
$zomboidDir = Join-Path $env:USERPROFILE 'Zomboid'
$modsDir = Join-Path $zomboidDir 'mods'
$approvalsPath = Join-Path $env:USERPROFILE '.zombie_buddy\mod_approvals.json'

function Write-Step([string]$m) { Write-Host "[install] $m" -ForegroundColor Cyan }
function Write-Ok([string]$m) { Write-Host "  [ok] $m" -ForegroundColor Green }
function Write-Warn2([string]$m) { Write-Host "  [warn] $m" -ForegroundColor Yellow }
function Set-TextNoBom([string]$path, [string]$text) {
    [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------- sanity checks
if (-not (Test-Path -LiteralPath $manifestPath)) { throw "manifest not found: $manifestPath" }
if (-not (Test-Path -LiteralPath $defaultTxt)) { throw "manifest/default.txt not found" }
if (-not (Test-Path -LiteralPath $GameDir)) { throw "GameDir not found: $GameDir" }
if (-not (Test-Path -LiteralPath (Join-Path $GameDir 'projectzomboid.jar'))) {
    Write-Warn2 "projectzomboid.jar not found in GameDir - is this a Project Zomboid 42.23 install?"
}
$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

# ---------------------------------------------------------------- 1. SteamCMD download
$contentDir = Join-Path $SteamCmdDir "steamapps\workshop\content\$AppId"
if ($SkipDownload) {
    Write-Step "SkipDownload: using $contentDir"
} else {
    $exe = Join-Path $SteamCmdDir 'steamcmd.exe'
    if (-not (Test-Path -LiteralPath $exe)) {
        Write-Step "Downloading SteamCMD..."
        New-Item -ItemType Directory -Force -Path $SteamCmdDir | Out-Null
        $zip = Join-Path $SteamCmdDir 'steamcmd.zip'
        Invoke-WebRequest -UseBasicParsing -Uri 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile $zip
        Expand-Archive -Path $zip -DestinationPath $SteamCmdDir -Force
        if (-not (Test-Path -LiteralPath $exe)) { throw "steamcmd.exe not found after extraction: $exe" }
    }
    New-Item -ItemType Directory -Force -Path $contentDir | Out-Null
    $failed = @()
    Push-Location $SteamCmdDir
    try {
        foreach ($m in $manifest) {
            $id = [string]$m.workshop_id
            $dest = Join-Path $contentDir $id
            if (Test-Path -LiteralPath $dest) { Write-Ok "workshop $id already downloaded ($($m.title))"; continue }
            $ok = $false
            for ($try = 1; $try -le 2; $try++) {
                Write-Step "SteamCMD workshop $id ($($m.title)) attempt $try"
                & $exe +login anonymous +workshop_download_item $AppId $id +quit | Out-Null
                if (Test-Path -LiteralPath $dest) { $ok = $true; break }
                Start-Sleep -Seconds 2
            }
            if ($ok) { Write-Ok "downloaded $id" } else { $failed += $id }
        }
    } finally { Pop-Location }
    if ($failed.Count -gt 0) { throw "Failed to download workshop items: $($failed -join ', ')" }
}

# ---------------------------------------------------------------- 2. prepare user mods dir
$folders = @()
foreach ($m in $manifest) { foreach ($f in $m.folders) { $folders += [string]$f } }
$folders = @($folders | Select-Object -Unique)

if (Test-Path -LiteralPath $modsDir) {
    $existingDirs = @(Get-ChildItem -LiteralPath $modsDir -Directory -ErrorAction SilentlyContinue)
    $foreign = @($existingDirs | Where-Object { $folders -notcontains $_.Name })
    if ($foreign.Count -gt 0) {
        if ($KeepOldMods) {
            Write-Warn2 "$($foreign.Count) foreign mod folder(s) in $modsDir left in place (-KeepOldMods)"
        } else {
            $leaf = 'mods_OLD_backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
            Write-Step "Moving existing mods folder to $leaf (rollback copy)"
            Rename-Item -LiteralPath $modsDir -NewName $leaf
        }
    }
}
if (-not (Test-Path -LiteralPath $modsDir)) { New-Item -ItemType Directory -Force -Path $modsDir | Out-Null }

# ---------------------------------------------------------------- 3. copy mods from workshop content
Write-Step "Copying mod folders into $modsDir"
$copied = 0
foreach ($m in $manifest) {
    $id = [string]$m.workshop_id
    foreach ($f in $m.folders) {
        $f = [string]$f
        $src = Join-Path $contentDir "$id\mods\$f"
        $dst = Join-Path $modsDir $f
        if (-not (Test-Path -LiteralPath $src)) {
            # some packages keep the mod folder directly under the item root
            $alt = Join-Path $contentDir "$id\$f"
            if (Test-Path -LiteralPath $alt) { $src = $alt } else { throw "Mod folder '$f' not found in workshop item $id ($src)" }
        }
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
        $copied++
    }
}
Write-Ok "copied $copied mod folders ($($folders.Count) unique names)"

# ---------------------------------------------------------------- 4. mod.info patches
Write-Step "Applying mod.info patches"
function Patch-ModInfo([string]$relPath, [string]$pattern, [string]$replacement, [string]$label) {
    $p = Join-Path $modsDir $relPath
    if (-not (Test-Path -LiteralPath $p)) { Write-Warn2 "not found (skip): $relPath"; return }
    $t = [System.IO.File]::ReadAllText($p)
    $n = [regex]::Replace($t, $pattern, $replacement)
    if ($n -ne $t) { Set-TextNoBom $p $n; Write-Ok "patched $relPath - $label" }
    else { Write-Ok "already ok $relPath - $label" }
}

# ViewpointBarricade was renamed upstream to VPBarricadeFix
Patch-ModInfo 'Barricades3D\common\mod.info' '(?m)^((?:\s*(?:require|loadModAfter)\s*=)[^\r\n]*?)ViewpointBarricade\b' '$1VPBarricadeFix' 'require/loadModAfter ViewpointBarricade -> VPBarricadeFix'
# versionMax bumps for 42.23
Patch-ModInfo 'ViewpointVisualFixes\42\mod.info' '(?m)^versionMax=42\.22\s*$' 'versionMax=42.23' 'versionMax 42.22 -> 42.23'
# True Damage ships id with a space, which breaks default.txt parsing and empties the list
Patch-ModInfo 'True Damage\mod.info' '(?m)^id=True Damage\s*$' 'id=TrueDamage' 'id=True Damage -> TrueDamage'
Patch-ModInfo 'True Damage\42\mod.info' '(?m)^id=True Damage\s*$' 'id=TrueDamage' 'id=True Damage -> TrueDamage'

# ---------------------------------------------------------------- 4b. Java class patches (42.23 / Viewpoint 0.1.7.2 compatibility)
# Overlay layout: patches\jars\<jar path relative to mods dir>.jar\<entry path inside jar>
$patchesRoot = Join-Path $RepoRoot 'patches\jars'
if (Test-Path -LiteralPath $patchesRoot) {
    Write-Step 'Applying Java class patches'
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $jarPatchDirs = @(Get-ChildItem -LiteralPath $patchesRoot -Directory | Where-Object { $_.Name.EndsWith('.jar') })
    foreach ($jd in $jarPatchDirs) {
        $jarRel = $jd.Name.Substring(0, $jd.Name.Length - 4)
        $jar = Join-Path $modsDir $jarRel
        if (-not (Test-Path -LiteralPath $jar)) { Write-Warn2 "jar not found (skip): $jarRel"; continue }
        $bak = "$jar.bak_43fix"
        if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $jar -Destination $bak }
        $zip = [System.IO.Compression.ZipFile]::Open($jar, [System.IO.Compression.ZipArchiveMode]::Update)
        $nClass = 0
        try {
            $files = @(Get-ChildItem -LiteralPath $jd.FullName -Recurse -File -Filter '*.class')
            foreach ($f in $files) {
                $entryName = $f.FullName.Substring($jd.FullName.Length + 1).Replace('\', '/')
                $old = $zip.GetEntry($entryName)
                if ($old) { $old.Delete() }
                $ne = $zip.CreateEntry($entryName, [System.IO.Compression.CompressionLevel]::Optimal)
                $s = $ne.Open()
                $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
                $s.Write($bytes, 0, $bytes.Length)
                $s.Close()
                $nClass++
            }
        } finally { $zip.Dispose() }
        Write-Ok "patched $jarRel ($nClass class files)"
    }
}

# ---------------------------------------------------------------- 5. ZombieBuddy + launcher patch
if (-not $SkipGamePatch) {
    Write-Step "Installing ZombieBuddy and patching launcher in $GameDir"
    $zbLibs = Join-Path $modsDir 'ZombieBuddy\libs'
    foreach ($f in @('ZombieBuddy.jar', 'ZombieBuddy.jar.zbs', 'zbNative.dll')) {
        $src = Join-Path $zbLibs $f
        if (Test-Path -LiteralPath $src) {
            Copy-Item -LiteralPath $src -Destination (Join-Path $GameDir $f) -Force
            Write-Ok "copied $f"
        } else { Write-Warn2 "ZombieBuddy file missing: $src" }
    }

    $bat = Join-Path $GameDir 'ProjectZomboid64.bat'
    if (Test-Path -LiteralPath $bat) {
        $orig = $bat + '.bak_orig'
        if (-not (Test-Path -LiteralPath $orig)) { Copy-Item -LiteralPath $bat -Destination $orig -Force }
        $t = [System.IO.File]::ReadAllText($bat)
        if ($t -notmatch '(?m)^SET _JAVA_OPTIONS=-javaagent:ZombieBuddy\.jar') {
            $t = [regex]::Replace($t, '(?m)^(@cd /d "%~dp0"\r?\n)', "`$1SET _JAVA_OPTIONS=-javaagent:ZombieBuddy.jar`r`n")
        }
        # -agentlib:zbNative must be the FIRST jvm option on the java.exe line (and no '--' before -D)
        $t = [regex]::Replace($t, '("\.\\jre64\\bin\\java\.exe"\s+)(?!-agentlib:zbNative)', '$1-agentlib:zbNative ')
        $t = [regex]::Replace($t, '-agentlib:zbNative\s+--\s+', '-agentlib:zbNative ')
        $t = $t -replace '-Xmx\d+m', '-Xmx6144m'
        Set-TextNoBom $bat $t
        Write-Ok "patched ProjectZomboid64.bat (-agentlib:zbNative, _JAVA_OPTIONS, -Xmx6144m)"
    } else { Write-Warn2 "ProjectZomboid64.bat not found" }

    $json = Join-Path $GameDir 'ProjectZomboid64.json'
    if (Test-Path -LiteralPath $json) {
        $orig = $json + '.bak_orig'
        if (-not (Test-Path -LiteralPath $orig)) { Copy-Item -LiteralPath $json -Destination $orig -Force }
        $j = Get-Content -LiteralPath $json -Raw | ConvertFrom-Json
        $va = @($j.vmArgs)
        if ($va -notcontains '-agentlib:zbNative') { $va = @('-agentlib:zbNative') + $va }
        $va = @($va | ForEach-Object { if ($_ -match '^-Xmx\d+m$') { '-Xmx6144m' } else { $_ } })
        $j.vmArgs = $va
        Set-TextNoBom $json ($j | ConvertTo-Json -Depth 10)
        Write-Ok "patched ProjectZomboid64.json (vmArgs)"
    } else { Write-Warn2 "ProjectZomboid64.json not found" }

    $ws = New-Object -ComObject WScript.Shell
    try {
        $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Project Zomboid 42.23 3D.lnk'
        $sc = $ws.CreateShortcut($lnk)
        $sc.TargetPath = $bat
        $sc.WorkingDirectory = $GameDir
        $sc.IconLocation = (Join-Path $GameDir 'ProjectZomboid64.exe') + ',0'
        $sc.Description = 'Project Zomboid 42.23 + Project Viewpoint 3D (51 mods)'
        $sc.Save()
        Write-Ok "desktop shortcut created: $lnk"
    } catch { Write-Warn2 "could not create desktop shortcut: $($_.Exception.Message)" }
}

# ---------------------------------------------------------------- 6. ZombieBuddy JAR approvals
Write-Step "Merging ZombieBuddy JAR approvals into $approvalsPath"
function Get-ApprovalEntries([string]$modsRoot) {
    $best = @{}
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    foreach ($d in @(Get-ChildItem -LiteralPath $modsRoot -Directory)) {
        foreach ($mi in @(Get-ChildItem -LiteralPath $d.FullName -Recurse -Filter 'mod.info' -ErrorAction SilentlyContinue)) {
            $rel = $mi.Directory.FullName.Substring($d.FullName.Length).TrimStart('\')
            if ($rel -match '\\') { continue }
            $score = -1.0
            if ($rel -eq '') { $score = 0.0 }
            elseif ($rel -eq 'common') { $score = 0.1 }
            elseif ($rel -match '^\d+(\.\d+)*$') {
                $v = 0.0
                if ([double]::TryParse($rel, [System.Globalization.NumberStyles]::Float, $inv, [ref]$v)) {
                    if ($v -le 42.23) { $score = $v } else { continue }
                } else { continue }
            } else { continue }
            $txt = [System.IO.File]::ReadAllText($mi.FullName)
            if ($txt -notmatch '(?m)^\s*id\s*=\s*(.+?)\s*$') { continue }
            $id = $Matches[1]
            if ($txt -notmatch '(?m)^\s*javaJarFile\s*=\s*(.+?)\s*$') { continue }
            $jf = $Matches[1] -replace '/', '\'
            $jar = [System.IO.Path]::GetFullPath((Join-Path $mi.Directory.FullName $jf))
            if (-not (Test-Path -LiteralPath $jar)) {
                $leaf = Split-Path -Leaf $jf
                $hits = @(Get-ChildItem -LiteralPath $d.FullName -Recurse -File -Filter $leaf -ErrorAction SilentlyContinue | Sort-Object FullName -Descending)
                if ($hits.Count -gt 0) { $jar = $hits[0].FullName }
            }
            if (-not (Test-Path -LiteralPath $jar)) { continue }
            if (-not $best.ContainsKey($id) -or $score -gt $best[$id].score) {
                $best[$id] = @{ score = $score; jar = $jar }
            }
        }
    }
    $list = @()
    foreach ($id in @($best.Keys | Sort-Object)) {
        $h = (Get-FileHash -LiteralPath $best[$id].jar -Algorithm SHA256).Hash.ToLowerInvariant()
        $list += [pscustomobject]@{ id = $id; jar_hash = $h; decision = $true }
    }
    return $list
}

$newEntries = @(Get-ApprovalEntries $modsDir)
$approvalsDir = Split-Path -Parent $approvalsPath
if (-not (Test-Path -LiteralPath $approvalsDir)) { New-Item -ItemType Directory -Force -Path $approvalsDir | Out-Null }
$data = $null
if (Test-Path -LiteralPath $approvalsPath) {
    Copy-Item -LiteralPath $approvalsPath -Destination ($approvalsPath + '.bak_' + (Get-Date -Format 'yyyyMMdd_HHmmss')) -Force
    try { $data = Get-Content -LiteralPath $approvalsPath -Raw | ConvertFrom-Json } catch { $data = $null }
}
$fmt = 2
if ($data -and $data.formatVersion) { $fmt = $data.formatVersion }
$list = New-Object System.Collections.ArrayList
$seenIds = @{}
if ($data) {
    foreach ($m in @($data.mods)) {
        if ($seenIds.ContainsKey($m.id)) { continue }
        $seenIds[$m.id] = $true
        [void]$list.Add($m)
    }
}
$added = 0; $updated = 0
foreach ($e in $newEntries) {
    $existing = $null
    foreach ($m in $list) { if ($m.id -eq $e.id) { $existing = $m; break } }
    if ($existing) {
        if ($existing.jar_hash -ne $e.jar_hash -or $existing.decision -ne $true) {
            $existing.jar_hash = $e.jar_hash
            $existing.decision = $true
            $updated++
        }
    } else { [void]$list.Add($e); $added++ }
}
$out = [pscustomobject]@{ formatVersion = $fmt; mods = @($list) }
Set-TextNoBom $approvalsPath ($out | ConvertTo-Json -Depth 6)
Write-Ok "JAR approvals: $($newEntries.Count) active mod jars scanned, $added added, $updated updated, total $($list.Count)"

# ---------------------------------------------------------------- 7. active mod list
Copy-Item -LiteralPath $defaultTxt -Destination (Join-Path $modsDir 'default.txt') -Force
Write-Ok "default.txt written to $modsDir"

# ---------------------------------------------------------------- 8. validation
Write-Step "Validating installed mods"
$activeIds = @()
foreach ($line in (Get-Content -LiteralPath $defaultTxt -Encoding ASCII)) {
    if ($line -match '^\s*mod\s*=\s*(.+?),?\s*$') { $activeIds += $Matches[1].TrimEnd(',') }
}
$installedIds = @{}
$brokenIds = @()
foreach ($d in @(Get-ChildItem -LiteralPath $modsDir -Directory)) {
    foreach ($mi in @(Get-ChildItem -LiteralPath $d.FullName -Recurse -Filter 'mod.info' -ErrorAction SilentlyContinue)) {
        $txt = [System.IO.File]::ReadAllText($mi.FullName)
        if ($txt -match '(?m)^\s*id\s*=\s*(.+?)\s*$') {
            $id = $Matches[1]
            if ($id -notmatch '^[A-Za-z0-9_.\-]+$') { $brokenIds += "$id ($($mi.FullName))" }
            $installedIds[$id] = $true
        }
    }
}
$missing = @($activeIds | Where-Object { -not $installedIds.ContainsKey($_) })
$problems = @()
foreach ($id in $activeIds) {
    $mi = Get-ChildItem -LiteralPath $modsDir -Recurse -Filter 'mod.info' -ErrorAction SilentlyContinue | Where-Object {
        ([System.IO.File]::ReadAllText($_.FullName) -match ('(?m)^\s*id\s*=\s*' + [regex]::Escape($id) + '\s*$'))
    } | Select-Object -First 1
    if (-not $mi) { continue }
    $txt = [System.IO.File]::ReadAllText($mi.FullName)
    foreach ($m in [regex]::Matches($txt, '(?m)^\s*(?:require|loadModAfter)\s*=\s*(.+?)\s*$')) {
        foreach ($dep in ($m.Groups[1].Value -split ',')) {
            $d = $dep.Trim().TrimStart('\')
            if ($d -and -not $installedIds.ContainsKey($d) -and $activeIds -notcontains $d) {
                # ignore missing optional/known-excluded references; only report required deps
                if ($m.Value -match 'require') { $problems += "$id requires missing mod '$d'" }
            }
        }
    }
}

Write-Host ""
Write-Host "=========== SUMMARY ===========" -ForegroundColor Cyan
Write-Host "Game dir:            $GameDir"
Write-Host "User mods dir:       $modsDir"
Write-Host "Active mods (list):  $($activeIds.Count)"
Write-Host "Installed folders:   $((Get-ChildItem -LiteralPath $modsDir -Directory).Count)"
Write-Host "JAR approvals:       $($list.Count)"
if ($brokenIds.Count -gt 0) { Write-Warn2 ("invalid mod ids: " + ($brokenIds -join '; ')) }
if ($missing.Count -gt 0) { Write-Warn2 ("active ids with no mod.info in mods dir: " + ($missing -join ', ')) }
if ($problems.Count -gt 0) { Write-Warn2 ("dependency warnings: " + ($problems -join '; ')) }
if ($brokenIds.Count -eq 0 -and $missing.Count -eq 0 -and $problems.Count -eq 0) {
    Write-Host "VALIDATION OK: all $($activeIds.Count) active mods are present, ids valid, dependencies satisfied." -ForegroundColor Green
}
Write-Host ""
Write-Host "Next: launch ProjectZomboid64.exe (or the desktop shortcut). After ~40s check the newest"
Write-Host "log in $zomboidDir\Logs for: [ZB] ZomboidFileSystem.loadMods(51 mods)"
Write-Host "and [ViewpointCompleteFixes] loading 9 fixes."

<#
.SYNOPSIS
    Fixes Dawn of War II / Chaos Rising / Retribution crash (0xC0000409) in DivxDecoder.dll
    on modern CPUs with 48-character CPUID brand strings (e.g., AMD Ryzen with Radeon Graphics).

.DESCRIPTION
    Patches 1 byte (jb -> jmp, 0x72 -> 0xEB) in DivxDecoder.dll so it skips the buggy
    unbounded strcpy() of the 48-byte CPUID brand string that overflows the stack cookie.
    Automatically creates a .bak backup before modifying any file.

.EXAMPLE
    .\fix_divx.ps1
    .\fix_divx.ps1 -Path "D:\SteamLibrary\steamapps\common\Dawn of War 2\DivxDecoder.dll"
    .\fix_divx.ps1 -Restore
#>

param(
    [string]$Path,
    [switch]$Restore
)

$ErrorActionPreference = "Stop"

# Byte signature in DivxDecoder.dll (works for both DoW II 434 KB and Retribution 503 KB builds):
#   81 7C 24 04 04 00 00 80  cmp dword ptr [esp+4], 80000004h
#   72 65                    jb  short +0x65   <-- patch 0x72 -> 0xEB (jmp)
#   B8 02 00 00 80           mov eax, 80000002h
#   0F A2                    cpuid
$origPattern    = [byte[]](0x81,0x7C,0x24,0x04,0x04,0x00,0x00,0x80, 0x72, 0x65,0xB8,0x02,0x00,0x00,0x80,0x0F,0xA2)
$patchedPattern = [byte[]](0x81,0x7C,0x24,0x04,0x04,0x00,0x00,0x80, 0xEB, 0x65,0xB8,0x02,0x00,0x00,0x80,0x0F,0xA2)
$patchOffsetInPattern = 8

function Find-Pattern([byte[]]$Data, [byte[]]$Pattern) {
    $matchesList = @()
    $limit = $Data.Length - $Pattern.Length
    for ($i = 0; $i -le $limit; $i++) {
        if ($Data[$i] -ne $Pattern[0]) { continue }
        $ok = $true
        for ($j = 1; $j -lt $Pattern.Length; $j++) {
            if ($Data[$i + $j] -ne $Pattern[$j]) { $ok = $false; break }
        }
        if ($ok) { $matchesList += $i }
    }
    return $matchesList
}

function Get-SteamLibraryFolders {
    $libs = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $steamReg = Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -Name "SteamPath" -ErrorAction SilentlyContinue
    if ($steamReg -and $steamReg.SteamPath) {
        $steamRoot = $steamReg.SteamPath -replace '/', '\'
        [void]$libs.Add($steamRoot)
        $vdf = Join-Path $steamRoot "steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            $content = Get-Content $vdf -Raw
            foreach ($m in [regex]::Matches($content, '"path"\s+"([^"]+)"')) {
                [void]$libs.Add(($m.Groups[1].Value -replace '\\\\', '\'))
            }
        }
    }
    return $libs
}

function Find-TargetDlls {
    $targets = @()
    if ($Path) {
        if (Test-Path $Path -PathType Container) {
            $dll = Join-Path $Path "DivxDecoder.dll"
            if (Test-Path $dll) { $targets += $dll }
        } elseif (Test-Path $Path -PathType Leaf) {
            $targets += (Resolve-Path $Path).Path
        } else {
            Write-Warning "Path not found: $Path"
        }
        return $targets
    }

    # Check current directory first
    $localDll = Join-Path (Get-Location) "DivxDecoder.dll"
    if (Test-Path $localDll) { $targets += $localDll }

    # Scan Steam libraries for Dawn of War II installations
    foreach ($lib in (Get-SteamLibraryFolders)) {
        $common = Join-Path $lib "steamapps\common"
        if (!(Test-Path $common)) { continue }
        Get-ChildItem $common -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'Dawn of War' } |
            ForEach-Object {
                $dll = Join-Path $_.FullName "DivxDecoder.dll"
                if ((Test-Path $dll) -and ($targets -notcontains $dll)) {
                    $targets += $dll
                }
            }
    }
    return $targets
}

$dlls = Find-TargetDlls
if ($dlls.Count -eq 0) {
    Write-Host "No DivxDecoder.dll found automatically." -ForegroundColor Yellow
    Write-Host "Place this script in your Dawn of War 2 folder or pass -Path <path-to-DivxDecoder.dll>."
    exit 1
}

foreach ($dll in $dlls) {
    Write-Host "`nTarget: $dll" -ForegroundColor Cyan
    $backup = "$dll.bak"

    if ($Restore) {
        if (Test-Path $backup) {
            Copy-Item $backup $dll -Force
            Write-Host "  [OK] Restored from backup ($backup)." -ForegroundColor Green
        } else {
            Write-Host "  [SKIP] No backup file found." -ForegroundColor Yellow
        }
        continue
    }

    $bytes = [System.IO.File]::ReadAllBytes($dll)
    $already = Find-Pattern $bytes $patchedPattern
    if ($already.Count -eq 1) {
        Write-Host "  [OK] Already patched at 0x$('{0:X}' -f ($already[0] + $patchOffsetInPattern))." -ForegroundColor Green
        continue
    }

    $hits = Find-Pattern $bytes $origPattern
    if ($hits.Count -ne 1) {
        Write-Host "  [SKIP] Signature not found (matches: $($hits.Count)). Unsupported DivxDecoder.dll version." -ForegroundColor Yellow
        continue
    }

    $patchAddr = $hits[0] + $patchOffsetInPattern
    if (!(Test-Path $backup)) {
        Copy-Item $dll $backup
        Write-Host "  Backup created: $backup"
    }

    $bytes[$patchAddr] = 0xEB
    [System.IO.File]::WriteAllBytes($dll, $bytes)
    Write-Host "  [FIXED] Patched 1 byte at 0x$('{0:X}' -f $patchAddr) (0x72 -> 0xEB)." -ForegroundColor Green
}

Write-Host "`nDone!" -ForegroundColor Green

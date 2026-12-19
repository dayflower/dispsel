<#
.SYNOPSIS
Packages the release build of dispsel.exe with the DLLs it needs.

.DESCRIPTION
Copies dispsel.exe, LICENSE and THIRD-PARTY-NOTICES.txt to the output directory, then follows the DLL
dependencies of dispsel.exe (with dumpbin /dependents) and copies every
dependency found in the Swift runtime directory, recursively. System DLLs are
not copied. The Swift runtime directory also holds the Visual C++ runtime DLLs,
so they are bundled when needed.

Fails if a bundled DLL is not listed in THIRD-PARTY-NOTICES.txt; regenerate it
with .github/windows/generate-third-party-notices.sh and update its file list.

Run after `swift build -c release`, with the Swift toolchain in PATH.

.PARAMETER OutputDir
Directory to put the package files in. Created if missing.
#>
param(
    [Parameter(Mandatory = $true)]
    [string] $OutputDir
)

$ErrorActionPreference = 'Stop'

$binPath = swift build -c release --show-bin-path
$exe = Join-Path $binPath 'dispsel.exe'
if (-not (Test-Path $exe)) {
    throw "dispsel.exe not found in $binPath (run 'swift build -c release' first)"
}

$swiftCore = where.exe swiftCore.dll | Select-Object -First 1
if (-not $swiftCore) {
    throw 'Swift runtime (swiftCore.dll) not found in PATH'
}
$runtimeDir = Split-Path $swiftCore
Write-Host "Swift runtime: $runtimeDir"

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$dumpbin = & $vswhere -latest -products * -find 'VC\Tools\MSVC\**\bin\Hostx64\x64\dumpbin.exe' |
    Select-Object -First 1
if (-not $dumpbin) {
    throw 'dumpbin.exe not found (Visual Studio C++ tools are required)'
}

# DLL names imported by an executable or DLL (including delay-load imports)
function Get-Dependents([string] $Path) {
    & $dumpbin /nologo /dependents $Path |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -match '^[\w.-]+\.dll$' }
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
Copy-Item $exe $OutputDir
Copy-Item (Join-Path $PSScriptRoot '..\..\LICENSE') $OutputDir
$noticesPath = Join-Path $PSScriptRoot '..\windows\THIRD-PARTY-NOTICES.txt'
Copy-Item $noticesPath $OutputDir

$bundled = @{}
$queue = [System.Collections.Generic.Queue[string]]::new()
$queue.Enqueue($exe)

while ($queue.Count -gt 0) {
    $current = $queue.Dequeue()
    foreach ($dll in Get-Dependents $current) {
        $key = $dll.ToLowerInvariant()
        if ($bundled.ContainsKey($key)) {
            continue
        }

        $candidate = Join-Path $runtimeDir $dll
        if (Test-Path $candidate) {
            $bundled[$key] = $true
            Copy-Item $candidate $OutputDir
            $queue.Enqueue($candidate)
        }
    }
}

# Every bundled DLL must be covered by the third-party notices
$notices = Get-Content -Raw $noticesPath
$unlisted = Get-ChildItem $OutputDir -Filter *.dll |
    Where-Object { $notices.IndexOf($_.Name, [StringComparison]::OrdinalIgnoreCase) -lt 0 } |
    ForEach-Object { $_.Name }
if ($unlisted) {
    throw "Bundled DLL(s) not listed in THIRD-PARTY-NOTICES.txt: $($unlisted -join ', ')"
}

Write-Host "Bundled $($bundled.Count) DLL(s):"
Get-ChildItem $OutputDir | Sort-Object Name | Format-Table Name, Length -AutoSize | Out-String | Write-Host

exit 0

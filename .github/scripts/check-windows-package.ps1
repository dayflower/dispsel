<#
.SYNOPSIS
Checks that a packaged dispsel.exe runs with only the bundled DLLs.

.DESCRIPTION
Removes the Swift toolchain and runtime from PATH, then runs dispsel.exe from
the package directory. A missing DLL makes the process fail to start with
STATUS_DLL_NOT_FOUND (0xC0000135) or a similar loader error.

`dispsel list` is also run: on a machine without monitors it fails with
"No displays found" (exit code 1), which still shows that the display
enumeration code loads and runs.

.PARAMETER PackageDir
Directory that holds dispsel.exe and its DLLs.
#>
param(
    [Parameter(Mandatory = $true)]
    [string] $PackageDir
)

$ErrorActionPreference = 'Stop'

$env:Path = ($env:Path -split ';' | Where-Object { $_ -notmatch '\\Swift\\' }) -join ';'
$exe = Join-Path $PackageDir 'dispsel.exe'

& $exe --version
if ($LASTEXITCODE -ne 0) {
    throw "dispsel.exe --version failed with exit code $LASTEXITCODE"
}

& $exe --help
if ($LASTEXITCODE -ne 0) {
    throw "dispsel.exe --help failed with exit code $LASTEXITCODE"
}

& $exe list
if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 1) {
    throw "dispsel.exe list failed with exit code $LASTEXITCODE"
}

Write-Host 'Package check passed'

# Reset $LASTEXITCODE (1 from `dispsel list`), which GitHub Actions uses as the step result
exit 0

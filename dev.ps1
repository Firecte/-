#requires -Version 7.0
[CmdletBinding()]
param(
    [switch]$Test,
    [switch]$Package
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or -not [Environment]::Is64BitProcess) {
    throw 'Run this script using 64-bit PowerShell 7 on Windows.'
}
if (-not (Test-Path -LiteralPath 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe')) {
    throw 'The .NET Framework x64 compiler is missing. Check the compiler path in work/build.ps1.'
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot 'work')
try {
    & .\build.ps1
    if ($LASTEXITCODE -ne 0) { throw 'Compilation failed.' }
    Write-Host 'Ready: work/EmberGroveMP.exe'

    if ($Test) {
        Write-Host 'Gameplay regression'
        & .\Test.exe features
        if ($LASTEXITCODE -ne 0) { throw 'Gameplay regression failed.' }
        Write-Host 'Offscreen frame pacing'
        & .\Test.exe pace
        if ($LASTEXITCODE -ne 0) { throw 'Frame pacing regression failed.' }
        Write-Host 'Loopback multiplayer regression'
        & .\Test.exe
        if ($LASTEXITCODE -ne 0) { throw 'Multiplayer regression failed.' }
    }

    if ($Package) {
        & .\package.ps1
        $installer = Join-Path $PSScriptRoot 'outputs/EmberGroveMP-Setup.msi'
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $installer -PathType Leaf)) {
            throw 'Packaging failed.'
        }
        Write-Host "Ready: $installer"
    }
}
finally {
    Pop-Location
}

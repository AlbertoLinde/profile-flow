[CmdletBinding()]
param([switch]$InstallToolchain)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if ($InstallToolchain -and !(Get-Command swift -ErrorAction SilentlyContinue)) {
        & winget install --id Microsoft.VisualStudio.2022.Community --exact --source winget --custom "--add Microsoft.VisualStudio.Component.Windows11SDK.22621 --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.VC.Tools.ARM64"
        if ($LASTEXITCODE -ne 0) { throw 'Check the Visual Studio C++ toolchain installation.' }
        & winget install --id Swift.Toolchain --exact --source winget
        if ($LASTEXITCODE -ne 0) { throw 'Swift Toolchain installation failed.' }
        $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
    }
    if (!(Get-Command swift -ErrorAction SilentlyContinue)) {
        throw 'Swift is unavailable. Follow https://www.swift.org/install/windows/ and reopen your terminal.'
    }
    & swift test
    if ($LASTEXITCODE -ne 0) { throw 'Core tests failed.' }
    & swift build -c release --product ProfileFlowCore
    if ($LASTEXITCODE -ne 0) { throw 'Core build failed.' }
    $bin = (& swift build -c release --show-bin-path | Select-Object -Last 1)
    $out = Join-Path $PWD 'dist-swift'
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    Copy-Item (Join-Path $bin 'ProfileFlowCore.dll') $out -Force
    Get-ChildItem $bin -Directory -Filter '*.resources' | Copy-Item -Destination $out -Recurse -Force
    $env:SWIFT_ENGINE='1'
    & .\Windows\build.ps1
    if ($LASTEXITCODE -ne 0) { throw 'Windows client build failed.' }
    & node .\Windows\HostTests.cjs (Join-Path $out 'ProfileFlow.exe')
    if ($LASTEXITCODE -ne 0) { throw 'Swift bridge integration failed.' }
    Write-Host "Built $out\ProfileFlow.exe with the Swift rule matcher."
} finally {
    Remove-Item Env:\SWIFT_ENGINE -ErrorAction SilentlyContinue
    Pop-Location
}

[CmdletBinding()]
param([string]$OutputPath)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
    $compiler = "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
    $target = if ($env:SWIFT_ENGINE -eq '1') { '..\dist-swift\ProfileFlow.exe' } else { 'ProfileFlow.exe' }
    if ($OutputPath) { $target = $OutputPath }
    $options = @('/nologo','/optimize+','/nowarn:0649','/codepage:65001','/target:winexe','/platform:x64',"/out:$target",
      '/win32manifest:ProfileFlow.manifest','/win32icon:ProfileFlow.ico','/r:System.Web.Extensions.dll','/resource:ProfileFlow.ico,ProfileFlow.ico','/resource:..\Engine\public_suffix_list.dat,suffixes',
      '/resource:..\Engine\public_suffix.md,license')
    foreach ($item in @('bridge.js','_runtime/react.js','_runtime/react-dom.js','_runtime/support.js','MenuBar.dc.html','Rules.dc.html','Profiles.dc.html','Onboarding.dc.html','Settings.dc.html','Picker.dc.html')) {
        $path = $item.Replace('/','\')
        $options += "/resource:ui\$path,$item"
    }
    if ($env:SWIFT_ENGINE -eq '1') {
        $options += @('/define:SWIFT_ENGINE','..\SwiftBridge\SwiftMatch.cs')
    }
    $info = $null
    if ($env:PF_VERSION) {
        if ($env:PF_VERSION -notmatch '^[0-9]{1,4}\.[0-9]{1,4}(\.[0-9]{1,4})?$') { throw 'Invalid version' }
        $info = Join-Path ([IO.Path]::GetTempPath()) ("ProfileFlow-{0}.cs" -f [Guid]::NewGuid())
        $version = $env:PF_VERSION
        @"
using System.Reflection;
[assembly: AssemblyVersion("$version")]
[assembly: AssemblyInformationalVersion("$version")]
[assembly: AssemblyProduct("ProfileFlow")]
"@ | Set-Content -LiteralPath $info -Encoding UTF8
        $options += $info
    }
    try { & $compiler @options Host.cs Engine.cs Tray.cs TrayMenu.cs DefaultBrowser.cs }
    finally { if ($info) { Remove-Item -LiteralPath $info } }
    if ($LASTEXITCODE -ne 0) { throw 'Windows client compilation failed.' }
} finally { Pop-Location }

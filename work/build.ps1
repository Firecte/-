param([switch]$RunTests)
Set-Location $PSScriptRoot
$csc="C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /optimize+ /platform:x64 /target:winexe /out:EmberGroveMP.exe /reference:System.Security.dll Grove.cs Network.cs GameNet.cs
if($LASTEXITCODE){exit 1}
& $csc /nologo /optimize+ /define:TEST /platform:x64 /out:Test.exe /reference:System.Security.dll Grove.cs Network.cs GameNet.cs Test.cs
if($LASTEXITCODE){exit 1}
if($RunTests){.\Test.exe}


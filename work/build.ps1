Set-Location $PSScriptRoot
$csc="C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /optimize+ /platform:x64 /target:winexe /out:EmberGrove.exe Grove.cs
if($LASTEXITCODE){exit 1}
& $csc /nologo /optimize+ /define:TEST /platform:x64 /out:Test.exe Grove.cs Test.cs
if($LASTEXITCODE){exit 1}
.\Test.exe

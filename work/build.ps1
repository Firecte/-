param([switch]$RunTests)
Set-Location $PSScriptRoot
$csc="C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /codepage:65001 /optimize+ /out:Foley.exe Foley.cs
if($LASTEXITCODE){exit 1}
.\Foley.exe
if($LASTEXITCODE){exit 1}
& $csc /nologo /codepage:65001 /optimize+ /platform:x64 /target:winexe /out:EmberGroveMP.exe /reference:System.Security.dll /resource:Foley.pcm,Foley.pcm Grove.cs Progress.cs Survival.cs Map.cs Forest.cs Network.cs GameNet.cs Stage.cs Motion.cs Partner.cs Models.cs TerrainGen.cs Routes.cs Choices.cs Hunt.cs Smooth.cs Loot.cs Wildlife.cs Inventory.cs Ambience.cs
if($LASTEXITCODE){exit 1}
& $csc /nologo /codepage:65001 /optimize+ /define:TEST /platform:x64 /out:Test.exe /reference:System.Security.dll /resource:Foley.pcm,Foley.pcm Grove.cs Progress.cs Survival.cs Map.cs Forest.cs Network.cs GameNet.cs Stage.cs Motion.cs Partner.cs Models.cs TerrainGen.cs Routes.cs Choices.cs Hunt.cs Smooth.cs Loot.cs Wildlife.cs Inventory.cs Ambience.cs Test.cs Preview.cs FeatureTests.cs UpdateTests.cs RecoveryTests.cs DisplayTests.cs PaceTest.cs
if($LASTEXITCODE){exit 1}
if($RunTests){.\Test.exe}





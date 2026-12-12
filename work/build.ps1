param([switch]$RunTests)
Set-Location $PSScriptRoot
$csc="C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$composer = Join-Path $PSScriptRoot '../music/Score.cjs'
$bank = Join-Path $PSScriptRoot 'Score.pcm'
if (!(Test-Path -LiteralPath $bank) -or (Get-Item $composer).LastWriteTimeUtc -gt (Get-Item $bank).LastWriteTimeUtc) {
    if (!(Get-Command node -ErrorAction SilentlyContinue)) {
        throw 'Node.js is needed to render the background score. No npm packages required.'
    }
    & node $composer $PSScriptRoot --bank
    if ($LASTEXITCODE -ne 0) { throw 'Music rendering failed.' }
}
& $csc /nologo /codepage:65001 /optimize+ /out:Foley.exe Foley.cs
if($LASTEXITCODE){exit 1}
.\Foley.exe
if($LASTEXITCODE){exit 1}
& $csc /nologo /codepage:65001 /optimize+ /platform:x64 /target:winexe /out:EmberGroveMP.exe /reference:System.Security.dll /resource:Foley.pcm,Foley.pcm /resource:Score.pcm,Score.pcm Score.cs Grove.cs Progress.cs Survival.cs Map.cs Forest.cs Network.cs GameNet.cs Stage.cs Motion.cs Partner.cs Models.cs TerrainGen.cs Routes.cs Choices.cs Hunt.cs Smooth.cs Loot.cs Wildlife.cs Inventory.cs Ambience.cs Travel.cs Passengers.cs Flight.cs SunCycle.cs Impacts.cs Birds.cs
if($LASTEXITCODE){exit 1}
& $csc /nologo /codepage:65001 /optimize+ /define:TEST /platform:x64 /out:Test.exe /reference:System.Security.dll /resource:Foley.pcm,Foley.pcm /resource:Score.pcm,Score.pcm Score.cs Grove.cs Progress.cs Survival.cs Map.cs Forest.cs Network.cs GameNet.cs Stage.cs Motion.cs Partner.cs Models.cs TerrainGen.cs Routes.cs Choices.cs Hunt.cs Smooth.cs Loot.cs Wildlife.cs Inventory.cs Ambience.cs Travel.cs Passengers.cs Flight.cs SunCycle.cs Impacts.cs Birds.cs Test.cs Preview.cs FeatureTests.cs UpdateTests.cs RecoveryTests.cs DisplayTests.cs PaceTest.cs TravelTests.cs EscapeTests.cs EnhancedTests.cs
if($LASTEXITCODE){exit 1}
if($RunTests){.\Test.exe}





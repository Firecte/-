$dir=$PSScriptRoot
$msi=[IO.Path]::GetFullPath("$dir\..\outputs\EmberGroveMP-Setup.msi")
$p=Start-Process -WindowStyle Hidden -Wait -PassThru -FilePath msiexec.exe -ArgumentList @('/a', ('"{0}"' -f $msi), '/qn', ('TARGETDIR="{0}\extract"' -f $dir), '/L*v', ('"{0}\verify.log"' -f $dir))
if ($p.ExitCode -ne 0) { throw "MSI extraction failed with code $($p.ExitCode)." }
Write-Host 'MSI extraction succeeded.'
Select-String -Path "$dir\verify.log" -Pattern 'Error |Return value 3|error status' | Select-Object -Last 15
Get-ChildItem "$dir\extract" -Recurse -Filter *.exe | Get-FileHash
Get-FileHash "$dir\EmberGroveMP.exe"

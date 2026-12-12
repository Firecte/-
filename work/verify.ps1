$dir=$PSScriptRoot
$msi=[IO.Path]::GetFullPath("$dir\..\outputs\EmberGroveMP-Setup.msi")
$p=Start-Process -WindowStyle Hidden -Wait -PassThru -FilePath msiexec.exe -ArgumentList @('/a',$msi,'/qn',"TARGETDIR=$dir\extract",'/L*v',"$dir\verify.log")
$p.ExitCode
Select-String -Path "$dir\verify.log" -Pattern 'Error |Return value 3|error status' | Select-Object -Last 15
Get-ChildItem "$dir\extract" -Recurse -Filter *.exe | Get-FileHash
Get-FileHash "$dir\EmberGroveMP.exe"

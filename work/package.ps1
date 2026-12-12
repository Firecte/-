$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
function Invoke-InstallerMethod($obj,$method,[object[]]$parameters=@()){
 $obj.GetType().InvokeMember($method,'InvokeMethod',$null,$obj,$parameters)
}
function Set-InstallerProperty($obj,$key,$index,$value){
 $obj.GetType().InvokeMember($key,'SetProperty',$null,$obj,@($index,$value))
}
$w=New-Object -ComObject WindowsInstaller.Installer
$msi=[IO.Path]::GetFullPath("$PSScriptRoot\..\outputs\EmberGroveMP-Setup.msi")
New-Item -Path (Split-Path -Parent $msi) -ItemType Directory -Force | Out-Null
$db=Invoke-InstallerMethod $w OpenDatabase @($msi,3)
function Invoke-Query([string]$sql,$record=$null){
 try{
 $v=Invoke-InstallerMethod $db OpenView @($sql.Replace('~',[char]96))
 if($record){Invoke-InstallerMethod $v Execute @($record)}else{Invoke-InstallerMethod $v Execute}
 Invoke-InstallerMethod $v Close
 }catch{Write-Host $sql;throw}
}
function Add-Table($name,$fields,$pk){
 $defs=foreach($f in $fields.Split(',')){$items=$f.Split(' ',2);'~'+$items[0]+'~ '+$items[1]}
 Invoke-Query ("CREATE TABLE ~$name~ ("+($defs -join ',')+" PRIMARY KEY ~$pk~)")
}
function Add-Row($table,$fields,$values){
 $cols=$fields.Split(',')|ForEach-Object {"~$_~"}
 $vals=foreach($value in $values){if($value -is [int]){"$value"}else{"'$value'"}}
 Invoke-Query ("INSERT INTO ~$table~ ("+($cols -join ',')+") VALUES ("+($vals -join ',')+")")
}
Add-Table Property 'Property CHAR(72) NOT NULL,Value CHAR(0) NOT NULL LOCALIZABLE' Property
$props=@{ProductCode='{08C61F31-AEF7-4126-8D38-A095ACB13606}';UpgradeCode='{37AAF47D-3BA1-4EB0-9BEB-0A6FD61CC6FE}';ProductName='Ember Grove Multiplayer';ProductVersion='1.4.0';ProductLanguage='1033';Manufacturer='Ember Grove Multiplayer';ARPNOMODIFY='1';SecureCustomProperties='PREVIOUSGROVE';INSTALLLEVEL='1'}
foreach($p in $props.GetEnumerator()){Add-Row Property 'Property,Value' @($p.Key,$p.Value)}
Add-Table Upgrade 'UpgradeCode CHAR(38) NOT NULL,VersionMin CHAR(20),VersionMax CHAR(20),Language CHAR(255),Attributes LONG NOT NULL,Remove CHAR(255),ActionProperty CHAR(72) NOT NULL' 'UpgradeCode~,~VersionMin~,~VersionMax~,~Language~,~Attributes'
Add-Row Upgrade 'UpgradeCode,VersionMin,VersionMax,Language,Attributes,ActionProperty' @($props.UpgradeCode,'1.1.0','1.4.0','1033',256,'PREVIOUSGROVE')
Add-Table Directory 'Directory CHAR(72) NOT NULL,Directory_Parent CHAR(72),DefaultDir CHAR(255) NOT NULL LOCALIZABLE' Directory
Add-Row Directory 'Directory,DefaultDir' @('TARGETDIR','SourceDir')
foreach($d in @('LocalAppDataFolder','ProgramMenuFolder','DesktopFolder')){
 Add-Row Directory 'Directory,Directory_Parent,DefaultDir' @($d,'TARGETDIR','.')
}
Add-Row Directory 'Directory,Directory_Parent,DefaultDir' @('INSTALLDIR','LocalAppDataFolder','EMBERGMP|EmberGroveMP')
Add-Table Component 'Component CHAR(72) NOT NULL,ComponentId CHAR(38),Directory_ CHAR(72) NOT NULL,Attributes SHORT NOT NULL,Condition CHAR(255),KeyPath CHAR(72)' Component
Add-Row Component 'Component,ComponentId,Directory_,Attributes,KeyPath' @('Game','{11975F5C-4DD2-4D92-97A6-CB9DD5D2A79F}','INSTALLDIR',260,'GameReg')
Add-Table Registry 'Registry CHAR(72) NOT NULL,Root SHORT NOT NULL,Key CHAR(255) NOT NULL LOCALIZABLE,Name CHAR(255) LOCALIZABLE,Value CHAR(0) LOCALIZABLE,Component_ CHAR(72) NOT NULL' Registry
Add-Row Registry 'Registry,Root,Key,Name,Value,Component_' @('GameReg',1,'Software\EmberGroveMP','Installed','1','Game')
Add-Table Feature 'Feature CHAR(38) NOT NULL,Feature_Parent CHAR(38),Title CHAR(64) LOCALIZABLE,Description CHAR(255) LOCALIZABLE,Display SHORT,Level SHORT NOT NULL,Directory_ CHAR(72),Attributes SHORT NOT NULL' Feature
Add-Row Feature 'Feature,Title,Display,Level,Directory_,Attributes' @('Main','Ember Grove Multiplayer',1,1,'INSTALLDIR',0)
Add-Table FeatureComponents 'Feature_ CHAR(38) NOT NULL,Component_ CHAR(72) NOT NULL' 'Feature_~,~Component_'
Add-Row FeatureComponents 'Feature_,Component_' @('Main','Game')
Add-Table File 'File CHAR(72) NOT NULL,Component_ CHAR(72) NOT NULL,FileName CHAR(255) NOT NULL LOCALIZABLE,FileSize LONG NOT NULL,Version CHAR(72),Language CHAR(20),Attributes SHORT,Sequence SHORT NOT NULL' File
Add-Row File 'File,Component_,FileName,FileSize,Version,Attributes,Sequence' @('EmberGroveMP.exe','Game','EMBERGMP.EXE|EmberGroveMP.exe',[int](Get-Item EmberGroveMP.exe).Length,'1.4.0.0',512,1)
Add-Table Media 'DiskId SHORT NOT NULL,LastSequence LONG NOT NULL,DiskPrompt CHAR(64) LOCALIZABLE,Cabinet CHAR(255),VolumeLabel CHAR(32),Source CHAR(72)' DiskId
Add-Row Media 'DiskId,LastSequence,Cabinet' @(1,1,'#Game.cab')
Add-Table Shortcut 'Shortcut CHAR(72) NOT NULL,Directory_ CHAR(72) NOT NULL,Name CHAR(128) NOT NULL LOCALIZABLE,Component_ CHAR(72) NOT NULL,Target CHAR(72) NOT NULL,Arguments CHAR(255),Description CHAR(255) LOCALIZABLE,Hotkey SHORT,Icon_ CHAR(72),IconIndex SHORT,ShowCmd SHORT,WkDir CHAR(72)' Shortcut
foreach($d in @('DesktopFolder','ProgramMenuFolder')){
 Add-Row Shortcut 'Shortcut,Directory_,Name,Component_,Target,WkDir' @("Link$d",$d,'EMBERGMP|Ember Grove Multiplayer','Game','[#EmberGroveMP.exe]','INSTALLDIR')
}
$seq=@{CostInitialize=800;FileCost=900;CostFinalize=1000;InstallValidate=1400;InstallInitialize=1500;ProcessComponents=1600;UnpublishFeatures=1800;RemoveRegistryValues=2600;RemoveShortcuts=3200;RemoveFiles=3500;InstallFiles=4000;CreateShortcuts=4500;WriteRegistryValues=5000;RegisterUser=6000;RegisterProduct=6100;PublishFeatures=6300;PublishProduct=6400;InstallFinalize=6600}
foreach($t in @('InstallExecuteSequence','InstallUISequence','AdminExecuteSequence','AdminUISequence')){
 Add-Table $t 'Action CHAR(72) NOT NULL,Condition CHAR(255),Sequence SHORT' Action
 foreach($a in $seq.GetEnumerator()){
 if($t.Contains('UI')-and $a.Value -gt 1000){continue}
 if($t.StartsWith('Admin')-and $a.Value -gt 1500 -and $a.Value -notin @(4000,6600)){continue}
 Add-Row $t 'Action,Sequence' @($a.Key,$a.Value)
 }
 if($t.StartsWith('Install')){Add-Row $t 'Action,Condition,Sequence' @('FindRelatedProducts','NOT Installed',25)}
 if($t -eq 'InstallExecuteSequence'){Add-Row $t 'Action,Condition,Sequence' @('RemoveExistingProducts','PREVIOUSGROVE AND NOT Installed',1510)}
 if($t.Contains('UI')){Add-Row $t 'Action,Sequence' @('ExecuteAction',1300)}
 if($t -eq 'AdminExecuteSequence'){Add-Row $t 'Action,Sequence' @('InstallAdminPackage',3900)}
}
makecab.exe EmberGroveMP.exe Game.cab
if ($LASTEXITCODE -ne 0) { throw "Could not create Game.cab" }
$r=Invoke-InstallerMethod $w CreateRecord @(1)
Invoke-InstallerMethod $r SetStream @(1,"$PSScriptRoot\Game.cab")
Invoke-Query "INSERT INTO ~_Streams~ (~Name~,~Data~) VALUES ('Game.cab',?)" $r
$s=$db.GetType().InvokeMember('SummaryInformation','GetProperty',$null,$db,@(20))
$summary=@{2='Installation Database';3='Ember Grove Multiplayer';4='Ember Grove Multiplayer';7='x64;1033';9=([Guid]::NewGuid().ToString('B').ToUpper());14=500;15=10;18='Ember Grove Multiplayer';19=2}
foreach($p in $summary.GetEnumerator()){Set-InstallerProperty $s Property $p.Key $p.Value}
Invoke-InstallerMethod $s Persist
Invoke-InstallerMethod $db Commit

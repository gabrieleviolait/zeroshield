#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding()]
param(
 [ValidateSet('Inventory','Plan','StartLab','Status','Restore')][string]$Action='Inventory',
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'network-policy.example.json'),
 [ValidateRange(3,30)][int]$Minutes=10,
 [switch]$AcknowledgeLab
)
$ErrorActionPreference='Stop'
Import-Module NetSecurity
$group='ZeroShield Network Guard Lab'
$task='ZeroShield-NetworkGuard-Rollback'
$base=Join-Path $env:ProgramFiles 'ZeroShield'
$state=Join-Path $base 'NetworkGuard'
$backup=Join-Path $state 'before.wfw'
$netsh=Join-Path $env:SystemRoot 'System32\netsh.exe'
function Invoke-Netsh([string[]]$Arguments) {
 & $netsh @Arguments | Out-Host
 if ($LASTEXITCODE -ne 0) { throw "netsh failed: $LASTEXITCODE" }
}
function Assert-StatePath {
 foreach ($p in @($base,$state,$backup)) {
  if (Test-Path -LiteralPath $p) {
   $item=Get-Item -LiteralPath $p -Force
   if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Reparse point refused: $p" }
  }
 }
 if (-not (Test-Path -LiteralPath $base -PathType Container)) { throw 'Install Foundation first.' }
}
function Get-Rules {
 $p=Get-Content -LiteralPath $PolicyPath -Raw | ConvertFrom-Json
 if ($p.schema -ne 1 -or $null -eq $p.rules -or @($p.rules).Count -lt 1 -or @($p.rules).Count -gt 100) { throw 'Policy requires schema 1 and 1-100 rules.' }
 $i=0
 foreach ($r in $p.rules) {
  $i++
  if ($r.direction -notin @('Inbound','Outbound') -or $r.protocol -notin @('TCP','UDP')) { throw "Rule $i invalid direction or protocol" }
  if ($r.port -isnot [int] -and $r.port -isnot [long]) { throw "Rule $i port must be integer" }
  if ($r.port -lt 1 -or $r.port -gt 65535) { throw "Rule $i invalid port" }
  if ($r.program -isnot [string] -or $r.program -notmatch '^[A-Za-z]:\\' -or $r.program -match '[*?%]') { throw "Rule $i requires absolute executable path" }
  $exe=Get-Item -LiteralPath $r.program
  if ($exe.PSIsContainer -or $exe.Extension -ne '.exe' -or ($exe.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Rule $i invalid executable" }
  if ($r.remoteAddress -isnot [string]) { throw "Rule $i requires exact IP address" }
  $ip=$null
  if (-not [Net.IPAddress]::TryParse($r.remoteAddress,[ref]$ip) -or $r.remoteAddress -notmatch '[.:]' -or $r.remoteAddress -match '%' -or $ip.Equals([Net.IPAddress]::Any) -or $ip.Equals([Net.IPAddress]::IPv6Any)) { throw "Rule $i invalid exact IP address" }
  [pscustomobject]@{Name=('ZeroShield-Lab-'+$i);Program=$exe.FullName;Direction=[string]$r.direction;Protocol=[string]$r.protocol;Port=[int]$r.port;RemoteAddress=$ip.ToString();Sha256=(Get-FileHash -LiteralPath $exe.FullName -Algorithm SHA256).Hash}
 }
}
function Show-Status {
 Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,AllowLocalFirewallRules | Format-Table -AutoSize
 Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -Action Allow | Group-Object PolicyStoreSourceType | Select-Object Name,Count | Format-Table -AutoSize
 Get-NetFirewallRule -PolicyStore ActiveStore -Group $group -ErrorAction SilentlyContinue | Select-Object Name,Direction,Enabled,Action | Format-Table -AutoSize
 Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue | Get-ScheduledTaskInfo | Select-Object LastRunTime,LastTaskResult,NextRunTime | Format-List
}
function Restore-Policy {
 Assert-StatePath
 if (-not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'No saved firewall policy. No changes made.' }
 Invoke-Netsh @('advfirewall','import',$backup)
 if (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $task -Confirm:$false }
 $archive=Join-Path $state ('restored-'+[Guid]::NewGuid().ToString('N')+'.wfw')
 Move-Item -LiteralPath $backup -Destination $archive
 Write-Host "Restored firewall policy. Backup retained at $archive"
}
switch ($Action) {
 'Inventory' {
  $map=@{}
  Get-Process | ForEach-Object { $map[[int]$_.Id]=$_.ProcessName }
  Get-NetTCPConnection | Select-Object @{n='Protocol';e={'TCP'}},State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess,@{n='Process';e={$map[[int]$_.OwningProcess]}} | Format-Table -AutoSize
  Get-NetUDPEndpoint | Select-Object @{n='Protocol';e={'UDP'}},LocalAddress,LocalPort,OwningProcess,@{n='Process';e={$map[[int]$_.OwningProcess]}} | Format-Table -AutoSize
 }
 'Plan' {
  Get-Rules | Format-List
  Write-Host 'Read-only preview. No firewall changes.'
 }
 'Status' { Show-Status }
 'Restore' { Restore-Policy }
 'StartLab' {
  if (-not $AcknowledgeLab) { throw 'Requires -AcknowledgeLab. Use local console in a disposable VM with snapshot. Never run on production or via RDP.' }
  if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { throw 'Domain-joined devices are not supported in this lab.' }
  if ((Get-Service MpsSvc).Status -ne 'Running' -or (Get-Service Schedule).Status -ne 'Running') { throw 'Firewall and Task Scheduler must be running.' }
  Assert-StatePath
  if ((Test-Path -LiteralPath $backup) -or (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue)) { throw 'Previous lab state exists. Run Restore before starting another test.' }
  if (Get-NetFirewallRule -PolicyStore PersistentStore -Group $group -ErrorAction SilentlyContinue) { throw 'Existing ZeroShield lab rules detected. Inspect before continuing.' }
  $rules=@(Get-Rules)
  $external=@(Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -Action Allow | Where-Object { $_.PolicyStoreSourceType -notin @('Local','Hardcoded','Generated','Dynamic') })
  if ($external.Count) { throw 'Externally managed allow rules detected; lab not supported.' }
  if (-not (Test-Path -LiteralPath $state)) { New-Item -ItemType Directory -Path $state | Out-Null }
  Assert-StatePath
  # The rollback file is accessible only to Administrators and SYSTEM.
  & icacls.exe $state /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Rollback directory ACL failed.' }
  $acl=Get-Acl -LiteralPath $state
  foreach ($ace in $acl.Access) {
   if ($ace.AccessControlType -eq 'Allow' -and $ace.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -notin @('S-1-5-18','S-1-5-32-544')) { throw 'Unexpected rollback ACL; refusing.' }
  }
  Invoke-Netsh @('advfirewall','export',$backup)
  if ((Get-Item -LiteralPath $backup).Length -le 0) { throw 'Empty firewall backup.' }
  $deadline=(Get-Date).AddMinutes($Minutes)
  $act=New-ScheduledTaskAction -Execute $netsh -Argument ('advfirewall import "'+$backup+'"')
  $trigger=New-ScheduledTaskTrigger -Once -At $deadline
  $settings=New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
  $principal=New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
  Register-ScheduledTask -TaskName $task -Action $act -Trigger $trigger -Settings $settings -Principal $principal | Out-Null
  if (-not (Get-ScheduledTask -TaskName $task)) { throw 'Rollback task registration failed.' }
  try {
   # Only local enabled ALLOW rules are changed. Existing BLOCK rules remain.
   $old=@(Get-NetFirewallRule -PolicyStore PersistentStore -Enabled True -Action Allow)
   foreach ($rule in $old) {
    if ((Get-Date) -ge $deadline.AddSeconds(-30)) { throw 'Insufficient rollback time.' }
    Disable-NetFirewallRule -PolicyStore PersistentStore -Name $rule.Name | Out-Null
   }
   foreach ($r in $rules) {
    if ((Get-Date) -ge $deadline.AddSeconds(-30)) { throw 'Insufficient rollback time.' }
    $params=@{PolicyStore='PersistentStore';Name=$r.Name;DisplayName=$r.Name;Group=$group;Enabled='True';Profile='Any';Action='Allow';Direction=$r.Direction;Program=$r.Program;Protocol=$r.Protocol;RemoteAddress=$r.RemoteAddress}
    if ($r.Direction -eq 'Outbound') { $params.RemotePort=$r.Port } else { $params.LocalPort=$r.Port }
    New-NetFirewallRule @params | Out-Null
   }
   Set-NetFirewallProfile -PolicyStore PersistentStore -Profile Domain,Private,Public -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Block
   $profiles=@(Get-NetFirewallProfile -PolicyStore ActiveStore)
   if (@($profiles | Where-Object { $_.Enabled -ne 'True' -or $_.DefaultInboundAction -ne 'Block' -or $_.DefaultOutboundAction -ne 'Block' }).Count) { throw 'Effective default policy did not match.' }
   foreach ($r in $rules) {
    $active=Get-NetFirewallRule -PolicyStore ActiveStore -Name $r.Name
    if ($active.Enabled -ne 'True' -or $active.Action -ne 'Allow') { throw 'An explicit rule is not active.' }
   }
   if ((Get-Date) -ge $deadline.AddSeconds(-30)) { throw 'Insufficient remaining test time.' }
   Write-Warning "Temporary firewall restrictions active. Scheduled rollback at $deadline (local time). Existing nonlocal/system rules may still permit traffic. Test and restore locally."
   Show-Status
  } catch {
   Write-Warning "Activation failed: $_. Attempting immediate restore."
   Restore-Policy
   throw
  }
 }
}

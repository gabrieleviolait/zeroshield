#Requires -RunAsAdministrator
$ErrorActionPreference='Stop'
if ((Test-Path (Join-Path $env:ProgramFiles 'ZeroShield\NetworkGuard\before.wfw')) -or (Get-ScheduledTask -TaskName 'ZeroShield-NetworkGuard-Rollback' -ErrorAction SilentlyContinue)) { throw 'Restore Network Guard before uninstalling.' }
if (Get-Service ZeroShield -ErrorAction SilentlyContinue) { Stop-Service ZeroShield; sc.exe delete ZeroShield; if ($LASTEXITCODE -ne 0) { throw 'Service removal failed' } }
Write-Output 'Service removed. Program files and audit data retained for review; remove manually if desired.'

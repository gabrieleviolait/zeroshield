#Requires -RunAsAdministrator
$ErrorActionPreference='Stop'
if (Get-Service ZeroShield -ErrorAction SilentlyContinue) { Stop-Service ZeroShield; sc.exe delete ZeroShield; if ($LASTEXITCODE -ne 0) { throw 'Service removal failed' } }
Write-Output 'Service removed. Program files and audit data retained for review; remove manually if desired.'

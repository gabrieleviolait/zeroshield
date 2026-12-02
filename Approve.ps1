#Requires -RunAsAdministrator
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference='Stop'
$file=Get-Item -LiteralPath $Path
if ($file.PSIsContainer) { throw 'Select a file' }
$hash=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
$policy=Join-Path $env:ProgramData 'ZeroShield\policy.json'
$p=Get-Content -LiteralPath $policy -Raw | ConvertFrom-Json
if ($p.schema -ne 1 -or $p.mode -ne 'audit') { throw 'Invalid policy' }
$p.allowedSha256=@($p.allowedSha256 + $hash | Sort-Object -Unique)
$tmp="$policy.new"
$p | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $tmp -Encoding ASCII
# Windows PowerShell 5.1 may marshal $null as an empty string.
[IO.File]::Replace($tmp,$policy,"$policy.bak")
Restart-Service ZeroShield
Write-Output "Approved for audit: $hash"

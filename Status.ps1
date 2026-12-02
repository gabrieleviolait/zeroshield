#Requires -RunAsAdministrator
Get-Service ZeroShield
Get-Content "$env:ProgramData\ZeroShield\policy.json"
if (Test-Path "$env:ProgramData\ZeroShield\audit.jsonl") { Get-Content "$env:ProgramData\ZeroShield\audit.jsonl" -Tail 20 | ForEach-Object { $_ | ConvertFrom-Json } | Format-Table utc,pid,name,decision,enforced -AutoSize }

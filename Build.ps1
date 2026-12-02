#Requires -Version 5.1
[CmdletBinding()]
param([string]$OutputDirectory=(Join-Path $PSScriptRoot 'dist'))
$ErrorActionPreference='Stop'
$dotnet=(Get-Command dotnet.exe -ErrorAction SilentlyContinue).Source
if (-not $dotnet) { $dotnet=Join-Path $env:ProgramFiles 'dotnet\dotnet.exe' }
if (-not (Test-Path -LiteralPath $dotnet)) { throw '.NET 8 SDK required on build host.' }
$stage=Join-Path ([IO.Path]::GetTempPath()) ('ZeroShield-build-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
 & $dotnet publish "$PSScriptRoot\src\ZeroShield.csproj" -c Release -r win-x64 --self-contained true -o "$stage\publish"
 if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
 foreach ($file in @('Install.ps1','Uninstall.ps1','Approve.ps1','Status.ps1','NetworkGuard.ps1','network-policy.example.json','README.md','SECURITY.md','LICENSE','docs')) {
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $stage -Recurse
 }
 New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
 $zip=Join-Path $OutputDirectory 'ZeroShield-v0.2.0-win-x64-testing.zip'
 Compress-Archive -Path "$stage\*" -DestinationPath $zip -Force
 $hash=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
 Set-Content -LiteralPath "$zip.sha256" -Value $hash -Encoding ASCII
 Write-Output "Package: $zip"
 Write-Output "SHA256: $hash"
} finally { Remove-Item -LiteralPath $stage -Recurse -Force }

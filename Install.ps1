#Requires -RunAsAdministrator
param([switch]$Prebuilt)
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:ProgramData 'ZeroShield'
$bin = Join-Path $env:ProgramFiles 'ZeroShield'
if (Get-Service ZeroShield -ErrorAction SilentlyContinue) { throw 'Service already exists. Uninstall first.' }
if ((Test-Path $root) -or (Test-Path $bin)) { throw 'Existing directory: inspect and move it before installing.' }
if ($Prebuilt) {
 if (-not (Test-Path -LiteralPath "$PSScriptRoot\publish\ZeroShield.exe" -PathType Leaf)) { throw 'Prebuilt executable missing.' }
} else {
 $dotnet=(Get-Command dotnet.exe -ErrorAction SilentlyContinue).Source
 if (-not $dotnet) { $dotnet=Join-Path $env:ProgramFiles 'dotnet\dotnet.exe' }
 if (-not (Test-Path -LiteralPath $dotnet)) { throw '.NET 8 SDK required for source build.' }
 & $dotnet publish "$PSScriptRoot\src\ZeroShield.csproj" -c Release --self-contained true -o "$PSScriptRoot\publish"
 if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
}
foreach ($dir in @($root,$bin)) {
 New-Item -ItemType Directory -Path $dir | Out-Null
 & icacls.exe $dir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
 if ($LASTEXITCODE -ne 0) { throw 'ACL setup failed' }
}
Copy-Item "$PSScriptRoot\publish\*" $bin -Recurse
'{"schema":1,"mode":"audit","allowedSha256":[]}' | Set-Content "$root\policy.json" -Encoding ASCII
New-Service -Name ZeroShield -BinaryPathName ('"'+$bin+'\ZeroShield.exe"') -DisplayName 'ZeroShield Audit Agent' -StartupType Manual
Start-Service ZeroShield
Get-Service ZeroShield

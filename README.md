# ZeroShield
**Experimental open-source Windows endpoint security · v0.2.0 Network Guard · ALPHA / TESTING**

ZeroShield is a local-first research project exploring default-deny policies, application allowlisting and network access control using Windows-native security mechanisms. No mandatory account, cloud service or ZeroShield telemetry. Apache-2.0.

**Do not use in production.** This is an experimental prototype, not an EDR replacement, not independently audited and not guaranteed to prevent attacks. Use a disposable Windows VM, snapshot and local console.

## Current status
- Foundation v0.1.0: Windows service, process inventory, SHA-256 audit allowlist, JSON logs. Compiled and tested in a Windows VM on 2026-12-02; Notepad changed from would_deny to would_allow after approval. No execution blocking.
- Network Guard v0.2.0: read-only TCP/UDP inventory, policy preview, explicit application/IP/port/protocol rules, temporary inbound/outbound default block using Windows Firewall, local firewall backup and timed recovery. Implemented; Windows enforcement and rollback tests pending.
- Firewall allowlisting uses executable paths, not cryptographic identity. Other Windows/system/managed rules and established sessions can affect effective traffic. No permanent enforcement or claims of complete Zero Trust coverage.

## Quick start
Windows 11 x64, Windows PowerShell 5.1, administrator, .NET 8 SDK for initial source build. Review scripts before running.
```powershell
.\Install.ps1
.\Status.ps1
```
For a previously installed Foundation agent, the new Network Guard scripts run separately; no service reinstall required. Copy the updated source folder to the VM and read [Network Guard instructions](docs/network-guard.md). Before removal, restore any active firewall lab using NetworkGuard.ps1 -Action Restore.

## Architecture
Foundation service (.NET 8) monitors processes every five seconds and logs simulated decisions. Network Guard (PowerShell / NetSecurity) manages a short-lived Windows Firewall test. No new kernel driver. Both require administrative privileges; administrators and SYSTEM remain outside the protection boundary. See [security policy](SECURITY.md).

## Roadmap
1. Foundation — basic VM tests passed.
2. Network Guard — lab implementation, validation pending.
3. Application Guard — WDAC integration and safe deployment.
4. Secure Administration — signed policy, key protection, Argon2id and recovery.
5. Desktop Experience — guided configuration.
6. Endpoint Hardening — least privilege, anti-tamper design.
7. Enterprise Management — optional self-hosted control plane.
8. Security Validation — independent review, recovery tests and release readiness.

## Foundation details
Windows 11 x64, .NET 8 SDK. Test only in a disposable VM with snapshot. No firewall or execution blocking is implemented. No cloud. Source build requires NuGet access. Run from elevated Windows PowerShell after reviewing scripts:

```powershell
.\Install.ps1
.\Status.ps1
.\Approve.ps1 -Path 'C:\Windows\System32\notepad.exe'
.\Status.ps1
.\Uninstall.ps1
```

The service starts manually (not at boot), polls processes every five seconds, hashes the executable on disk and logs simulated decisions. Unknown or unreadable files default to would_deny. Short-lived processes may be missed; on-disk hashes do not attest running memory. Policy changes via Approve restart the service. Logs rotate at approximately 10 MB, keeping one previous file. Logs contain local paths and process names. No network inventory, GUI, signed policy, password vault or tamper resistance yet. Local administrators and SYSTEM can alter the service and policy. The service runs as LocalSystem for this prototype; reduce privileges before production. Installation failures may leave directories behind; inspect before retrying. No Windows runtime or compiler was available during authoring; build and runtime tests remain required. Do not deploy in production.


## Build a standalone testing package
On a Windows x64 build host with .NET 8 SDK:
```powershell
powershell -ExecutionPolicy Bypass -File .\Build.ps1
```
Transfer the ZIP in dist and its SHA-256 checksum, verify the hash, extract locally and run Install.ps1 -Prebuilt as administrator. No SDK needed on the target because the runtime is included. This is unsigned development output, not a trusted release; use only in the lab. Existing Foundation installations do not need reinstall for Network Guard.

## License
Apache-2.0. No warranty. Contributions and reproducible test reports welcome; avoid posting sensitive telemetry.

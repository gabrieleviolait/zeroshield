# ZeroShield 0.1.0 — Foundation (prototype)
Windows 11 x64, .NET 8 SDK. Test only in a disposable VM with snapshot. No firewall or execution blocking is implemented. No cloud. Source build requires NuGet access. Run from elevated Windows PowerShell after reviewing scripts:

```powershell
.\Install.ps1
.\Status.ps1
.\Approve.ps1 -Path 'C:\Windows\System32\notepad.exe'
.\Status.ps1
.\Uninstall.ps1
```

The service starts manually (not at boot), polls processes every five seconds, hashes the executable on disk and logs simulated decisions. Unknown or unreadable files default to would_deny. Short-lived processes may be missed; on-disk hashes do not attest running memory. Policy changes via Approve restart the service. Logs rotate at approximately 10 MB, keeping one previous file. Logs contain local paths and process names. No network inventory, GUI, signed policy, password vault or tamper resistance yet. Local administrators and SYSTEM can alter the service and policy. The service runs as LocalSystem for this prototype; reduce privileges before production. Installation failures may leave directories behind; inspect before retrying. No Windows runtime or compiler was available during authoring; build and runtime tests remain required. Do not deploy in production.

## Acceptance checks
1. Install in VM; service Running; audit.jsonl appears.
2. Start Notepad; observe would_deny if sampled. Approve actual executable path reported in log; observe would_allow after restart.
3. Corrupt policy in VM; restart; observe default deny simulation and error in service event logs. Restore policy.
4. Verify ordinary user cannot edit ProgramData policy or service executable.
5. Uninstall; verify service gone and no firewall or WDAC changes.

## Next
Replace polling with ETW; add least-privilege service, validated signed policies, authenticated IPC, network inventory and GUI. Implement WDAC/WFP enforcement only after recovery tests. Threat model: untrusted standard user and applications; privileged attacker, kernel compromise and physical access are outside current protection. License proposal Apache-2.0; see LICENSE.

# Network Guard 0.2.0 — experimental
Native Windows Firewall, not a new kernel driver. Inventory and Plan are read-only. StartLab modifies the local firewall only after an export and registration of a timed SYSTEM rollback task. Use Windows PowerShell 5.1 as administrator at the VM console, not RDP. Take a snapshot first. Disconnect shared folders and avoid production networks.

1. Copy network-policy.example.json to network-policy.local.json. Change the exact IPv4/IPv6 address, executable and port to your lab endpoint. Do not use loopback for the enforcement test. No wildcard, DNS/FQDN or CIDR in this version. Rules are explicit TCP/UDP; outbound port is remote, inbound port is local. The remote address identifies the peer in both directions.
2. Run Inventory and Plan. The displayed executable SHA-256 is informational: firewall rules match paths, not hashes or signatures. Use executables in administrator-writable-only directories.
3. StartLab with -AcknowledgeLab and -Minutes 10. This disables existing enabled local allow rules (both directions), keeps existing block rules and enables block-by-default on all profiles. Existing system, dynamic and centrally managed rules may still affect behavior; external managed allow rules or domain membership cause refusal in common cases. This is not a complete WFP allowlist, not tamper-proof and does not guarantee every connection is denied. DHCP, DNS, Windows Update and remote management may stop. Existing connections may behave differently; open fresh connections.
4. Test a new curl connection to a deliberately prepared HTTP server on the isolated VM peer at the approved IP/port, then a different port with a second listening server; the second connection should fail. Verify the approved endpoint worked before activation. Test inbound separately with a listening application on the VM and a second peer, explicit inbound rule and distinct ports. Check actual traffic using packet capture or peer logs. No internet required.
5. Run Restore manually. Verify both previously reachable test endpoints work again. Repeat and wait for scheduled rollback to test task execution; check LastTaskResult and connectivity. Run Restore to clear retained active state and archive the backup. Do not change firewall settings concurrently. Automatic rollback is best-effort (scheduler, sleep, system failure or admin interference can prevent timely restoration); use local console or VM snapshot if necessary.
6. If firewall import fails, retain the backup and use the VM snapshot. The saved .wfw is under Program Files/ZeroShield/NetworkGuard. Full import restores the previous local firewall policy, including any settings changed since export. It does not roll back external policy.

Examples:
```powershell
powershell -ExecutionPolicy Bypass -File .\NetworkGuard.ps1 -Action Inventory
powershell -ExecutionPolicy Bypass -File .\NetworkGuard.ps1 -Action Plan -PolicyPath .\network-policy.local.json
powershell -ExecutionPolicy Bypass -File .\NetworkGuard.ps1 -Action StartLab -PolicyPath .\network-policy.local.json -Minutes 10 -AcknowledgeLab
powershell -ExecutionPolicy Bypass -File .\NetworkGuard.ps1 -Action Status
powershell -ExecutionPolicy Bypass -File .\NetworkGuard.ps1 -Action Restore
```

Not implemented: permanent enforcement, continuous drift detection, per-packet audit, network-rule cryptographic enforcement, GUI, authenticated administration, signed policies, domain/MDM integration. Inventory is a snapshot (UDP local endpoints only). App execution remains audit-only. Lab scripts have not yet been executed on Windows; review and validate before public release.

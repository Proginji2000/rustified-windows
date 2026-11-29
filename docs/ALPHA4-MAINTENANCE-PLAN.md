# Alpha 4+ — maintenance, hardware and software replacement plan

Status: planned, not deployed. User requests centralized updates, main-PC driver qualification, alternative application inventory and antivirus combination study.

## Update channels
Use a versioned manifest per package: upstream owner/repository or vendor, stable ID, current and candidate version, architecture, SHA256, signature/provenance, license, update source, dependencies, install/uninstall commands, qualification status, previous known-good version, restart requirements.
- Windows servicing, Defender intelligence and Edge security updates remain supported.
- WinGet is preferred where package identity and source are verified; use pins for qualified versions.
- GitHub Release artifacts for Rust software not in WinGet; verify publisher/repository, asset digest or signature. Never run an unpinned remote installer.
- WinRust fork releases promoted only after build and guest smoke test. No upstream auto-update overwriting custom binaries.
- Browser and antivirus updates have a short security review path; do not freeze vulnerable builds indefinitely.
- Check on a scheduled basis without an always-running update agent. Download and apply are separate; defer driver, firmware and breaking updates for explicit review. Keep logs local and retain previous packages when licensing allows.
- Future Rustified Control Center provides native GUI and delegates to supported update tools; no implementation yet.

## Host inventory and driver profile
Run builder/Export-HostInventory.ps1 on the main PC, read-only except for writing a report in C:\RustifiedLab\reports. No upload, installation, network request, or driver-store export. Review report before sharing; portable apps and launcher-managed games may be absent.
Inventory motherboard, BIOS version, CPU, GPU, storage, RAM, registered PnP drivers, app registry, current-user Appx, process names, active/automatic services and startup entry names.
Use actual hardware IDs and exact motherboard model to choose AMD chipset, NVIDIA GPU, network, Bluetooth, audio and storage packages. Prefer signed vendor packages and Windows Update. Do not assume newest is best. Do not replace kernel drivers merely to use Rust. Keep WHQL/security compatibility; no firmware auto-flash. Future signed INF export/integration into offline WIM only after review; vendor EXE installations handled separately. Never alter host drivers during inventory. Verify Secure Boot, GPU gaming/AI, network, sleep and audio on eventual physical qualification. No driver redistribution without permission.

## Antivirus
Sentinella (GPL-2.0, alpha) is the first Windows candidate; upstream describes ClamAV + ARGUS + YARA and directory watchers, not independently proven equivalent to Defender. AetherAV: Apache-2.0, native scanning candidate, project website reports kernel real-time protection Linux only at present. PRX-SD: MIT/Apache-2.0, documentation describes Linux/macOS/WSL2. Aegis: on-demand Windows candidate, real-time planned. Reconfirm exact versions and capabilities at qualification.
Keep Defender real-time active in normal lab and production profile. Evaluate separate on-demand scanners only after verifying they do not register as primary AV or disable Defender. No concurrent always-on engines, exclusions or live malware. Compare on benign synthetic files and EICAR, signature-update integrity, quarantine/restore, false positives, idle RAM, scan time, coverage and privileges. EICAR validates plumbing, not efficacy; independent detection evidence needed before any production replacement. Evaluate distinct detection layers before considering one integrated engine; avoid duplicate ClamAV/YARA databases and incompatible licenses.

## References
- https://learn.microsoft.com/windows/package-manager/winget/
- https://learn.microsoft.com/windows/package-manager/winget/pinning
- https://learn.microsoft.com/windows-hardware/drivers/devtest/pnputil-command-syntax
- https://learn.microsoft.com/windows-hardware/manufacture/desktop/dism-driver-servicing-command-line-options-s14
- https://github.com/LeewayOpenSoftware/Sentinella
- https://aether.aswss.com/
- https://docs.openprx.dev/en/prx-sd/
- https://github.com/rounak1434/aegis-antivirus
- https://support.microsoft.com/en-us/defender/antivirus-and-antimalware-software-faq

No test performed on the host; no new software installed; no runner triggered. This plan complements Alpha 4 application decisions and R3 polish backlog.

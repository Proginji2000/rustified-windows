# Alpha 1 ISO — build result

Evidence: user-provided PowerShell console, 2026-11-29. ISO mastering and read-only content verification succeeded. No boot or guest runtime test executed yet.

- ISO: output/Rustified-0.1-alpha1-20261129-102431-78323191.iso
- SHA256: C96A0627E7A8052CCC65F9EAC12AFEDFBA3BD9E67F9AE75E4BAED34451C097A2
- Bytes: 8403036160
- Media WIM SHA256: 707358572A525D75B5A425A67775C5E6EE3CC127EB341348803D1411604FECA9
- Source: verified Clean WIM, 12 provisioned Appx removals.
- Payload: rustyfiles 1.0.0, Oculante 0.9.6, Alacritty 0.17.0. All hashes verified from output media; no automatic execution.
- Boot media files: boot.wim, etfsboot.com, efisys.bin, bootx64.efi and setup.exe match staged files.
- Oscdimg: completed; 1070 files, 109 directories.
- Reports: reports/alpha1-20261129-102431-78323191
- Status: ISO-CONTENT-VERIFIED; BootTest: NOT-RUN; VMQualification: NOT-RUN.

Next: create generation 2 Hyper-V VM using builder/New-Alpha1VM.ps1 (0b3826c). Network disconnected, Secure Boot and virtual TPM required. VM configuration and disk within lab; Hyper-V host registration and key protection metadata are unavoidable external state. No host feature activation by script. If OOBE requires network or account, stop and choose a supported provisioning method; do not use personal credentials. Do not run unsigned applications on host or enable shared drives in guest.

VM acceptance: UEFI boot, target edition installation, OOBE completion, expected OEM payload and hash checks, provisioned Appx delta, essential Windows functionality, then isolated application smoke tests. No performance claim. No physical deployment authorization; licensing unresolved.

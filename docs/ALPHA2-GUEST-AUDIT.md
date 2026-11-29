# Alpha 2 — guest recovery and audit

Evidence: user-provided OOBE screenshots and PowerShell Direct audit, 2026-11-29.

- Offline OOBE automation FAIL: network screen displayed; local account and privacy options required manual interaction. Answer-file discovery/processing root cause remains unconfirmed.
- Manual SYSTEM recovery of Provision-Alpha2.ps1 completed, MSVC exit 0, BypassNRO enabled offline path after reboot. RustLab created manually. Temporary recovery task deleted as part of reboot command.
- Guest Windows 11 ProfessionalWorkstation 26H2 build 26300.9457. Defender AV, real-time and AM service true. Secure Boot true, TPM present/ready. Three firewall profiles enabled. Windows Update service Manual/Stopped (offline; update functionality not tested).
- All 15 audited privacy registry values match expected values. User explicitly declined privacy options during OOBE. Effective policy behavior, fresh automatic application and persistence require later verification.
- MSVC 14.52.37029.0 present. Three initial asset hashes PASS.
- Batch02 audit incorrectly treated seven deserialized items as one object under Windows PowerShell 5.1. No demonstrated asset corruption. Fixed in e3380de; targeted check against host manifest and recovery checkpoint in Complete-Alpha2Baseline.ps1 remain NOT-RUN.
- Current status PARTIAL. Continue shell qualification only after targeted check and checkpoint. Alpha 2.1 must correct OOBE discovery, security questions, privacy screens and test credentials in a single revision; preserve earlier media. No production deployment.

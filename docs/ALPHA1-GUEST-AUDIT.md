# Alpha 1 — installed guest audit

Evidence: user-provided PowerShell Direct console, 2026-11-29, RUSTIFIED-DEV-01. First authentication attempt failed; second completed.

- Windows ProfessionalWorkstation, 26H2, 26300.9457.
- Defender antivirus, real-time protection and AM service enabled.
- Secure Boot true; TPM present and ready.
- 36 provisioned Appx display names in guest. All 12 Clean removal targets absent. Compared with the 35 offline entries, Microsoft.MicrosoftEdge.Stable is additional. Cause not independently established.
- OEM transfer to C:\Rustified succeeded: manifest, README, three payloads.
- rustyfiles ZIP SHA256 C25EED7E524719D7B69840493013797C33E316E5BC5EC128E190712401C6C65E
- Oculante EXE SHA256 85BF65B56FAA3F353384A9CAFBCA83E969D73CF7D6D0E0C10E5CD85C0070A6D9
- Alacritty EXE SHA256 5AD70DDC5C2A2BFE84084A2C4C73558E9360914F035A902D7A69277BE7249F1F
- All three match prior locked hashes.
- Total visible memory 8387476 KiB, free physical memory 5354080 KiB; difference 3033396 KiB (2.89 GiB). Single observation, no comparative benchmark.
- Boot and installed guest audit PASS; fully unattended offline OOBE BLOCKED in Alpha 1 (manual intervention occurred). Application runtime NOT-RUN. No production qualification.
- Next: checkpoint before experimental execution, interactive smoke tests in disconnected guest only; Alpha 2 must address issue #11 and expand candidate deployment.

# Alpha 4 — application integration decisions

Date: 2026-11-29. Status: user-approved direction; no new package installed or qualified.

| Domain | Candidate | Decision | Source |
|---|---|---|---|
| Browser | Hermes | Experimental Windows source build; inspect pinned dependencies/build instructions before building; do not set as default until qualified | https://github.com/KaykCaputo/hermes-browser |
| Browser fallback | Microsoft Edge | Retain working browser, updates and WebView2; StartupBoostEnabled=0, BackgroundModeEnabled=0; verify closed-browser processes after reboot | Microsoft Edge policies |
| Office | ibisOffice | Stage Windows package after release provenance and redistribution-license review; use synthetic DOCX/XLSX/PPTX fixtures | https://github.com/ibisjp/ibis-office |
| Office fallback | Microsoft Office | Optional user-installed licensed product; no bundled activation or proprietary redistribution | Microsoft |
| Mail | MailCraft | Stage verified Windows portable or MSI beta; synthetic/sample data only until security and compatibility qualified; no real account credentials in lab | https://github.com/UCSLabs/mailcraft |
| Antivirus | PRX-SD, Sentinella, Aegis, AetherAV | Research only; compare actual Windows-native real-time implementation, signed updates, privileges, independent detection evidence, quarantine, recovery, false positives and idle/scan resource usage | https://github.com/openprx/prx-sd ; https://github.com/LeewayOpenSoftware/Sentinella ; https://github.com/rounak1434/aegis-antivirus ; https://github.com/MaliosDark/AetherAV |

## Security boundary

Retain Defender real-time protection, Firewall, SmartScreen, UAC, Secure Boot, TPM, Windows Update and recovery. No Defender exclusions for experiments; no second always-on scanner in baseline. Antivirus comparisons initially on-demand, isolated, using EICAR and benign synthetic fixtures; no live malware or uploading private files. Defender removal or replacement is not authorized by this decision. No claims of equivalent protection based on implementation language or vendor descriptions.

## Execution

1. Group ordinary application candidates and available Office/Mail packages into one Alpha 4 staging batch, pinned by version and SHA256; inspect license, signature, source, dependencies and install/uninstall path.
2. Keep host isolated from experimental execution. Use disposable VM, preserve existing checkpoints, do not add real accounts. Hermes Windows build is a separate dependency task; do not block other packages on it.
3. Preserve Edge as usable fallback and avoid redundant autostart. Verify effective process inventory and security state after deployment.
4. Keep WinRust R2 cosmetic fixes and residual localization in R3 batch. Do not start a runner solely for cosmetic issues.
5. Antivirus review is independent; no change to Defender in Alpha 4.

Interpretation: user mentioned Microsoft installation; preserve optional licensed Microsoft Office and qualify ibisOffice as the Rust candidate, without forcing either as a default. Hermes Windows packaging currently reported as source-build only; reconfirm at staging. MailCraft public beta and ibisOffice Windows packages reported upstream; no hashes or releases selected yet.

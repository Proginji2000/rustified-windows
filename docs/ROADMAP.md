# Rustified Windows — consolidated roadmap

Date: 2026-11-29. Scope: Windows 11 Pro for Workstations, Rust-first user environment, reproducible private ISO. No claim of full system rewrite or production qualification.

Status legend: PASS = stated phase evidence complete for its limited scope; PARTIAL = outstanding gates; BLOCKED = observed blocker; PLANNED = no execution.

| Phase | Status | Scope and exit gate |
|---|---|---|
| Alpha 1 | PASS (clean baseline) | Official FR source ISO, offline WIM export and 12 provisioned Appx removals verified; ISO boots in lab. |
| Alpha 2 | PARTIAL | Automated provisioning, privacy policies, local account, runtime/CLI payloads. Manual provisioning verified; fix answer-file discovery and OOBE, no forced network/account/security questions/offers; qualify unattended setup, updates and recovery. |
| Alpha 3 | PARTIAL | WinRust shell, French R2 installed, explorer workaround functional. R3 batch: separator continuity, residual French, language refresh, pin persistence, dark theme; verify security and updater policy after update. Keep separate upstream localization and graphics PRs, no cosmetic-only CI. |
| Alpha 4 A | PARTIAL | Ten packages staged/hash verified; seven original basic smoke PASS, HatchZip subsequently accepted for extraction with archive retention, FastPad preferred over Sonarpad and UI accepted, French UI pending; Clipo BLOCKED after retry, cause unproven; Zed BLOCKED by VM GPU; MailCraft UI only, performance and account integration unqualified. |
| Alpha 4 B | PLANNED — next | Browser Hermes source-build experiment, maintained Edge fallback with optional background disabled; terminal WezTerm or compatible alternative, clipboard, audio mixer, capture replacement candidate, storage tools, remote access and other workstation candidates. Pin sources and versions, batch staging; qualify actual functions, default associations and no unwanted autostart. |
| Alpha 5 | PLANNED | ASRock X870 Pro-A WiFi / Ryzen 7 9850X3D / RTX 5080 workstation driver profile; official signed AMD/NVIDIA/Realtek packages, both GPUs, CUDA/WSL, peripherals; optional profiles for gaming/dev/AI/homelab/office. No host firmware or driver changes during lab. Measure idle RAM, CPU, I/O, startup, compatibility. |
| Alpha 6 | PLANNED | Native Rustified Control Center and maintenance: inventory, versioned manifests, GitHub/WinGet/Microsoft/vendor update channels, staged promotion, rollback, profiles, locale/themes, privacy, resident processes, driver and security status. Avoid permanent unnecessary services. |
| Alpha 7 | PLANNED | Independent antivirus evaluation: Sentinella first, AetherAV/PRX-SD/Aegis complementary on-demand candidates only if compatible; no concurrent real-time engines or Defender disable; establish independent efficacy evidence, signature updates, false positives, resource cost and recovery. |
| Advanced shell track S1-S3 | PLANNED, parallel | RustyFiles is intended file manager; maintain rust-explorer temporarily and rs-shell desktop/recovery. Audit RustyFiles CLI/API, folder/selection arguments, desktop dependencies, NTFS/UNC, clipboard/drag-drop, tabs, context menus, associations, memory. Implement provider adapter and rollback. Research native Rust picker and dialog integration with HatchZip first; then owned/open-source apps. Investigate supported visual customization of Windows dialogs and scoped compatibility prototypes against test apps in a separate disposable VM. No blanket interception or modification of system binaries/COM registrations in baseline; no claim universal replacement is possible. Retain native fallback. |
| Beta 1 | PLANNED | Rebuild reproducible FR ISO, offline setup/OOBE, app associations, themes, package updates and rollback, security, profile selection, memory/CPU benchmarks and regression checks. |
| RC 1 | PLANNED | Physical hardware validation including Zed/Alacritty/Oculante GPU, Clipo or replacement capture, HDR/VRR, multi-monitor, anti-cheat, USB/audio/network, AI/CUDA, fan control fail-safe; rollback and no destructive install without backup. |
| V1 | PLANNED | Freeze qualified versions, document builder, limitations, release/license requirements and rollback. Never redistribute proprietary Windows images or packages without permission. |

## Cross-cutting requirements
French when available; dark/system theme default; retain user choice. FastPad French UI and HatchZip French/keep-archive-by-default are follow-up polish. Group WinRust R3 and language/theme improvements; do not replay passed tests or launch runners for minor cosmetic fixes. Clipo failure after Ctrl+Shift+K is unresolved; VM limitation is only a hypothesis. Try a different capture candidate in B, retain Windows capture fallback until replacement proven. Archive extraction must preserve source; keep 7-Zip or qualified creation tool for creating archives. No real credentials in disconnected test VM. Keep Defender, firewall, SmartScreen, WinRE, Windows Update, WebView2 and necessary runtimes. Microsoft Edge remains usable; Microsoft Office optional with valid license. Preserve raw host inventory locally.

## Next execution
Alpha 4 B staging and qualification, independently of shell research, R3 polish and physical-only GPU tests. Use separate versioned work packages and evidence; do not delay functional progress for speculative system-wide replacement.

References: docs/ALPHA4-A-SMOKE-RESULTS.md, docs/ALPHA4-SHELL-INTEGRATION.md, docs/ALPHA4-MAINTENANCE-PLAN.md, catalog/alpha4-application-decisions.md, catalog/alpha4-workstation-candidates.md, issues #12 and #13.

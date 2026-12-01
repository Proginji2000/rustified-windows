# Rustified Windows — consolidated roadmap

Date: 2026-12-01. Scope: reproducible private French Windows 11 Pro for Workstations ISO, Rust-first user environment. Laboratory only. **No production qualification or system-wide rewrite claim.**

Detailed evidence, Git references, pinned artefacts, checkpoints and operator handoff: [HANDOFF-2026-12-01.md](HANDOFF-2026-12-01.md). This documentation-only branch is based on remote main c3d81a8; code through integration/r3 262e1a3 is local and not published. Reconcile this roadmap with the local integration branch without overwriting newer work.

PASS = stated limited gate met; PARTIAL = outstanding gates; BLOCKED = observed blocker; PLANNED = no execution; NEXT = priority for the next mission.

| Phase | Status | Scope and exit gate |
|---|---|---|
| Alpha 1 | PASS (clean baseline) | Official FR source ISO, offline WIM export and 12 provisioned Appx removals verified; ISO boots in lab. |
| Alpha 2 | PARTIAL | Manual SYSTEM provisioning and ten payload hashes verified; privacy policy values audited (AllowTelemetry=1, not disabled). Answer-file discovery and unattended OOBE still open: local lab account, offline setup, no security questions/privacy/offer prompts when supported. Qualify new install, recovery, update and security. |
| Alpha 3 / WinRust R3 | PARTIAL | WinRust shell, R2 French, Explorer pin workaround observed. R3 built, staged and operator-tested; 433 FR strings, separator geometry, dark native menus, settings writes, tray geometry. Visual acceptance pending; Decibar tray click fails while Ctrl+Shift+V works. R3.1: generic tray callback/focus correction, DPI/scroll dividers, FR residuals, settings and updater regression. Keep upstream localization and graphics changes separately reviewable. |
| Alpha 4 A | PARTIAL | Ten packages staged, basic smoke results recorded, FastPad preferred to Sonarpad; HatchZip extraction accepted with archive retention, French/theme polish pending. Peashot replaces Clipo candidate; Zed physical GPU test; MailCraft UI only, accounts/performance open. |
| Alpha 4 B | PARTIAL — staging PASS 5/5 | Alacritty 0.17.0, patched Clipjar 1.2.0, Decibar 1.0.0, Peashot 0.2.0, Hermes 0.2.1. Peashot first smoke PASS. Clipjar VM blocker proven by OpenGL 2.0 error; Alacritty physical deferred. Decibar keyboard/interface PASS, tray click FAIL. Hermes compiled but no VM window, hardware GPU suspected only; physical qualification deferred. Maintain Edge/WebView2 fallback. Integration, persistence and associations not fully qualified. |
| Alpha 5 | PLANNED | ASRock X870 Pro-A WiFi / Ryzen 7 9850X3D / RTX 5080 + AMD iGPU; official signed AMD/NVIDIA/Realtek drivers, CUDA/WSL and peripherals; gaming/dev/AI/homelab/office profiles. No host firmware or driver changes during lab. Controlled idle RAM, CPU, I/O, startup, compatibility metrics. |
| Alpha 6 | PLANNED | Native Rustified Control Center: inventory, versioned manifests, GitHub/WinGet/Microsoft/vendor update channels, staged promotion, rollback, profiles, locale/theme/privacy, resident processes, driver/security state. No unnecessary permanent service. |
| Alpha 7 | PLANNED | Independent antivirus evaluation: Sentinella first; AetherAV/PRX-SD/Aegis on-demand candidates only if compatible. No competing real-time engines or Defender disable. Evidence of efficacy, updates, false positives, resource cost and recovery required. |
| S0 (provider adapter) | PASS — dry-run only | rs-files-adapter 156 MSVC tests PASS and release build. VM dry-run selected rust-explorer and missing RustyFiles fallback. No associations changed; actual RustyFiles launch not qualified. |
| S1/S2 (RustyFiles) | NEXT | Reuse pinned portable archive, test RUSTYFILES_RENDERER=cpu. RustyFiles intended primary, then rust-explorer, then native Explorer fallback. Integrate Win+E, folder opens, selection/context menus, pinning and recovery; retain rs-shell desktop. Do not enable RustyFiles option that rewrites HKCU Folder verbs at launch. |
| S3 (rust-picker) | NEXT prototype | File/folder/open/save picker reusing RustyFiles components if feasible, HatchZip first. Native IFileDialog fallback; supported, scoped customization only, no global interception of system binaries or COM registration in baseline. |
| M0 | PASS documentary | 56 candidates, 5 priority 1, 6 schema tests PASS; inventory script parse-only, gains unmeasured. |
| M1–M3 | NEXT / PLANNED | Prioritize real user-mode function replacements over duplicate CLI apps, reuse supported APIs, measure and roll back. Indexing, notifications, diagnostics, storage, power, device management, update orchestration, network frontends. Separate disposable VM for compatibility experiments. Driver research only; vendor-signed drivers retained. |
| Agent enablement A0 | PARTIAL — controlled development GO | P21 real repo connected, Rust MSVC/WSL, SDK/ADK, SSH, verified handoffs, broker private scope. Distinct registered projects per writer; coordinator commits. Native context/fencing not solved, UID shared, privileged Hyper-V/DISM operator only. R3 engine unavailable (quota/unknown Claude), subagents used for this mission; no general requalification. |
| Beta 1 | PLANNED | Rebuild reproducible FR ISO with offline setup/OOBE, associations, themes, updates, profiles, security and rollback. Controlled performance and regression checks. |
| RC 1 | PLANNED | Physical GPU (Zed, Alacritty, Clipjar, Hermes, Oculante as needed), HDR/VRR, multi-monitor, anti-cheat, USB/audio/network, AI/CUDA, fan fail-safe; no destructive installation without backup. |
| V1 | PLANNED | Freeze qualified versions, builder docs, license/release limits and recovery. No proprietary Windows image redistribution. |

## Next execution

Read the latest local commits and reports first: the R3.1/S1/S2/picker/M1 prompt may already have been submitted, but no execution report is established at this snapshot. If not, group these four lots in one mission; use P21 if available, otherwise previously approved scoped subagents and handoffs. Preserve independent workspaces, build local, review and transfer with pinned checksums. No repeated passed tests, no cosmetic CI, no push or merge of code without explicit approval. Qualify tray callbacks with Decibar and a generic test client, then RustyFiles actual routing and picker prototype, independently of physical GPU gates.

## Cross-cutting requirements

French and dark/system theme when available, user choice retained. Keep archive source on extraction and 7-Zip or qualified creation tool. Keep Defender, firewall, SmartScreen, WinRE, Windows Update, Edge/WebView2 and runtimes. No real credentials in disconnected test VM. Preserve raw host inventory locally. Do not bypass broker or administrative isolation. No global DLL replacement, protected component removal or unsupported blanket interception in stable profile. Measure gains rather than assume. Reconcile local branch docs with this branch before publication; only documentation has been published in this handoff.

Historical references on remote main: docs/ALPHA4-A-SMOKE-RESULTS.md, docs/ALPHA4-SHELL-INTEGRATION.md, docs/ALPHA4-MAINTENANCE-PLAN.md, catalog/alpha4-application-decisions.md, catalog/alpha4-workstation-candidates.md, issues #12 and #13. New local references listed in the handoff.

## Operational checkpoint — 2026-12-01, post-handoff

The resubmitted agent report is the original R3 / S0 / M0 delivery, not a result of the next R3.1 / S1-S2 / S3 / M1 mission. Subsequent operator tests already supersede its pre-VM status. Keep all existing phase statuses: no new qualification or performance gain demonstrated.

**Next mission status: UNCONFIRMED.** Submission has been mentioned, but no current local HEAD, job/run or post-R3 execution report has been verified. First retrieve the read-only status from the existing Claude Code session. Do not duplicate active work. Review completed lots or launch only outstanding work if no mission is active. The priority remains generic tray callback/focus repair, actual CPU-rendered RustyFiles and provider routing, scoped picker/HatchZip integration, and measurable reversible user-mode M1 replacements.

P21 has a 2026-12-01 controlled operational GO (FIX01 read/revoke/audit accepted, FIX03 demonstrated, broker V5 private operations reported; write/put and FIX04 concurrency not fully qualified). Check current quotas and routing at dispatch; the previous R3 quota refusal is historical. No general infrastructure qualification, new builds or VM tests were performed for this update. See [handoff section 8](HANDOFF-2026-12-01.md#8-reprise-opérationnelle--01122026-après-passation) and [central issue #14](https://github.com/Proginji2000/rustified-windows/issues/14).

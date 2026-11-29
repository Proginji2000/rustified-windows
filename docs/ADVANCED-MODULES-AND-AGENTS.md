# Advanced modules and development-agent workstreams

Date: 2026-11-29. Status: PLANNED. Agent readiness not demonstrated in this project. No changes to Windows modules performed.

## Objective
Rust-first user-mode functional replacement, not a claim of Windows kernel rewrite. Prefer existing maintained open-source components, then native Rust wrappers/providers, then narrowly scoped compatibility prototypes only if warranted. Establish actual benefit with comparable measurements. Windows Resource Protection, driver signing, servicing and recovery remain intact.

## Module track
- M0: collect actual services, packages, scheduled tasks, process/module dependencies and supported APIs from stock and Rustified guests; classify preserve / replace frontend / replace optional backend / experiment / reject. No removal during audit.
- M1: prioritize optional user-mode search, notification presentation, diagnostics, storage, power/device management and update tooling. Use windows-rs/windows-sys, documented service APIs, least privilege, explicit dependency and rollback contracts.
- M2: RustyFiles provider and rust-picker; test scoped compatibility with representative open-source apps, supported UI customization, native fallback. Keep separate from stable shell.
- M3: advanced backend/driver feasibility and benchmarks. WDK/windows-drivers-rs research only; never replace signed vendor drivers merely for language choice. Preserve kernel, DWM, DirectX, COM/RPC, Windows servicing, Defender and recovery in stable profile. No unsupported system file overwrites, global COM hijacking, security disabling, or host experiments.
- Gates: same workload and build, function parity, security controls, startup/idle RAM (private bytes and working set distinguished), CPU/I/O, reboot, update/rollback. No PASS from unexecuted tests. Reject replacements that worsen compatibility or provide no meaningful benefit.

## Agent work packages
A0: preflight existing P21 Codex/Claude stack (read-only diagnostics plus harmless scoped smoke test, no production promotion); confirm actual worker identity boundaries and GitHub broker access, Windows/MSVC/SDK/Rust build capability and lab VM access, logs and evidence. Report blocked items rather than assuming they are fixed. Use existing P21 gates; do not reopen passed tests without cause.
A1: Alpha4 B discovery, pinning, staging and app integration.
A2: WinRust R3 French/theme/geometry, separate branches for upstream PRs.
A3: RustyFiles/provider and picker prototype, separate disposable guest.
A4: module inventory and candidate matrix, read-only initially.
A5: Control Center architecture and package/update manifest contract.
A6: driver and AV research, separate scopes; no physical host modification or concurrent real-time AV.
Orchestrator assigns separate worktrees/branches, immutable inputs, acceptance criteria, STOP/rollback. Workers cannot access shared reusable GitHub credentials; broker or authorized scoped identity handles publishing. Independent reviewer verifies diff/evidence, orchestrator promotes only qualified changes. Local builds first, Windows runner only when needed. No pushing private host inventory or credentials.

## References
https://github.com/microsoft/windows-rs
https://github.com/microsoft/windows-drivers-rs
https://learn.microsoft.com/windows/win32/wfp/about-windows-file-protection

## A0 execution follow-up — 2026-11-29

Source: user-supplied P21 qualification report (not independently rerun in this chat). Main job `70ea1fc2-36f2-4eed-9ea8-4531782542be`; parallel jobs `572222fd-e93d-4975-91c6-e10c9efaf45c` and `1f783108-194f-48bb-9b4e-f702a375aef1`; local report `QUALIF-REPORT.md` at commit `e1b4108`. Rust WSL 4/4 PASS. Native context FAIL; mission `p21-ctx-transfer-01` fenced twice; same-project writers serialized, coordinator commits. Use separate registered disposable workspaces, explicit immutable input/handoff files and coordinator-driven review. No assumption of security isolation from separate worktrees or projects; shared Unix UID remains a limitation. No unattended sensitive jobs. Windows MSVC 14.44, SDK 26100 and ADK tools found; Rust unavailable to p21-exec. Install or expose a dedicated user-scoped toolchain only with authorization, test one native build. Verify loaded SQLite revision through controlled service lifecycle, not timestamps alone (report timing inconsistent). Keep admin operations manually controlled; design allowlisted administrative channel separately, no general privilege grant. Register private rustified-windows only through authorized broker workflow if needed; public WinRust stays on existing publication path. No repeat of passed smoke tests, no F02 restart or policy bypass. Alpha4 B proceeds independently.

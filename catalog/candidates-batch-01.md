# Rust-first candidate catalog — discovery batch 01

Research date: 2026-11-28. All entries are DISCOVERED, not qualified. Upstream descriptions are not independent performance measurements. No binary downloaded or executed. No installation allowlist created.

| Domain | Candidate | Source | Architecture | Platform evidence | Open qualification checks |
|---|---|---|---|---|---|
| files | rustyfiles | https://github.com/gelenmedya/rustyfiles | Rust / GPUI | Windows; independent app | Compare shell integration; license and signed release pending |
| files | Atlas | https://github.com/neondeex/atlas-filemanager | Rust / GPUI | Windows | Compare file operations, provenance |
| files | Keel | https://github.com/Runitupshawty/keel | Rust / egui / wgpu | Windows, cross-platform | Review indexing and network access |
| files | rexplorer | https://github.com/CodingDiego/rexplorer | Rust / Win32 | Windows shell namespace | Review integration and recovery before use |
| files | Pathfinder | https://github.com/rorohecker/pathfinder | Rust / Slint / Win32 | Windows | Review releases and shell operations |
| files | Arke | https://github.com/Koimsurai/Arke | Rust / GPUI | Windows | Review destructive file operations and releases |
| terminal | WezTerm | https://wezterm.org/ | Rust terminal | Windows x64 | Test PowerShell, WSL, clipboard, GPU rendering |
| images | Oculante | https://github.com/woelper/oculante | Rust viewer | Windows | Test HDR, ICC, RAW and default associations |
| storage | Krokiet | https://github.com/qarmin/czkawka | Rust GUI and CLI | Windows builds | Scan-only initially; validate duplicate detection |
| windows | Komorebi | https://github.com/LGUG2Z/komorebi | Rust DWM extension | Windows | Commercial license terms require review; optional |
| backup | rustic | https://github.com/rustic-rs/rustic | Rust CLI | Windows support reported; maturity to verify | Experimental until full restore tested |
| remote | RustDesk | https://github.com/rustdesk/rustdesk | Rust core / Flutter UI | Windows | Hybrid, optional; access control, server trust, license review |
| dev | uv | https://docs.astral.sh/uv/ | Rust CLI | Windows | Test Python environments and lockfiles |
| web | Firefox | https://firefox-source-docs.mozilla.org/writing-rust-code/update-policy.html | Mixed C++ / Rust and others | Windows | Mature fallback; browser security updates required |
| web | Servo | https://servo.org/download/ | Rust web engine; external components | Windows nightly | Experimental; not a default browser |

## Required fields before review acceptance

Record repository revision, release tag, date, SPDX license or custom terms, binary origin, signature/hash, distribution method, dependencies, maintenance evidence, uninstall method, settings recovery and test evidence. Unknown values stay unknown. No unpinned remote script execution. No default app or shell changes until rollback is tested.

## Browser decision

Firefox is the provisional daily browser candidate, not a full-Rust browser. Servo is an embeddable engine with Windows nightlies intended for experimentation. Do not enter real credentials in unqualified browsers. Test using a disposable VM/profile and synthetic accounts: sandbox and isolation, TLS, security update mechanism, extensions, DRM, WebRTC, download handling, accessibility, GitHub and web application compatibility. Do not infer security from language choice.

Sources: https://servo.org/ ; https://doc.servo.org/ ; https://www.mozilla.org/en-US/security/advisories/ ; https://firefox-source-docs.mozilla.org/writing-rust-code/update-policy.html

## Remaining discovery

Search, launchers, task manager, clipboard, capture, PDF, office, mail, media, audio mixer, archive, sync, password management, accessibility, settings and monitoring. Previous conversational candidates remain unverified unless included above; do not automatically reuse them as accepted packages.

Issues #2 and #4 remain open.

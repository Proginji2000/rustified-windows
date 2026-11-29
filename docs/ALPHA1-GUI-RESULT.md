# Alpha 1 GUI qualification and Alpha 2 transition

Evidence: user console 2026-11-29, report gui-20261129-111530-d66bec83; interactive session 2 via PowerShell Direct.

- MSVC vcruntime140.dll and vcruntime140_1.dll 14.52.37029.0 present.
- rustyfiles launches according to user observation after runtime installation; full file operation test not reported.
- Oculante 0.9.6: OpenGL 1.1.0, GDI Generic, Microsoft Corporation; panic glCreateShader not loaded. BLOCKED by observed guest OpenGL capability.
- Alacritty 0.17.0: WGL hardware_accelerated false; OpenGL error requesting shader version: invalid enum. BLOCKED by observed guest graphics capability.
- No matching application events. Exit codes not captured. Do not claim application runtime PASS.
- No host graphics changes, GPU passthrough or further Alpha 1 requalification planned. Keep candidates for suitable hardware qualification.

## Alpha 2 VM-only build

Builder: builder/Build-Alpha2ISO.ps1; guest specialize: unattend/Provision-Alpha2.ps1. Preserve all prior artifacts and VM. Reuse exact verified Alpha 1 WIM from the ISO, not a new servicing pass. Add signed Visual C++ x64 runtime and supported privacy policy registry mappings, default user preferences, and documented local-account unattended OOBE settings. No automatic disk wipe, no automatic launch of unsigned programs. Seven optional candidates attempted, exact release asset hashes required; missing assets are reported without blocking ISO. New candidates not qualified. Latest releases for uv, Ruff and Nushell resolved once and recorded in manifest; other tags pinned. No new shell/default associations yet.

Private ISO contains a random disposable RustLab administrator password in plaintext Autounattend.xml; never commit, share, or use it on physical equipment. Separate production account provisioning needed. Policy settings may lock UI until removed by administrator; some consumer preferences are version-dependent. Required diagnostic data retained at level 1. No blanket security disable. Validate offline OOBE, runtime, actual user settings, security, and install phase execution in a fresh VM. Alpha 2 build and all runtime outcomes NOT-RUN at time of writing.

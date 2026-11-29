# Alpha 2 — ISO build evidence and qualification gate

Evidence: user console 2026-11-29. Status ISO-CONTENT-VERIFIED; boot and VM qualification NOT-RUN.

- ISO: output/Rustified-0.1-alpha2-20261129-121340-ffba8617.iso
- SHA256: 4B630ABB63535BE831AB36654D40A96A79818E8E8F31F2036E665D11D86364A8
- Bytes: 8569769984
- MSVC 14.52.37029.0 reused from local verified cache.
- Seven optional candidates staged: Krokiet 12.0.2, ripgrep 15.2.0, fd v10.5.0, bat v0.26.1, uv 0.13.10, Ruff 0.17.6, Nushell 0.117.0. Total 10 including Alpha 1 assets; no runtime qualification.
- Answer file generated locally with disposable RustLab account. ISO and answer file are private, contain a plaintext test credential, and must never be distributed.
- Next: builder/New-Alpha2VM.ps1 creates RUSTIFIED-DEV-02 without touching Alpha 1; builder/Test-Alpha2Guest.ps1 uses the local answer file to authenticate without printing the credential. Confirm offline OOBE without manual bypass, provision log, runtime and registry settings, then visual effective privacy settings. If setup fails, inspect logs instead of repeating full build.
- Alpha 3 direction: evaluate native Rust replacement shell (WinRust or alternatives), per-user recovery path and checkpoint, measure private/committed memory and functional compatibility. Avoid overlapping resident processes; preserve Defender and core Windows infrastructure. No unsupported service removal, no physical deployment authorization, no claimed RAM gains.

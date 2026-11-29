# Alpha 4 — shell integration follow-up (2026-11-29)

User field results: FastPad 0.8.0 acceptable, French menu not found; HatchZip GUI extraction works with archive removal disabled; native Windows folder selection persists; Clipo launches without visible UI, process presence uncertain. No full parity or production promotion.

## Decisions
- Prefer FastPad over Sonarpad for base profile, pending localization and theme configuration. FastPad v0.8.0 docs/reference.md documents theme=system/dark but no interface language setting. Do not confuse syntax languages with UI languages.
- HatchZip accepted for extraction only, archive preservation mandatory. GUI setting must persist and CLI always specify --keep-archive. French not in v0.1.12 documented languages. Keep archive creation fallback.
- Clipo remains PARTIAL/BLOCKED pending one targeted diagnostic. v0.1.2 source main.rs explicitly tray-resident, no main window; Ctrl+Shift+K opens all-in-one menu. Check actual process and startup logs, avoid relying on PrintScreen which may invoke Windows Snipping Tool. If unsupported graphics or unresolved, defer or select another candidate instead of repeating tests.
- No CI run for cosmetic issues.

## Native Rust file dialogs
HatchZip v0.1.12 crates/gui/src/main_window.rs uses rfd::AsyncFileDialog for pick_folder and pick_file, not necessarily explorer.exe. Windows common dialogs use COM IFileDialog/IFileOpenDialog/IFileSaveDialog. Replacing Folder shell verbs alone cannot replace these dialogs.
Propose optional shared WinRust picker for open-file (including multi-select), save-file, folder selection, parent HWND/modality, cancellation, extension filters, overwrite confirmation, local and UNC paths, Unicode, permissions and keyboard accessibility. Reuse rust-explorer navigation/UI where practical. First qualify in one Rust application (HatchZip); then integrate other maintained source builds through adapter, with explicit fallback to native Windows dialog for unsupported features. Retain OS shell namespace and system DLLs. No global COM registration hijack, system DLL replacement, injection, IFEO redirection or removal of explorer.exe. Direct calls to explorer.exe can be handled in individual owned application sources or supported associations, not blindly redirected globally. This is a separate backlog item, not a prerequisite to Alpha 4 B.
Sources: https://github.com/xevrion/hatchzip/blob/v0.1.12/crates/gui/src/main_window.rs ; https://github.com/0hgawa/Clipo/blob/v0.1.2/src/main.rs ; https://github.com/coccor/Fastpad/blob/v0.8.0/docs/reference.md ; https://learn.microsoft.com/windows/win32/shell/common-file-dialog .

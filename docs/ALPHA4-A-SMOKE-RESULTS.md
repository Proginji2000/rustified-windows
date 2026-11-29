# Alpha 4 A — manual smoke results (2026-11-29)
Run 20261129-165350-fed2bbc3. User console report: ten asset hashes and ten staging operations PASS. Manual tests reported 9 PASS / 1 FAIL. Assessment: 7 smoke PASS, 2 PARTIAL (capture and extraction handler identity not confirmed), 1 BLOCKED (Zed unsupported virtual GPU). No full parity claim.

- Sonarpad: PASS, UI design unsatisfactory. Compare FastPad v0.8.0 (native Rust/Win32, Scintilla, MIT, unsigned according to project; portable release pinned SHA256 b1f473e011eb81866acc6a0f1c3535a5e30b53fb018957ca565f39fc39264963). Keep Sonarpad until decision; no fork/reskin yet.
- CalcCraft, PaintFE, BarePDF, ibisOffice: reported PASS.
- Vivi: PASS; offline plugin catalog DNS error and software renderer noted, no network requirement for playback.
- MailCraft: PASS UI only, perceived lag; physical benchmark needed; no real account tested.
- Clipo: PARTIAL; use Clipo tray menu instead of Windows shortcut, verify saved image and source process. No upload, no auto-start yet.
- HatchZip: PARTIAL; portable GUI directly, test explicit output and source ZIP preservation. CRITICAL policy: disable Remove the archive during extraction before integration. Upstream documentation says archive-consuming extraction is default. Check version 0.1.12 behavior with disposable copy; no destructive extraction on real archives. No handler registration until verified. Keep 7-Zip fallback for archive creation.
- Zed: BLOCKED on VM GPU, defer physical validation rather than retry.

## UI policy
Dark/system theme by default wherever documented, French when available, retain user choice. Map actual config schema per app, avoid inventing settings or forcing unsupported themes. Group missing dark/French support into later polish; no dedicated rebuild for cosmetic defects. Test theme persistence after restart. BarePDF Night mode (page rendering) distinct from UI dark mode.

## References
https://github.com/coccor/Fastpad
https://github.com/0hgawa/Clipo
https://github.com/xevrion/hatchzip
https://github.com/Woffluon/BarePDF

Follow-up: stage FastPad separately using already verified VM checkpoint, no repeat of Alpha 4 A download or successful smoke tests. No new CI runner.

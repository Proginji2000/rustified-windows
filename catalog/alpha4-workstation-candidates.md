# Workstation candidate extensions — 2026-11-29

Status: discovery only; no installation, performance claim, or removal approval.
This derived catalog deliberately excludes the raw private host inventory, personal account data and device instance IDs.

| Domain | Candidate | Source / update channel | Qualification |
|---|---|---|---|
| Code editor | Zed | https://zed.dev/download | WSL, remote SSH, agent workflow, extensions; keep VS Code fallback |
| Archives | HatchZip | https://github.com/xevrion/hatchzip/releases | Extractor; test create/encrypt support separately; retain 7-Zip until equivalent |
| Disk cleanup | Krokiet / Czkawka | https://github.com/qarmin/czkawka/releases | Duplicate analysis; scan-only first; not full BleachBit parity |
| Disk usage | WinRust Disk / dua | https://github.com/Lemxy/WinRust ; https://github.com/Byron/dua-cli/releases | Read-only scans, NTFS and reparse points |
| Hardware monitor | PerfWindow | https://github.com/lukastojiljkovic/PerfWindow | Read-only sensors, SMART/NVMe, both GPUs |
| Fan control | fancontrol-rs | https://github.com/Leyukaka/fancontrol-rs | Physical hardware only; signed PawnIO compatibility; fail-safe BIOS curves; one controller at a time |
| Torrent | rqbit | https://github.com/ikatson/rqbit/releases | Legal test data, VPN interface binding and fail-closed behavior; keep existing client until verified |
| Container runtime | Kiri | https://github.com/libracoder/kiri | WSL2; test Docker API, Compose, volume preservation, GPU/CUDA; retain Docker Desktop until qualified |
| Keyboard automation | WinRemap, Espanso | https://github.com/DaikiSuganuma/winremap ; https://espanso.org/install/ | Partial AHK replacement; no overlapping hooks |
| Git | gitoxide | https://github.com/GitoxideLabs/gitoxide | Library/CLI candidate; keep Git and gh for scripts and agent compatibility |
| Remote access | RustDesk | https://github.com/rustdesk/rustdesk | Rust core, hybrid UI; preserve remote access until secure equivalent proven |
| File search | rust-search | WinRust fork | Compare Everything indexing, results, permissions and APIs |
| PDF / media / office / mail | BarePDF, Vivi, ibisOffice, MailCraft | Prior application decisions | Feature parity, safe local fixtures and licensing |
| Browser | Hermes | Prior application decisions | Experimental; retain maintained browser |
| Antivirus | Sentinella, AetherAV, PRX-SD | Prior maintenance plan | Separate analysis; no real-time stacking or Defender disable |
| Third-party chat clients | Deferred | Official client policies | No account credentials in unofficial clients; retain official client |

## Hardware qualification profile

AMD X870 / AM5, Ryzen X3D, NVIDIA RTX 5080 with AMD integrated graphics, Realtek RTL8922AE Wi-Fi, RTL8125 Ethernet, Realtek audio/Bluetooth, NVMe and SATA storage. Source: local read-only inventory; actual board ASRock X870 Pro-A WiFi. Official board support: https://www.asrock.com/mb/AMD/X870%20Pro-A%20WiFi/ .

Preserve official chipset, GPU, network, audio and Bluetooth drivers, CUDA/WSL2/Hyper-V, GameInput and anti-cheat compatibility, .NET and VC++ runtimes. Validate vendor-signed packages and hardware IDs before staging. Do not infer installed BIOS or driver recency from this discovery. No automatic firmware flashing or host driver changes. Keep personal driver inventory local.

## Residency
Review optional app UI autostarts separately from security updates, VPN, remote orchestration, device services and cooling. No automatic service disable. Snapshot process counts are not memory usage or idle benchmarks. Confirm whether apps are intentionally running. Preserve network access needed by agent workflow and gaming. Keep app updater safety paths even when UI autostart is disabled.

## Next batch
Group daily-use alternatives and Zed / archive / disk utilities as Alpha 4. Hardware monitoring and container migration are optional workstation profile tests, fan control only on hardware. Update manifest per package before promotion. Keep WinRust R3 fixes grouped.

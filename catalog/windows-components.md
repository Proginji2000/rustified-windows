# Windows component inventory — initial P0 baseline

Date: 2026-11-28. Status: initial coverage map, not a host-derived inventory. Target Windows 11 Pro for Workstations x64. Each row is a functional domain, not a complete list of packages or services.

| ID | Scope | Policy | Requirements / boundaries |
|---|---|---|---|
| shell | Explorer desktop / taskbar / Start / tray / notifications | preserve | Independent launcher and file manager; experimental shell only |
| files | File Explorer, dialogs, namespace, context menus, Recycle Bin | replace-app | Keep explorer.exe and shell namespace; verify NTFS ACL, SMB, UNC, reparse points, OneDrive, undo |
| search | Windows Search, indexing, Start search | optional | Compare file indexer; preserve search dependencies and mail indexing |
| windows | DWM, Snap, virtual desktops, multimonitor | extend | Keep DWM; optional tiling manager |
| web | Edge, browser defaults, WebView2, HTTP handlers | replace-app | Keep WebView2; supported browser default; Servo experimental |
| images | Photos, thumbnails, codecs, Paint | replace-app | Viewer and editor separate; keep codecs and shell handlers |
| media | Media Player, audio/video codecs, DRM | replace-app | Test HDR, subtitles, hardware decode and DRM |
| pdf | PDF reader and print integration | replace-app | Test forms, signatures, print, accessibility |
| office | Office hub, Word, Excel, PowerPoint, notes | optional | Preserve required Office compatibility; no assumption of Rust parity |
| mail | Outlook, mail/calendar, contacts, notifications | optional | Test IMAP/SMTP, OAuth, Exchange, calendars |
| utilities | Calculator, Clock, Notepad, sticky notes, weather | replace-app | Independent candidates; locale and accessibility |
| capture | Snipping Tool, Game Bar, screen recording | optional | Test HDR, clipboard, global hotkeys; preserve gaming captures if used |
| clipboard | Win+V, sync, clipboard formats | extend | Sensitive entries exclusion; avoid storing secrets |
| archive | ZIP shell, archive manager, compression | replace-app | Test paths, traversal defense, encryption and archive formats |
| storage | Storage Sense, disk management, cleanup, defrag | extend | Keep disk/volume management; report-only cleanup default |
| backup | File History, Windows Backup, restore, VSS | extend | Independent data backups; keep WinRE and tested recovery |
| sync | OneDrive, SMB, cloud clients | optional | No removal before migration and verification |
| credentials | Credential Manager, DPAPI, Windows Hello, password managers | preserve | Keep security infrastructure; optional separate password manager |
| network | TCP/IP, DNS, DHCP, Wi-Fi, Ethernet, VPN, proxy, firewall | preserve | Diagnostics only; no network-stack replacement |
| bluetooth | Bluetooth, pairing, input devices, USB, device discovery | preserve | Retain drivers and services |
| audio | Windows Audio, WASAPI, mixer, spatial sound, microphone | extend | Optional mixer frontend; retain audio stack |
| print | Print spooler, printer drivers, scan, PDF printing | preserve | Optional frontends only |
| power | ACPI, sleep, hibernate, power plans, scheduler | preserve | Avoid unmeasured tuning |
| gpu | WDDM, DirectX, Vulkan, NVIDIA drivers, HDR, VRR | preserve | Verify on physical hardware |
| gaming | Steam, game launchers, anti-cheat, Xbox, Gaming Services | optional | Keep required services and runtimes; test title-specific |
| security | Defender, Firewall, SmartScreen, TPM, Secure Boot, UAC, BitLocker | preserve | No disable/remove operations |
| system | NT kernel, Win32, COM, RPC, .NET, VC runtimes, services | preserve | No replacement of system binaries |
| updates | Windows Update, servicing stack, Store, WinGet, WinRE | preserve | Update and recovery functional checks |
| settings | Settings, Control Panel, MMC, administrative tools | extend | Custom control center invokes supported APIs |
| monitoring | Task Manager, Event Viewer, PerfMon, Resource Monitor | extend | Alternative UI; retain stock recovery tools |
| accessibility | Narrator, Magnifier, on-screen keyboard, UI Automation | preserve | Test any replacement for keyboard and screen-reader use |
| localization | IME, language packs, fonts, region, time, keyboard | preserve | French and English compatibility |
| identity | User accounts, sign-in, Entra/domain, UAC, permissions | preserve | No credential bypass or weakening |
| dev | Terminal, shell, editors, git, Python, compilers, WSL2, Hyper-V | extend | Keep Windows PowerShell and required runtimes; Rust alternatives optional |
| ai | Local inference, CUDA, agents, MCP, remote orchestration | extend | Preserve GPU runtimes and agent isolation |
| remote | RDP, SSH, remote desktop, management | extend | Optional RustDesk with separate consent and security policy |
| privacy | Optional telemetry, recommendations, widgets, promotional apps | optional | Allowlist changes; audit effective settings and rollback |
| setup | OOBE, provisioning, Appx, default associations, drivers, licensing | preserve | Official ISO, documented deployment, no license bypass |

## Policy definitions

- preserve: retain the Microsoft implementation and dependencies.
- replace-app: install a separate user-facing application; leave platform and recovery paths intact.
- extend: add functionality without removing the underlying Windows component.
- optional: per-profile decision, never automatic removal without dependency review.

## Next inventory pass

Capture stock VM build, SKU, locale, installed and provisioned Appx, Win32 packages, Windows optional features, capabilities, services, scheduled tasks, startup entries and default associations. Store sanitized evidence. Do not collect credentials, personal paths, tokens or private user data. Distinguish built-in components from OEM and user-installed software. Map actual package identities and dependencies before any removals.

## Microsoft references

- https://learn.microsoft.com/en-us/windows/client-management/enterprise-app-management
- https://learn.microsoft.com/windows/apps/develop/windows-integration/default-apps-platform
- https://learn.microsoft.com/windows-hardware/manufacture/desktop/dism-default-application-association-servicing-command-line-options
- https://learn.microsoft.com/en-us/windows/configuration/shell-launcher/
- https://learn.microsoft.com/en-us/windows/configuration/policy-based-inbox-app-removal/policy-based-inbox-app-removal

No tests or removals performed. Issue #1 remains open until a stock VM inventory is captured.

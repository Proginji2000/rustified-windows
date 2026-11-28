# Qualification guardrails — P0 draft

Date: 2026-11-28. Research only; no operational authorization or test execution implied.

## Deployment design

Use official Microsoft installation media and record build, SKU, locale and source SHA256. Start with stock Windows VM and baseline snapshot. Use post-install provisioning before modifying WIM files. Package changes must have an explicit allowlist, dry-run plan, supported install/uninstall mechanism, logged result and recovery procedure. Do not automate disk wiping in P0. Use supported default-app mechanisms; do not forge UserChoice hashes.

Microsoft documents separate removal of provisioned Appx packages and user installations. The newer policy-based inbox app removal feature is limited to supported managed Enterprise/Education editions; do not assume availability on Pro for Workstations. Shell Launcher edition support also excludes Pro for Workstations; keep Explorer shell in stable profiles.

Sources:
- https://learn.microsoft.com/windows-hardware/manufacture/desktop/dism-app-package--appx-or-appxbundle--servicing-command-line-options?view=windows-11
- https://learn.microsoft.com/en-us/windows/configuration/policy-based-inbox-app-removal/policy-based-inbox-app-removal
- https://learn.microsoft.com/en-us/windows/configuration/shell-launcher/
- https://learn.microsoft.com/windows/apps/develop/windows-integration/default-apps-platform

## Existing projects to review

- https://github.com/Raphire/Win11Debloat — PowerShell application and settings cleanup; inspect pinned source, explicit operations and undo coverage.
- https://github.com/ChrisTitusTech/winutil — application deployment, tweaks and diagnostics; inspect individual changes rather than applying presets wholesale.
- https://github.com/microsoft/PowerToys — established non-Rust baseline for launcher, window management and utility comparisons.

No remote script execution or upstream code copied. Licenses and precise releases still require review.

## Qualification gates

1. Provenance: pinned upstream release, license, source and binary origin, signature/hash if supplied, dependency and security advisory review.
2. VM: install and uninstall, file associations, app launch, required workflows, restart and update compatibility, documented rollback. Use synthetic test data.
3. Hardware: GPU/HDR/VRR, gaming and anti-cheat, physical peripherals, sleep, WSL2 and development stack. Do not use primary disk for initial deployment.
4. Acceptance: working daily workflow, no demonstrated blocking regression, recorded limitations, rollback available. Optional improvements go to backlog.

Keep Defender, Windows Update, recovery, firewall, TPM, Secure Boot, UAC and required runtimes. Avoid global antivirus exclusions, unsigned driver injection, registry ownership hacks and disabling critical services. No claims of performance benefits without measurements. Do not auto-enable remote access or experimental browser/shell.

Issues #3, #7 and #8 remain open; this is a preliminary design baseline.

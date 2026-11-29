# Alpha 2 — offline setup and privacy-by-default requirements

Status: REQUIRED; not implemented or VM-tested. User direction 2026-11-29. All profiles.

- Complete installation with disconnected NIC and a local account, without personal Microsoft credentials or manual bypass commands. Manual target disk selection. Never commit reusable passwords or product keys.
- Location and app location access, Find my device, optional diagnostic data, optional inking/typing data, online input personalization, tailored experiences and advertising ID: off by default.
- Required diagnostic data: lowest supported level for target edition (Required, level 1 on Pro/Pro for Workstations). Required service data is distinct; no claim of zero traffic.
- Activity history, consumer promotions, welcome/suggestion notifications and feedback prompts: off where supported. No automatic OneDrive backup, cloud account linkage or Microsoft 365 offers.
- Preserve user control of camera/microphone and legitimate peripheral access; optional privacy choices can be explicitly re-enabled later where supported.
- Preserve Defender, SmartScreen, Firewall, Windows Update, Secure Boot, TPM, UAC, WinRE and activation. No blanket network blocks or security weakening.

## Private disposable VM profile (Alpha 2.1 onward)

- User-requested simple test credential: local RustLab administrator, password `admin`, only for disposable Hyper-V guests with disconnected network and no personal data. Generate the answer file locally; do not use this credential on physical installations or network-connected guests. Do not weaken host account policy. If password policy rejects it, stop and report.
- Disable local password reset security questions before account creation. No autologon by default. Production profile must use a separately supplied secure credential.
- Alpha 2 observed: OOBE network bypass worked via BypassNRO after reboot; manual SYSTEM provisioning completed with MSVC exit 0, but privacy screens still appeared. Automatic setup remains unqualified. Correct all OOBE failures in one revision and retain the existing ISO and guest.

## Implementation and acceptance

Use documented unattended setup settings (oobeSystem, HideWirelessSetupInOOBE, HideOnlineAccountScreens, local account provisioning as appropriate), supported privacy policy and per-user defaults. Validate against target edition. Hiding OOBE screens is not proof of effective privacy settings. If using ProtectYourPC=3, explicitly verify web protection remains enabled. Fresh disconnected VM must reach desktop without commands at OOBE; verify settings after first login and reboot, including a second user where relevant. Record unsupported settings and effective state. Preserve Alpha 1 ISO and WIM; create distinct Alpha 2 artifacts. No production deployment until security and compatibility gates pass.

## References

- https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/automate-oobe
- https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-shell-setup-oobe-protectyourpc
- https://learn.microsoft.com/en-us/windows/privacy/configure-windows-diagnostic-data-in-your-organization
- https://learn.microsoft.com/en-us/windows/privacy/required-service-data
- https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy

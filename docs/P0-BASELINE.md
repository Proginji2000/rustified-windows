# P0 — Research and architecture baseline

Status: ACTIVE. No candidate is qualified for production yet.

## Target

Windows 11 Pro for Workstations x64, official Microsoft installation media. Workstation and gaming first; Rust is preferred, not a requirement at the expense of compatibility, security or performance.

## Work packages

| Issue | Scope | Priority |
|---|---|---|
| #1 | Windows component inventory | P0 |
| #2 | Rust-first application catalog | P0 |
| #3 | Existing debloat projects | P0 |
| #4 | Browser and rendering engines | P0 |
| #5 | Gaming, AI and developer compatibility | P0 |
| #6 | GUI frameworks | P1 |
| #7 | Installation and ISO builder | P1 |
| #8 | Security and rollback | P0 |
| #9 | Performance baseline | P1 |
| #10 | Identity and documentation | P2 |

## Decisions

- Preserve the Windows kernel, drivers, update and recovery mechanisms, Defender, Secure Boot and TPM.
- Use official installation media; distribute tooling and manifests, not Windows images.
- Start with post-install provisioning and reversible changes; offline image servicing only when it adds value.
- Core and Workstation profiles retain the Microsoft shell; shell replacement is experimental.
- Keep a mature supported browser for daily use; independent Rust rendering engines are experimental until qualified.
- Prefer existing upstream software to bespoke implementations.
- No GitHub Actions runners for initial research.
- No changes to the primary PC before VM qualification and a recovery plan.
- No repeated tests without a demonstrated need. Fix blocking defects first.
- Public licensing remains undecided.

## Candidate catalog contract

For every entry record: Windows component, candidate, upstream URL, license, architecture (native Rust / hybrid / other), Windows support, release/version, maintenance evidence, install mechanism, dependencies, security/provenance, rollback, verification date, qualification status and evidence.

Statuses: discovered, reviewed, VM-tested, hardware-tested, accepted, rejected. Never equate discovery with qualification.

## Exit gate

P0 is complete when component coverage, candidate evidence, compatibility requirements, installation strategy and recovery constraints are documented. Start with #1 and #2 in parallel with #4 and #8; defer custom GUI development until a working baseline exists.

## Measurement

Compare official Windows, clean Windows and Rustified Windows on identical OS builds, drivers and hardware. Record raw measurements and environmental conditions. No claimed gains before execution.

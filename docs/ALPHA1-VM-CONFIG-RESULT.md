# Alpha 1 VM configuration evidence

Evidence: user-provided PowerShell console, 2026-11-29.

- VM: RUSTIFIED-DEV-01
- VM ID: dfef189d-0a12-4196-b70e-104c2cda041a
- Hyper-V generation 2, 4 vCPU, 8 GiB RAM, 100 GiB dynamic virtual disk.
- VHDX: C:\RustifiedLab\vm\RUSTIFIED-DEV-01\system.vhdx
- ISO: Rustified-0.1-alpha1-20261129-102431-78323191.iso
- ISO SHA256: C96A0627E7A8052CCC65F9EAC12AFEDFBA3BD9E67F9AE75E4BAED34451C097A2
- Secure Boot: On; virtual TPM: enabled; network: disconnected.
- Status: VM-CONFIG-VERIFIED; powered off at end of creation.
- BootTest: NOT-RUN; VMQualification: NOT-RUN.

Next gate: boot ISO, install to the virtual disk only, complete OOBE using an appropriate test-only local account, verify guest edition and OEM payload, then smoke-test the three portable candidates with synthetic files. Use basic VM console, no shared host drives or personal credentials. Keep the network disconnected for initial evaluation. If OOBE blocks offline setup, record the screen and use a supported provisioning path. No physical deployment or activation claim. No CI run requested.

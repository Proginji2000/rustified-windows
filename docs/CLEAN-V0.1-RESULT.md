# Clean v0.1 — offline servicing result

Evidence: user-provided PowerShell console, 2026-11-29. No independent VM or hardware execution by the assistant.

- Source ISO: Windows11_Client_x64_fr-fr_26300_9457.iso
- Edition: ProfessionalWorkstation, x64, fr-FR, build 26300.9457, index 1.
- Baseline SHA256: 77FEDDCED5CEDE0268D4C2C515BB4E5F68698F283AE677E4E14636BBA31C3388
- Clean WIM: work/clean-20261129-100124-6a0315d5/install.wim
- Clean SHA256: D1E4A8422FA2A9F7931D777CC266F6C834E7F988DA59FF61CA561A88C6211103
- Clean bytes: 7632369590
- ADK DISM: 10.0.26100.9457; Authenticode Valid in console.
- Provisioned Appx: 47 before, 35 after; all 12 requested removals passed.
- Commit, read-only remount, exact remaining Appx set, discard unmount and edition check passed.
- Reports: reports/clean-20261129-100124-6a0315d5
- Status: OFFLINE-APPX-VERIFIED; VMQualification: NOT-RUN.

Preserve both baseline and Clean WIM. No performance claim or runtime compatibility claim. Clean WIM is slightly larger than baseline; export compression can be applied during media construction. Host edition reported Professional; Workstation licensing must be resolved before physical deployment. No VM created. Keep issue #8 open for operational recovery qualification.

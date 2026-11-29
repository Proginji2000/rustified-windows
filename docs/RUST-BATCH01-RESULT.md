# Batch 01 — download evidence

Evidence: user console, 2026-11-29. All three assets downloaded, matched release SHA256, no execution.

| Candidate | Version | SHA256 | Signature |
|---|---|---|---|
| rustyfiles | 1.0.0 | C25EED7E524719D7B69840493013797C33E316E5BC5EC128E190712401C6C65E | ZIP members not checked |
| Oculante | 0.9.6 | 85BF65B56FAA3F353384A9CAFBCA83E969D73CF7D6D0E0C10E5CD85C0070A6D9 | NotSigned |
| Alacritty | 0.17.0 | 5AD70DDC5C2A2BFE84084A2C4C73558E9360914F035A902D7A69277BE7249F1F | NotSigned |

Local batch: packages/rust-batch01-20261129-102039-162cca3d. Release metadata and lock retained locally. Hash match is not publisher identity or security qualification.

Next: Build-Alpha1ISO.ps1 (661fc6b) copies the original media, exports the Clean WIM, stages the portable assets via sources/$OEM$/$1/Rustified and masters dual-boot-entry UDF media. This does not install or launch applications automatically. VM boot, OEM transfer, license, dependencies, runtime and security qualification remain pending. Keep originals and all stock replacements. Private experimental evaluation only; no public redistribution.

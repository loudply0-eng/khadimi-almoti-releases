# Exact-source Windows release QA and promotion (draft)

This proposed workflow change is an unsigned QA path, not a released application or a production rollout. Canonical application source stays private and the public repository remains the Windows builder and original stable channel.

## Baseline and immutable trust

The existing stable channel, application identity and package name are unchanged:

- `https://github.com/loudply0-eng/khadimi-almoti-releases/releases/latest/download/latest.json`
- Application identifier: `KhadimiNext`; stable channel; package `Khadimi-Windows-win-x64.zip`.
- Stable v1.0.7 live manifest SHA-256: `90289aabb73dc26e0647eba4c415a1879d89fe4234e058ffed39cff4f5f243d4`. Its RSA-PSS/SHA-256 signature independently verified against the embedded original 3072-bit public key (SPKI SHA-256 `ff946d0e8b88d2cdb82ca22adc81d46fddb8d080b42d2b7ab78aa8c1e7c42717`).
- The complete ZIP is 74,852,574 bytes, SHA-256 `167a5aa3be16f3d40c33c6b1ab4b339717e10e29d242b19df21d957f6f0cd173`.
- It contains exactly one root executable, `خادمي المطيع.exe`, 80,504,236 bytes, SHA-256 `f2901dc87b3ba8e72caf0104ebc50a0061abe7136a8d24320855dac28e4c4e62`. This was verified against the existing original installation. The updater is embedded; no standalone updater executable belongs in the stable ZIP.

Do not generate or replace a publisher key. The public verification pin is not a private key. Existing signer secret and read-only source access remain as-is; neither is put in public artifacts or logs.

## QA first

Use an exact 40-character lowercase commit SHA for `source_ref`, explicit three-component `release_version` and `minimum_supported_version`, `qa_only=true`, and `publish_release=false`. The QA job verifies the checkout, pins the original publisher public key before running the build/tests, and checks that the produced executable reports the exact version and source identity. The package is confined to the runner; only its SHA-256 is printed. No release signing secret, signed artifacts, or public release are used in this mode.

A future reviewed signed-preview dispatch must run on protected public main, use the exact current private main, set `qa_only=false` and keep `publish_release=false`. Signing and publishing are distinct jobs. This mode is **not** authorized by an unsigned QA result alone. The isolated signing job checks the original public fingerprint derived from the existing signing secret and independently verifies the signature against the pinned application key. Do not use any secret to run an unreviewed private branch.

Before promotion, test the exact signed package on an isolated copy of the original application, including real in-app discovery/download, data retention, updater apply/restart and failure/rollback. The gate requires a separate explicit promotion dispatch with the exact previously accepted ZIP hash (`approved_package_sha256`), protected public main, and a strictly newer stable version. A rebuilt package that differs from the accepted package is refused; do not override the hash. The existing stable release is not overwritten. If repeat builds are not byte-identical, a separately reviewed immutable-artifact promotion path will be needed before release, not a bypass of the approval/hash gate.

The legacy `build-windows.yml` workflow remains unchanged for its historical non-stable two-executable build artifact; that output must not be used as the current one-executable stable package. Align it separately only after reviewing its purpose and exact source.

## Offline validation performed for this draft

- Parsed YAML with GitHub-style boolean handling; verified explicit dispatch only, default unsigned QA, isolated signing/promotion conditions, original SHA/key and permissions boundaries, and QA upload disabled.
- PowerShell 7.7 parser accepted all 16 workflow script blocks after substituting only the GitHub run-number expression.
- 21 executed isolated input/guard fixtures passed: default QA, missing/moving/uppercase SHA, invalid version, version below minimum, QA+publish forbidden, unprotected/non-main signing forbidden, protected-main signed-preview input, promotion missing/malformed/exact hash, unchanged/older/newer stable version, wrong/exact package hash, wrong/original public-key fingerprint and wrong key size.

No GitHub workflow was dispatched, no secret was accessed, no signature was generated, no new release was created, and no live application was changed for this draft. Full Windows CI, actual signed candidate, update/restart/data-preservation and rollback acceptance are still required.

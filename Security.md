# Security and Privacy

QtO's security goals are to preserve original user content, keep local AI local, limit permissions, validate imported/downloaded data and avoid leaking private content into diagnostics or publication artifacts.

## Report a vulnerability privately

Contact [support@qtoapp.de](mailto:support@qtoapp.de) with a short description, affected version/SHA, impact and a minimal reproduction using synthetic data. Do not open a public issue containing secrets, private notes, images, backups, deletion tokens, signing files or raw diagnostic exports. Do not send passwords or private signing keys to this mailbox either. Share only the minimum non-sensitive evidence needed to arrange further investigation.

The repository's GitHub private-vulnerability-reporting availability has not been verified; use the contact above rather than assuming that UI is enabled. No response-time or supported-version guarantee is promised here. Dependency or historical-vendor findings must identify whether the affected code actually ships or executes in Android.

## Current data protection limits

- AI inference runs on device after model installation. Model downloads, consented system speech fallback and explicitly reviewed/configured content reports can use the network.
- SQLite storage is currently unencrypted. Manual backups are ZIP archives without QtO encryption; device OS protections do not make exported backups safe to publish.
- Original notes are preserved and suggestions require confirmation. Imported attachment files and backup restoration must stay within trusted app-owned paths.
- Downloaded models require catalog identity, expected size, SHA-256 and trusted staging/promotion paths before readiness. Do not weaken integrity checks to solve installation problems.
- Ordinary diagnostics should contain counts, lengths, stages and other non-sensitive metadata. Explicit AI quality-review exports may include raw notes and require separate consent/private handling. Old diagnostic exports can contain data written by earlier builds; a code fix does not sanitize existing files. Opaque prebuilt native/runtime error logs have not been proven content-free and remain a separate privacy review item.

## Repository hygiene

Keep credentials/signing material outside Git. The root ignore rules and [security checks](tool/security/) reduce accidental staging, while Gitleaks scans fetched Git history using reviewed narrow exceptions. Ignore rules do not remove already tracked content or old commits, PR refs, LFS objects or server caches.

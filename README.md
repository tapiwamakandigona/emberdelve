# Emberdelve Android builder

Build-only branch: generic CI scripts, public upload certificate, build metadata
and encrypted source transport. No readable private game source is stored here.
Public main and Pages are unrelated and remain unchanged.

Only manually dispatch **Private source - signed Android** after committed
`build.json` and `payload/` have been prepared from the final private source SHA.
The job reuses existing signing secrets; never generate a replacement key.
Failures expose a fixed stage label only, never raw private logs. Successful
artifacts contain signed APK/AAB, SHA-256 hashes and a validation report only.

The upload certificate is public and pinned to:
`031acb42566a51d5b59ffd5deb173f1b0e817a9edff1bb6979f68564d44b7a0d`.

Encryption protects source transport, not executable game code in released
binaries. A signed-APK emulator launch is checked, but this workflow does not
publish to Play, test purchases or validate a physical-device launch.

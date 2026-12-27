# Internal release preparation — 27 December 2026

Latest supplied source imported on an isolated release branch. Older commits and branches are retained.
Final bundle checks pin package identity, version code, upload certificate, minimum Android version,
processor architectures and 16 KB native-library alignment. Signing values are never committed.

Godot candidates use Compatibility/OpenGL ES 3.0 with ARM32, ARM64, x86 and x86_64 exports,
API 24 minimum and target 36. Renderer and export changes require runtime checks before promotion.
The existing Play package is retained for installation updates; cross-engine save migration is
not proven by that change. Preserve old app data and previous bundles until migration is reviewed.

No production promotion is authorized by a successful CI build alone. Compare Play device coverage
with the active release and retain earlier bundles for devices the candidate cannot serve.
Physical-phone performance, sound and upgrade/save continuity still require testing.

Keep the returning title within the small-phone scroll budget. Validation is rerun by the signed internal-candidate workflow.

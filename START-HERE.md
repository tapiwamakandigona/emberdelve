# Emberdelve • PR 132 playtest and repair brief

Use this Flutter dice roguelite source snapshot from feature/borrowed-bell at ec426ee6174ecc8d7bd49df7f7fc3bc6d68d7354. It includes all main changes through b3f9353e and nine later commits. This is draft work, not a release. Read docs/oaths, docs/glassworks and docs/wildfire, including the crown playtest notes.

## First priority • reproduce the failing test

GitHub CI run 51588952957 reported 1,738 passing tests and one failure. The prior commit f8aed3ed was green. The exact failure is unconfirmed. Use Flutter 3.44.9, run flutter pub get, flutter analyze and flutter test, and record the baseline. Inspect the actual failure before making changes. The newest change touched Crown Guard, phase transitions, three synergies and their previews. Never skip tests or change expected results just to make the suite pass. Add focused regression coverage. Distinguish missing native project files from the original CI failure.

## Second priority • make Wildfire decisions readable

Play a seeded campaign with and without Wildfire. Check whether players can tell how much opening guard will absorb, when it expires and what the boss will do next. Make actual damage and planning previews agree for Glass Fang, Furnace, Chorus and Spire. Clarify those decisions in the existing combat UI without covering dice or adding mandatory tutorials. Check small phones, large text, localization, accessibility and undo. Keep standard and shared runs deterministic.

The earlier automated playtest reported 88 wins in 96 campaigns. Compare the same seeds, character choices and routes before and after changes. Report boss phase reach rates and win rates by character. Do not assume that one automated sample establishes player difficulty. Propose any balance changes separately. Preserve saves, unlocks, receipts and existing game modes. Keep checkout disabled and do not touch billing, telemetry, signing, release versions or publication.

## Return package

Return Emberdelve-Updated.zip with pubspec.yaml at root, all provided source and assets, regression tests, change notes, a list of intentional deletions and QA results. Record commands and actual results, including failures or tests you could not run. Exclude generated builds, caches and credentials. Native projects, CI and signing are intentionally omitted except for Android XML test fixtures. The receiving developer will integrate into the original branch and verify native builds. Do not publish.

# U6 SDK Preview outputs

This directory is the approved output location for U6 SDK Preview runs.

For each run, `src/sdk/universal_sdk_exporter.py` writes three timestamped artifacts here:

- `.hpp` — generated C++ Preview header; keep it in this directory.
- `.txt` — run summary, validation gates, and identifier-collision audit; keep it in this directory.
- `.json` — structured Preview model, including type and field identity data. These files can exceed the 50 MB repository limit.

The exporter writes to the explicit existing `--output-dir` inside `~/SpTry2/`. For Preview runs, use `~/SpTry2/reports/sdk/`. After the run, move only the generated `.json` file(s) larger than 50 MB into `~/SpTry2/big/sdk/`; do not commit them. The local-only directory is registered in `FOLDERS.md`, and its files are described in `BIG_FILES.md`. The `.hpp` and `.txt` artifacts remain in `reports/sdk/` and are eligible for Git when the run is ready to preserve.

The exporter reads the selected U5 Reflection Catalog and matching U6 UEnum Inventory from `~/neznay/archive/data/` as read-only inputs.

These are Preview artifacts, not a compiler-ready SDK. Their existence does not authorize Stage 5 export. Review remaining identifier collisions and unresolved UE semantics, then validate the generated header with the compiler before changing the Stage 5 authorization gate.

## Investigation reports

Do not keep collision audits, focused UObject dumps, terminal JSON/log output, or other diagnostic results only in chat. Preserve the complete available evidence and a separate interpretation report in this directory automatically, without waiting for a separate user request. Keep the raw records, source input identity (path/size/SHA256), counts, tool provenance when known, validation state, and unresolved questions. For this investigation, see `SilverPalace_U6_Preview_1.0.0.41_AnimBlueprintGeneratedConstantData_Collision_20261230.md`.


## C++ type-name collision policy

The U6 exporter preserves the FName-derived base C++ identifier and separately records the emitted candidate and its resolution status. Duplicate `UCLASS/USCRIPTSTRUCT` identifiers are qualified as `<base>__Outer_<sanitized Outer name>__Path_<first 12 uppercase hex SHA256(immediate Outer object path)>` only when the UObject header Outer pointer at `+0x20`, the matching Outer `UCLASS` row in the same U5 Catalog, and the child/Outer object paths agree. Unverified or conflicting candidates remain unresolved; no FName Number or registry-index suffix is invented. Type references continue to bind by exact UObject address.

Implementation: `src/sdk/universal_sdk_exporter.py`, introduced in commit `e2ea4ee952a8ad7509d67be1b8ac2a282c3471b0`. Focused owner-path qualification and address-based reference binding are covered by self-tests and JSON readback validation.

## Latest dual-build owner-path regression — 2026-12-30

- Five SDK Python files passed syntax validation. U6 self-test, Stage 5 self-test, and Build Detector self-test all passed.
- Build 1.0.0.31: 815 selected types, 6,575 fields, 795 dependency types, zero unresolved type dependencies, 58 owner-path-qualified type identifiers; exported-scope C++ type/field/function/enum identifier collision counts are all zero. JSON schema/population readback PASS.
- Build 1.0.0.41: 816 selected types, 6,583 fields, 796 dependency types, zero unresolved type dependencies, 73 owner-path-qualified type identifiers; exported-scope C++ type/field/function/enum identifier collision counts are all zero. JSON schema/population readback PASS.
- The two target .41 ScriptStruct records `0x99D7C2E70` and `0x9A16C3AB0` were both found; their verified immediate Outers are `ABP_ALI_N_CynthiaCatLocomotion_C` and `ABP_Horse_SkeletalConrtol_C`. The assertions confirmed distinct qualified C++ identifiers and the expected owner evidence.
- The full-catalog unresolved owner-path groups remain outside the selected Preview declaration scope: one in .31 (`UMG_Common_Toast_C`) and two in .41 (`BP_InteractableActorCollectableNormal_flower_C`, `UMG_Common_Toast_C`), each because the immediate Outer is absent from the U5 Reflection Catalog. This does not contradict zero collisions in the generated Preview scope.
- Full exporter output and generated headers are preserved as `.txt` and `.hpp` artifacts for both builds. Full JSON models are local-only in `big/sdk/`; their exact sizes and SHA256 values are recorded in `BIG_FILES.md`.
- `tools/check.py` found 207 files and zero missing references, but returned failure because the two new local JSON entries still had `НЕТ ОПИСАНИЯ` placeholders. Those descriptions have since been replaced with the exact report sizes and SHA256 values. A local checker rerun after pulling that metadata fix is still required.
- Generated-header compiler validation remains `NOT_RUN`; `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

Reports:
- Build .31: `SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt` and `.hpp`.
- Build .41: `SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt` and `.hpp`.



Примечание: `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` — метрика по полному U5 Catalog, а не по выбранной Preview-выборке. Для acceptance конкретного Preview используй выбранный `CPP_IDENTIFIER_AUDIT`: ноль collision groups и проверку адресно ожидаемых type records.


## Owner-path name normalization regression

The first local dual-build run passed syntax and all self-tests, generated both headers with distinct verified Outer-qualified names, then failed JSON readback in both builds. Root cause: the expected identifier used `__` delimiters, but `stage5.cpp_ident()` collapses repeated underscores to `_`; the HPP therefore had a normalized identifier while the readback expected the unnormalized candidate. The renderer now creates the candidate with single `_Outer_` and `_Path_` delimiters and the self-test checks `cpp_ident(candidate) == candidate`. The follow-up dual-build Preview readback on 2026-12-30 passed for both .31 and .41; see “Latest dual-build owner-path regression” above.

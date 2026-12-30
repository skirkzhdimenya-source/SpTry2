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


## Repository validation records

Preserve the complete user-supplied terminal output for repository synchronization and `tools/check.py` runs here, not only the summarized count in chat.

The latest recorded local run is `SpTry2_Local_Pull_and_ToolsCheck_20261230_161150.txt`: `git pull --rebase` fast-forwarded from `6655d17` to `f9f2b3a`, then `tools/check.py` reported 199 files and zero missing references. The final status showed only `M INDEX.md`; this is consistent with the generator refreshing the index to include the already-committed `161020` transcript, which was absent from the committed index at `f9f2b3a`. The local check preceded publication of the `161150` transcript and the documentation/index updates, so pull those updates and rerun `tools/check.py` once to validate the final tree.

The earlier run `SpTry2_Local_Pull_and_ToolsCheck_20261230_1551.txt` remains as historical evidence: fast-forward from `3db7c4b` to `04268bb`, then 197 files and zero missing references.

## C++ type-name collision policy

The U6 exporter preserves the FName-derived base C++ identifier and separately records the emitted candidate and its resolution status. Duplicate `UCLASS/USCRIPTSTRUCT` identifiers are qualified as `<base>__Outer_<sanitized Outer name>__Path_<first 12 uppercase hex SHA256(immediate Outer object path)>` only when the UObject header Outer pointer at `+0x20`, the matching Outer `UCLASS` row in the same U5 Catalog, and the child/Outer object paths agree. Unverified or conflicting candidates remain unresolved; no FName Number or registry-index suffix is invented. Type references continue to bind by exact UObject address.

Implementation: `src/sdk/universal_sdk_exporter.py`, commit `e2ea4ee952a8ad7509d67be1b8ac2a282c3471b0`. The source includes focused self-tests and JSON readback validation for owner-path qualification. The new self-test and fresh `.31`/`.41` Preview regression have not yet been run locally; the `.41` collision remains open until the generated report and JSON readback confirm zero unresolved type-name collisions.

Примечание: `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` — метрика по полному U5 Catalog, а не по выбранной Preview-выборке. Для acceptance конкретного Preview используй выбранный `CPP_IDENTIFIER_AUDIT`: ноль collision groups и проверку адресно ожидаемых type records.


## Owner-path name normalization regression

The first local dual-build run passed syntax and all self-tests, generated both headers with distinct verified Outer-qualified names, then failed JSON readback in both builds. Root cause: the expected identifier used `__` delimiters, but `stage5.cpp_ident()` collapses repeated underscores to `_`; the HPP therefore had a normalized identifier while the readback expected the unnormalized candidate. The renderer now creates the candidate with single `_Outer_` and `_Path_` delimiters and the self-test checks `cpp_ident(candidate) == candidate`. The `.31` / `.41` preview readback remains pending.


## Latest owner-path regression

- Последняя owner-path regression (2026-12-30T17:15:00+01:00): syntax/self-tests, оба Preview JSON readbacks и адресные owner assertions PASS. .31 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt; .41 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt. Compiler validation remains NOT_RUN; STAGE5_SDK_EXPORT_AUTHORIZED=NO.

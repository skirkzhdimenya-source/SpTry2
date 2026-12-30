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
- После исправления двух BIG_FILES placeholders пользователь выполнил локальную проверку 30.12.2026 17:14: JSON sizes/SHA256 — PASS; `tools/check.py` — exit 0, 207 файлов и 0 отсутствующих ссылок; BIG_FILES metadata assertions — PASS; push — up-to-date; локальный и удалённый SHA совпали (`da20ebfa4b768636b986a6181d015fb0aad6a2b0`); рабочая копия чистая.
- Generated-header compiler validation remains `NOT_RUN`; `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

Reports:
- Build .31: `SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt` and `.hpp`.
- Build .41: `SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt` and `.hpp`.



Примечание: `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` — метрика по полному U5 Catalog, а не по выбранной Preview-выборке. Для acceptance конкретного Preview используй выбранный `CPP_IDENTIFIER_AUDIT`: ноль collision groups и проверку адресно ожидаемых type records.


## Compiler preflight — 2026-12-30

Статический осмотр обоих сохранённых Preview headers выявил структурные причины, по которым прямую компиляцию нельзя считать осмысленно выполненной:

- В обоих файлах нет `#include`. Первая декларация — `class Actor : public Object` (строка 9), а полное определение `class Object` стоит на строке 4085. На момент объявления Actor базовый класс ещё не объявлен.
- В `universal_sdk_exporter.py` результат `stage5.add_parent_chain()` позднее теряет parent-first порядок из-за повторной сортировки `selected_types` по category/name/address.
- `StructProperty` отображается как тип-член по значению. Полный ScriptStruct dependency должен быть определён до owner; forward declaration этого не решает.
- В .31 191 field declaration и в .41 194 field declarations используют имена UEnum, хотя активные UEnum declarations намеренно не генерируются и остаются комментариями. Подтверждённый underlying type неизвестен, поэтому нельзя просто придумать enum declaration.
- Header использует Unreal Core types/templates (`FName`, `FString`, `FText`, `TArray`, `TMap`, `TSet`, delegates, pointer wrappers) без подключённого UE Core header.

Компилятор не запускался: исходная структура уже доказывает блокирующие ошибки порядка/объявлений. Поэтому `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN` не меняется. Следующий инженерный этап — исправить declaration dependency ordering, сохранить UEnum неизвестность без ложного типа и установить подтверждённый UE include/test environment. Любой standalone shim должен маркироваться только как syntax smoke test, не как валидация настоящего Unreal SDK.

## Owner-path name normalization regression

The first local dual-build run passed syntax and all self-tests, generated both headers with distinct verified Outer-qualified names, then failed JSON readback in both builds. Root cause: the expected identifier used `__` delimiters, but `stage5.cpp_ident()` collapses repeated underscores to `_`; the HPP therefore had a normalized identifier while the readback expected the unnormalized candidate. The renderer now creates the candidate with single `_Outer_` and `_Path_` delimiters and the self-test checks `cpp_ident(candidate) == candidate`. The follow-up dual-build Preview readback on 2026-12-30 passed for both .31 and .41; see “Latest dual-build owner-path regression” above.

## C++ declaration and include preflight — implementation update

The exporter now emits UE Core and required CoreUObject includes, forward declarations for all selected reflected types, and topologically ordered complete definitions. The ordering graph covers inheritance and direct/nested by-value ScriptStruct members; unresolved by-value targets and dependency cycles fail the export instead of producing a misleading header.

Enum declarations remain comment-only. ByteProperty with UEnum remains `uint8_t`; EnumProperty uses a clearly marked `uint8_t` syntax placeholder because the underlying numeric property class is not captured. The placeholder is not an ABI/layout claim. InterfaceProperty uses type-erased UE `FScriptInterface`; sparse delegate storage maps to UE `FSparseDelegate`. Exact UEnum/interface targets remain preserved in field evidence and comments.

These are source changes awaiting local syntax/self-tests and a fresh dual-build Preview. They do not mean compiler validation passed. `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN`; `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

#### Последняя локальная регрессия C++ renderer

- Общий результат: PASS; компиляторная проверка UE headers остаётся `NOT_RUN`.
- Build 1.0.0.31 (2026-12-30T17:44:48+01:00): status=PASS; types=815; fields=6575; dependencies=795; unresolved_dependencies=0; declaration_order={'policy': 'BASE_AND_BY_VALUE_SCRIPTSTRUCT_DEPENDENCIES_BEFORE_OWNER', 'selected_type_count': 815, 'inheritance_dependency_edges': 390, 'by_value_scriptstruct_dependency_edges': 1121}; identifier_collisions=0/0/0/0; readback=PASS; JSON=110307152 bytes SHA256=b8c3fa727d52fa2bc1e09f536d4e30ddfe67e0c0f6da2dab6f0fe24f05121ebb; header=4855806 bytes SHA256=6aa2947aa2a121653947c0996881c014d91978c488d0c2d5725ae9a706327527; report=`SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_174420_980798.txt`.
- Build 1.0.0.41 (2026-12-30T17:45:16+01:00): status=PASS; types=816; fields=6583; dependencies=796; unresolved_dependencies=0; declaration_order={'policy': 'BASE_AND_BY_VALUE_SCRIPTSTRUCT_DEPENDENCIES_BEFORE_OWNER', 'selected_type_count': 816, 'inheritance_dependency_edges': 391, 'by_value_scriptstruct_dependency_edges': 1156}; identifier_collisions=0/0/0/0; readback=PASS; JSON=110589503 bytes SHA256=0d98b1867055f2a9f9695cb64c73be944ed6aebddcc9ddad86a8b751a00b389e; header=4862655 bytes SHA256=51ebe3659d60b213dbd92af2251d0d1ddd113c0f9cfdaf5140743fb50e3677c6; report=`SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_174457_230202.txt`.
- Stage 5 authorization remains `NO`.

## Engine version evidence — 2026-12-30

- Official Elementa materials identify Silver Palace as built with Unreal Engine 5, but do not state a minor version.
- Game-specific third-party compatibility evidence: in the Gildor/UE Viewer forum topic '[UE5] Silver Palace', Global Moderator `spiritovod` states `UE5 version: 5.4` in the first post dated 2026-01-10. The same post records updates on 2026-12-15 saying the specific build was updated for the latest game versions and that separate overrides exist for older CBT and current versions. This makes UE 5.4 the leading working minor-version candidate for the current game. It is not a first-party statement or direct binary proof.
- Existing direct binary evidence remains bounded: the user-run 2026-12-20 scan of the 1.0.0.31 core (`11,733,532,672` bytes) uniquely identified the embedded main Mach-O image and scanned all `219,152,384` file-backed bytes across `__TEXT`, `__DATA_CONST`, and `__DATA` (`ScanTruncated=0`). It found 16 generic `Changelist` string occurrences, but no `++UE5+Release-`, `FEngineVersion`, UE branch or release marker. The report status is `NOT_FOUND_IN_SCANNED_MAIN_IMAGE_SPANS`.
- That scan also found a string-path prefix under `/Users/happyelements/UE5/Builds/LSJ-0102001009...`, which independently supports UE5 build tooling but does not identify a minor version. The scan did not cover other embedded images/modules or numeric runtime `FEngineVersion` data.
- Assessment: record `UE5.4` as a medium-confidence, game-specific external working reference. Exact patch version, Epic changelist, branch and the exact engine revision used for the 1.0.0.31 / 1.0.0.41 binaries remain unconfirmed. Do not claim these are binary-verified.
- Next use: prefer UE 5.4 when evaluating compatible headers/tooling, but do not install an engine or promote Stage 5 authorization until the target headers/build environment are selected and their provenance is verified.

Evidence:
- Official engine-family statement: https://silverpalace.elementagames.com/en-us/newsDetail?id=1
- Game-specific UE minor-version statement and current-version override updates: https://www.gildor.org/smf/index.php?topic=9358.0
- Existing raw scan report in read-only `neznay`: `archive/reports/probes/SilverPalace_Unreal_Build_String_Probe_20261220_114516_66880.txt` (Git blob `8de9d05c3598e78cab1aa44beb8e2b3002d6fd76`; report SHA-256 `d6d30ced232c2dc7b5614291b8d193cb6983afd4667e38030d6e4fe9237a7406`).


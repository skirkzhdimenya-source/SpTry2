# Core SDK Exporter — рабочая копия SpTry2

Перенос существующего U6 SDK Preview exporter и его локальных зависимостей из исторического набора `neznay/archive/source/tools/core_sdk_explorer/`. Исходники `neznay` остаются только для чтения; рабочая версия находится здесь.

## Происхождение

- `universal_sdk_exporter.py` — Git blob `4772c07228612a0b294d41a98363f49901476ba7`.
- `stage5_sdk_export.py` — Git blob `b5d3a87244916fbf5c678bffd6a24ee8bc2e288d`.
- `stage5_target_config.py` — Git blob `16e85f8d5149d1d2fb370cd002cb30c8519033c3`.
- `build_detector.py` — Git blob `7ae2cd571e94e3e7d76184fe09602de077cf4ef8`.
- `core_reader.py` — Git blob `82761d489913d471d5726bd9b0cea4e2929c0e15`.
- `1.0.0.31.json` — Git blob `8eed11184fbfe03cf6bf682b4d58ca1b0cd29fc7`.
- `1.0.0.41.json` — Git blob `3fd88af40b39784d2389bb9ced4f3f7d75ad7cdc`.
- Two pure UEnum helper functions, copied from the historical inventory source — Git blob `bb74d825bac3665118cbdccd1186587a36555c00`.

Профили .31 и .41 находятся рядом с инструментами, поскольку `build_detector.load_profiles()` читает JSON из одного каталога. Полный UEnum scanner не переносится: две реально используемые чистые helper-функции перенесены в U6 exporter.

## Обработка FName Number

- FField: исходные `name_entry_id` / `name_number_raw` сверяются с `raw_field_header_hex` по смещению `+0x20`.
- UObject и UFunction: ID и Number читаются из `raw_header_hex` по смещениям `+0x18` и `+0x1C`.
- Исходные base-name и raw words сохраняются; отдельно добавляется `display_name_candidate`.
- Type / enum references и nested property pointers разрешаются по адресу UObject, а не только по базовому имени.
- Для дублирующихся `UCLASS/USCRIPTSTRUCT` C++ identifiers U6 сохраняет исходный base identifier и применяет owner-qualified symbol `<base>_Outer_<sanitized Outer name>_Path_<first 12 uppercase hex SHA256(immediate Outer object path)>` только после тройной сверки: raw UObject Outer pointer `+0x20`, соответствующая Outer `UCLASS`-запись U5 Catalog и связь `object_path` дочернего объекта с полным путём непосредственного Outer. Итоговый candidate сразу проходит `stage5.cpp_ident()` и должен быть идемпотентным при повторной нормализации; двойные подчёркивания не используются как разделители, потому что `cpp_ident()` схлопывает последовательности `_`. Недоказанные collisions и конфликты с уже существующими identifiers не переименовываются. Ссылки на типы остаются address-based. До успешного dual-build Preview readback Stage 5 не разрешён.

## Входы и запись

- U6 читает U5 Reflection Catalog и U6 UEnum Inventory из `~/neznay/archive/data/` только для чтения. Отдельный U6 Preview не открывает core.
- `registry_dataset.path` в build profiles трактуется относительно `~/neznay`; абсолютный `source_registry.path` принимается только если после разрешения указывает внутрь того же `~/neznay`. U5 Catalog и UEnum Inventory сравниваются с одним каноническим registry path, bytes и SHA256.
- Legacy Stage 5 exporter читает CP32/37/38/39/80/84/96 datasets из `neznay`; SQLite базы открываются в read-only режиме.
- Текущий legacy Stage 5 config полностью настроен только для сборки 1.0.0.31; набор входов для .41 не настроен.
- Экспорт требует явный `--output-dir` на уже существующий каталог внутри `~/SpTry2`. Старые default пути записи в `neznay/archive/reports` удалены. Новые папки сами не создаются.
- Инструменты не прикрепляются к игровому процессу, не читают live memory и не изменяют core или IDA.

## Проверки

Из корня SpTry2 после checkout:

```bash
python3 tools/check.py
PYTHONDONTWRITEBYTECODE=1 python3 - <<'PY'
from pathlib import Path
for path in sorted(Path("src/sdk").glob("*.py")):
    compile(path.read_text(encoding="utf-8"), str(path), "exec")
    print(f"PYTHON_SYNTAX_PASS={path}")
PY
PYTHONDONTWRITEBYTECODE=1 python3 src/sdk/universal_sdk_exporter.py --self-test
PYTHONDONTWRITEBYTECODE=1 python3 src/sdk/stage5_sdk_export.py --self-test
PYTHONDONTWRITEBYTECODE=1 python3 src/sdk/build_detector.py --self-test
```

U6 self-test читает эталонный U5 fixture из `~/neznay/archive/data/` без записи туда. До получения вывода команд статус проверок — **NOT RUN**.

## Compiler validation preflight

The latest .31/.41 Preview headers pass the exporter JSON readback and owner-path assertions, but are not yet valid standalone C++ translation units:

- The renderer sorts all selected declarations alphabetically after building parent chains, so `Actor` is emitted at line 9 while its complete base `Object` is not emitted until line 4085.
- `StructProperty` members are rendered by value; their ScriptStruct definitions must be ordered before the owning type.
- 191 (.31) / 194 (.41) active field declarations refer to UEnum names even though UEnum declarations are comments-only because underlying types are not established.
- The headers contain no UE Core include despite using `FName`, `FString`, `FText`, container templates, delegates, and object pointer wrappers.

Do not run a plain `clang++ -fsyntax-only` command against these files and interpret its predictable missing-base/type errors as meaningful compiler validation. First correct the declaration dependency ordering, preserve unknown UEnum semantics, and establish the actual UE header/include environment. Until then `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN` and `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

## Допуск Stage 5

U7 dual-core regression остаётся принятой. Этот перенос восстанавливает FName Number в U6 model и готовит новый collision audit, но не закрывает остаточные collisions, compiler validation или неизвестные UE semantics. `STAGE5_SDK_EXPORT_AUTHORIZED=NO` остаётся в силе; Preview не является compiler-ready SDK.


Примечание: `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` — метрика по полному U5 Catalog, а не по выбранной Preview-выборке. Для acceptance конкретного Preview используй выбранный `CPP_IDENTIFIER_AUDIT`: ноль collision groups и проверку адресно ожидаемых type records.


Первый dual-build regression 30.12.2026 выявил рассогласование нормализации `__` → `_` между emitted header identifier и JSON readback; исправлено на одиночные `_Outer_` / `_Path_` разделители с self-test на идемпотентность. Повторный запуск 30.12.2026 в 17:14:34 (.31) и 17:14:57 (.41) прошёл: оба JSON readback PASS, адресные assertions для двух .41 ScriptStruct PASS, все экспортированные C++ identifier collision counts равны нулю. Подробные результаты и остающиеся full-catalog owner-path groups описаны в `reports/sdk/README.md` и полных `.txt` run reports.

## Latest owner-path regression

- 2026-12-30 dual-build Preview: .31 and .41 `U6_RUN_STATUS=PASS`; JSON readback and target owner assertions PASS; exported-scope identifier collisions = 0 for both builds.
- .41 target records `0x99D7C2E70` and `0x9A16C3AB0` are distinguished by verified immediate Outer paths. Full-catalog owner-path groups with missing Outer catalog rows remain outside the selected Preview scope and are not represented as globally resolved.
- Five Python syntax checks; U6, Stage 5, and Build Detector self-tests: PASS. Compiler validation: `NOT_RUN`; Stage 5 authorization: `NO`.

## C++ declaration ordering and conservative member types

The exporter now prepares standalone declaration syntax as follows: include UE Core/FieldPath/delegate/interface headers; forward-declare every selected reflected type; then topologically emit full definitions so base classes and by-value ScriptStruct targets precede their owners. A by-value ScriptStruct target that cannot be resolved by exact UObject address, or a by-value dependency cycle, stops export with a specific error instead of emitting a knowingly invalid declaration order.

UEnum identity remains preserved in JSON and diagnostic comments. ByteProperty uses `uint8_t` storage; EnumProperty uses an explicitly documented `uint8_t` syntax-only placeholder while its underlying numeric property type is unknown. This is not a storage ABI claim. InterfaceProperty uses the UE type-erased `FScriptInterface` storage class while retaining the target interface candidate; sparse multicast delegate storage uses UE `FSparseDelegate`.

The self-tests cover inheritance/by-value ordering, forward declarations, dependency-cycle rejection, exact-address bound nested references, and the conservative enum/interface/delegate C++ type mappings. These tests are code changes only until run on the user's Mac.

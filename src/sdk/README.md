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

## Допуск Stage 5

U7 dual-core regression остаётся принятой. Этот перенос восстанавливает FName Number в U6 model и готовит новый collision audit, но не закрывает остаточные collisions, compiler validation или неизвестные UE semantics. `STAGE5_SDK_EXPORT_AUTHORIZED=NO` остаётся в силе; Preview не является compiler-ready SDK.


Примечание: `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` — метрика по полному U5 Catalog, а не по выбранной Preview-выборке. Для acceptance конкретного Preview используй выбранный `CPP_IDENTIFIER_AUDIT`: ноль collision groups и проверку адресно ожидаемых type records.


Первый dual-build regression 30.12.2026: пять syntax checks и все self-tests PASS, но оба Preview readback завершились `SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH`. Причина найдена в нормализации разделителей: `stage5.cpp_ident()` схлопывает `__` в `_`, поэтому первоначальный expected identifier не совпадал с emitted header name. Код исправлен на одиночные разделители и в self-test добавлена проверка идемпотентности; повторный Preview ещё не выполнен.


## Latest owner-path regression

- Последняя owner-path regression (2026-12-30T17:15:00+01:00): syntax/self-tests, оба Preview JSON readbacks и адресные owner assertions PASS. .31 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt; .41 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt. Compiler validation remains NOT_RUN; STAGE5_SDK_EXPORT_AUTHORIZED=NO.

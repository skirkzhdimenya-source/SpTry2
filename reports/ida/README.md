# IDA reports

Результаты запусков IDAPython из `src/ida/` сохраняются здесь.
Имена файлов: `<версия>_<тема>_<дата>.txt`; если версия не определяется из имени IDB, используется `unknown`.
Профиль `AUDIT_PROFILE = "camera_pitch"` в `src/ida/ida_string_xref_audit.py` создаёт отчёт темы `CameraPitch_Audit`. После записи отчёт автоматически передаётся через `tools/send_ida_report.sh` в текущую ветку `main`.

IDA-скрипты выполняют статический анализ открытой базы: читают строки, xrefs, дизассемблирование и доступный Hex-Rays pseudocode. Они не читают live memory и не меняют IDB или игровой бинарник. Пользователь подтвердил byte-for-byte идентичность Mach-O .41 и .46, поэтому SDK Preview .41 описывает тот же executable.

## Текущая проверка open-world camera pitch

Отчёт `unknown_CameraPitch_Audit_20270101_185004_275531.txt` (клиент 1.0.0.46) подтверждает формат reflected property metadata: encoded offset расположен по адресу property-name pointer slot +0x30. Для `ViewPitchMin` name slot `0x10B9F92A0`, qword `0x10B9F92D0 = 0x3ACC0001`; для `ViewPitchMax` name slot `0x10B9F92D8`, qword `0x10B9F9308 = 0x3AD00001`. Соседние Yaw/Roll поля используют тот же формат и совпадают с SDK offsets. С учётом byte-identical Mach-O .41/.46 это подтверждает `PlayerCameraManager.ViewPitchMin=+0x3ACC` и `ViewPitchMax=+0x3AD0` в текущем бинарнике .46.

Exact code scan отчёта 5 нашёл 0 operand hits, но был усечён: IDA перечислила 1,027,715 function starts, выбрала 200,000 и обработала 95,342 функции / 5,000,000 инструкций до лимита. Ошибок scan/enumeration не было, но `GLOBAL_EXACT_OFFSET_SCAN_COMPLETE=False`; отрицательный результат нельзя распространять на весь `__text`.

`sub_10444256C` — circular-angle clamp helper, но direct callers не найдены и связь с pitch не доказана. `sub_1012BB680` содержит имена `PlayerController.PlayerCameraManager` и `AddPitchInput` только в контексте построения reflection metadata; это не доказывает runtime acquisition path. Runtime camera object и open-world clamp path остаются неизвестны.

Новый вариант существующего `src/ida/ida_string_xref_audit.py` теперь выводит encoded offsets по правилу +0x30 и сканирует каждый decoded code head `__text` один раз (лимит 100 млн code instructions), отдельно маркируя полный или усечённый результат. Коммит скрипта `dd3bc662abea25714f4ced8dcda27cf9d19bc45a`; новая версия пока ещё не запускалась в IDA. Пока не писать в память.

## World-context / camera acquisition follow-up — 2027-01-01

Raw report: [unknown_CameraPitch_Audit_20270101_203918_710178.txt](unknown_CameraPitch_Audit_20270101_203918_710178.txt), archived in commit `282d492e579e4a67787d3743cf12a7abb40f5199`. The IDA run resolved all 12 configured targets, recorded 85 direct code targets and 24 static data-reference targets, and remained IDB-only (no process attachment or live-memory reads).

### Engine world-context container

- `HYP_EngineWorldContextLookup` allocates a `0x2C8` record, inserts its pointer into the Engine-owned array whose TArray data pointer is at `Engine+0xFD0`, increments Num at `+0xFD8`, and compares/updates Max at `+0xFDC`. This confirms the array header and that its elements are pointers to separately allocated context records.
- `qword_10D57B620` is in `__common` and is passed as the first argument to `GetWorld_FromContextObject`. Its broad use is consistent with an Engine singleton pointer (`GEngine` role), but the IDB has no initialized value or confirmed writer for this slot. Do not hardcode the symbolic name or treat the slot as resolved until initialization/type evidence is found.
- The current `HYP_WorldContext_FromOwner` pseudocode does not by itself prove a field offset in the Engine's `0x2C8` context records. It tries a handle at owner `+0xB0`; otherwise it checks owner `+0x20` and returns it only when its class hierarchy matches `Engine.World`. The input owner type has not yet been tied directly to an element in the Engine context array.
- `HYP_Resolve_ContextObject_FromHandle` validates an object-handle/registry path, checks object flags/index bounds, and then uses `HYP_FindOuterObjectByClass` with `Engine_Level_StaticClass`; it is not itself a confirmed FWorldContext resolver.

### Xref limits and camera fields

- The report counted 2,987 incoming references to `qword_10D57B620` and 57,676 to `byte_10D5244C8`, but emitted only the first 192 references for each symbol. It omitted 2,795 and 57,484 references respectively. The 62 and 43 owner-function counts are only for those emitted samples; they are not exhaustive totals.
- Both globals are in `__common`. The reported byte `0xFF` for `byte_10D5244C8` is IDA's common-segment fill value, not a verified runtime flag value. This byte gates calls to the thunk `sub_1012DCEBC`; its purpose is not established.
- SDK Preview .41 still gives the candidate nested layout `PlayerCameraManager.CameraCachePrivate +0x1EB0` → `CameraCacheEntry.POV +0x10` → `MinimalViewInfo.Rotation +0x18` → `Rotator.Pitch +0x0` (`double`), hence the calculated address candidate `PlayerCameraManager+0x1ED8`. No direct current-build read of this chain has been found yet.
- The registered `PlayerCameraManager_ExecGetViewRotation` adapter uses a separate pointer path: `PlayerCameraManager+0x1B0` → pointer at `+0x340` → values at `+0xDE0/+0xDF0`. The owners/types of these intermediate fields are not yet established; do not promote this alternate path to a runtime layout.
- `ViewPitchMin +0x3ACC` and `ViewPitchMax +0x3AD0` remain confirmed current-build reflected metadata offsets. The runtime camera-manager instance and open-world pitch clamp remain unresolved.

Next static pass: inspect the UEngine callers of `HYP_EngineWorldContextLookup` and the outer-object helper to tie an allocated context record to its current `UWorld`; then confirm the live camera-cache field path before adding any V4.4 reads.

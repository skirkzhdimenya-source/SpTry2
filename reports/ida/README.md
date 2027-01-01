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


## Direct GEngine → GameViewport → camera chain — 2027-01-01

The user redirected the acquisition path to:

`qword_10D57B620` (candidate GEngine) → `GameViewport` → `GameInstance` → `LocalPlayers` → `PlayerController` → `PlayerCameraManager`.

The existing `src/ida/ida_camera_world_chain_trace.py` was repurposed for this pass; no duplicate script was added. It audits exact reflected property-name records using the current-build encoded offset at name-pointer slot `+0x30`. It enumerates all discovered `GameViewport` records, checks `GameInstance` against the SDK Preview .41 candidate `+0x78`, and cross-checks `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, and `ViewPitchMax +0x3AD0`.

SDK Preview .41 currently lists `GameViewportClient.GameInstance +0x78` and `GameInstance.LocalPlayers +0x38`; these are not treated as current-build confirmed until the IDA metadata report shows the matching encoded offsets. The current-build `GameViewport` offset remains to be found in reflected metadata.

`qword_10D57B620` remains a candidate GEngine global. The previous report counted 2,987 incoming xrefs, but only 192 were emitted with instruction contexts; this pass also reports all xref-type counts and owner-function evidence. No static value is read from its `__common` storage.

WorldContexts and UWorld resolution are explicitly out of scope at the user's direction. No live memory access or game-memory writes occur in the IDA pass.

Next: run the existing script in the open IDA database with **File → Script file...**. After the offsets and GEngine candidate are correlated, add the 1 Hz read-only runtime sampler to SpMap V4.4 using the FIOSAsyncTask callback drained from `MainAppThread` as the Game Thread execution point. The sampler must null-check every pointer and log the chain addresses plus `ViewPitchMin` / `ViewPitchMax`; current pitch is optional. No game-memory writes.


## Direct GEngine route — metadata-owner follow-up (2027-01-01)

The first direct-chain metadata pass completed as `reports/ida/unknown_CameraPitch_Audit_20270101_205659_906707.txt`. It confirmed current-build encoded offsets `GameInstance +0x78`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, and `ViewPitchMax +0x3AD0`.

The exact `GameViewport` property name occurs in two reflected records with different offsets, `+0x200` and `+0xAB0`. The current report does not yet identify their owning UClasses, so neither is promoted to the GEngine.GameViewport offset. The SDK Preview .41 does not provide a usable UEngine class layout for resolving this ambiguity.

The `qword_10D57B620` candidate has 2,987 incoming xrefs. The first report counted xref types `0x1:1312`, `0x2:3`, `0x3:1672`; its original detailed sample was address-biased toward the lowest addresses. The follow-up pass includes all type-2 write references, a stratified sample across the full incoming-xref address range, and xrefs from GEngine lifecycle strings.

The existing `src/ida/ida_camera_world_chain_trace.py` has been extended in place to inspect metadata-table ownership links and the small set of functions adjacent to these property records. It continues to avoid WorldContexts, UWorld resolution, process attachment, live-memory reads, IDB edits, and game writes.

Next: run this updated existing script in the already-open IDA database. Only after the owner of the correct `GameViewport` record and the global singleton are resolved should the V4.4 FIOSAsyncTask 1 Hz sampler be integrated.

## Direct GEngine identity / duplicate GameViewport cross-check — 01.01.2027

Raw report: `unknown_CameraPitch_Audit_20270101_210323_582300.txt` (329 638 bytes, blob SHA `d35a899f5e028aad0d16f11d28782c2dd80884d4`, archived on `main` by commit `3003cdc287eeece1460839df8b745164d12a4cb5`). The pass completed (`AUDIT_STATUS=COMPLETE`), resolved 8/8 configured functions, and remained static IDB-only.

- **`qword_10D57B620` is confirmed as GEngine.** In `sub_104A36CC0` (Engine startup), the code constructs `/Script/Engine.Engine` named `GameEngine`, stores the resulting pointer in this slot, then calls `GEngine->ParseCommandline()` and virtual `GEngine->Init`. `sub_1047A1328` clears the slot during teardown. The slot is in `__common`; no static value is claimed.
- Current-build metadata confirms `GameInstance +0x78`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, and `ViewPitchMax +0x3AD0`.
- Two exact `GameViewport` metadata records remain: `+0x200` at name slot `0x10B918130` and `+0xAB0` at `0x10B91B738`. The shared getter `sub_103FC02C4` constructs the `Engine.GameViewportClient` type for both entries; it does not identify their owner UClass.
- In `sub_106896F04` and `sub_1068D0E48`, code first loads `qword_10D57B620` (now confirmed GEngine), then reads a pointer at `GEngine+0xAB0` and null-checks it. This is strong cross-correlation with the `GameViewport +0xAB0` metadata record, but consumer semantics and metadata ownership still need to be closed before hardcoding the offset.
- `sub_104A3773C` also reads an object at `+0xAB0`; its pointer provenance is to be traced. The static table associated with the `+0x200` metadata record references `sub_1039749C4` and `sub_1039757DC`; those functions are added to the next pass.
- The same existing script `src/ida/ida_camera_world_chain_trace.py` was extended in place with these five function targets. Run it in the already-open IDA database with **File → Script file...**. The next report should establish whether the directly accessed `GEngine+0xAB0` member is the desired `UGameViewportClient` and identify the other record's owner.
- Do not add the V4.4 runtime sampler until this last field is resolved. No WorldContexts/UWorld analysis, process attachment, live reads, IDB edits, or game-memory writes are introduced.

## Direct GEngine → GameViewport confirmed — 01.01.2027

Raw report: `unknown_CameraPitch_Audit_20270101_211055_421828.txt` (386 292 bytes, blob SHA `d8d6194f454b070a83fd9ab0c2c46d77d4a32557`, sender commit `97fd2ded2d54a63b41aee83bdce4a986effe4bc6`). The pass completed with 13/13 target functions resolved and remained static IDB-only.

- `qword_10D57B620` is confirmed as GEngine by the startup path that constructs `/Script/Engine.Engine` / `GameEngine`, stores the result in that slot, and subsequently calls `ParseCommandline` and `Init`; teardown clears it.
- **`GEngine.GameViewport = +0xAB0` is now confirmed.** The current-build reflected `GameViewport` record at name slot `0x10B91B738` encodes `+0xAB0`; its type getter resolves `Engine.GameViewportClient`. The `SPFunctionLibrary::execGetViewportSize` caller uses helper `sub_106896F04`, which loads GEngine, reads `GEngine+0xAB0`, null-checks the resulting pointer and passes it to the viewport-dimension helper `sub_103FC6730`. `FEngineLoop::Tick` also directly reads `GEngine+0xAB0` and dispatches a virtual call on that object. Another consumer `sub_1068D0E48` independently reads the same member.
- The other same-name record, `GameViewport +0x200` at name slot `0x10B918130`, is not the member used by those GEngine code paths. Do not confuse the two.
- The remaining current-build confirmed links are `GameInstance +0x78`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, and `ViewPitchMax +0x3AD0`.
- Thus the full requested acquisition path is statically established: `GEngine → GameViewport (+0xAB0) → GameInstance (+0x78) → LocalPlayers (+0x38) → PlayerController (+0x30) → PlayerCameraManager (+0x348)`. The 1 Hz read-only V4.4 sampler can now be implemented using the existing FIOSAsyncTask/MainAppThread scheduling path; current pitch remains out of scope.

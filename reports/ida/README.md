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
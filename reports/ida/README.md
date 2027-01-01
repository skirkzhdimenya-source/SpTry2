# IDA reports

Результаты запусков IDAPython из `src/ida/` сохраняются здесь.
Имена файлов: `<версия>_<тема>_<дата>.txt`; если версия не определяется из имени IDB, используется `unknown`.
Профиль `AUDIT_PROFILE = "camera_pitch"` в `src/ida/ida_string_xref_audit.py` создаёт отчёт темы `CameraPitch_Audit`. После записи отчёт автоматически передаётся через `tools/send_ida_report.sh` в текущую ветку `main`.

IDA-скрипты выполняют статический анализ открытой базы: читают строки, xrefs, дизассемблирование и доступный Hex-Rays pseudocode. Они не читают live memory и не меняют IDB или игровой бинарник. Пользователь ранее подтвердил byte-for-byte идентичность Mach-O .41 и .46, поэтому SDK Preview .41 описывает тот же executable. Однако exporter по-прежнему маркирует оба Offset_Internal как candidates, не promoted/confirmed; это семантическое ограничение экспорта, а не несовпадение версий.

## Текущая проверка open-world camera pitch

Отчёт `unknown_CameraPitch_Audit_20270101_182717_656035.txt` (клиент 1.0.0.46) зафиксировал значения `0x3ACC0001` / `0x3AD00001` в соседних окнах статических metadata возле записей `ViewPitchMin/Max`; отдельное соответствие каждого qword конкретному FField не доказано. SDK Preview .41 (тот же byte-identical Mach-O, что и .46) объявляет поля в `PlayerCameraManager` с `Offset_Internal candidate +0x44 = 0x3ACC/0x3AD0`. Кандидаты применимы к .46, но exporter не promoted их семантический статус. `sub_10444256C` — circular-angle clamp helper без найденных прямых callers; связь с pitch не доказана. В скрипт уже добавлен exact-only search этих двух операндов по всем defined functions в `__text` (лимиты 200000 функций / 5 млн инструкций); этот проход ещё не запускался в IDA. Пока не писать в память.

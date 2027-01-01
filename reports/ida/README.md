# IDA reports

Результаты запусков IDAPython из `src/ida/` сохраняются здесь.
Имена файлов: `<версия>_<тема>_<дата>.txt`; если версия не определяется из имени IDB, используется `unknown`.
Профиль `AUDIT_PROFILE = "camera_pitch"` в `src/ida/ida_string_xref_audit.py` создаёт отчёт темы `CameraPitch_Audit`. После записи отчёт автоматически передаётся через `tools/send_ida_report.sh` в текущую ветку `main`.

IDA-скрипты выполняют статический анализ открытой базы: читают строки, xrefs, дизассемблирование и доступный Hex-Rays pseudocode. Они не читают live memory и не меняют IDB или игровой бинарник. Смещения из SDK Preview 1.0.0.41 являются только кандидатами, пока не подтверждены на текущем executable.

## Текущая проверка open-world camera pitch

Отчёт `unknown_CameraPitch_Audit_20270101_182717_656035.txt` (клиент 1.0.0.46) обнаружил в статических reflected metadata записи `ViewPitchMin` / `ViewPitchMax` encodings `0x3ACC0001` / `0x3AD00001`, соответствующие candidate offsets `+0x3ACC` / `+0x3AD0` из SDK Preview 1.0.0.41. Это не устанавливает runtime object/owner или функцию применения clamp. `sub_10444256C` выглядит как circular-angle clamp helper, но callers не найдены и связь с pitch не доказана. Следующий проход — exact-only operand search для двух значений по `__text` и дополнительная проверка metadata table header; пока не писать в память.

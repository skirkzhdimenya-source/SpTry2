# IDA scripts

- `ida_string_xref_audit.py` — read-only аудит FPS/frame-pacing, player-state quality CVar, запрошенных texture-streaming CVar, `TextureLODGroups` и строк-кандидатов для used/required streaming memory. Сохраняет найденные строки, xrefs, функции и псевдокод в `reports/ida/`.
- `ida_texture_pool_confirm.py` — read-only подтверждение ранее исследованного ARM64 texture-pool setup.
- `tools/send_ida_report.sh` остаётся отдельным служебным отправителем; он принимает новые отчёты из `reports/ida/` и исторические отчёты из `reports/`.

Оба IDAPython-файла предназначены для открытой IDA database. Они не подключаются к процессу, не читают live memory, не изменяют IDB/бинарник и не записывают CVar. Значения CVar, эффективные настройки DeviceProfile и runtime used/required memory должны подтверждаться отдельным runtime-исследованием.

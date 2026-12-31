# IDA scripts

- `ida_string_xref_audit.py` — read-only аудит FPS/frame-pacing, player-state quality CVar, texture-streaming CVar, `TextureLODGroups` и строк-кандидатов для used/required streaming memory. Также явно трассирует `sub_104722054` (CVar special-value path при ненулевом vtable+72) и byte-global `byte_10D53D898`; сохраняет xrefs, дизассемблирование и полный Hex-Rays pseudocode в `reports/ida/` без символьного усечения.
- `ida_texture_pool_confirm.py` — read-only подтверждение ранее исследованного ARM64 texture-pool setup.
- `tools/send_ida_report.sh` остаётся отдельным служебным отправителем; он принимает новые отчёты из `reports/ida/` и исторические отчёты из `reports/`.

Оба IDAPython-файла предназначены для открытой IDA database. Они не подключаются к процессу, не читают live memory, не изменяют IDB/бинарник и не записывают CVar. Значения CVar, эффективные настройки DeviceProfile и runtime used/required memory должны подтверждаться отдельным runtime-исследованием.

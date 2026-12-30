# Папки

- `tools/` : служебные скрипты репозитория
- `tools/bin/` : локальные результаты сборки .NET, не добавлять в git
- `tools/obj/` : промежуточные файлы сборки .NET, не добавлять в git
- `game-data/` : извлечённые игровые файлы, разложенные по назначению
- `game-data/collections/` : система коллекционирования и связанные таблицы/награды
- `game-data/maps/` : карты, регионы, блоки, координаты и маркеры мира
- `game-data/items-rewards/` : предметы, Drop-таблицы и составы наград
- `game-data/puzzles-safes/` : головоломки, сейфы и связанные объекты
- `game-data/logic-scripts/` : игровые скрипты и bytecode
- `game-data/localization/` : игровые таблицы и ресурсы локализации

- `src/` : рабочие исходники исследовательских инструментов
- `src/sdk/` : рабочая копия U6 / Stage 5 Core SDK exporter и его локальные зависимости
- `src/ida/` : read-only IDAPython research and confirmation scripts
- `reports/` : результаты запусков инструментов по направлениям
- `reports/sdk/` : U6 SDK Preview headers, JSON-модели и отчёты collision audit
- `reports/ida/` : reports produced by the IDAPython scripts
- `big/` : локальные большие и чувствительные артефакты, не добавлять в Git
- `big/sdk/` : полные JSON-модели U6 SDK Preview размером больше 50 МБ, только локально

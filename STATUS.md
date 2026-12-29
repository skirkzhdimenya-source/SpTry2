# Где мы сейчас (сверка SpTry2 и SpMap, 29.12.2026)

## Главное
- В SpTry2 находятся документация, архивные материалы и инструменты исследования оригинальной игры; рабочей реализации BigMap dylib здесь нет.
- Реализация BigMap и встроенного HUD находится в отдельном репозитории `skirkzhdimenya-source/SpMap`. Его актуальное состояние указано ниже. Не переносить его исходники в SpTry2 и не смешивать с исследованиями оригинальной игры.
- `neznay` сохраняет назначение репозитория с данными и исследованиями оригинальной игры. Не удалять его.

## Три направления (не смешивать)

### 1. AES / IoStore
- Журнал: `archive/docs/SILVER_PALACE_AES_KEY_RECOVERY_WORKLOG.md`
- Ключей: 511 (число 343 в `map_asset_inventory/README.md` устарело). Не найдены 2 GUID.
- Оба контейнера этих GUID старые; не доказано, что клиент 1.0.0.41 их вообще использует.
- Проба по существующему core: по журналу ещё не отработала. Её файлов в SpTry2 нет.

### 2. Core SDK Explorer
- Журнал: `archive/docs/SILVER_PALACE_CORE_SDK_EXPLORER_WORKLOG.md`
- U7 принят на .31 и .41. Stage 5 (SDK Export) не разрешён.
- Коллизии имён и проверка заголовка компилятором не закрыты.
- CP-документы (CP32–CP101) — подзадачи и история этого направления.

### 3. Карта / HUD

#### Разделение проектов
- Исследования оригинальной игровой системы, данные карты, классы, таблицы и игровые объекты относятся к `neznay`. Журнал: `archive/docs/SILVER_PALACE_MAP_WORKLOG.md`.
- Реализация BigMap dylib, hooks, Lua wrappers, встроенный HUD/controller, сборка, runtime-логи и отчёты о поведении dylib находятся в `skirkzhdimenya-source/SpMap`.
- В SpMap рабочая структура — `src/`; `handoff/source/` содержит исторические снимки, а не основное место разработки.
- Локальная каноническая копия SpMap по документации проекта: `~/SpMap`. `~/SilverPalaceBigMapDylib` — старое staging/build-пространство.
- Проверенный HEAD SpMap на момент этой записи: `6779c8ba6f33e9ed1214d4f7fa0854ec393e5b41` (ветка `main`, 27.12.2026).

#### Состояние исходников SpMap
- **Stable baseline:** V4.2 — текущая стабильная базовая реализация в `src/bridge/stable/`. Во время разработки V4.3 её предписано сохранять без изменений.
- **Working experiment:** V4.2 bulk — отдельный runtime-проверенный эксперимент в `src/bridge/experimental/v4_2_bulk/`; это не замена stable baseline.
- **V4.3 UIKit:** кандидат в `src/bridge/candidates/v4_3_uikit/`. В нём находятся BigMap marker changes и встроенный HUD, размещаемый в основном окне игры. Это кандидат, не объявленный стабильной версией.
- **V4.3 AppKit R4:** кандидат в `src/bridge/candidates/v4_3_r4/`; в README SpMap отмечено, что он не собран.
- В README SpMap зафиксирована более ранняя сборка main-window HUD с ad-hoc signature verification (SHA-256 `aebdeae3d0720e81722301f3002f44bebde0b7cfc02a0c0249a1028d16dd3e9b`). После этой сборки в исходники внесены дополнительные изменения; этот hash не подтверждает сборку самого позднего состояния `main`.
- Работа HUD-кнопки обычной мышью при выключенном PlayCover Keymapping остаётся непроверенной.

#### Подтверждённые данные BigMap
- Статический cross-check `P_WorldCollectObjTable` нашёл 3 532 строки, из них 520 с `CollectType=1`. Семь template-групп дают 471 объект с существующим chest marker; ещё 49 объектов имеют `TemplateID=203` без обычной icon-конфигурации. Это данные-кандидаты, а не доказательство, что каждый из 49 объектов — физический reward chest.
- В runtime-логе `logs/runtime/SilverPalace_BigMap_20261227_005405_41571.log` зафиксировано: `targetObjects=520`, `template203=49`, `sent=520`, `sendFailed=0`, `dataErrors=0`, `dataMissing=0`, `setErrors=0`; `COLLECTION_MARKER_COLLECTTYPE_MISMATCH count=0`.
- В этом же захвате максимальный записанный sample для BigMap TagType 41: `query41=448 withWidget=448 noWidget=0`. Это runtime sample данного захвата, а не утверждение, что в любой области карты одновременно отображаются все 520 объектов.
- Отдельный отчёт `reports/20261226_WidgetPoolV2_SecondaryChestPool_Success_163902.md` фиксирует успешный runtime-тест второго WidgetPoolV2 pool: запрошенная ёмкость 200, handle получен с free=200, в проверенном запросе 422/422 entries имели виджеты; зафиксированы успешные Pick/Init/Push для вторичного handle. Отчёт отдельно оговаривает, что проверка не охватывает все типы карт и отдельный track-widget path.
- Региональная диагностика распределила 520 объектов по 28 BlockID-группам. Числовые NameID ещё не сопоставлены с локализованными названиями; для части WorldID соответствующие строки в загруженных C_RegionData/C_SubRegionData не найдены.

#### Steel Safe и счётчик HUD
- Текущий V4.3 UIKit source содержит 30 записей в таблице Safe marker rows. Runtime-лог подтверждает `SAFE_MAP_MARKERS_INJECTED inserted=30 failed=0`; SafeID `11234508` пропущен с причиной `MAP_ID_400_UNCONFIGURED`.
- Более поздние commits добавили обновление HUD progress из `PuzzleManager.GetPuzzleExternalState` и установили начальное значение `gSPHUDSteelSafeTotal=38`. При успешном refresh callback передаёт в HUD `#SAFE_MARKER_ROWS` как total (сейчас 30). Это различие 38 и 30 требует отдельной проверки/согласования; пользовательского runtime-подтверждения после этих изменений в SpMap пока нет.
- Последний сохранённый runtime log датирован раньше commits, добавивших HUD safe-progress и изменение обработки deferred tag queue. Поэтому он подтверждает предшествующую версию runtime, но не проверяет эти поздние изменения исходников.

#### Что ещё не подтверждено
- Текущий HEAD V4.3 UIKit после последних изменений ещё не подтверждён новым build + runtime log.
- Не завершена регрессия с повторными циклами открытия/закрытия BigMap для второго pool.
- Не проверено обычное мышиное нажатие HUD при отключённом Keymapping.
- Не согласовано расхождение между 30 Safe marker rows и значением HUD total 38.
- Для всех 49 объектов `TemplateID=203` не установлено, что каждый соответствует физическому reward chest; для объекта 106004 зафиксированы unlock/reward-related данные, но его тождество физическому сундуку не доказано.
- Локализация названий 28 групп CollectType=1 ещё не закрыта.

#### Следующий шаг по карте / HUD
- Продолжать реализацию в SpMap, в его существующей canonical source tree; не переносить BigMap исходники в SpTry2.
- Проверить сборку именно текущего V4.3 UIKit source, затем выполнить runtime-проверку после полного перезапуска игры и сохранить новый raw log в SpMap.
- В этой проверке отдельно проверить HUD с Keymapping off, повторные циклы BigMap и итоговое значение Steel Safe counter. Stable V4.2 не менять.

## Что читать
- Для AES / IoStore — соответствующий журнал и последние записи в нём.
- Для Core SDK Explorer — его worklog и только те CP-документы, которые относятся к выбранной подзадаче.
- Для BigMap dylib — актуальные README, AGENTS.md и docs SpMap, затем соответствующие source/report/runtime log в SpMap.
- Старые CP-документы в `archive/docs/` — исторические материалы; их прежние статусы не считать текущим состоянием без сверки с более поздними результатами.

## Следующий шаг
- Для BigMap продолжать работу в SpMap; исходники этого проекта не переносить в SpTry2.
- Для AES или Core SDK Explorer выбрать один конкретный инструмент и переносить его из `neznay` по одному вместе с его импортируемыми зависимостями, запуском и фиксацией результата в STATUS.md, как указано в RULES.md.


## Универсальный UE-контейнерный инструмент — 29.12.2026

- Исходник: `tools/ue_container_tool.cs`; проект: `tools/ue_container_tool.csproj`. Используется существующая папка `tools/`; новые каталоги не создавались.
- Основа и повторно использованные механизмы: `neznay/archive/source/tools/map_asset_inventory/chest_probe/SafeCoordinateTableProbe.cs` (регистрация TableData PAK / Extern UTOC, AES, `GameFile.Read()`), `map_asset_inventory/Program.cs` (инвентаризация VFS), `DefaultKeyProbe.cs` (проверка Default key через `IoStoreReader.TestAesKey`). Также полностью проверены близкие целевые экспортёры `MapUiConfigExport.cs`, `MapWorldAssetsExport.cs`, `MapLuaModuleExport.cs` и `SilverPalaceLuaBytecodeExtractV2.cs`; они не дают универсального поиска и извлечения без фиксированных путей/списков.
- Команды первой версии: `containers` — состояние PAK/IoStore контейнеров; `files` — поиск по виртуальному пути, подстроке, расширению и контейнеру; `extract` — извлечение выбранных файлов. Принимает повторяемые `--container` и `--container-dir`, опциональный `--recursive`, профиль `--game <EGame>` и AES mapping file с динамическим числом записей.
- Нулевой GUID Default key не отправляется провайдеру без явного `--default-key-check-container`: сначала выполняется `TestAesKey` на точном UTOC, затем — `SubmitKey`. Байты ключей не печатаются.
- Извлечение использует `GameFile.Read()`: это содержимое файла после обработки CUE4Parse, а не физический зашифрованный диапазон контейнера. Вывод — только в уже существующий каталог внутри SpTry2; имена файлов уплощаются до basename, дубликаты/неоднозначные виртуальные пути отклоняются, перезапись запрещена. Данные разных контейнеров не выбираются молча.
- Ограничение первой версии: это контейнерный браузер/извлекатель, не protobuf-декодер и не UE package/DataTable analyzer. `GameFile.Read()` загружает файл в память целиком; по умолчанию файлы больше 50 MiB пропускаются до чтения, предел можно изменить параметром `--max-bytes`. Размер фактически прочитанного payload проверяется повторно.
- Профиль игры задаётся параметром. Для Silver Palace используется `GAME_SilverPalace`; в проверенной версии CUE4Parse он объявлен как UE 5.4.
- Зависимость: существующий checkout `~/CUE4Parse`, ожидаемая ревизия `a7e32148515693b0ec6debe4ca69141e2ca8b78c`; `.csproj` принимает `CUE4ParseRoot` (по умолчанию `$HOME/CUE4Parse`). Целевая платформа проекта — установленный .NET 11.
- Для локальной сборки каталоги `tools/bin/` и `tools/obj/` зарегистрированы в `FOLDERS.md`, исключены из Git через `.gitignore` и пропускаются `tools/check.py`, чтобы результаты сборки не попадали в индекс и не считались рабочими файлами.
- Сборка на Mac подтверждена: .NET SDK `11.0.101`, CUE4Parse checkout `a7e32148515693b0ec6debe4ca69141e2ca8b78c`, `dotnet build tools/ue_container_tool.csproj -p:CUE4PARSE_SKIP_NATIVE=true` — SUCCESS. `tools/check.py` до и после сборки: 82 файла, 0 отсутствующих ссылок; `git status --short` пустой.
- Первый локальный поиск по TableData PAK и Extern UTOC также успешен: зарегистрировано и смонтировано 2/2 контейнера; загружено 511 AES mapping (510 именованных GUID + один нулевой GUID Default). Именованные ключи дали 0 новых mount; Default прошёл `TestAesKey` на указанном Extern UTOC и `SubmitKey` смонтировал оба контейнера. Байты ключей не выводились.
- В двух контейнерах проиндексировано 123 209 виртуальных путей. Поиск `p_collectiontable.data` вернул одну запись: `SilverPalace/Content/TableData/Binary/Client/p_collectiontable.data`, 16 990 байт, `IsEncrypted=True`, compression `Oodle`.
- Таблица извлечена из `pakchunk0-tabledata-iosclient.pak` командой `extract` контейнерного инструмента: исходный виртуальный путь `SilverPalace/Content/TableData/Binary/Client/p_collectiontable.data`; локальный файл `game-data/collections/p_collectiontable.data`; размер 16 990 байт; SHA256 `35ADB6BEDD27E47CA1AAF2C81ACC6D515541C60E5E8BCC2369FF85F048EC0AB0`. `shasum -a 256` на Mac совпал с SHA256, напечатанным инструментом. Извлечён 1 файл, пропущено по размеру 0, ошибок 0.
- Внутренний формат подтверждён: перед данными находится protobuf schema preamble размером 1 748 байт (`proto2`); затем внешний field 2 содержит 15 236 байт payload, а payload состоит из 431 повторяющейся записи `P_CollectionTable`. Все 431 `ID` уникальны, диапазон ID: 100–3 010 337.
- В 431 записи `CollectionType=0` у 324 строк и `CollectionType=1` у 107 строк. Поле `DropID` присутствует у 403 строк; `CollectionDropID` — у 9; `DropCoreCollectionID` сериализован во всех строках, но ненулевой только у ID 3002 (значение 21800001; у той же строки `DropID=413010`). Это разные назначения, их нельзя смешивать.
- Подтверждённый UI reward path: дизассемблирование `neznay/archive/reports/probes/LUA_CollectionUISystem_Disassembly_20261225_103214_upload.txt` показывает lookup `P_CollectionTable` по `InCollectionObject.TemplateID`, затем чтение массива `DropID` и передачу каждого ID в `UIFunctionLibrary:GetDropRewardShow`. В этом конкретном UI path `CollectionDropID` не читается; это не доказывает, что поле нигде в игре не используется.
- В `neznay/archive/reports/SilverPalace_sBW_CO_WorldCollectionSystem_FullDecomp_20261226.lua` `DropCoreCollectionID` используется в `InitCoreCollectionInfo` для сопоставления TemplateID с CoreCollectionID и группировки мировых объектов; само по себе это поле не является доказанным прямым ID награды.
- Следующий шаг: свести строки `P_CollectionTable` с `P_WorldCollectObjTable` по `TemplateID/ID`, отдельно отметить строки с прямым `DropID`, а затем проверить фактический resolver `GetDropRewardShow`, соответствующие drop tables, item definitions и локализацию. Для строк только с `CollectionDropID` не приписывать предметы, пока не найдена подтверждённая игровая цепочка.


## Хранилище извлечённых игровых файлов — 29.12.2026

- По прямому указанию пользователя создана корневая папка `game-data/` для payload-файлов, извлечённых из игровых контейнеров. Это отдельное хранилище; `tools/` остаётся только для исходников и служебных скриптов.
- Разделы: `collections/`, `maps/`, `items-rewards/`, `puzzles-safes/`, `logic-scripts/`, `localization/`. Назначение каждой папки описано в её README и зарегистрировано в `FOLDERS.md`.
- `p_collectiontable.data` извлечён в `game-data/collections/p_collectiontable.data` из `pakchunk0-tabledata-iosclient.pak`, виртуальный путь `SilverPalace/Content/TableData/Binary/Client/p_collectiontable.data`; размер 16 990 байт; SHA256 `35ADB6BEDD27E47CA1AAF2C81ACC6D515541C60E5E8BCC2369FF85F048EC0AB0`. Hash подтверждён локальным `shasum -a 256` и совпал с выводом извлекателя.
- Файл зафиксирован в commit `86b6e02` (`data: extract collection table`) и отправлен в `main`. Локальная проверка после добавления: 90 файлов, 0 отсутствующих ссылок; вывод `git status --short` пустой.

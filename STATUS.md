# Где мы сейчас (сверка SpTry2 и SpMap, 31.12.2026)

## Главное
- **Текущая версия установленной игры (со слов пользователя, 31.12.2026): 1.0.0.46.** Переход выполнен через внутриигровую докачку ресурсов без переустановки из App Store. Пользователь сравнил dwarfdump --uuid установленного SilverPalaceClient с прежним crash log: UUID совпал — 149022EB-5FDB-350F-8818-F8AB7AE9DAA0 (arm64). Это подтверждает тот же Mach-O build identity и поддерживает применимость прежних IDA preferred VAs; runtime addresses всё равно требуют ASLR/image slide. UUID не доказывает идентичность загруженных игровых ресурсов. SHA256 текущего executable из инвентаризации .46: 978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b; пользователь ранее подтвердил прямое byte-for-byte сравнение Mach-O .41/.46: бинарники идентичны; SHA256 .41 отдельно не дублирован в этом журнале. Отдельный core .46 не зарегистрирован; core 1.0.0.41 остаётся историческим материалом; SDK Preview .41 относится к тому же Mach-O, что и клиент .46, и применим как reference layout; .31 остаётся историческим материалом.
- **Доступная точка сравнения до `.46`:** `reports/UEContainerSearch_20261231_010515.txt` создан 31.12.2026 в 01:05 (+01:00), до сообщённого обновления. Он зарегистрировал 1 388 смонтированных и 5 несмонтированных контейнеров, выбрал 792 773 виртуальных файла; успешно прочитаны 792 665, 108 чтений завершились ошибкой, размерных пропусков — 0. В источниках присутствуют отдельно скачанные ресурсы из `.../Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks/...`, в том числе каталог `DLC-1.0.0.38-Common-001`. Это полезный, но неполный pre-update baseline: отчёт не заявляет полного инвентаря контейнеров и не фиксирует точный номер клиентской версии.
- В SpTry2 находятся документация, архивные материалы и инструменты исследования оригинальной игры; рабочей реализации BigMap dylib здесь нет.
- Реализация BigMap и встроенного HUD находится в отдельном репозитории `skirkzhdimenya-source/SpMap`. Его актуальное состояние указано ниже. Не переносить его исходники в SpTry2 и не смешивать с исследованиями оригинальной игры.
- `neznay` сохраняет назначение репозитория с данными и исследованиями оригинальной игры. Не удалять его.

## Графика — DeviceProfile / Scalability / Texture Streaming (.46)

### Идентичность клиента

- Установленная игра: 1.0.0.46, обновление выполнено внутриигровой докачкой ресурсов без переустановки из App Store.
- Пользовательский dwarfdump --uuid для установленного SilverPalaceClient совпал с UUID в прежнем crash log: 149022EB-5FDB-350F-8818-F8AB7AE9DAA0 (arm64). Это подтверждает тот же Mach-O build identity и поддерживает применимость прежних IDA preferred VAs; runtime addresses всё равно требуют ASLR/image slide.
- SHA256 текущего executable в инвентаризации .46: 978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b. Старого SHA256 для byte-for-byte сравнения нет. Совпадение UUID не означает совпадения загруженных игровых ресурсов.
- Отдельного core .46 пока нет; core 1.0.0.41 и SDK Preview .31/.41 остаются историческими материалами своих версий.

### Startup: DeviceProfile и Scalability

В IDA-функции sub_104A3ADC8 установлена последовательность:

1. InitScalabilitySystem → sub_10455499C.
2. InitializeCVarsForActiveDeviceProfile → sub_103EE6A58(0, 0, 0).
3. Scalability::LoadState → sub_1045575AC.
4. LoadConsoleVariablesFromINI → sub_1010E1650.

Источник: [IDA report, startup sequence](reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L44592-L44645).

Это подтверждает, что клиент на старте инициализирует Scalability, применяет CVars активного DeviceProfile, загружает состояние групп Scalability и читает console variables из INI. Это не раскрывает активное имя профиля или окончательные значения CVar.

### Зарегистрированные Scalability groups

IDA-регистрации описывают уровни 0..4 (Low, Medium, High, Epic, Cinematic) и registration default 3 (Epic) для явно распознанных групп, включая sg.AntiAliasingQuality, sg.GlobalIlluminationQuality и sg.ReflectionQuality. Для sg.ViewDistanceQuality, sg.AntiAliasingQuality, sg.ShadowQuality, sg.GlobalIlluminationQuality, sg.RayTracingQuality и sg.ReflectionQuality явно указано число доступных quality levels: пять (0..4).

Это только регистрационные defaults и число вариантов. Они не доказывают, что на .46 реально применён Epic или любой другой заданный уровень.

В том же блоке есть scalar quality state с диапазоном 10..100 и default 100, но в pseudocode его ключ представлен generic string "s". Не отождествлять его без дополнительных xrefs с sg.ResolutionQuality или иной конкретной CVar.

Источники: [IDA report, Scalability group registration](reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72143-L72265) и [quality-level registrations](reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72421-L72505).

### Scalability.ini и сохранённые группы

- sg.UseScalabilityIniWithoutBase зарегистрирована с default 1. Значение 0 означает использование merged Scalability.ini; значение 1 — применение platform-specific Scalability.ini layers без BaseScalability.ini.
- В Mach-O присутствуют диагностические строки для включённого режима, когда platform layers отсутствуют, а fallback на BaseScalability.ini отключён; также есть вариант, когда нужная секция не найдена в доступных platform layers.
- Это потенциальная проблема поставки/доступности platform config, но нет доказательства, что такая ошибка произошла в конкретном запуске .46. Runtime значение CVar и состав доступных layers ещё не проверены.
- sub_10455625C записывает настройки в config section ScalabilityGroups; sub_1045575AC читает/загружает сохранённое состояние. Среди явно распознанных ключей записи — sg.AntiAliasingQuality, sg.GlobalIlluminationQuality, sg.ReflectionQuality.

Источник для sg.UseScalabilityIniWithoutBase: [IDA report](reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72401-L72410).

### DeviceProfile implementation: найдено / неизвестно

В Mach-O обнаружены секции/имена DeviceProfiles и Scalability, BaseProfileName, обработка DeviceProfileNameAndVideoMemory и DeviceProfileNameAndTypes, а также модуль IOSDeviceProfileSelector.

Связанные функции в IDA: sub_103EE5974, sub_103EE331C, sub_103EE6D70, sub_103EE7A4C; startup-функция инициализации активного профиля — sub_103EE6A58.

Не установлено: имя реально активного DeviceProfile в PlayCover, итоговые применённые profile CVar values и источник выбора этого профиля. Наличие IOSDeviceProfileSelector в бинарнике не доказывает конкретный выбранный профиль.

### Историческая таблица C_GraphicsSetting

В read-only репозитории neznay сохранён исходный protobuf payload [SilverPalace_Content_TableData_Binary_Client_c_graphicssetting.data.data](https://github.com/skirkzhdimenya-source/neznay/blob/main/archive/evidence/probe_bundles/safe_type_reference_probe_20261226201642/Matches/SilverPalace_Content_TableData_Binary_Client_c_graphicssetting.data.data), Git blob a17e64eafa2b55928ba759395a064c07e79d4cb8.

В разобранном historical наборе было 137 строк Plat=IOS:

| Level | Записей |
|---:|---:|
| 1 — максимальная детализация по описанию схемы | 0 |
| 2 | 45 |
| 3 | 12 |
| 4 | 4 |
| 5 — минимальная детализация по описанию схемы | 76 |

Поля включают ID, GPU, DeviceModel, LevelSetting, DefaultLevel, MappingLevel, Plat, EnableRT, Level, DeviceProcessedName. Точная версия клиента, из которого получен этот снимок, не установлена; не считать таблицу доказанно относящейся к .46.

IDA string/xref scan не нашёл прямых совпадений C_GraphicsSetting, DeviceProcessedName, LevelSetting, MappingLevel, EnableRT в executable strings. Это ограниченный отрицательный результат: generic table/protobuf loader мог не содержать этих имён в Mach-O. Связь этой таблицы с активным DeviceProfile или runtime graphics settings не доказана.

### Runtime CVar и Texture Pool на .46

Runtime V4.4 capture сохранён в SpMap: [logs/runtime/SilverPalace_BigMap_20261231_101308_89942.log](https://github.com/skirkzhdimenya-source/SpMap/blob/a772ca31a80046639bd75ee2d054e506a652498d/logs/runtime/SilverPalace_BigMap_20261231_101308_89942.log), commit a772ca31a80046639bd75ee2d054e506a652498d.

Каждая из следующих CVar измерялась 191 раз; указанное значение оставалось постоянным в capture:

| CVar | Runtime value |
|---|---:|
| r.ScreenPercentage | 100 |
| r.Streaming.MipBias | 0 |
| r.MipMapLODBias | 0 |
| r.Streaming.UsePerTextureBias | 1 |
| r.Streaming.FullyLoadUsedTextures | 0 |
| r.Streaming.LimitPoolSizeToVRAM | 1 |
| r.Streaming.PoolSize (CVar getter) | 200 |

Дополнительно:
- Fallback override V4.4 установлен на 4096 MiB; он касается fallback path. Более ранняя percentage-of-VRAM ветка не изменена и может обходить fallback.
- Runtime pool global прочитан 191 раз: 29 sample показывали 200 MiB, 162 — 3072 MiB. Первый 3072-MiB sample — 10:10:27.009; последний sample на 10:13:09.328 всё ещё показывал 3072 MiB.
- Отложенный Set r.Streaming.PoolSize=3072 в 10:10:26.148 сразу вернул VALUE_MISMATCH: CVar getter и pool global в этот момент ещё показывали 200. Getter оставался 200 во всех 191 sample.
- Set запускался на main dispatch queue; принадлежность потока к Unreal Game Thread не подтверждена. Переход pool global произошёл в следующем sample, но одной временной последовательности недостаточно для доказательства причинности. Нельзя называть CVar успешно установленной в 3072 или утверждать, что сам Set вызвал переход.
- Значения pool global — не объём реально занятой видеопамяти. Этот capture не измерял used/required texture memory.

### Открытые вопросы

- Какое имя DeviceProfile реально активно в PlayCover.
- Какие значения имеют runtime sg.* группы после применения профиля и INI.
- Какое значение реально имеет sg.UseScalabilityIniWithoutBase и доступны ли platform Scalability.ini layers.
- Связана ли историческая таблица C_GraphicsSetting с выбором DeviceProfile.
- Каковы used/required texture memory и реальная загрузка GPU.

Не считать registration defaults текущими настройками игры. Для завершения исследования нужны read-only runtime samples эффективных Scalability/DeviceProfile values и проверка platform config layers клиента .46.

## Три направления (не смешивать)

### 1. AES / IoStore
- Журнал: `archive/docs/SILVER_PALACE_AES_KEY_RECOVERY_WORKLOG.md`
- Ключей: 511 (число 343 в `map_asset_inventory/README.md` устарело). Не найдены 2 GUID.
- Оба контейнера этих GUID старые; не доказано, что текущий клиент 1.0.0.46 их вообще использует.
- Проба по существующему core: по журналу ещё не отработала. Её файлов в SpTry2 нет.

### 2. Core SDK Explorer
- Журнал: `archive/docs/SILVER_PALACE_CORE_SDK_EXPLORER_WORKLOG.md`
- U7 принят на .31 и .41. Stage 5 (SDK Export) не разрешён.
- Причина `.41` Preview type-name collision установлена по исходным U5 Reflection Catalog records. Owner-path qualification внесена; первый dual-build regression подтвердил правильные имена в `.hpp`, но выявил рассогласование между не-нормализованным кандидатом с `__` и `stage5.cpp_ident()`, который схлопывает повторные подчёркивания. Коррекция разделителей и self-test на идемпотентность внесены, повторный Preview ещё не запускался. Проверка заголовка компилятором не выполнена.
- CP-документы (CP32–CP101) — подзадачи и история этого направления.

#### Рабочая копия U6 / Stage 5 renderer
- Существующий U6 exporter и его локальные зависимости перенесены в `src/sdk/`; исходники `neznay/archive/source/tools/core_sdk_explorer/` не изменялись.
- U6 использует явные U5 Catalog / UEnum Inventory из `~/neznay/archive/data/` только для чтения; отдельный U6 Preview не открывает core.
- В exporter добавлено восстановление FName Number: FField header `+0x20`, UObject / UFunction header `+0x18/+0x1C`; base-name и raw words сохраняются отдельно от display candidate.
- C++ type / enum references и nested property pointers связываются по адресу UObject; функция проверки коллизий учитывает display candidate.
- Вывод требует явный существующий `--output-dir` внутри SpTry2; прежние default output paths в `neznay/archive/reports` отключены.
- Зарегистрированный каталог результатов U6 Preview: `reports/sdk/`; в нём размещаются сгенерированные `.hpp`, `.json` и `.txt`.
- На Mac после исправления Registry path повторно выполнены syntax checks всех пяти `.py` файлов и U6 self-test: все проверки PASS; `tools/check.py` до Preview запусков выдал 192 файла и 0 отсутствующих ссылок. Сам путь Registry теперь разрешается относительно `~/neznay`; проверки канонического пути, размера и SHA256 сохранены.
- Оба U6 Preview запуска завершились `U6_RUN_STATUS=PASS`; проверка повторного чтения выходных файлов и JSON schema/population также PASS. Оба запуска используют 5 class roots и 5 struct roots, то есть это Preview с ограниченной выборкой и зависимостями, не полный экспорт всех типов игры.
- Build 1.0.0.31 (latest dual-build Preview 30.12.2026 17:14:34): 815 selected types, 6 575 fields, 795 dependency types, 0 unresolved type dependencies; 58 owner-path-qualified types; exported Preview C++ type/field/function/enum identifier collisions — 0; JSON schema/population readback PASS. Required enum names: 322/322. JSON: 109 833 232 bytes; SHA256 `50954fb2a36c24f86a4c4b9cf58e6dbbd0aea824149d0dfb79ecf0e39ef10b85`; header: 4 813 022 bytes; SHA256 `c3b6768af667ebf966ec4568b919a7ca0e9a694580a14d8fe7ed1ee3aea6be5d`.
- Build 1.0.0.41 (latest dual-build Preview 30.12.2026 17:14:57): 816 selected types, 6 583 fields, 796 dependency types, 0 unresolved type dependencies; 73 owner-path-qualified types; exported Preview C++ type/field/function/enum identifier collisions — 0; JSON schema/population readback PASS. Required enum names: 321/321. The two target ScriptStructs `0x99D7C2E70` and `0x9A16C3AB0` have distinct verified Outer-qualified identifiers. JSON: 110 110 766 bytes; SHA256 `04312e7cf714812ea324df9c3cbae0f51d4b9f56c1760159248108c1e530e327`; header: 4 819 653 bytes; SHA256 `bfd9234e74c74f998600c1eea7dcb384cd17fd889a8508e5616ff2d8493e04d4`. Two full-Catalog owner-path groups remain unresolved outside this Preview: `BP_InteractableActorCollectableNormal_flower_C` and `UMG_Common_Toast_C`.
- Оба JSON перемещены на Mac из `reports/sdk/` в `big/sdk/`. После перемещения SHA256 обоих файлов проверены и совпали с записями в `BIG_FILES.md`; содержимое `big/` исключено из Git. Заголовки `.hpp` и текстовые отчёты `.txt` остаются в `reports/sdk/` и сохраняются в Git.
- Числа `ADDRESS_UNRESOLVED_TYPE_REFERENCES` около 545 тыс. отражают не связанные по адресу ссылки вне выбранного Preview набора; это не то же самое, что `UNRESOLVED_TYPE_DEPENDENCIES=0`.
- Разбор `.41` collision сохранён: `reports/sdk/SilverPalace_U6_Preview_1.0.0.41_AnimBlueprintGeneratedConstantData_Collision_20261230.md`. Первый объект: registry/internal index `306166`, Outer `ABP_ALI_N_CynthiaCatLocomotion_C`, 63/63 child-field owner matches, `PropertiesSize` candidate `0x7E8`. Второй: index `284477`, Outer `ABP_Horse_SkeletalConrtol_C`, 68/68 owner matches, candidate `0x838`. У обоих `ClassPrivate=0x9B7B70C10`, `SuperStruct=0x9B525DDD0`. `outer_path_status=ROOT` означает, что полная цепочка Outer дошла до терминального root; это не означает null immediate Outer. Политика квалификации дублирующихся C++ type identifiers внесена в `src/sdk/universal_sdk_exporter.py` (commit `e2ea4ee952a8ad7509d67be1b8ac2a282c3471b0`): исходный base identifier сохраняется отдельно; только для дубликатов `UCLASS/USCRIPTSTRUCT` строится `<base>__Outer_<sanitized Outer name>__Path_<first 12 uppercase hex SHA256(immediate Outer object path)>`. Квалификация допускается только после проверки raw UObject header `+0x20` (Outer pointer), совпадения Outer с отдельной `UCLASS`-записью того же U5 Catalog и согласованности полного `object_path` дочернего объекта и Outer. Если проверка не проходит или готовое имя сталкивается с другим типом, исходные имена остаются, а collision остаётся открытой. Type references по-прежнему разрешаются по точному UObject address; JSON сохраняет базовое/итоговое имя, статус и доказательства квалификации, а readback повторно проверяет эти доказательства. В self-test добавлен fixture двух Blueprint Outer и адресная проверка ссылок. Локальный прогон пользователя 30.12.2026 в 16:47: syntax checks всех 5 SDK Python-файлов — PASS; U6 self-test, включая `U6_SELF_TEST_OWNER_PATH_TYPE_NAME_QUALIFICATION` и `U6_SELF_TEST_OWNER_PATH_REFERENCE_BINDING`, — PASS; Stage 5 self-test и Build Detector tests — PASS. Новые Preview `.31` и `.41` создали заголовки с правильными owner-qualified именами, но оба завершились `SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH` на `0x7B914B730` и `0x99D7C2E70`. В `.hpp` уже записаны нормализованные одиночные `_`, тогда как readback recomputed ожидаемое имя с `__`; `stage5.cpp_ident()` схлопывает повторные `_`. Это ошибка согласования generated identifier/readback, а не отказ Outer evidence. Объекты и сырые доказательства остаются неповреждёнными. `tools/check.py` сообщил 203 файла и 0 отсутствующих ссылок. Commit `e7a58199465187a7b88ba107195de4ede6c2e1bd` был push-нут; пользователь подтвердил LOCAL_SHA=REMOTE_SHA и чистую рабочую копию на этом commit. `.41` collision считается НЕЗАКРЫТОЙ до повторного Preview readback после исправления нормализации, в котором оба объекта `0x99D7C2E70` и `0x9A16C3AB0` имеют статус `OWNER_PATH_DISAMBIGUATED`, разные `cpp_name_candidate`, их JSON evidence совпадает с фактически emitted identifiers, а выбранный Preview audit сообщает `CPP_TYPE_IDENTIFIER_COLLISIONS=0` и `JSON_SCHEMA_AND_POPULATION_READBACK=PASS`. Метрика `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` относится ко всем декларациям полного U5 Catalog и может учитывать невыбранные типы; это не gate отдельного Preview. `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN`; `STAGE5_SDK_EXPORT_AUTHORIZED=NO` сохраняется.
- Предыдущая локальная синхронизация после добавления collision report: `git pull --rebase` завершился fast-forward с `3db7c4b` до `04268bb`; `python3 tools/check.py` сообщил 197 файлов и 0 отсутствующих ссылок. Полный предоставленный terminal excerpt сохранён в `reports/sdk/SpTry2_Local_Pull_and_ToolsCheck_20261230_1551.txt`.
- Последняя локальная проверка, предоставленная пользователем 30.12.2026: `git restore -- INDEX.md` завершился без ошибки; `git pull --rebase` выполнил fast-forward с `04268bb` до `6655d17`; `python3 tools/check.py` сообщил 198 файлов и 0 отсутствующих ссылок. Последняя строка `git status --short --branch` — `## stage5-fname-number-fix...origin/stage5-fname-number-fix`, без строк изменённых файлов: рабочая копия чистая, локальная ветка совпадала с tracking branch на момент проверки. Полный transcript: `reports/sdk/SpTry2_Local_Pull_and_ToolsCheck_20261230_161020.txt`. Этот запуск произошёл до добавления данного transcript и обновления документации; после их pull требуется ещё один `tools/check.py`, чтобы обновить генерируемый `INDEX.md` и проверить итоговые ссылки.
- Последующая локальная проверка, предоставленная пользователем 30.12.2026 (сессия 16:11:50): `git pull --rebase` выполнил fast-forward с `6655d17` до `f9f2b3a`; `python3 tools/check.py` сообщил 199 файлов и 0 отсутствующих ссылок. Итоговый `git status --short --branch` показал только `M INDEX.md`. Это ожидаемо: `tools/check.py` генерирует `INDEX.md`, а committed INDEX на `f9f2b3a` ещё не содержал уже добавленный отчёт `SpTry2_Local_Pull_and_ToolsCheck_20261230_161020.txt`. Полный вывод сохранён в `reports/sdk/SpTry2_Local_Pull_and_ToolsCheck_20261230_161150.txt`. Проверка выполнена до сохранения этого нового отчёта и обновления документации/индекса; после их pull требуется повторный запуск для проверки итогового дерева.


- Последняя owner-path regression (2026-12-30T17:15:00+01:00): syntax/self-tests, оба Preview JSON readbacks и адресные owner assertions PASS. .31 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt; .41 report=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt. Compiler validation remains NOT_RUN; STAGE5_SDK_EXPORT_AUTHORIZED=NO.


#### Последняя локальная сверка U6 Preview (30.12.2026, 17:14)

- Пользовательский Mac проверил оба локальных JSON: размеры и SHA256 совпали с отчётами и BIG_FILES.md.
- `tools/check.py`: 207 файлов, 0 отсутствующих ссылок; exit 0.
- Проверка метаданных `BIG_FILES.md`: оба Preview JSON имеют полные описания, `BIG_FILES_METADATA=PASS`.
- `git push`: Everything up-to-date; LOCAL_SHA = REMOTE_SHA = `da20ebfa4b768636b986a6181d015fb0aad6a2b0`; рабочая копия чистая.

#### Compiler preflight — статические блокеры и план исправления (30.12.2026)

- В обоих generated Preview `.hpp` отсутствовали необходимые UE includes и forward declarations. Первая декларация — `class Actor : public Object` на строке 9; полное определение `class Object` находится на строке 4085.
- U6 exporter сначала строит parent-first цепочки через `stage5.add_parent_chain()`, но затем сортирует `selected_types` по категории и имени; эта сортировка уничтожает порядок базовых классов перед наследниками.
- `StructProperty` экспортируется как член по значению, поэтому полные определения целевых ScriptStruct также должны предшествовать владельцу; одного forward declaration недостаточно.
- Preview содержит 191 (.31) и 194 (.41) поля, типизированных именами UEnum, при том что UEnum declarations оставлены только в комментариях. Эти имена не имеют активных C++ объявлений в header.
- Используются UE core-типы и шаблоны (`FName`, `FString`, `FText`, `TArray`, `TMap` и другие), но header не подключает предоставляющий их UE header.
- Компилятор не запускался: обнаруженные структурные причины уже делают прямую компиляцию текущего header заведомо некорректной. `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN` остаётся честным статусом. До реального теста нужно исправить порядок деклараций, сохранить неизвестную enum-семантику без выдуманного underlying type и определить подтверждённый UE include/test environment. `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

### 3. Карта / HUD

#### Разделение проектов
- Исследования оригинальной игровой системы, данные карты, классы, таблицы и игровые объекты относятся к `neznay`. Журнал: `archive/docs/SILVER_PALACE_MAP_WORKLOG.md`.
- Реализация BigMap dylib, hooks, Lua wrappers, встроенный HUD/controller, сборка, runtime-логи и отчёты о поведении dylib находятся в `skirkzhdimenya-source/SpMap`.
- В SpMap рабочая структура — `src/`; `handoff/source/` содержит исторические снимки, а не основное место разработки.
- Локальная каноническая копия SpMap по документации проекта: `~/SpMap`. `~/SilverPalaceBigMapDylib` — старое staging/build-пространство.
- Проверенный HEAD SpMap на момент этой сверки: `bad00b7e83645628eff331d24eb6d083f535c0e3` (ветка `main`, 30.12.2026; commit обновил документацию версии, не исходники dylib).

#### Состояние исходников SpMap
- **Stable baseline:** V4.3 UIKit — текущая стабильная база по явному решению пользователя; исходник находится в `src/bridge/candidates/v4_3_uikit/`. Сохранять эту базу без изменений при разработке V4.4.
- **Historical experiment:** V4.2 bulk — отдельный runtime-проверенный эксперимент в `src/bridge/experimental/v4_2_bulk/`; это не текущая стабильная база.
- **V4.4:** следующий будущий кандидат для новых изменений; на момент этой сверки V4.4 ещё не реализована. Новые функции не добавлять в стабильную V4.3.
- **V4.3 AppKit R4:** невыбранная альтернативная реализация в `src/bridge/candidates/v4_3_r4/`; не собрана и не проходила runtime-проверку.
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
- V4.3 UIKit обозначена пользователем как стабильная база; при этом текущий HEAD после последних изменений ещё не подтверждён новым build + runtime log. Назначение стабильной версии не заменяет проверку сборки и runtime.
- Не завершена регрессия с повторными циклами открытия/закрытия BigMap для второго pool.
- Не проверено обычное мышиное нажатие HUD при отключённом Keymapping.
- Не согласовано расхождение между 30 Safe marker rows и значением HUD total 38.
- Для всех 49 объектов `TemplateID=203` не установлено, что каждый соответствует физическому reward chest; для объекта 106004 зафиксированы unlock/reward-related данные, но его тождество физическому сундуку не доказано.
- Локализация названий 28 групп CollectType=1 ещё не закрыта.

#### Следующий шаг по карте / HUD
- Продолжать реализацию в SpMap, в его существующей canonical source tree; не переносить BigMap исходники в SpTry2.
- Отдельно проверить сборку неизменённого V4.3 UIKit source, затем выполнить runtime-проверку после полного перезапуска игры и сохранить новый raw log в SpMap.
- В этой проверке отдельно проверить HUD с Keymapping off, повторные циклы BigMap и итоговое значение Steel Safe counter. Новые изменения — Lost Parcels, значок сейфа, видимый размер Treasure Chest и координаты игрока в HUD — разрабатывать только для V4.4; исходник стабильной V4.3 не менять.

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
- Команды: `containers` — состояние PAK/IoStore контейнеров; `files` — поиск по виртуальному пути, подстроке, расширению и контейнеру; `search` — regex-поиск в содержимом файлов; `extract` — извлечение выбранных файлов. Принимает повторяемые `--container` и `--container-dir`, опциональный `--recursive`, профиль `--game <EGame>` и AES mapping file с динамическим числом записей.
- Нулевой GUID Default key не отправляется провайдеру без явного `--default-key-check-container`: сначала выполняется `TestAesKey` на точном UTOC, затем — `SubmitKey`. Байты ключей не печатаются.
- Извлечение использует `GameFile.Read()`: это содержимое файла после обработки CUE4Parse, а не физический зашифрованный диапазон контейнера. Вывод — только в уже существующий каталог внутри SpTry2; имена файлов уплощаются до basename, дубликаты/неоднозначные виртуальные пути отклоняются, перезапись запрещена. Данные разных контейнеров не выбираются молча.
- `search` принимает обязательный `--regex <pattern>` и по умолчанию проверяет оба представления payload: RAW bytes (Latin-1, позиция соответствует byte offset) и UTF-16LE. По умолчанию regex нечувствителен к регистру; `--encoding raw|utf16le|both`, `--case-sensitive`, `--match` (фильтр виртуального пути), `--path`, `--extension`, `--source`, `--max-bytes` и `--report` уточняют поиск. В отчёт записываются контейнер, виртуальный путь, совпадения и их byte offsets; AES bytes не выводятся. Отчёт по умолчанию создаётся в уже существующей `reports/`.
- `search` читает `GameFile.Read()` payload после обработки CUE4Parse, а не физические зашифрованные диапазоны `.ucas/.pak`. Для `.utoc` требуется соседний `.ucas`; поиск проходит только по смонтированным контейнерам. Незагруженные контейнеры с их AES GUID явно перечисляются как NOT SEARCHED, поэтому отсутствие совпадений не означает, что эти контейнеры были просмотрены.
- Ограничение: это контейнерный браузер/regex content scanner/извлекатель, не protobuf-декодер и не UE package/DataTable analyzer. `GameFile.Read()` загружает каждый payload в память целиком; по умолчанию файлы больше 50 MiB пропускаются до чтения, предел можно изменить параметром `--max-bytes`. Размер фактически прочитанного payload проверяется повторно.
- Профиль игры задаётся параметром. Для Silver Palace используется `GAME_SilverPalace`; в проверенной версии CUE4Parse он объявлен как UE 5.4.
- Зависимость: существующий checkout `~/CUE4Parse`, ожидаемая ревизия `a7e32148515693b0ec6debe4ca69141e2ca8b78c`; `.csproj` принимает `CUE4ParseRoot` (по умолчанию `$HOME/CUE4Parse`). Целевая платформа проекта — установленный .NET 11.
- Для локальной сборки каталоги `tools/bin/` и `tools/obj/` зарегистрированы в `FOLDERS.md`, исключены из Git через `.gitignore` и пропускаются `tools/check.py`, чтобы результаты сборки не попадали в индекс и не считались рабочими файлами.
- Сборка на Mac подтверждена: .NET SDK `11.0.101`, CUE4Parse checkout `a7e32148515693b0ec6debe4ca69141e2ca8b78c`, `dotnet build tools/ue_container_tool.csproj -p:CUE4PARSE_SKIP_NATIVE=true` — SUCCESS. `tools/check.py` до и после сборки: 82 файла, 0 отсутствующих ссылок; `git status --short` пустой.
- Первый локальный поиск по TableData PAK и Extern UTOC также успешен: зарегистрировано и смонтировано 2/2 контейнера; загружено 511 AES mapping (510 именованных GUID + один нулевой GUID Default). Именованные ключи дали 0 новых mount; Default прошёл `TestAesKey` на указанном Extern UTOC и `SubmitKey` смонтировал оба контейнера. Байты ключей не выводились.
- Дополнение 31.12.2026: `search` расширена в `tools/ue_container_tool.cs` (интерактивный ввод и полный отчёт — commit `d1902162dde297598a48b5ee7c11005adf8e8e3c`; регистрозависимый режим — `2cff28f51257f31b0b49e06cca884d32f64350b3`; машиночитаемый вывод пути отчёта — `294cead7a5dbd15a6d527e952509a05ab6c8759a`). При запуске `search` без `--terms` программа просит ввести буквальные термы через `|`, например `primer1|primer2|primer3`; каждый терм ищется отдельно (OR), пустые значения удаляются, совпадения сохраняются все, включая перекрывающиеся. По умолчанию поиск без учёта регистра; `--case-sensitive` включает точное сравнение. Для каждого совпадения пишется отдельная строка с контейнером, физическим путём источника, виртуальным путём, представлением `RAW`/`UTF16LE` и смещением в расшифрованном/распакованном payload. По умолчанию отчёт создаётся в существующем `reports/` с timestamp в имени; если совпадений нет или ничего не смонтировано, файл всё равно содержит сводку и список непросмотренных контейнеров. Используется существующая динамическая AES map и проверка zero-GUID Default через точный `--default-key-check-container`; ключевые байты не печатаются. Файлы больше лимита `--max-bytes` пропускаются и перечисляются в отчёте; для поиска по ним лимит нужно увеличить. Изменённая версия НЕ собрана и НЕ запускалась на Mac; требуется пользовательская локальная сборка и проверка.
- Диагностика AES payload на 31.12.2026 (пользовательский отчёт `UEContainerSearch_20261231_010515.txt` и фильтр `containers`): выбрано 792 773 файлов, успешно прочитано 792 665, ошибки чтения — 108, пропусков по размеру — 0. Все 108 ошибок относятся к 10 уже смонтированным PAK с `EncryptionKeyGuid=00000000000000000000000000000000`, `IsEncrypted=False` и `EncryptedFileCount>0`: `pakchunk0-base-ini-iosclient_1_p.pak` (27), `_2_p.pak` (3), `_4_p.pak` (4), `_14_p.pak` (1), `_15_p.pak` (15), `_17_p.pak` (13), `_21_p.pak` (25), `_24_p.pak` (16), `pakchunk500-shaderbytecode-iosclient.pak` (2), `pakchunk501-shaderbytecode-iosclient.pak` (2). Сумма encrypted entries по ним — 108.
- Причина подтверждена в pinned CUE4Parse `a7e32148515693b0ec6debe4ca69141e2ca8b78c`: `PakFileReader.IsEncrypted` отражает `Info.EncryptedIndex`, не шифрование каждого payload; `EncryptedFileCount` учитывает зашифрованные entries отдельно. `AbstractVfsFileProvider.SubmitKeysAsync` выбирает только `_unloadedVfs`, поэтому PAK с открытым индексом уже оказывается в `_mountedVfs` до подачи ключа; поздний `SubmitKey` не назначает ему `AesKey`, и `GameFile.Read()` падает при чтении encrypted entry. Наличие zero-GUID строки в AES map само по себе не доказывает, что ключ назначен уже смонтированному reader.
- Исправление в `tools/ue_container_tool.cs`, commit `bac8f2f381e968e7b12b079e7642304cd07458e9`: после всех попыток mount инструмент назначает соответствующий AES mapping уже смонтированным readers с `EncryptedFileCount>0`; zero-GUID Default назначается только если точный UTOC `TestAesKey` завершился `VALIDATED_AND_SUBMITTED`. Список назначений (контейнер, GUID, число encrypted entries, путь) записывается в отчёт без байтов ключей. Это исправляет отсутствие назначения ключа таким PAK; локальная сборка и повторный поиск ещё НЕ выполнены.
- Два иных IoStore GUID по-прежнему отсутствуют в AES map: `37866CFC47150995B7423487A04AF9E9` (Normal 1.0.0.10) и `3455B7BA4BBC2BC46365C39BE37765EB` (Normal 1.0.0.17); соответствующие `.pak/.utoc` пары остаются UNLOADED и без новых ключей не сканируются. `global.utoc` в этом выводе имеет нулевой GUID, `IsEncrypted=False`, `HasDirectoryIndex=False` и 0 файлов; это отдельный незакрытый global-container случай, а не одна из 108 ошибок payload.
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

## TableData: извлечение и первичный разбор — 29.12.2026

### Извлечённые payload-файлы

Все перечисленные ниже файлы извлечены через `tools/ue_container_tool.cs` из `pakchunk0-tabledata-iosclient.pak` с успешно проверенным zero-GUID Default AES key. Их виртуальные пути имеют общий префикс `SilverPalace/Content/TableData/Binary/Client/`; имя после префикса совпадает с basename. Payload — результат `GameFile.Read()` после обработки контейнером, а не зашифрованные диапазоны PAK.

Файлы добавлены в commit `9f2bf9c` (`data: extract world collection and reward tables`). Извлекатель сообщил `Extracted successfully` для всех четырёх групп; в сумме 20 новых файлов, `Skipped by size limit: 0`, `Failed: 0`. `tools/check.py` после извлечения сообщил 110 файлов и 0 отсутствующих ссылок. Commit `d5d2d94` добавил `.gitattributes` с правилом `*.data binary`, чтобы Git не показывал эти payload как текст.

| Раздел | Файл | Байты | SHA256 |
|---|---|---:|---|
| collections | `c_collectionobjecticoninfo.data` | 874 | `86C4AB0D62FEA8472B602646BACA38CFC57F9555A07A9234B3D554A25CC3ECC3` |
| collections | `c_mailboxtemplatetable.data` | 2 365 | `C0FB843961C050F04950E2C835BF3473077E2649C897940ABC6AD55374F01639` |
| collections | `c_worldcollectclientdata.data` | 32 195 | `F573DD82A034CF32E48EEB1E78E60AE9905995FEF10D4FDA6F37F4ED8B0DFC8C` |
| maps | `p_worldcollectobjtable.data` | 294 627 | `3D9AE6BB9812BE5E7BDB17A5747ACFF5D2A552B1A6B9240C1D6E3E838A9D961E` |
| puzzles-safes | `c_interactingobjectentrytable.data` | 37 238 | `6838207028ABD16B8B0071C69BDD51664CFA9122E0ADCD2044332C87B5BB8E9F` |
| puzzles-safes | `c_interactingobjectentrytableqd.data` | 79 272 | `49F2313ABC3D4D62F3F2680EF2B44FD0EEF71604A5983045B1887F930A49D8DA` |
| puzzles-safes | `c_interactingobjecttypetable.data` | 126 498 | `2AE65C51CB7CF795D9ABACFADB221BC9728DDA55CE4443EBC3A5EFD2932ABF5B` |
| puzzles-safes | `c_interactingobjecttypetableqd.data` | 198 279 | `859A1ABA29AC4E27F8300A59DB9FB79B1FE8E499CDE80E8ACF77313F3395768B` |
| items-rewards | `c_itemuitable.data` | 679 293 | `EEC6DEE0740AAFB70D1D866E983486C7035C60DAD9E7B28879FAE739707B4861` |
| items-rewards | `p_collectiondroptable.data` | 646 | `673EA0084523E9009CA7F8FB070806F6DD8D80F87C9B42A7EDFB2B748C077659` |
| items-rewards | `p_droptable.data` | 30 840 | `AFD21B6D29CBA1C35BDC3E44F7F1978048EDF3DD37EFA27E6AA0CCEDFADC7B5D` |
| items-rewards | `p_droptable_mono.data` | 1 155 | `AF12BAEF25E2FA32DB7CEDEDEBB4B02C0F864BB276C335629D6AC9CAF46FD53B` |
| items-rewards | `p_droptable_system.data` | 46 580 | `06E91609B48A5AFD4D7ED20F43BA1D30AF664E3A2BE81F475838E2ABE8CEB319` |
| items-rewards | `p_fixeddroptable.data` | 932 | `75A27C723044E00C75CC4A5CB265559D1CC09A6750292E9579AC93F4CCAE034A` |
| items-rewards | `p_subdroptable.data` | 3 210 | `D523CB381B1E5D0DB38F7C2D178E7EB0F26C3C036B1BD92BA19557E905943DE4` |
| items-rewards | `p_subdroptable_mono.data` | 486 | `96CD3CA66BFBA73EEE2D936FAE1E7AE19BA8B681B4CA71018089B391A57E93D8` |
| items-rewards | `p_subdroptable_system.data` | 2 951 | `938537A86C3C7EEDE37DB0D391E5C9D1820A57383F8AE17ED7EDB278AD191D05` |
| items-rewards | `s_droptable.data` | 83 721 | `0AFB5B99A8B3B8C9BF76D7F9E8CCDF77668E0B2D4AE94443EE9660EF277C0575` |
| localization | `c_zh.data` | 1 949 814 | `205135D3AE19783A58384A8CD61717CC0EC8EF29CEC6F294B6AC6665A3575C5D` |
| localization | `c_zhtw.data` | 2 019 809 | `2A03187EA8B93A1A6CB6DE0E7058F2B4DC97DB33705DFF9949DA38656397E6FA` |

### Формат и покрытие таблиц

Файлы `.data` содержат встроенную текстовую protobuf-схему в envelope field 1 и сериализованный массив строк, обычно в envelope field 2. CUE4Parse уже снял шифрование/сжатие контейнера; protobuf-десериализация — отдельный этап. Оригинальные payload-файлы оставлять неизменными.

Подтверждённые текущие объёмы:
- `P_WorldCollectObjTable`: 3 532 строки.
- `C_WorldCollectClientData`: 3 532 строки; множества ID полностью совпадают с `P_WorldCollectObjTable` (3 532 уникальных ID с обеих сторон, отсутствующих пар нет).
- `P_CollectionTable`: 431 строка.
- `P_CollectionDropTable`: 16 строк.
- `P_DropTable`: 879 строк.
- `S_DropTable`: 3 966 строк, 749 различных `DropID`.
- `C_ItemUITable`: 3 176 строк.
- `c_zh`: 26 112 строк; `c_zhtw`: 28 376 строк.
- `C_InteractingObjectTypeTable`: 785 строк; `C_InteractingObjectTypeTableQD`: 1 287 строк.
- `C_MailBoxTemplateTable`: 1 строка.

### Cross-check мировых коллекционных объектов

Среди 3 532 мировых размещений ровно 520 имеют `CollectType=1`. Их распределение по `TemplateID` и настройке награды из `P_CollectionTable`:

| TemplateID | Размещений | CollectionDropID | Прямой DropID | IconID |
|---:|---:|---:|---:|---:|
| 200 | 221 | 9000 | — | 3 |
| 201 | 85 | 9001 | — | 3 |
| 202 | 36 | 9002 | — | 3 |
| 203 | 49 | 9001 | — | — |
| 301 | 64 | 9000 | — | — |
| 302 | 30 | — | 500004 | — |
| 304 | 22 | 9001 | — | 3 |
| 6204 | 13 | 9001 | — | 3 |
| **Итого** | **520** | | | |

`TemplateID=302` отдельно помечен в `P_CollectionTable` как `IsSkyCollection=true`, `StaminaType=1`; его 30 размещений не следует автоматически называть обычными сундуками. `TemplateID=3002` — другая группа: 148 размещений с `CollectType=0`, поэтому она не входит в эти 520.

В `C_WorldCollectClientData` по всем 3 532 строкам: `InitialState=0` — 3 432 строки, `InitialState=1002` — 100 строк; `ObjectParam` присутствует в 94 строках. Среди 520 строк `CollectType=1` код 1002 встречается в 97 строках: TemplateID 200 — 3, 201 — 24, 202 — 8, 203 — 49, 6204 — 13. Остальные 3 строки с `InitialState=1002` относятся к другим `CollectType`. Значение 1002 пока фиксировать как числовой код; без подтверждённого значения `SubModuleConfig.ServerLockState` не переименовывать его в «locked».

### Связи CollectionDropID и DropID

Схема `P_CollectionTable` описывает `CollectionDropID` как ID случайного выпадения коллекционного объекта. `P_CollectionDropTable` содержит `ID`, `CollectionDropID`, `GroupID`, `CollectionID`, `Weight`. В данных найдены три пула:
- `CollectionDropID=9000`: 4 строки, `CollectionID=11010/11020/11030/11040`; веса 100.
- `CollectionDropID=9001`: 6 строк, `CollectionID=12010/12020/12031/12032/12041/12042`; веса 100/100/80/100/80/100.
- `CollectionDropID=9002`: 6 строк, `CollectionID=13010/13020/13031/13032/13041/13042`; все веса 100.

Cross-reference дочерних `CollectionID` в `P_CollectionTable` показывает:
- `CollectionID=11010` имеет `DropID=500004`; строки 11020/11030/11040 прямого `DropID` не содержат.
- `CollectionID=12010` имеет `DropID=500005`; остальные строки пула 9001 прямого `DropID` не содержат.
- `CollectionID=13010` имеет `DropID=500006`; остальные строки пула 9002 прямого `DropID` не содержат.

`P_DropTable` содержит эти ID и для каждого использует `ShowType=1`, то есть по комментарию встроенной схемы отображение читает `FixedDrop`:
- `DropID=500004`: `770002=5`, `11201001=2`, `12220001=2`, `1=1000`.
- `DropID=500005`: `770002=10`, `11201002=2`, `12230001=2`, `1=2000`.
- `DropID=500006`: `770002=20`, `11201003=2`, `12240001=2`, `1=4000`.

Все перечисленные ItemID найдены в `C_ItemUITable`; ID названий разрешаются через `c_zh`/`c_zhtw`. Например, `770002` — «反应釜晶体», `11201001/2/3` — три уровня «《万物研究》», `12220001/30001/40001` — три варианта книжной закладки, `1` — «盎司». Табличная связь подтверждена; реальный алгоритм выбора строки `P_CollectionDropTable` по `CollectionDropID/GroupID/Weight` в игровом коде ещё не найден, поэтому не утверждать, что все варианты пула обязательно выдаются или что выбор происходит именно указанным способом.

Отдельный прямой Drop path подтверждён для `P_CollectionTable.ID=3002`: `DropID=413010`, `DropCoreCollectionID=21800001`. `P_DropTable.ID=413010` содержит `FixedDrop=["21800001=1"]`; `S_DropTable` также содержит строку `ID=922, DropID=413010, GroupID=1, ItemID=21800001, ItemCount=1, Odds=10000`. `C_ItemUITable` сопоставляет ItemID 21800001 с китайским названием «迷失包裹» (lost parcel). Этот шаблон размещён 148 раз в мире с `CollectType=0`; это не часть списка 520.

Из дизассемблирования `LUA_CollectionUISystem_Disassembly_20261225_103214_upload.txt` подтверждён UI-вызов: lookup `P_CollectionTable` по `TemplateID`, затем чтение поля `DropID` и вызов `UIFunctionLibrary:GetDropRewardShow(DropID)` для каждого ID. Этот конкретный UI path не читает `CollectionDropID`; реализация `GetDropRewardShow` и игровой call site, который потребляет `CollectionDropID`, остаются неустановленными.

### Уточнение C_CollectionObjectIconInfo

Точный payload размером 874 байта (Git blob SHA совпадает с историческим файлом из neznay) декодирован построчно:
- ID 1: `TagType=41`, `MapIconID=1`, присутствует `IconPath=/Game/UI/Common/Atlas/Icon/Navigation/T_Navigation_Regional_Box...`.
- ID 2: `TagType=41`, `MapIconID=72`.
- ID 3: `TagType=41`, `MapIconID=101033`; собственного поля `IconPath` в этой строке нет.

Поэтому прежняя историческая заметка, приписывающая прямой `IconPath` записи ID 3, неточна. Для IconInfo ID 3 путь следует разрешить через `C_MapIconTable.MapIconID=101033`; сама таблица `C_MapIconTable` ещё не извлечена/сопоставлена.

### Связанные interacting-object таблицы

`C_InteractingObjectTypeTable` и QD содержат пути StateLoader Blueprint: например, ID 2 основной таблицы ведёт к `BP_InteractableObjectNormalChest_C`; QD ID 1204001 — к `BP_InteractableObjectClue_C`. Это class/path mapping, а не доказательство конкретного world placement. `C_InteractingObjectEntryTable` и `C_InteractingObjectEntryTableQD` уже извлечены, но их строки ещё не декодированы и не сопоставлены с мировыми TemplateID.

### Следующий шаг по TableData

1. Найти и извлечь `C_MapIconTable`, чтобы разрешить MapIconID 101033, не подменяя его прямым `IconPath`.
2. Декодировать `C_InteractingObjectEntryTable` и QD, затем связать их с `C_InteractingObjectTypeTable`/QD и объектами мира.
3. Найти игровой call site для `CollectionDropID` и реализации `GetDropRewardShow`; пока известны схема и table-level cross-reference, но не полный runtime resolver.
4. Декодировать оставшиеся Drop/SubDrop таблицы и проверить точные цепочки наград там, где `P_DropTable.FixedDrop` отсутствует.

## Извлечённые Lua bytecode модули коллекционирования

Оригинальные bytecode payload сохранены без изменений.
Контейнер: `pakchunk0_scriptrelease-iosclient.pak`.
Виртуальный каталог: `SilverPalace/Content/ScriptBytecode/MOBILE/`.

Декодер: `jte/lua-decompiler`, commit `feef0240126d8b0e34db0dff4c63608ccb2aa265`.
Оба вызова CLI завершились с кодом 0. Decompiled Lua — реконструкция, а не оригинальный исходник.
Полнота семантического восстановления ещё требует проверки; полный disassembly сохранён отдельно.

| Модуль | Артефакт | Байты | SHA256 |
|---|---|---:|---|
| `game-data/logic-scripts/s_BW_CO_CollectionUISystem.luac` | `.luac` | 14599 | `C3EEB1DC1527F73A267E788E714B251B4F79A94C20A1B03DF2ED45C2727C34F1` |
| `game-data/logic-scripts/s_BW_CO_CollectionUISystem.decompiled.lua` | `.decompiled.lua` | 21918 | `C05DF17D79419580C339904B9CB9845672A4F231173A0B845EF4C30859AD0750` |
| `game-data/logic-scripts/s_BW_CO_CollectionUISystem.disassembly.txt` | `.disassembly.txt` | 76906 | `FCB1CA1AD9EAE3A3A3A6774698A92662254F2329969ADE20ECB85B929D47E3F0` |
| `s_BW_CO_CollectionUISystem` | Число Function-прототипов в disassembly (с main chunk) | 34 | — |
| `game-data/logic-scripts/s_BW_CO_DynamicCollectionSystem.luac` | `.luac` | 19222 | `83740A2345080040CC1D27E5628723EF8E41FD52D97F344AAA53FB012B252C99` |
| `game-data/logic-scripts/s_BW_CO_DynamicCollectionSystem.decompiled.lua` | `.decompiled.lua` | 24040 | `7EACE47C5655173E273E133A56AB2669A2AEDC368C5ED5A342379888419DA21D` |
| `game-data/logic-scripts/s_BW_CO_DynamicCollectionSystem.disassembly.txt` | `.disassembly.txt` | 105926 | `FDCE040E5039C54D6A66718918FB4E05920A3A3C39EC7B0D5E5881DAA19DD1E0` |
| `s_BW_CO_DynamicCollectionSystem` | Число Function-прототипов в disassembly (с main chunk) | 47 | — |

### Результаты анализа кода двух модулей

Источники: `game-data/logic-scripts/s_BW_CO_CollectionUISystem.decompiled.lua`,
`game-data/logic-scripts/s_BW_CO_DynamicCollectionSystem.decompiled.lua`
и их соответствующие полные `.disassembly.txt`.

Счётчики проверены по структуре файлов: CollectionUISystem содержит 29 объявлений методов в реконструированном Lua и 34 Function-прототипа в disassembly (33 closure плюс основной chunk). DynamicCollectionSystem содержит 46 объявлений методов и 47 Function-прототипов (46 closure плюс основной chunk). Ранее записанное значение 0 было ошибкой подсчёта формата заголовков; исправлено.

#### 1. Предварительный показ награды и серверная операция

- `TryOpenRedeemRewardUI` открывает особое окно только для объекта с `FromType=ECOLLECT_FROM_BATTLE`, ненулевым `FromID`, найденной строкой `P_CollectionTable` и положительным `StaminaCost`.
- `OpenRedeemRewardUI` читает из `P_CollectionTable` массив `DropID`. Для каждого ID вызывается `UIFunctionLibrary:GetDropRewardShow(DropID)`. Возвращённые строки разбираются как `ItemID=ItemCount`; количества одинаковых ItemID суммируются в локальный `RewardList`.
- Это именно подготовка UI-preview. В этих двух модулях нет локальной выдачи предметов в инвентарь. Обработчик подтверждения вызывает `CollectionSystem:Send_CS_COLLECTION_OPERATE_Req(InCollectionObject)`; фактическая награда после серверной операции здесь не реализована и пока не прослежена.
- В `DynamicCollectionSystem:OnCollectObjEnterOperateState` при отсутствии UI или когда `TryOpenRedeemRewardUI` возвращает false, тот же запрос отправляется напрямую. При открытом redeem UI отправка происходит после подтверждения пользователем.
- Отмена ведёт в `ShowExposeAwardGiveUpPopup`; закрытие окна вызывает `ResetOnOperateFailed`.

#### 2. Жизненный цикл динамических коллекционных объектов

- `IsDynamicItem` принимает три типа источника: `ECOLLECT_FROM_COLLECTION`, `ECOLLECT_FROM_BATTLE` и `ECOLLECT_FROM_TASK`.
- `OnCollectionNtfItem` обрабатывает уведомление с серверными данными: destroyed-объект удаляется; принадлежащий системе объект обновляется; новый объект проходит `FilterWantedPoster`, после чего передаётся в `AddServerItem`.
- `AddServerItem` копирует запись и раскладывает её в одну из трёх map-таблиц, затем добавляет UUID в `PendingDynamicCandidates`. Фактическое создание откладывается.
- `OnCoreTick` обрабатывает кандидатов и очередь создания; во время глобальной паузы `UIOpen` выходит без обработки. Для battle-объектов с `CollectionType=CHEST` `CanCreateBattleCO` разрешает создание только в `EWS_Normal`; в других состояниях кандидат остаётся отложенным.
- `CreateCollectionObject` берёт конфигурацию по `ItemInfo.cfg_id`, клиентскую запись по `ItemInfo.from_id`, выделяет экземпляр через recycler, вызывает `instance:Initialize(ItemInfo, ClientConfig, InteractingObjectSystem)` и привязывает callbacks operate/destroy/spawn-fly. Само тело этого метода не содержит прямой выдачи награды.

#### 3. SpawnCollectObjDropChest

`SpawnCollectObjDropChest(InChestTemplateID)` — отдельный локальный helper внутри DynamicCollectionSystem:

- использует переданный TemplateID или значение по умолчанию 204;
- генерирует синтетический UUID как `Util.DYNAMIC_BEGIN_UID + math.random(1, 999999)`;
- формирует item со статусом `ECS_CAN_COLLECT`, типом источника `ECOLLECT_FROM_BATTLE`, `from_id=0`;
- задаёт позицию примерно в 200 единицах по X от текущей позиции персонажа;
- вызывает `AddServerItem`, `TryCreateObject`, затем напрямую `CreateCollectionObject`, удаляет эту запись из pending и возвращает boolean успешности.

Внутри этого helper нет вызова `Send_CS_COLLECTION_OPERATE_Req`, сетевого spawn-запроса или прямой выдачи предметов. Поэтому он подтверждает локальный путь тестового/ручного создания коллекционного объекта, но не доказывает штатный серверный алгоритм появления сундука и не устанавливает его таблицу наград.

#### 4. Карта и маркеры

`GetMiniMapTagData` получает запись мира и конфигурацию по TemplateID, затем читает `IconID` из `P_CollectionTable` и `TagType/MapIconID` из `C_CollectionObjectIconInfo`. Координаты берутся из `StaticItemInfo.location`, WorldID — через `ClientBlockID`. При проверке статуса завершённые объекты не возвращаются; при `bCheckStatus=false` этот фильтр пропускается, что позволяет восстановить данные для удаления существующего маркера. Этот путь использует MapIconID, а не требует прямого IconPath.

#### 5. Что пока не доказано и следующие цели

- В двух декомпилированных модулях нет чтения поля `CollectionDropID`; UI-preview читает именно `DropID`. Это не исключает использование `CollectionDropID` в других модулях.
- Реализация `UIFunctionLibrary:GetDropRewardShow`, тело `CollectionSystem:Send_CS_COLLECTION_OPERATE_Req` и серверное подтверждение/выдача награды не находятся в этих двух файлах.
- Recycler, util и конфигурационный модуль теперь извлечены и декодированы; их результаты и SHA перечислены в разделе «Зависимости динамических коллекционных объектов». Не раскрыты класс `lt_BW_CO_Instance` и тело `instance:Initialize`.
- Следующий Lua этап: извлечь класс `lt_BW_CO_Instance` по пути `Module/MainModule_BigWorld/SM_BW_CollectionObject/ModuleSystem/Instance/lt_BW_CO_Instance`, затем найти реализацию CollectionSystem и `UIFunctionLibrary:GetDropRewardShow`, проследить серверный request/response path. После этого отдельно перейти к полным protobuf-экспортам `.data` по обязательному правилу выше.


## Зависимости динамических коллекционных объектов

Три импортируемых зависимых Lua-модуля извлечены из того же контейнера и опубликованы вместе с оригинальными bytecode payload и полными результатами jte/lua-decompiler.

- Контейнер: pakchunk0_scriptrelease-iosclient.pak.
- Виртуальная папка: SilverPalace/Content/ScriptBytecode/MOBILE/.
- Извлечение: tools/ue_container_tool.cs, CUE4Parse GameFile.Read(), профиль GAME_SilverPalace; 3 файла извлечены, 0 ошибок, 0 пропусков.
- Декодер: jte/lua-decompiler, commit feef0240126d8b0e34db0dff4c63608ccb2aa265.
- Все 6 вызовов декодера (3 --decompile и 3 --disassemble) завершились сообщением Done. По структуре результаты содержат все 23 Function-прототипа: 1 + 14 + 8. Реконструкция Lua не является оригинальным исходником; функциональная эквивалентность каждого выражения отдельно не доказана.

| Модуль | Оригинальный payload: байты / SHA256 | Декомпиляция: байты / SHA256 | Дизассемблер: байты / SHA256 | Прототипы / структура |
|---|---|---|---|---|
| SMC_BW_CollectionObject.luac | 3759 / 53289CC73DE57FF5ED7B4FC9078D9D6BD9B9C7DE242298EF0654EDC9E47CD2BF | 6039 / b8a91095918e8bbf6940172867c74fad41d242457ff277f9c212ca2dd60bdae9 | 22537 / 94a767764f0b29d14afd8bfcf45f8dfeef9da836f675a6b8f2fd5d1c6ed7083b | 1 основной chunk, 0 вложенных функций; 134 constants |
| lt_BW_CO_InstanceRecycler.luac | 3563 / 2740A420DD6476B89693A1ACAE9B83B9C92B41186B5D9E74CD40F4FC242A1A82 | 3739 / aa47ae6e729b3c93fe9d5883d0a694862a46ae1692589339cdad89244e5b481e | 18797 / 509f4cfc338785d864c22735c1ab109f523faaf28317414672e37ab81b6cc7ed | 14: основной chunk + 12 методов + 1 вложенный callback |
| lt_BW_CO_CollectionUtil.luac | 1432 / FE0F4C3134CB84EBB70552284CE8BF1BDC106984CC14A58811D8AED0D3049705 | 1395 / 20f735e26f4ce2cca9ea3de4a61788ddcaf291e6a57db82b78f5b127525188b2 | 6481 / 65f6b8ec98d2b6281867f55937aec7d1d9cd652ecea46c486ba5a03824881f8e | 8: основной chunk + 7 функций |

Размеры декодированных файлов и SHA256 сверены с локальным выводом пользователя. Число Function-заголовков пересчитано по полным опубликованным disassembly; число объявленных функций — по полным .decompiled.lua.

### Подтверждённое поведение

**Конфигурация SMC_BW_CollectionObject:**
- Статусы: ECS_LOCK=0, ECS_CAN_COLLECT=1, ECS_COLLECTED=2, ECS_DESTROYED=3.
- Типы источника: GM=0, TABLE=1, COLLECTION=2, BATTLE=3, TASK=4.
- Операции: COLLECT=1, DESTROY=2; тип коллекционного объекта CHEST=1, NORMAL=0.
- Основные параметры: EntityPoolSize=50, SpawnQueueSize=1, DestroyQueueSize=1, ForceDestroyTime=20, DYNAMIC_BEGIN_UID=1000000000, LockDistance=5000, VisibilitySafeDistance=2500, MaxBlockCount=64.
- В этом модуле находятся значения и таблицы конфигурации, не методы игрового поведения. DynamicScaleConfig задаёт отдельные NearLoadRadius / SkyNearLoadRadius, лимит CalcDistanceMaxNum и период StaticItemUpdateTime для PC, Mobile и Console по уровням графики.

**lt_BW_CO_InstanceRecycler:**
- InitializeInstancePool(poolSize) создаёт заданное число экземпляров класса lt_BW_CO_Instance; DynamicCollectionSystem передаёт сюда EntityPoolSize=50.
- AllocateInstance() забирает последний элемент из пула (LIFO); при пустом пуле создаёт новый экземпляр, поэтому пул не является жёстким лимитом числа объектов.
- ReleaseInstance() снимает три делегата, вызывает DestroyObject() у экземпляра и возвращает его в пул.
- Обычная очередь уничтожения дедуплицируется по UUID. Повторный запрос с clearData=true повышает флаг очистки уже стоящей в очереди записи. За один Tick обрабатывается не более DestroyQueueSize элементов (по текущей конфигурации — один).
- Отложенное force-destroy хранит остаток времени; повторное планирование для UUID, уже находящегося в таблице, не сбрасывает таймер. По истечении времени callback вызывает DestroyObjectInternal(uuid, true).
- DestroyObjectInternal в DynamicCollectionSystem возвращает экземпляр в пул, очищает карты/таймеры, удаляет серверную запись при clearData=true (кроме случая OperateExceedLimit) и вызывает ClearPendingForceDestroy. Поэтому счётчик ожидающих force-destroy уменьшается в owner callback, а не в самом цикле TickForceDestroy.
- Clear() очищает пул и очереди; в OnClear DynamicCollectionSystem перед этим вызывает DestroyObjectInternal для живых объектов.

**lt_BW_CO_CollectionUtil:**
- Содержит предикаты для четырёх статусов; IsCompletedStatus означает строго ECS_COLLECTED или ECS_DESTROYED.
- UUID считается динамическим при значении >= 1000000000, статическим — при значении ниже порога; nil возвращает false в обеих проверках.

### Связь с DynamicCollectionSystem и оставшаяся зависимость

- DynamicCollectionSystem:OnInitialize вызывает Recycler:InitializeInstancePool(SubModuleConfig.EntityPoolSize).
- CreateCollectionObject выделяет экземпляр через recycler, получает ClientConfig по from_id, вызывает instance:Initialize(ItemInfo, ClientConfig, InteractingObjectSystem) и привязывает делегаты operate, destroy и start-spawn-fly.
- UpdateCollectionObjectInfo и OperateCollectionObjectInfo планируют отложенное уничтожение на ForceDestroyTime=20 для completed-объектов с AutoDestroy=true. Явный статус DESTROYED при обновлении удаляется сразу.
- Сам recycler создаёт класс по точному пути Module/MainModule_BigWorld/SM_BW_CollectionObject/ModuleSystem/Instance/lt_BW_CO_Instance. Этот Lua-модуль пока не извлечён и его Initialize не исследован.
- Ни в трёх новых зависимостях, ни в их декомпиляциях не обнаружено реализации выдачи награды. Они описывают конфигурацию, статусы и жизненный цикл экземпляров, а не серверную выдачу Drop.



## Сверка наградных WorldCollectObjTable и BigMap (29.12.2026)

### Объём и ключи соединения
- `P_WorldCollectObjTable`: 3 532 мировых размещения, 145 уникальных `TemplateID`.
- Все 145 значений `TemplateID` найдены в `P_CollectionTable.ID`; связь выполняется по `WorldCollectObjTable.TemplateID = P_CollectionTable.ID`.
- `C_CollectionObjectIconInfo` связывает `P_CollectionTable.IconID` с `TagType/MapIconID`.
- В текущем индексе локализации есть `c_zh` и `c_zhtw`, но нет `c_ru`; названия предметов в текущем аудите взяты из `c_zh`.

### Критерий BigMap и оговорки
- Целевой маркер пользовательского BigMap — `TagType=41 / MapIconID=101033`. В текущем V4.3 UIKit source обычная цель ограничена `CollectType=1`; для `TemplateID=203` предусмотрена отдельная синтетическая подстановка того же маркера.
- Шаблоны 200, 201, 202, 304 и 6204 имеют `IconID=3`, который разрешается в `TagType=41 / MapIconID=101033`; шаблон 203 не имеет обычного IconID, но обрабатывается отдельным кодом V4.3.
- Шаблоны 301 и 302 не имеют `IconID`. Старый runtime-log от 27.12.2026 фиксирует отправку всех 520 объектов `CollectType=1`, но актуальный кандидат V4.3 после этого лога не проходил runtime-регрессию; по его текущему исходнику обычная иконка для 301/302 не строится. Их текущее отображение помечено как НЕПОДТВЕРЖДЁННОЕ, а не как установленное «не видно».
- 3002 имеет `CollectType=0`, `IconID=2` → `TagType=41 / MapIconID=72`; это штатная иконка иного типа, не целевой маркер 101033. Его нельзя считать объектом без любой иконки; он вынесен отдельно.
- Следовательно, уверенная основная выборка ниже — 133 шаблона с `CollectType=0`, без `IconID` в CollectionObject config, с прямым `DropID`. Для этого пути `GetMiniMapTagData` не строит CollectionObject map-tag при отсутствующем IconID.

### Результат выборки
- **133 шаблона / 2 695 размещений**: `CollectType=0`, `IconID` отсутствует, `CollectionDropID=0`, `DropCoreCollectionID=0`, прямой `DropID` задан. Предметы и количества раскрыты по `P_DropTable`; когда ID там отсутствует, найденная строка из `P_DropTable_System` указана как системный вариант.
- **301 / 64 размещения**: `CollectType=1`, `IconID` отсутствует, `CollectionDropID=9000`. Пул 9000 содержит дочерние `CollectionID=11010/11020/11030/11040`; только 11010 имеет прямой `DropID=500004`. Условия выбора дочернего элемента игровым кодом в этом аудите не восстановлены, поэтому это возможный путь к награде, не гарантированная выдача.
- **302 / 30 размещений**: `CollectType=1`, `IconID` отсутствует, `DropID=500004`, `IsSkyCollection=true`, `StaminaType=1`. В `P_DropTable` показаны реакторные кристаллы ×5, вводная книга исследования ×2, закладка ×2 и унции ×1000; в `P_DropTable_System` добавляется репутация ×10. Это отдельная воздушная коллекция, её текущий BigMap status не подтверждён.
- **3002 / 148 размещений**: `CollectType=0`, `IconID=2` → `MapIconID=72`, `DropID=413010`, `DropCoreCollectionID=21800001`; содержимое — предмет 21800001 «迷失包裹» (потерянная посылка) ×1. Не является целью маркера 101033; наличие штатной MapIconID=72 отмечено отдельно.
- Lua caller подтверждает, что `OpenRedeemRewardUI` получает `P_CollectionTable.DropID` и вызывает `UIManager.UIFunctionLibrary:GetDropRewardShow(id)`, затем разбирает строки `ItemID=ItemCount`. Реализация самой функции `GetDropRewardShow` здесь не извлечена. Поэтому содержимое, взятое из `P_DropTable_System` при отсутствии записи в `P_DropTable`, помечается как системное табличное соответствие, а не как runtime-подтверждённый результат вызова helper.
- Для `CollectionDropID=9000` найдено соответствие 11010 → DropID 500004; для 9001 — 12010 → 500005; для 9002 — 13010 → 500006. Остальные дочерние записи этих трёх групп не содержат прямого DropID. Эти косвенные пути не приписывались основной прямой выборке.

### Полные JSON-экспорты использованных таблиц
Все файлы ниже содержат полные записи и поля, встроенную protobuf schema, число записей и сведения о разборе. Декодированные JSON сохранены рядом с исходными .data.

| Исходная таблица | Записей | Размер исходника | SHA256 исходника | JSON экспорт | Размер JSON | SHA256 JSON |
|---|---:|---:|---|---|---:|---|
| `p_worldcollectobjtable.data` | 3532 | 294627 | `3d9ae6bb9812be5e7bdb17a5747acff5d2a552b1a6b9240c1d6e3e838a9d961e` | `p_worldcollectobjtable.json` | 853142 | `de1655811f5151a0d45ca0f6a64d6abb04217438d97fe139a62536f046d7f0bc` |
| `p_collectiontable.data` | 431 | 16990 | `35adb6bedd27e47ca1aaf2c81acc6d515541c60e5e8bcc2369ff85f048ec0ab0` | `p_collectiontable.json` | 95107 | `cd091195335551d730b0cfc5ab0854c112adbb213923f2fd81ea046a68a492d0` |
| `c_collectionobjecticoninfo.data` | 3 | 874 | `86c4ab0d62fea8472b602646baca38cfc57f9555a07a9234b3d554a25cc3ecc3` | `c_collectionobjecticoninfo.json` | 2794 | `3afb9698c817b1d38aa35240892ddabd45706747fea883c6937e2dab3260f9dc` |
| `p_collectiondroptable.data` | 16 | 646 | `673ea0084523e9009ca7f8fb070806f6dd8d80f87c9b42a7edfb2b748c077659` | `p_collectiondroptable.json` | 3557 | `fb2457a794e684e1c4d90c700cadecdc71c776d3febb24bc2a567ec16b7dc8c4` |
| `p_droptable.data` | 879 | 30840 | `afd21b6d29cba1c35bdc3e44f7f1978048edf3dd37efa27e6aa0ccedfadc7b5d` | `p_droptable.json` | 113873 | `4d2c5c1df5ca5759320e2e8511ddd96849228034c1f1ab0da51d2bfa1c4951b3` |
| `p_droptable_system.data` | 1504 | 46580 | `06e91609b48a5afd4d7ed20f43ba1d30af664e3a2be81f475838e2abe8ceb319` | `p_droptable_system.json` | 178028 | `86c305fcd5e624e02a2652d7ba408567fa6b956b56645da0c8ca2de82a8beae9` |
| `p_droptable_mono.data` | 27 | 1155 | `af12baef25e2fa32db7cededebb4b02c0f864bb276c335629d6ac9caf46fd53b` | `p_droptable_mono.json` | 4722 | `29697cf162b6515335f0c58845f7479502824ba3c23f086de4684f1458054cf5` |
| `c_itemuitable.data` | 3176 | 679293 | `eec6dee0740aafb70d1d866e983486c7035c60dad9e7b28879fae739707b4861` | `c_itemuitable.json` | 1160077 | `a844b9c9d63f4cf65e5905eb32a8775741aec83e889026b17d8e19721bb22528` |
| `c_zh.data` | 26112 | 1949814 | `205135d3ae19783a58384a8cd61717cc0ec8ef29cec6f294b6ac6665a3575c5d` | `c_zh.json` | 2908142 | `8a7ac9ced3dbd27b77dd5a0b3c18bd7b7729fcd44102ca5574edd34d8906aa00` |

Контейнер и виртуальный путь для ранее сохранённых payload в текущих provenance-записях не указаны; эти два поля намеренно не угадывались и остаются unknown в JSON. Парсер завершил чтение всех перечисленных таблиц без ошибок. Локальный `python3 tools/check.py` после этой удалённой публикации ещё не запускался.

## Фактический список PAK/UTOC в установленном PlayCover-клиенте — 30.12.2026

Источник: полный вывод команды, выполненной пользователем на Mac 30.12.2026:

```bash
APP="$HOME/Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app"
find "$APP" -type f \( -iname '*.pak' -o -iname '*.utoc' \) -print | sort
```

Фактический каталог контейнеров:

`/Users/denisrazuvaev/Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app/cookeddata/silverpalace/content/paks/`

В выводе найдены **20 файлов: 10 PAK и 10 UTOC**. Имена ниже сохранены в точном написании из вывода:

```text
global.utoc
pakchunk0-audioandmovie-iosclient.pak
pakchunk0-audioandmovie-iosclient.utoc
pakchunk0-chapter0-iosclient.pak
pakchunk0-chapter0-iosclient.utoc
pakchunk0-extern-iosclient.pak
pakchunk0-extern-iosclient.utoc
pakchunk0-hugin-iosclient.pak
pakchunk0-hugin-iosclient.utoc
pakchunk0-logicres-iosclient.pak
pakchunk0-logicres-iosclient.utoc
pakchunk0-munin-iosclient.pak
pakchunk0-munin-iosclient.utoc
pakchunk0-project-iosclient.pak
pakchunk0-project-iosclient.utoc
pakchunk0-tabledata-iosclient.pak
pakchunk0-tabledata-iosclient.utoc
pakchunk0-uijson-iosclient.pak
pakchunk0-uijson-iosclient.utoc
pakchunk0_scriptrelease-iosclient.pak
```

Точный путь к Extern UTOC для `--default-key-check-container`:

`$APP/cookeddata/silverpalace/content/paks/pakchunk0-extern-iosclient.utoc`

Важно:
- Не искать эти контейнеры непосредственно в корне `$APP`: фактическая папка — `$APP/cookeddata/silverpalace/content/paks/`.
- В этом конкретном выводе `global.utoc` присутствует без одноимённого `.pak`, а `pakchunk0_scriptrelease-iosclient.pak` — без одноимённого `.utoc`. Сохраняем наблюдение как есть, не предполагая причину.
- Это подтверждает только наличие файлов и их имена на момент выполнения `find`. Состояние монтирования, пригодность ключей, содержимое и фактическое использование каждого контейнера отдельно не проверялись.
- Перед будущими командами использовать этот список как подтверждённую исходную точку, а не подставлять имена контейнеров в другой каталог по предположению. Если состав установленной сборки изменится, повторно получить список командой выше.

### Результат фактического монтирования контейнеров

Пользователь запустил `tools/ue_container_tool.cs` с фактическим каталогом `cookeddata/silverpalace/content/paks/`, всеми найденными PAK/UTOC, текущим `AES_Key.txt` и точным `pakchunk0-extern-iosclient.utoc` для проверки Default key.

Подтверждённый вывод запуска:
- Game profile: `GAME_SilverPalace`.
- Selected containers: 20; Registered containers: 20.
- Initial mounts: 3.
- Named AES GUIDs unlocked: 0.
- AES mappings loaded: 511 (значения ключей не выводились).
- Zero-GUID Default key: `VALIDATED_AND_SUBMITTED`; newly mounted readers: 16.
- Mounted containers: 19; Unloaded containers: 1.
- Indexed virtual paths: **222 386**.

Распределение индексированных путей по выводу контейнеров (ненулевые значения):

| Контейнер | Файлов в индексе |
|---|---:|
| `pakchunk0-audioandmovie-iosclient.pak` | 10 389 |
| `pakchunk0-chapter0-iosclient.utoc` | 9 443 |
| `pakchunk0-extern-iosclient.utoc` | 35 808 |
| `pakchunk0-hugin-iosclient.utoc` | 3 505 |
| `pakchunk0-logicres-iosclient.utoc` | 25 543 |
| `pakchunk0-munin-iosclient.utoc` | 4 737 |
| `pakchunk0-project-iosclient.pak` | 18 908 |
| `pakchunk0-project-iosclient.utoc` | 16 279 |
| `pakchunk0-tabledata-iosclient.pak` | 87 401 |
| `pakchunk0-uijson-iosclient.pak` | 3 080 |
| `pakchunk0_scriptrelease-iosclient.pak` | 7 293 |

Сумма по этим 11 контейнерам равна 222 386. Остальные восемь зарегистрированных контейнеров показали 0 файлов. Единственный `UNLOADED` — `global.utoc`: в выводе у него `DIRECTORY_INDEX=False`, 0 файлов. Не делать вывод о причине отсутствия индекса без отдельной проверки.

Для дальнейшего поиска приоритетны:
- `pakchunk0-tabledata-iosclient.pak` — таблицы (`.data`).
- `pakchunk0_scriptrelease-iosclient.pak` и `pakchunk0-logicres-iosclient.utoc` — кандидаты на скрипты/логику; содержимое и назначение ещё предстоит проверить по виртуальным путям.
- `pakchunk0-uijson-iosclient.pak` — кандидат на UI-описания; назначение отдельных файлов ещё не установлено.

Это фактический результат одного запуска инвентаризации, а не утверждение, что каждый смонтированный контейнер используется игрой во время работы. Последующее исследование таблиц и Lua-системы скинов сохранено ниже; точная связь этих файлов с контейнерами/версией 1.0.0.46 пока не установлена.

#### Ashley / CharacterID 1501 — два существующих костюма (2027-01-01)

- Полная декодировка `game-data/items-rewards/p_characterskintable.data` сохранена рядом как `game-data/items-rewards/p_characterskintable.json`: 24/24 записей, embedded proto2 schema, неизвестных полей и ошибок декодирования нет. Источник: Git blob SHA1 `e7f7a3206d10f712aaf9397459be82c9648f78b5`, 3 136 bytes, SHA256 `24dc25673578ac815199d7025eb30af129d31064174d96a10b9a0505bc37fe6d`. Container и virtual path не зафиксированы; не приписывать таблицу сборке .46 без подтверждения.
- Для CharacterID=1501 найдены две отдельные записи: Magic Night («Магическая ночь»), ID=101501001 / PawnSkinID=1501001 / unlock item 22315011 / SkinName 1631501001 / SkinDesc 1600004179; и New Assistant («Новая помощница»), ID=101501002 / PawnSkinID=1501002 / unlock item 22315012 / SkinName 1631501004 / SkinDesc 1631501005. У них разные существующие display/card/portrait asset tokens.
- c_itemuitable.json содержит оба unlock item ID и соответствующие bust-icon paths; c_zh.json подтверждает локализованные названия Magic Night и New Assistant.
- c_UMG_CharacterSkin_Main уже включает locked skin records в список (GetSkinIDList 120–127; PDD GetCharacterSkinIDList 2688–2728). Ограничение идёт через IsSkinUnlocked (PDD 2661–2663) и locked UI state (widget 160–209, 308–352); обработчик Equip вызывает штатный Request_CharacterChangeSkin (widget 408–412).
- Request_ChangeSkin преобразует public SkinID в protocol ID и отправляет CS_CHARACTER_CHANGE_SKIN_REQ (PDD 430–507). Только response result==0 меняет локальный character record, вызывает _RefreshCharacterAssembleSkinID и broadcast (PDD 508–529). Server ownership validation не подтверждён; одного UI bypass недостаточно, чтобы утверждать успех экипировки.
- PawnSkinID path: GetCharacterPawnSkinID (PDD 2540–2547) → SetCharacterAssembleSkinID (PDD 997–1009; CharacterOperator 2109–2116). Visual-only runtime application ещё не тестировался.
- Не подделывать network unlock notifications, server response или account inventory. Минимальный следующий эксперимент — локальный allowlist только для SkinID 101501001/101501002, оставить штатный request/response, затем логировать server result и фактическую смену Pawn appearance.
- Внешние неофициальные справочники описывают Cinderella/Ashley №1501 и те же outfits; New Assistant предназначена для exploration и возвращает базовый облик в бою, Magic Night имеет специальные combat/transform/idle effects: https://silverpalacegame.wiki/characters/ashley/ ; https://silvernia.dev/zh-tw/guides/after-story/ .
- Таблица/скрипты находятся в tracked SpTry2, однако их точная связь с загруженными ресурсами клиента .46 пока неизвестна. Полный разбор: reports/CharacterSkin_Ashley_20270101.md.

#### Подготовленное исправление C++-генерации (после синхронизации и локальных тестов)

- U6 exporter изменён: выбранные полные определения сортируются topologically по inheritance и by-value ScriptStruct dependencies; forward declarations генерируются перед определениями.
- Добавлены стандартные UE includes для CoreMinimal, FieldPath, ScriptDelegates, ScriptInterface и SparseDelegate.
- ByteProperty с UEnum сохраняет точную ссылку, но использует byte storage; EnumProperty при неизвестном underlying numeric type использует явно помеченный `uint8_t` compile-only placeholder, не ABI claim.
- InterfaceProperty использует type-erased `FScriptInterface` и сохраняет target interface candidate в комментарии/evidence. MulticastSparseDelegateProperty отображается как UE `FSparseDelegate`.
- Добавлены self-tests dependency order, forward declarations и by-value cycle gate; локальный прогон этих изменений пока NOT RUN.
- Настоящая UE compiler validation остаётся NOT RUN до локального Preview, подтверждения UE include environment и фактического запуска компилятора. Stage 5 authorization остаётся NO.

#### Последняя локальная регрессия C++ renderer

- Общий результат: PASS; компиляторная проверка UE headers остаётся `NOT_RUN`.
- Build 1.0.0.31 (2026-12-30T17:44:48+01:00): status=PASS; types=815; fields=6575; dependencies=795; unresolved_dependencies=0; declaration_order={'policy': 'BASE_AND_BY_VALUE_SCRIPTSTRUCT_DEPENDENCIES_BEFORE_OWNER', 'selected_type_count': 815, 'inheritance_dependency_edges': 390, 'by_value_scriptstruct_dependency_edges': 1121}; identifier_collisions=0/0/0/0; readback=PASS; JSON=110307152 bytes SHA256=b8c3fa727d52fa2bc1e09f536d4e30ddfe67e0c0f6da2dab6f0fe24f05121ebb; header=4855806 bytes SHA256=6aa2947aa2a121653947c0996881c014d91978c488d0c2d5725ae9a706327527; report=`SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_174420_980798.txt`.
- Build 1.0.0.41 (2026-12-30T17:45:16+01:00): status=PASS; types=816; fields=6583; dependencies=796; unresolved_dependencies=0; declaration_order={'policy': 'BASE_AND_BY_VALUE_SCRIPTSTRUCT_DEPENDENCIES_BEFORE_OWNER', 'selected_type_count': 816, 'inheritance_dependency_edges': 391, 'by_value_scriptstruct_dependency_edges': 1156}; identifier_collisions=0/0/0/0; readback=PASS; JSON=110589503 bytes SHA256=0d98b1867055f2a9f9695cb64c73be944ed6aebddcc9ddad86a8b751a00b389e; header=4862655 bytes SHA256=51ebe3659d60b213dbd92af2251d0d1ddd113c0f9cfdaf5140743fb50e3677c6; report=`SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_174457_230202.txt`.
- Stage 5 authorization remains `NO`.

## Engine version evidence — 2026-12-30

- Official Elementa materials identify Silver Palace as built with Unreal Engine 5, but do not state a minor version.
- Game-specific third-party compatibility evidence: in the Gildor/UE Viewer forum topic '[UE5] Silver Palace', Global Moderator `spiritovod` states `UE5 version: 5.4` in the first post dated 2026-01-10. The same post records updates on 2026-12-15 saying the specific build was updated for the latest game versions and that separate overrides exist for older CBT and current versions. This makes UE 5.4 the leading working minor-version candidate for the current game. It is not a first-party statement or direct binary proof.
- Existing direct binary evidence remains bounded: the user-run 2026-12-20 scan of the 1.0.0.31 core (`11,733,532,672` bytes) uniquely identified the embedded main Mach-O image and scanned all `219,152,384` file-backed bytes across `__TEXT`, `__DATA_CONST`, and `__DATA` (`ScanTruncated=0`). It found 16 generic `Changelist` string occurrences, but no `++UE5+Release-`, `FEngineVersion`, UE branch or release marker. The report status is `NOT_FOUND_IN_SCANNED_MAIN_IMAGE_SPANS`.
- That scan also found a string-path prefix under `/Users/happyelements/UE5/Builds/LSJ-0102001009...`, which independently supports UE5 build tooling but does not identify a minor version. The scan did not cover other embedded images/modules or numeric runtime `FEngineVersion` data.
- Assessment: record `UE5.4` as a medium-confidence, game-specific external working reference. Exact patch version, Epic changelist, branch and the exact engine revision used for the 1.0.0.31 / 1.0.0.41 binaries remain unconfirmed. Do not claim these are binary-verified.
- Next use: prefer UE 5.4 when evaluating compatible headers/tooling, but do not install an engine or promote Stage 5 authorization until the target headers/build environment are selected and their provenance is verified.

Evidence:
- Official engine-family statement: https://silverpalace.elementagames.com/en-us/newsDetail?id=1
- Game-specific UE minor-version statement and current-version override updates: https://www.gildor.org/smf/index.php?topic=9358.0
- Existing raw scan report in read-only `neznay`: `archive/reports/probes/SilverPalace_Unreal_Build_String_Probe_20261220_114516_66880.txt` (Git blob `8de9d05c3598e78cab1aa44beb8e2b3002d6fd76`; report SHA-256 `d6d30ced232c2dc7b5614291b8d193cb6983afd4667e38030d6e4fe9237a7406`).

## IDA — Texture Streaming pool verifier (30.12.2026)

- Static verifier: `tools/ida_texture_pool_confirm.py`. It checks the IDB function at preferred VA `0x107D77044`, control flow around `0x107D777F4–0x107D7781C`, and the exact ARM64 instruction sequence at `0x107D77820/824/828`: `LDRSW`, `LSL #20`, `STR`. Preferred Mach-O base is `0x100000000`; addresses are translated using the active IDB image base.
- The script is read-only: it does not patch executable bytes, rename functions, alter comments, or attach to the game. It saves the complete report directly into the existing `~/SpTry2/reports/` directory and prints the absolute `REPORT_PATH` plus `IDA_REPORT_COMPLETE=YES`. It does not use `SilverPalaceMapInventory/ida_map_recon`.
- Report sender: `tools/send_ida_report.sh`, adapted from the existing `neznay/archive/source/tools/map_asset_inventory/chest_probe/ida/send_ida_report.sh`. The neznay source remains unchanged. The sender operates on the report already present in `~/SpTry2/reports/`; it does not copy the report or use an external deduplication-state file. It accepts the exact report path or selects the latest matching report.
- Sender target: `~/SpTry2`, branch `stage5-fname-number-fix`. It requires the report to be the only working-tree change, pulls and verifies the branch, runs `python3 tools/check.py`, stages only the report and generated metadata (`INDEX.md`, and `BIG_FILES.md` only if applicable), commits, pushes, then verifies local/remote SHA equality, remote report SHA-256, and clean working tree. A rerun against an already committed report verifies it and does not create another commit.
- No new folders were added: the report uses the already registered `reports/` directory. The old `SilverPalaceMapInventory/ida_map_recon/` path is no longer an input or output for this verifier/sender pair.
- The script is read-only against the IDB and game binary. Actual execution in the user's IDA 9.4 database and report transfer remain pending.
- Current analysis boundary: the decompiler evidence shows an earlier `TextureStreaming/PoolSizeVRAMPercentage` branch that computes a percentage-of-VRAM value and bypasses the fallback block. Therefore replacing the fallback `LDRSW` with a fixed immediate would affect only the fallback path; it would not override the earlier percentage branch when that branch is active.

## IDA — FPS / frame-pacing static locator (30.12.2026)

- Reusable read-only scanner: `tools/ida_string_xref_audit.py`. It searches FPS-related strings and directly resolves the CVar-related global symbols from the supplied `InitFunc_10321` decompilation. The global-data xref scan and the function-caller scan are integrated into this existing script; no one-off IDA script or new directory was added.
- Direct data targets are symbol names `qword_10D3510A8`, `qword_10D3510B0`, and `qword_10D3510B8`, resolved against the active IDB rather than converted to hard-coded EAs. The report records their incoming xrefs, code/data type, source function, disassembly, and instruction windows. Non-function data sources receive one bounded backreference pass.
- The script also enumerates incoming xrefs to every function that references those globals. This traces callers of the CVar setter/getter candidates without hard-coding their function addresses. Caller owners are prioritized in the optional Hex-Rays pseudocode section. Xref caps and truncation counts are explicit; enumeration errors and missing symbols are recorded.
- IDA run report received and verified on GitHub: `reports/IDA_StringXrefAudit_20261230_193922_520063.txt`, SHA-256 `254ceeddf04e9faf520eb8f6330ddac6f78a11c6bbc52cf22be3a3c0e74e499b`, report blob `6f1edd2f36171e7822a1d520265819193aaaf706`, sender commit `ef5968ed0c63f2388b97b65c1b226bf51ca1ce84`. It scanned 298,075 IDA strings, matched 326, resolved all 3 global symbols, and found 11 incoming global-data xrefs.
- Confirmed from that report: `qword_10D3510A8` is referenced only in `InitFunc_10321` (registration-object storage and vtable write); `qword_10D3510B0` is read by `sub_1047A427C` and during initialization; `qword_10D3510B8` is read by `sub_1047A4004` and `sub_1047A4234`, and written by initialization.
- `sub_1047A427C(float)` formats the input as `%g` and calls the CVar object's virtual method at vtable offset `0x90`; this is the current setter candidate, not yet proven to be the 30/45/60 UI path. `sub_1047A4234` returns the current float from the accessor-result object. `sub_1047A4004` checks the same value against `0.0`, returns zero when it is non-positive, and otherwise returns the configured value; it also contains the separate `t.UnsteadyFPS` branch.
- IDAPython script is read-only: it does not patch binary bytes, rename/comment IDB items, attach to the process, read live memory, or scan a core. Hex-Rays is optional. Static bytes printed for a target are explicitly IDB bytes, not runtime values.
- Report is saved directly to the existing `~/SpTry2/reports/` as `IDA_StringXrefAudit_<timestamp>.txt`; `tools/send_ida_report.sh` accepts this report prefix and archives it in SpTry2.
- Next step: run the extended caller scan, inspect which functions call `sub_1047A427C` / the getters, and identify the 30/45/60 option mapping plus any independent iOS frame-pacing/present cap. No FPS patch has been applied to V4.4.

## IDA — FPS / frame-pacing CVar registration evidence (30.12.2026)

- User-provided decompilation of `InitFunc_10321` is preserved verbatim in `reports/IDA_FPS_FramePacing_InitFunc_10321_20261230.md`. The submitted excerpt did not include the function VA, target Mach-O version, or original bytes; these remain unknown.
- Confirmed CVar registration: `t.MaxFPS` with description `Caps FPS to the given value. Set to <= 0 to be uncapped.` and default argument exactly `0.0`. The registration object is stored through `qword_10D3510A8`; the subsequent accessor result is stored at `qword_10D3510B8`.
- This function does not assign 60 to `t.MaxFPS`. The 60-FPS menu setting therefore still needs to be traced to a setter, another CVar, or the platform frame-pacing/present path. Do not patch this registration's default: it is already zero in the supplied decompile.
- Other frame-related registrations: `t.FramePacing.SleepForFrameRemainder` default argument 0; render-thread-one-frame-lag option default 1; `t.UnsteadyFPS` default 0 (described as deliberately varying 8–32 FPS); stat-FPS output-after-frame-generation option. Their exact impact on the game's 60-FPS limit has not been established.
- Latest read-only IDA autotrace (30.12.2026) is saved in `reports/IDA_FramePacer_AutoTrace_20261230_214649_561197.txt` and was auto-committed to this branch (commit `f3fe2f5503168f614f1f9b03995d82b7f9508db4`). It scanned 298,077 IDA strings / 327 matches, resolved 4/4 configured globals, recorded 17 global-data xrefs, 11 function incoming xrefs, traced 11 functions and one indirect callsite. The run was read-only.
- Confirmed in `sub_1014921E4`: cached iOS setting `/Script/IOSRuntimeSettings.IOSRuntimeSettings`, key `b`, selects either `UIScreen.mainScreen.maximumFramesPerSecond` or a fallback 60. For requested rate `a1 >= 1`, it computes integer interval `baseFPS / a1`, formats it, and calls the object in `qword_10D21E050` via vtable slot `+0x90`, passing flags `0x0D000000`. At 120 Hz, request 60 produces interval 2; request 120 produces interval 1. This is an independent RHI/iOS frame-pacing path, separate from `t.MaxFPS`.
- The second autotrace confirms the exact CVar name `rhi.syncinterval`: guarded initializer `sub_109E74BBC` resolves it and stores the IConsoleVariable reference in `qword_10D21E040`. Its documented semantics are 0 = unlocked/present immediately, 1 = every VBlank, 2 = every second VBlank, etc. A separate `r.vsync` CVar is initialized into `qword_10D21E030` and gates the iOS signal-side update. This confirms the CVar identity, but not yet that the setter object `qword_10D21E050` used by `sub_1014921E4` is the same CVar instance.
- `rhi.EnableConsole120Fps` is registered in `InitFunc_1012` with description “Enable Console 120fps if Monitor supports it and Console is properly setup”; the registration stores callback `sub_1019AFBE8`. That callback conditionally clears `dword_10D53E540` and calls `sub_1014921E4(60)`, confirming a dedicated 60-FPS reset path associated with the console-120 setting.
- `r.SetFramePace` is registered in `InitFunc_528`; its help text says it sets a target frame rate for the frame pacer (example: `r.SetFramePace 30`). Callers `sub_1014993B4` and `sub_101499460` parse numeric text and call `sub_1014921E4`, but their exact registration/callback linkage still needs pointer/xref confirmation.
- The guarded object setup reaches `sub_107C079A8 → sub_10149D2C0`; the latter is a simple store helper (`*a2 = a1; return a2 + 1`). `sub_10149D244` calls the console-manager vtable at `+0xB8` with `("r", 1)`. The purpose/type of the returned object in `qword_10D21E050` and its relationship to `qword_10D21E040` are still unresolved. The second autotrace now fully dumps `-[FIOSFramePacer run:]` and `signal:`; their separate `r.vsync` / `rhi.syncinterval` read path is recorded below.
- No FPS patch or runtime modification has been applied.

### iOS frame-pacer target selection — sub_1014921E4 (30.12.2026)

- Полная пользовательская декомпиляция `sub_1014921E4(int a1)`, все три callers, список Xrefs глобала `qword_10D21E050` и guarded initialization path `sub_109E74C14` сохранены в `reports/IDA_FPS_FramePacing_InitFunc_10321_20261230.md`.
- `sub_1014921E4` лениво читает байт из `/Script/IOSRuntimeSettings.IOSRuntimeSettings` по ключу `"b"`. При установленном bit 0 берёт `UIScreen.maximumFramesPerSecond`; иначе использует жёсткое значение 60. Для `a1 >= 1` вычисляет `v4 = v3 / a1` и передаёт строку с этим значением в virtual method объекта `qword_10D21E050` по смещению vtable `0x90` (144), с флагами `218103808` и последним аргументом 0.
- Все три caller разобраны:
  - `sub_1014993B4+0x70`: выбирает UTF-16 текст, вызывает `sub_100FB7490` (подготовка строки и `atof`), затем приводит результат `double` к `int` и передаёт его в frame pacer.
  - `sub_101499460+0x70`: повторяет тот же текстовый путь и передаёт `int`; после обработчика возвращает 1.
  - `sub_1019AFBE8+0x2C`: если `dword_10D53E540 != 0`, обнуляет его и вызывает `sub_1014921E4(60)`; `dword_10D53E544` обнуляется безусловно. Это подтверждает условный reset-запрос 60, но не доказывает, что ветка выполняется постоянно или во время каждого игрового кадра.
- На экране с максимумом 120 Гц и при включённом dynamic max FPS literal request 60 даёт вычисленный интервал `v4 = 2`. Объект `qword_10D21E050` и назначение метода vtable `+0x90` всё ещё не установлены; нельзя пока называть его `rhi.SyncInterval` или другой конкретной CVar/API.
- Xrefs глобала: пять записей находятся внутри `sub_1014921E4` (формирование PAGE-адреса и чтение указателя); единственная внешняя ссылка — `sub_109E74C14+0x30: ADRL X8, qword_10D21E050`. Это получение адреса глобала, а не доказанная запись в него.
- `sub_109E74C14` использует `__cxa_guard_acquire(&byte_10D21E058)`; при уже захваченном guard возвращает `sub_107C079A0()`. В initialization path последовательно вызывает `sub_107C07994`, условно `sub_107C05510`, затем `sub_107C07988`, передаёт `&qword_10D21E050` и полученный `v2` в `sub_107C079A8`, а его результат — в `sub_107C079AC`. Это подтверждает guarded initialization path и передачу адреса storage slot helper-функции, но не раскрывает класс объекта и не доказывает, что именно этот helper выполняет прямую запись.
- Инструмент tools/ida_string_xref_audit.py расширен read-only frame-pacer trace: resolution по IDA-именам sub_1014921E4, трёх известных callers и helpers; входящие call xrefs; прямые callees; один уровень helper-функций от initializer/storage helper; BLR-контекст вокруг возможного vtable slot +0x90; data xrefs qword_10D21E050.
- Скрипт не зашивает абсолютные EAs и не меняет IDB/бинарник. Он использует существующий ~/SpTry2/reports/ и формирует IDA_FramePacer_AutoTrace_<timestamp>.txt. Hex-Rays нужен для псевдокода; если плагин недоступен, скрипт всё равно сохраняет xrefs и дизассемблирование.
- После сохранения отчёта IDAPython автоматически запускает существующий tools/send_ida_report.sh с точным путём отчёта. Sender проверяет, что отчёт — единственное локальное изменение, выполняет pull --rebase и tools/check.py, коммитит отчёт и сгенерированный INDEX.md (и BIG_FILES.md, если он изменён), push и проверяет SHA256/readback/clean tree. Для нового IDA_FramePacer_AutoTrace_ префикса sender расширен. Если sender отсутствует или не проходит проверку, полный отчёт остаётся в reports/ и печатается явный REPORT_TRANSFER_STATUS.
- Следующее действие после локального pull: в открытой базе SilverPalaceClient один раз выполнить File → Script file... для ~/SpTry2/tools/ida_string_xref_audit.py. Отчёт и попытка отправки будут выполнены самим скриптом. Сам скрипт здесь не запускался в IDA; runtime-результат и причина 60 FPS ещё не подтверждены.
- Не применять патч к rhi.SyncInterval, config byte или qword_10D21E050 до установления идентичности объекта. Runtime-проверка этой функции ещё не проводилась.


## IDA — confirmed iOS r.vsync / rhi.SyncInterval → CADisplayLink path (30.12.2026)

- Second read-only report: `reports/IDA_FramePacer_AutoTrace_20261230_220147_123980.txt`, 879,838 bytes, Git blob `c276e751614d1c87937c7ad48f411a1f262bdd2e`, sender commit `fa64cb89f2999f10b231772a221badc23ecd0f7d`. It scanned 298,081 strings / 387 matches, resolved 8/8 configured globals, found 28 global-data xrefs, 14 incoming function xrefs, resolved 21/21 requested frame-pacer symbols, traced 23 functions and 55 indirect calls. The report explicitly records `READ_ONLY=YES`.
- Exact CVar identity is now confirmed: `rhi.syncinterval` is resolved by guarded initializer `sub_109E74BBC` and its IConsoleVariable reference is stored in `qword_10D21E040`. Separate CVar `r.vsync` is resolved by `sub_109E74B64` and stored in `qword_10D21E030`. These are not the same global as setter-object storage `qword_10D21E050`.
- In `-[FIOSFramePacer signal:]`, if the value at `qword_10D21E030 + 4` (the `r.vsync` value) is at least 1, the code reads the current integer from `qword_10D21E040 + 4` (the `rhi.syncinterval` value; falls back to `dword_10D06B860` if no object). When it changes, it updates `dword_10D06B860`, obtains the base display rate from `UIScreen.maximumFramesPerSecond` when IOSRuntimeSettings `b` bit 0 is set or uses 60 otherwise, then calls `CADisplayLink.setPreferredFramesPerSecond(baseFPS / interval)`. It also stores that derived rate in `dword_10D5387B0`.
- `-[FIOSFramePacer run:]` creates a `CADisplayLink`. If `EnablePresentPacing` is false, its initial `preferredFramesPerSecond` is likewise set to `baseFPS / dword_10D06B860`; if `EnablePresentPacing` is true, the code passes 0. The display link is then added to the current run loop. Thus the client has a concrete iOS-side preferred-frame-rate limiter driven by `r.vsync` and `rhi.syncinterval`, independent of the `t.MaxFPS` registration.
- Crucial distinction: `sub_1014921E4` writes a formatted interval through vtable slot `+0x90` on `qword_10D21E050`. The real `rhi.syncinterval` lookup result is separately stored at `qword_10D21E040`. The trace has not yet proven that this object is the same CVar instance as `qword_10D21E040` or that its setter updates that CVar. Do not conflate these two objects.
- `sub_10149233C` is also the frame-pace getter: it reads the guarded object at `qword_10D21E060`, obtains its current value through virtual slot `+0xA8`, and returns `baseFPS / value`. It is called by `GameUserSettings::execGetFramePace`. The setter callers `sub_1014993B4` and `sub_101499460` pass parsed integers to `sub_1014921E4`; their callback linkage to the `r.SetFramePace` registration's stored object still needs to be recovered from its vtable/delegate data.
- Transfer incident: the child `send_ida_report.sh` did finish committing and pushing the report. GitHub branch readback confirms the full 879,838-byte report. The visible `REPORT_TRANSFER_STATUS=FAILED` was produced by the IDAPython wrapper's `subprocess.run(text=True)` attempting to decode the sender's Cyrillic stdout as ASCII after the child exited; it was not a Git/report upload failure. The wrapper is fixed below to decode UTF-8 with replacement and safely relay text to IDA's console.
- Next static pass: add xrefs for `qword_10D21E030`, `qword_10D21E040`, `qword_10D21E060`, `qword_10D331390`, `dword_10D06B860`, `dword_10D5387B0`, and the `r.SetFramePace` vtable; trace the two guarded CVar initializers and secondary `rhi.syncinterval` path; compare the vtable/setter object in `qword_10D21E050` with the real CVar reference at `qword_10D21E040`. No patch has been applied.

## IDA — перенос скриптов и Texture Streaming audit (31.12.2026)

- Рабочая ветка `stage5-fname-number-fix` объединена в `main` через PR #1; merge commit `d353cea9775aa6e6c983c0a6718150ad8fdb7b4f`. Пользователь синхронизировал Mac с `origin/main`: `LOCAL_SHA=REMOTE_SHA=d353cea9775aa6e6c983c0a6718150ad8fdb7b4f`; `tools/check.py` сообщил 221 файл и 0 отсутствующих ссылок; рабочая копия чистая.
- IDAPython-скрипты перенесены из `tools/` в `src/ida/`: `ida_string_xref_audit.py` и `ida_texture_pool_confirm.py`. `tools/send_ida_report.sh` остаётся служебным скриптом в `tools/`.
- Существующий `ida_string_xref_audit.py` расширен без создания второго параллельного string/xref scanner. Он отдельно считает точные совпадения для `r.Streaming.PoolSize`, `r.Streaming.MipBias`, `r.MipMapLODBias`, `r.Streaming.UsePerTextureBias`, `r.Streaming.FullyLoadUsedTextures`, `r.ScreenPercentage`, `r.MobileContentScaleFactor`, `r.DynamicRes.OperationMode`; ищет `TextureLODGroups`, `MaxLODSize`, `LODBias`, `MaxLODSizeMobile` и строки-кандидаты для streaming memory/stat paths. Для найденных строк сохраняются xrefs, контекст инструкций и доступный Hex-Rays pseudocode.
- В data-xref targets добавлены уже исследованные символы texture-pool path: `qword_10D53D6A8`, `dword_10D53D6B0`, `qword_10D473AB0`. Их разрешение выполняется по именам активной IDB; статические байты не выдаются за runtime values.
- Оба инструмента сохраняют отчёты в `reports/ida/`. Отправитель `tools/send_ida_report.sh` переведён на ветку `main`, поддерживает новые build-labelled имена отчётов в `reports/ida/` и оставляет совместимость с тремя историческими префиксами непосредственно в `reports/`.
- Ограничение: статический IDA-сканер не считывает текущие значения CVar, эффективные per-group DeviceProfile values или runtime used/required texture memory. Он ищет реализацию и xrefs; runtime counters и запись CVar не реализованы. Никаких CVar writes, game-thread callbacks или изменений 120 FPS в этих скриптах нет.
- Проверки до запуска в IDA: исходники проверены на согласованные пути и синтаксические изменения; требуется выполнить локальный `python3 tools/check.py`, Python syntax checks и `bash -n tools/send_ida_report.sh`. Сам аудит ещё не запускался в IDA 9.4; результаты строк/xrefs и фактические runtime значения пока не подтверждены.
- Следующий шаг: запустить `src/ida/ida_string_xref_audit.py` в открытой базе SilverPalaceClient и изучить полный отчёт из `reports/ida/`. После статического подтверждения адресов/offsets отдельно проектировать read-only runtime sampling; не добавлять CVar writes до доказательства точного объекта и game-thread context.


### IDA — Hex-Rays pseudocode без символьных лимитов (31.12.2026)

- Отчёт `reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_022030_925266.txt` сохранён на GitHub (2 455 516 байт, commit `cf8a4997f1f1a552d1e335c9c078c5baed130c1b`). Pseudocode целевой `sub_104722054` присутствует полностью: внутри его блока нет `[PSEUDOCODE_TRUNCATED]`.
- В 13 других блоках pseudocode этого же отчёта есть `[PSEUDOCODE_TRUNCATED]`. Причина — два ограничения в скрипте: `MAX_PSEUDOCODE_CHARS=14000` и `MAX_FRAME_TRACE_PSEUDOCODE_CHARS=36000`.
- Оба ограничения и обе операции обрезания удалены из `src/ida/ida_string_xref_audit.py`. В обоих путях вывода Hex-Rays результат теперь добавляется целиком через `add(str(pseudocode))`, без ограничения по числу символов.
- Исправленная версия ещё не запускалась в IDA. Существующий отчёт не переписывался и сохраняет исходные 13 маркеров усечения; повторный запуск нужен только для получения полного pseudocode остальных функций.

## IDA — открытый мир: ограничение наклона камеры (01.01.2027)

- Цель: установить, где в открытом мире ограничиваются pitch min/max камеры. Это отдельная задача от жестов камеры предпросмотра костюмов; preview-патч удалён из SpMap.
- **Идентичность бинарника закрыта:** пользователь ранее выполнил прямое byte-for-byte сравнение Mach-O клиентов 1.0.0.41 и 1.0.0.46 и подтвердил их полную идентичность. Следовательно, SDK Preview .41 описывает тот же Mach-O, что исследуется как .46. SHA256 executable .46: `978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b`.
- **Смещения полей подтверждены на .46 статическими reflected metadata.** SDK Preview `reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_174457_230202.hpp` объявляет `class PlayerCameraManager : public Actor` и поля `ViewPitchMin +0x3ACC`, `ViewPitchMax +0x3AD0` (в SDK они обозначены как `Offset_Internal candidate +0x44`). Отчёт 5 подтверждает формат metadata: encoded offset находится по адресу name-pointer slot +0x30.
- Прямое соответствие из отчёта 5: `ViewPitchMin` name slot `0x10B9F92A0` → qword `0x10B9F92D0 = 0x3ACC0001`; `ViewPitchMax` name slot `0x10B9F92D8` → qword `0x10B9F9308 = 0x3AD00001`. Соседние свойства по тому же правилу: `ViewYawMin=0x3AD4`, `ViewYawMax=0x3AD8`, `ViewRollMin=0x3ADC`. Это независимо подтверждает pitch offsets в бинарнике .46; статус `candidate` в SDK отражает ограничение exporter, а не различие версий.
- Источник: `reports/ida/unknown_CameraPitch_Audit_20270101_185004_275531.txt` (GitHub commit `b10ebf4adf5d7e65f4210a1f7fddb39173524fa8`). В нём 298265 strings, 184 camera strings, 243 string xrefs, 91 candidate functions, 16 traced functions, 6 helpers, 16 pseudocode; 8 metadata roots, 15 chain nodes, 16 incoming xrefs, 20 code functions, 17 forward metadata records.
- Exact code scan отчёта 5 не завершился: IDA перечислила 1,027,715 function starts, выбрала первые 200,000 и дошла до лимита 5,000,000 instructions после 95,342 функций. Exact hits — 0; scan/enumeration errors — 0; `TRUNCATED=True`, `GLOBAL_EXACT_OFFSET_SCAN_COMPLETE=False`. Это отрицательный результат только по обработанной части кода, не по всему `__text`.
- Пять nearby hits по `0x3AC8` — короткие функции, читающие/устанавливающие биты 16-битного слова; они не читают pitch floats и не являются найденными pitch accessors.
- `sub_10444256C` связан указателем с metadata `ASPPlayerCameraManager` и выполняет circular-angle clamp, читая/записывая double по `X1+8`. Прямые code callers не найдены; поле структуры и связь с pitch не установлены. Не считать его найденным open-world pitch clamp.
- `sub_1012BB680` содержит xrefs на `PlayerController.PlayerCameraManager`, `PlayerController.PlayerCameraManagerClass` и `PlayerController.AddPitchInput`, но эти участки строят reflection metadata names через `sub_100F84164` / `sub_1012E7324`; runtime acquisition path этим не подтверждён.
- В существующий read-only скрипт `src/ida/ida_string_xref_audit.py` внесено новое расширение: metadata offset reader выводит значение по `name slot +0x30` для Pitch/Yaw/Roll полей; exact-only search обходит decoded code heads сегмента `__text` по одному разу, без дублирования перекрывающихся function chunks, с лимитом 100,000,000 code instructions, progress и Esc cancellation. Итог различает полный отрицательный проход и усечённый.
- Эта последняя версия скрипта записана в `SpTry2/main` commit `dd3bc662abea25714f4ced8dcda27cf9d19bc45a`, но **ещё не запускалась в IDA**. Перед запуском нужна синхронизация локального `~/SpTry2`, синтаксическая проверка, затем повторный `File → Script file...`.
- Текущий вывод: **owner `PlayerCameraManager` и offsets `ViewPitchMin=+0x3ACC`, `ViewPitchMax=+0x3AD0` подтверждены статически**. Runtime manager instance, связь game-specific `SPPlayerCameraManager` с реальным игровым экземпляром, реальные callsites чтения полей и функция open-world clamp пока не найдены. Никаких memory writes или dylib patch пока не делать.
- Существующий инструмент и единственная IDA база сохраняются: `src/ida/ida_string_xref_audit.py`, `~/SilverPalace_IDA`. Все действия статические и read-only.

## IDA — быстрый статический camera-chain / GWorld check (01.01.2027)

- Добавлен отдельный скрипт `src/ida/ida_camera_pitch_chain_quick_check.py`. Запуск — в открытой IDA-базе через **File → Script file...**.
- Это узкий одноразовый проход: девять точных reflected property names, incoming xrefs, qword по `name-pointer slot +0x30`, сравнение encoded offset с известными SDK Preview значениями; отдельно перечисляются IDA names и literal strings, содержащие `GWorld`, а также символы GetWorld / GetGameInstance / GetPlayerCameraManager / GetViewRotation.
- Совпадения по `OwningGameInstance`, `LocalPlayers`, `PlayerController`, `PlayerCameraManager`, `CameraCachePrivate`, `POV`, `Rotation` остаются проверкой соответствия SDK Preview candidates. Одно совпадение offset не доказывает owner. Pitch min/max имеют отдельную текущую binary metadata опору, уже зафиксированную в предыдущем IDA report.
- Отдельный скрипт оправдан, потому что общий `ida_string_xref_audit.py` выполняет более широкий поиск функций, call tracing, helper tracing и optional decompilation; для проверки этих конкретных metadata records и GWorld names такой полный проход не нужен. Найденные в read-only `neznay` IDA probes решают другие задачи: фиксированный GUObjectArray/core inspection и специализированные FField registration/reflection traces.
- Скрипт не сканирует live memory, не подключается к процессу, не меняет IDB, имена, комментарии, типы или байты executable. Отсутствие символа/строки `GWorld` не доказывает отсутствие глобала; адрес GWorld и runtime object chain этот короткий проход сам по себе не подтверждает.
- Фактический запуск 01.01.2027 завершён на базе `SilverPalaceClient`: 9 target fields, 94 property xrefs, 11 совпадений ожидаемых metadata offsets. Найдены candidate records `OwningGameInstance +0x2B0`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `CameraCachePrivate +0x1EB0` и `Rotation +0x18`; owner для этих SDK candidates не установлен. `POV` string не найден. `ViewPitchMin +0x3ACC` / `ViewPitchMax +0x3AD0` подтверждены текущими metadata. `GWorld_GLOBAL_ADDRESS=NOT_RESOLVED_BY_NAME_SEARCH_ALONE`. Полный отчёт: `reports/ida/unknown_CameraPitch_Audit_20270101_191658_185568.txt`, commit `365054255702e419a669e66096560a8bf4db2a0b`.


## IDA — focused World / Camera acquisition trace (01.01.2027)

- Скрипт `src/ida/ida_camera_world_chain_trace.py` использует имена функций из активной IDB, без жёстко заданных EAs. Начальный запуск охватил семь функций; полный отчёт: `reports/ida/unknown_CameraPitch_Audit_20270101_192422_473547.txt`, commit `98520c7c28f9d3f29013889593c600f64d95b589`.
- Второй запуск того же скрипта завершён 01.01.2027; отчёт `reports/ida/unknown_CameraPitch_Audit_20270101_193524_680602.txt`, commit `fda002db6b0dfa2da31d8f403cfd36e850d9fce6`. `GameplayStatics_GetPlayerController_Lookup` добавлен восьмым target и разобран; отчёт содержит 8 функций, 67 direct code targets и 10 static data-reference targets.
- **Подтверждённое использование `World.OwningGameInstance +0x2B0`:** `GameplayStatics::execGetGameInstance` (`0x103FA4C0C`) вызывает `GetWorld_FromContextObject` и при ненулевом World читает qword по `World + 688 (0x2B0)` в результат GameInstance.
- **Подтверждённое использование `PlayerController.PlayerCameraManager +0x348`:** `GameplayStatics_GetPlayerCameraManager_Reflected` (`0x103FA5C44`) вызывает `GameplayStatics_GetPlayerController_Lookup(World, PlayerIndex)`; при ненулевом результате читает qword по `PlayerController + 840 (0x348)` и возвращает его как PlayerCameraManager.
- `GetWorld_FromContextObject` (`0x1047A5700`) получает World через виртуальный вызов по vtable offset `+0x190` у переданного context UObject (`BLR X8`). Это подтверждает путь при наличии подходящего живого context object, но не даёт сам context object и не находит глобал `GWorld`.
- `HYP_EngineWorldContextLookup` (`0x1047876E8`) не является resolver-ом текущего World: функция выделяет блок `0x2C8`, добавляет его в массив Engine по `a1+0xFD0` и увеличивает счётчик по `a1+0xFD8`. Её назначение в этом проходе уточнено как создание/регистрация `FWorldContext`.
- Декомпиляция `GameplayStatics_GetPlayerController_Lookup` закрыла путь от World до PlayerController: `World +0x2B0` → GameInstance; `GameInstance +0x38` → data массива LocalPlayers, `+0x40` → Num; каждый элемент LocalPlayer читается через `LocalPlayer +0x30` → PlayerController. Это уже подтверждено фактическими чтениями в коде, а не только совпадением SDK offsets.
- SDK Preview .41 связывает `PlayerCameraManager.CameraCachePrivate +0x1EB0` → `CameraCacheEntry.POV +0x10` → `MinimalViewInfo.Rotation +0x18` → `Rotator.Pitch +0x0` (`double`). Расчётный current-pitch адрес — `PlayerCameraManager +0x1ED8`; это пока layout-кандидат, не подтверждённый прямым current-build code access. `ViewPitchMin +0x3ACC` и `ViewPitchMax +0x3AD0` по-прежнему подтверждены current-build metadata как поля `PlayerCameraManager`.
- Третий запуск 01.01.2027 завершён; полный отчёт `reports/ida/unknown_CameraPitch_Audit_20270101_203918_710178.txt`, commit `282d492e579e4a67787d3743cf12a7abb40f5199`. В отчёте 12 resolved functions, 85 direct code targets, 24 static data-reference targets; `STATIC_IDB_ANALYSIS_ONLY=YES`.
- `HYP_EngineWorldContextLookup` выделяет record размером `0x2C8`, добавляет указатель в TArray-подобный массив Engine: data `Engine+0xFD0`, Num `+0xFD8`, Max `+0xFDC`. Это подтверждает расположение заголовка массива world-context records, но пока не поле `UWorld*` внутри записи.
- `qword_10D57B620` в `__common` передаётся первым аргументом в `GetWorld_FromContextObject`; его применение согласуется с глобальным указателем на Engine / ролью `GEngine`, но само имя глобала и его инициализирующая запись ещё не подтверждены. В IDB нет его статического значения.
- Для `qword_10D57B620` найдено 2 987 входящих xrefs, для `byte_10D5244C8` — 57 676. Скрипт вывел только первые 192 xrefs на каждый слот; оставшиеся 2 795 и 57 484 соответственно не выведены. Owner counts из этого отчёта относятся только к выборке.
- Оба глобала находятся в `__common`; `STATIC_IDB_BYTE=0xFF` для `byte_10D5244C8` — fill byte IDA, а не runtime-значение. Этот байт проверяется перед вызовом thunk `sub_1012DCEBC`, но его назначение пока неизвестно.
- Уточнена семантика helpers: `HYP_Resolve_ContextObject_FromHandle` проверяет UObject handle/registry и ищет outer класса `Engine.Level`; это не подтверждённый resolver FWorldContext. `HYP_WorldContext_FromOwner` проверяет handle по `owner+0xB0`, затем прямой указатель `owner+0x20` с class check `Engine.World`, но тип входного owner и связь с элементами массива Engine ещё не установлены.
- `PlayerCameraManager_ExecGetViewRotation` содержит альтернативное чтение через `PlayerCameraManager+0x1B0` → вложенный pointer `+0x340` → данные `+0xDE0/+0xDF0`. Владельцы промежуточных полей не подтверждены. SDK camera-cache путь к `Pitch` по `+0x1ED8` также остаётся layout-кандидатом, не доказанным прямым current-build code access.
- Следующий IDA проход расширяет тот же скрипт до UEngine callers `sub_1047A5838`, `sub_1047A5A98`, `sub_1047A5BA4`, `sub_1047A6064`, а также `HYP_FindOuterObjectByClass` и `Engine_World_StaticClass`. Цель — связать выделенную context record с текущим UWorld. После этого отдельно подтвердить CameraCachePrivate/POV/Rotation, прежде чем добавлять чтение pitch в V4.4.
- Все выполненные проходы остаются статическими и read-only: без изменений IDB/executable/game memory, attach к процессу и live-memory reads.


## Open-world camera pitch — direct GEngine route (01.01.2027)

- По указанию пользователя acquisition path заменён на прямую цепочку: `GEngine → GameViewport → GameInstance → LocalPlayers (+0x38) → PlayerController (+0x30) → PlayerCameraManager (+0x348)`. WorldContexts и разрешение UWorld исключены из дальнейшего анализа.
- Существующий `src/ida/ida_camera_world_chain_trace.py` переделан под этот маршрут; новый файл-дубликат не создавался. Проход проверяет encoded reflected offsets по правилу `name-pointer slot +0x30`, отдельно выводит все записи `GameViewport` и сопоставляет `GameInstance` с SDK Preview .41 candidate `+0x78). Известные offsets LocalPlayers +0x38, PlayerController +0x30, PlayerCameraManager +0x348, ViewPitchMin +0x3ACC и ViewPitchMax +0x3AD0 включены для cross-check.
- В SDK Preview .41 найдено: `GameViewportClient.GameInstance +0x78`, `GameInstance.LocalPlayers +0x38`. Первое пока candidate, до совпадения с current-build reflected metadata не использовать как подтверждённое runtime offset. `UEngine.GameViewport` offset пока не установлен.
- `qword_10D57B620` остаётся кандидатом на GEngine. Предыдущий IDA report насчитал 2 987 входящих xrefs, но подробно вывел только 192; новый проход дополнительно покажет типы всех xrefs и контексты owner-функций. Identity этого глобала ещё не повышать до подтверждённой.
- Пользовательский execution contract для следующего runtime probe: FIOSAsyncTask block, который исполняется из `MainAppThread`, считать Game Thread. Будущий probe — строго read-only, с частотой 1 Hz; логировать указатели всей цепочки и `ViewPitchMin` / `ViewPitchMax`, проверяя каждый указатель на null. Текущий pitch необязателен. Никаких записей в игровую память.
- Следующий шаг: запустить существующий IDA script через **File → Script file...**. После подтверждения `GameViewport` / `GameInstance` offsets и кандидата GEngine добавить runtime sampler в SpMap V4.4; до этого непроверенные offsets в dylib не вставлять.


## Open-world camera pitch — resolve duplicate GameViewport records (01.01.2027)

- Первый прямой IDA-проход опубликован: `reports/ida/unknown_CameraPitch_Audit_20270101_205659_906707.txt`. Подтверждены текущими metadata `GameInstance +0x78`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, `ViewPitchMax +0x3AD0`.
- Для exact property-name `GameViewport` найдены две metadata-записи: `+0x200` и `+0xAB0`. Их owning UClass пока не определён; ни одно значение ещё не объявляется смещением `GEngine.GameViewport`.
- `qword_10D57B620` имеет 2 987 входящих xrefs; типы из IDA: `0x1:1312`, `0x2:3`, `0x3:1672`. В первом проходе выборка 192 xrefs была отсортирована от младших адресов и не покрывала равномерно весь image. Поэтому глобал остаётся кандидатом GEngine, пока не проверены все три type-2 write references и обращения в коде инициализации/жизненного цикла GEngine.
- Существующий `src/ida/ida_camera_world_chain_trace.py` дополнен проверкой owner links двух GameViewport metadata records, телами и callers восьми связанных descriptor functions, равномерной выборкой xrefs по всему диапазону и xrefs строк `Create GEngine`, `GEngine->Init`, `GEngine->Start`. Новый скрипт/путь не создавался.
- FIOSAsyncTask блок из `MainAppThread` пользователь разрешил считать Game Thread. Частота будущего read-only sampler — 1 Hz. Логировать указатели цепочки и pitch min/max с null checks; current pitch необязателен. До разрешения двух GameViewport records sampler в V4.4 не добавлять, чтобы не зашить непроверенный offset.

## Direct GEngine identity and GameViewport offset cross-check (01.01.2027)

- Новый полный отчёт: `reports/ida/unknown_CameraPitch_Audit_20270101_210323_582300.txt`, 329 638 байт, Git blob `d35a899f5e028aad0d16f11d28782c2dd80884d4`, архивирован в commit `3003cdc287eeece1460839df8b745164d12a4cb5`. `AUDIT_STATUS=COMPLETE`; IDB/executable/game memory не изменялись, process attach и live-memory reads не выполнялись.
- **Идентичность `qword_10D57B620` как `GEngine` теперь подтверждена статически.** В `sub_104A36CC0` engine startup path создаёт объект класса `/Script/Engine.Engine` с именем `GameEngine` через `HYP_UObject_ConstructFromInitializationParams`, записывает указатель в `qword_10D57B620`, затем вызывает на нём `ParseCommandline` и virtual `Init`. В `sub_1047A1328` глобал обнуляется в teardown path. Содержимое storage в `__common` по-прежнему не читается из IDB; подтверждена логика записи/использования, а не статическое значение.
- Все остальные нужные смещения подтверждены текущими reflected metadata по правилу `name-pointer slot +0x30`: `GameInstance +0x78`, `LocalPlayers +0x38`, `PlayerController +0x30`, `PlayerCameraManager +0x348`, `ViewPitchMin +0x3ACC`, `ViewPitchMax +0x3AD0`.
- Для имени `GameViewport` остаются две записи: `+0x200` (name slot `0x10B918130`) и `+0xAB0` (name slot `0x10B91B738`). Общий getter `sub_103FC02C4` разрешает тип поля `Engine.GameViewportClient` для обеих записей, но не определяет owning UClass.
- Найдено дополнительное прямое use-site evidence для `+0xAB0`: `sub_106896F04` и `sub_1068D0E48` загружают `GEngine` из `qword_10D57B620`, затем читают указатель по `GEngine +0xAB0` и проверяют его на null. Это сильно поддерживает соответствие записи `GameViewport +0xAB0` полю на объекте GEngine, но назначение потребителей и owner metadata ещё требуют совместной проверки; до неё offset не зашивать в dylib.
- Тот же отчёт содержит ещё один участок `sub_104A3773C`, где читается `[object +0xAB0]`; происхождение этого object pointer нужно подтвердить по полному телу функции. Для записи `+0x200` важны функции `sub_1039749C4` и `sub_1039757DC`, на которые ссылается связанная static table.
- Существующий `src/ida/ida_camera_world_chain_trace.py` расширен этими пятью IDA function targets и уточнёнными описаниями getter-функций. Следующий запуск в той же открытой базе должен сопоставить use-sites `GEngine+0xAB0` с семантикой объекта и дополнительно разобрать descriptor table для `+0x200`; новый скрипт не создаётся.
- Runtime sampler в SpMap V4.4 пока не добавляется: сначала требуется однозначно закрыть `GEngine.GameViewport` и подтвердить, что загруженный объект — именно нужный `UGameViewportClient`. После этого sampler останется read-only, с частотой 1 Hz, null-check каждого звена и логированием pointer chain, `ViewPitchMin` и `ViewPitchMax`; current pitch optional.

## Direct GEngine → GameViewport field confirmed (01.01.2027)

- Новый полный отчёт: `reports/ida/unknown_CameraPitch_Audit_20270101_211055_421828.txt`, 386 292 bytes, Git blob `d8d6194f454b070a83fd9ab0c2c46d77d4a32557`; опубликован sender-ом в commit `97fd2ded2d54a63b41aee83bdce4a986effe4bc6`. `AUDIT_STATUS=COMPLETE`, все 13 целевых функций разрешены. Статический IDA-only проход: без IDB/executable/game-memory writes, process attach и live-memory reads.
- **`GEngine` confirmed:** `qword_10D57B620` receives the object returned by `HYP_UObject_ConstructFromInitializationParams` after creation of `/Script/Engine.Engine` / `GameEngine` in `sub_104A36CC0`; the same startup routine calls `GEngine->ParseCommandline()` and `GEngine->Init`. Teardown routine `sub_1047A1328` clears the global.
- **`GEngine.GameViewport +0xAB0` confirmed by combined metadata and code use:** current-build reflected record `GameViewport` at name slot `0x10B91B738` encodes `+0xAB0`; its shared type getter `sub_103FC02C4` resolves `Engine.GameViewportClient`. `SPFunctionLibrary::execGetViewportSize` calls `sub_106896F04`, which loads `qword_10D57B620`, reads `[GEngine+0xAB0]`, null-checks it and passes the object to `sub_103FC6730` to obtain viewport dimensions. Separately `FEngineLoop::Tick` (`sub_104A3773C`) also loads the same global and reads `[GEngine+0xAB0]` before using the object's virtual method at vtable slot `+0x190`. A further consumer `sub_1068D0E48` also fetches the same member.
- The second same-name reflected record `GameViewport +0x200` (name slot `0x10B918130`) belongs to a different descriptor set and is not the `GEngine.GameViewport` member used by the direct code paths. Its adjacent `sub_103975418` is a lazy getter for another global; the static-table functions do not override the direct `GEngine+0xAB0` evidence.
- **Complete static acquisition offsets:** `GEngine.GameViewport +0xAB0`; `GameViewportClient.GameInstance +0x78`; `GameInstance.LocalPlayers +0x38`; `LocalPlayer.PlayerController +0x30`; `PlayerController.PlayerCameraManager +0x348`; `PlayerCameraManager.ViewPitchMin +0x3ACC`; `ViewPitchMax +0x3AD0`. The current pitch/cache path remains optional and is not included in the sampler.
- The direct route requested by the user is now statically resolved. Next implementation target is the existing SpMap V4.4 UIKit source: a strictly read-only sampler at 1 Hz scheduled via the existing FIOSAsyncTask callback drained from `MainAppThread` (user-designated Game Thread), logging every pointer in the chain, null-checking each step, then logging `ViewPitchMin` / `ViewPitchMax`. No writes to game memory.

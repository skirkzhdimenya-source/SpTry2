# Графическая конфигурация Silver Palace — DeviceProfile, Scalability и Texture Streaming

Дата фиксации: 2026-12-31. Текущая пользовательская версия игры: 1.0.0.46. Здесь собраны только графические настройки и связанные с ними данные.

## Идентичность исполняемого образа .46

Пользователь выполнил dwarfdump --uuid для установленного SilverPalaceClient:

    UUID: 149022EB-5FDB-350F-8818-F8AB7AE9DAA0 (arm64)

Этот UUID совпадает с UUID в прежнем crash log. Это сильное подтверждение того, что основной Mach-O сохранил тот же build identity; прежние IDA preferred VAs и статические выводы по этому образу можно продолжать использовать. Runtime-адреса по-прежнему требуют учёта ASLR/image slide. Совпадение UUID не означает совпадения игровых ресурсов: они обновляются отдельно.

## Подтверждённая последовательность инициализации в Mach-O

В IDA-функции sub_104A3ADC8 в блоке системных настроек и CVar initialization зафиксирована последовательность:

1. InitScalabilitySystem → sub_10455499C.
2. InitializeCVarsForActiveDeviceProfile → sub_103EE6A58(0, 0, 0).
3. Scalability::LoadState → sub_1045575AC.
4. LoadConsoleVariablesFromINI → sub_1010E1650.

Источник: [IDA report, startup sequence](https://github.com/skirkzhdimenya-source/SpTry2/blob/main/reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L44592-L44645).

Это подтверждает, что клиент на старте инициализирует систему Scalability, затем применяет CVars активного DeviceProfile, загружает состояние групп Scalability и читает console variables из INI. Само наличие этих вызовов не показывает, какой профиль выбран сейчас и какие итоговые значения применились.

## Scalability CVars и INI

### Уровни групп

IDA-регистрации показывают для явно распознанных group CVars sg.AntiAliasingQuality, sg.GlobalIlluminationQuality и sg.ReflectionQuality описание уровней:

- 0 — Low;
- 1 — Medium;
- 2 — High;
- 3 — Epic;
- 4 — Cinematic;
- регистрационный default — 3 (Epic).

Отдельные описания указывают, что для sg.ViewDistanceQuality, sg.AntiAliasingQuality, sg.ShadowQuality, sg.GlobalIlluminationQuality, sg.RayTracingQuality и sg.ReflectionQuality предусмотрено пять quality levels (0..4). Это число доступных уровней, а не доказательство текущего выбранного уровня. Регистрационный default также нельзя автоматически считать runtime value после применения DeviceProfile и INI.

В том же блоке найдено описание отдельного scalar quality state с диапазоном 10..100 и default 100, однако имя этого регистрационного ключа в данном pseudocode представлено как generic string "s"; не приписывать его без дополнительных xrefs к sg.ResolutionQuality или другому конкретному CVar.

Источник: [IDA report, Scalability registrations](https://github.com/skirkzhdimenya-source/SpTry2/blob/main/reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72143-L72265) и [quality-level registrations](https://github.com/skirkzhdimenya-source/SpTry2/blob/main/reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72421-L72505).

### sg.UseScalabilityIniWithoutBase

CVar sg.UseScalabilityIniWithoutBase зарегистрирована с default 1:

- 0 — использовать объединённый Scalability.ini;
- 1 — применять platform-specific Scalability.ini layers без BaseScalability.ini.

В бинарнике также присутствуют диагностические строки о ситуации, когда эта опция включена, но platform Scalability.ini layers отсутствуют, и BaseScalability fallback выключен. Есть и сообщение о ненайденной секции в доступных platform layers с тем же пояснением.

Это потенциально важная точка проверки: если нужные platform layers не поставляются или не находятся в .46, настройки из базового файла не обязательно будут применены. Однако наличие строк в бинарнике не доказывает, что такая ошибка произошла в текущем запуске. Фактическое значение этой CVar и доступность слоёв ещё нужно получить из runtime/config.

Источник: [IDA report, sg.UseScalabilityIniWithoutBase](https://github.com/skirkzhdimenya-source/SpTry2/blob/main/reports/ida/unknown_FPS_TextureStreaming_Audit_20261231_030034_386358.txt#L72401-L72410).

### Хранение ScalabilityGroups

В бинарнике обнаружены функции, работающие с секцией ScalabilityGroups:

- sub_10455625C записывает настройки групп в конфигурацию;
- sub_1045575AC читает и загружает сохранённое состояние.

В числе явно подтверждённых ключей записи — sg.AntiAliasingQuality, sg.GlobalIlluminationQuality, sg.ReflectionQuality. Это отдельный механизм хранения настроек пользователя/состояния Scalability; его нельзя смешивать с defaults при регистрации CVar.

## DeviceProfile: что подтверждено и что неизвестно

В Mach-O есть следующие элементы DeviceProfile implementation:

- строковые/конфигурационные секции DeviceProfiles и Scalability;
- обращение к BaseProfileName;
- обработка DeviceProfileNameAndVideoMemory;
- обработка DeviceProfileNameAndTypes;
- строка модуля IOSDeviceProfileSelector.

Функция sub_103EE6A58 явно вызывается на startup под именем InitializeCVarsForActiveDeviceProfile. Другие связанные функции из IDA-трассировки: sub_103EE5974, sub_103EE331C, sub_103EE6D70, sub_103EE7A4C.

**Не установлено:** фактическое имя активного DeviceProfile в текущем PlayCover запуске, итоговые применённые DeviceProfile CVar values, а также конкретный источник выбранного профиля. Наличие IOSDeviceProfileSelector в бинарнике само по себе не доказывает, какой профиль выбрался.

## Таблица C_GraphicsSetting — исторические данные, не доказанная связь с runtime

В read-only источнике neznay сохранён бинарный protobuf-файл:

[C_GraphicsSetting source](https://github.com/skirkzhdimenya-source/neznay/blob/main/archive/evidence/probe_bundles/safe_type_reference_probe_20261226201642/Matches/SilverPalace_Content_TableData_Binary_Client_c_graphicssetting.data.data)

Git blob: a17e64eafa2b55928ba759395a064c07e79d4cb8. В разобранном наборе было 137 строк Plat=IOS. Распределение поля Level:

| Level | Число записей |
|---:|---:|
| 1 — максимальная детализация по описанию схемы | 0 |
| 2 | 45 |
| 3 | 12 |
| 4 | 4 |
| 5 — минимальная детализация по описанию схемы | 76 |

Среди полей таблицы: ID, GPU, DeviceModel, LevelSetting, DefaultLevel, MappingLevel, Plat, EnableRT, Level, DeviceProcessedName.

Точный номер версии игры, из которой получен этот снимок, в текущей записи не установлен. Поэтому это исторический источник, а не подтверждённая таблица .46.

В соответствующем IDA string/xref scan не найдено прямых совпадений строк C_GraphicsSetting, DeviceProcessedName, LevelSetting, MappingLevel, EnableRT в исполняемом Mach-O. Это ограниченный отрицательный результат: таблица может загружаться через generic table/protobuf path без прямых строковых ссылок. Связь этой таблицы с активным DeviceProfile или runtime graphics settings пока не доказана.

## Runtime cross-reference для .46

Графические runtime значения, снятые при запуске V4.4 на клиенте .46, сохранены отдельно в SpMap:

- [V4.4 graphics runtime report](https://github.com/skirkzhdimenya-source/SpMap/blob/main/reports/V4_4_Graphics_Runtime_1.0.0.46_20261231.md);
- [raw runtime log, commit a772ca31a80046639bd75ee2d054e506a652498d](https://github.com/skirkzhdimenya-source/SpMap/blob/a772ca31a80046639bd75ee2d054e506a652498d/logs/runtime/SilverPalace_BigMap_20261231_101308_89942.log).

Тот runtime capture прочитал r.ScreenPercentage=100, r.Streaming.MipBias=0, r.MipMapLODBias=0, r.Streaming.UsePerTextureBias=1, r.Streaming.FullyLoadUsedTextures=0, r.Streaming.LimitPoolSizeToVRAM=1. При этом getter r.Streaming.PoolSize возвращал 200, хотя отдельный pool global после примерно 30 секунд показывал 3072 MiB. Полные измерения, расхождение Set/getter и ограничения интерпретации описаны в SpMap report.

В этом runtime capture **не снимались** sg.* values, фактическое значение sg.UseScalabilityIniWithoutBase и имя активного DeviceProfile. Следовательно, текущий уровень теней, постобработки, дальности прорисовки и прочих Scalability groups по имеющимся значениям ещё не установлен.

## Итог и незакрытые вопросы

Подтверждено:

1. Основной Mach-O .46 имеет тот же UUID, что и предыдущий crash log.
2. Startup path включает инициализацию активного DeviceProfile, Scalability state и INI CVar load.
3. В бинарнике есть DeviceProfile/Scalability implementation и регистрация нескольких графических групп.
4. В отдельном историческом C_GraphicsSetting protobuf присутствуют 137 iOS rows с приведённым распределением Level.
5. Runtime .46 значения r.* и pool global зафиксированы в связанном SpMap отчёте.

Не установлено:

- активное имя DeviceProfile;
- фактические runtime values всех sg.* CVar;
- применённые platform Scalability.ini layers и фактическое значение sg.UseScalabilityIniWithoutBase;
- runtime linkage таблицы C_GraphicsSetting с выбором DeviceProfile;
- фактический used/required texture memory и реальная загрузка GPU.

Не считать регистрационные defaults текущими настройками игры. Для завершения исследования нужны read-only runtime samples эффективных Scalability/DeviceProfile values и проверка реально доступных .46 platform config layers.

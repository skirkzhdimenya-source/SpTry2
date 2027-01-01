# Ashley (CharacterID 1501): два существующих костюма и путь экипировки

Дата исследования: 2027-01-01

## Вывод

В имеющемся P_CharacterSkinTable для CharacterID=1501 присутствуют две отдельные одежды: **Magic Night / «Магическая ночь»** и **New Assistant / «Новая помощница»**. Это две записи существующего персонажа с разными PawnSkinID, item IDs и asset tokens. Новые модели создавать не требуется.

Самый узкий первый вариант модификации — локально разрешить владение только этими двумя SkinID, оставив оригинальные Request_ChangeSkin, сетевой запрос и response handler неизменными. Это только эксперимент: сервер может отклонить закрытый skin, и такой UI bypass сам по себе не доказывает успешную экипировку.

## Источник и декодирование

- Source: `game-data/items-rewards/p_characterskintable.data`
- Git blob SHA1: `e7f7a3206d10f712aaf9397459be82c9648f78b5`
- Размер: 3136 bytes
- SHA256: `24dc25673578ac815199d7025eb30af129d31064174d96a10b9a0505bc37fe6d`
- Embedded proto2 schema: P_CharacterSkinTable (18 полей) + repeated array wrapper.
- Декодировано 24/24 записей; неизвестных полей и parse errors — 0.
- Full JSON: `game-data/items-rewards/p_characterskintable.json`. Length-delimited asset fields сохранены как UTF-8 и base64 wire bytes.
- Container/virtual path происхождение отсутствует в текущем tracked source. Нельзя утверждать, что этот snapshot точно относится к загруженным ресурсам клиента 1.0.0.46.

## Две записи CharacterID=1501

| Поле | Magic Night | New Assistant |
|---|---:|---:|
| Skin ID | 101501001 | 101501002 |
| PawnSkinID | 1501001 | 1501002 |
| SkinName | 1631501001 | 1631501004 |
| SkinDesc | 1600004179 | 1631501005 |
| UnlockItemID | 22315011 | 22315012 |
| UnlockGainItems | 22210028 | 22210049 |
| SkinDisplayIcon | `T_SkinDisplayIcon_15011_skin_1` | `T_SkinDisplayIcon_15011_skin_2` |
| CardIcon | `T_Character_Bust_15011_skin_1` | `T_Character_Bust_15011_skin_2` |
| UnlockIllustration | `T_CharacterPortrait_15011_skin_1` | `T_CharacterPortrait_15011_skin_2` |
| UnlockPerformance | true | false |
| UnlockMovie | `GaCha_Ashley` | отсутствует |
| Order | 1 | 2 |

Для базового образа того же персонажа есть отдельная строка: ID=101501000, CharacterID=1501, PawnSkinID=999, SkinName=1601501002.

## Дополнительное подтверждение из таблиц

- `c_itemuitable.json`: item 22315011 с именем 1631501001 и bust icon `T_Character_Bust_15011_skin_1`; item 22315012 с именем 1631501004 и bust icon `T_Character_Bust_15011_skin_2`. Reward item IDs из skin table — 22210028 и 22210049; их item icons отдельно помечены skin_1/skin_2.
- `c_zh.json`: 1631501001 = «魔法一夜»; 1631501004 = «新任助手»; 1631501005 — описание заплатанной юбки и старой накидки; 1600004179 — описание Magic Night и специальных эффектов.

## Штатный UI и locked state

- `c_UMG_CharacterSkin_Main.decompiled.lua:120–127`: `GetSkinIDList()` вызывает `GetCharacterSkinIDList(inst_id)` без `unlocked_only=true`.
- `s_PlayerDetailData_CharacterData.decompiled.lua:2688–2728`: по умолчанию формирует и unlocked, и locked списки. Значит, записи уже появляются в wheel view; добавлять строки или переделывать UI-list не требуется.
- `IsSkinUnlocked()` в PDD 2661–2663 возвращает true для default skin или для ID в `_unlocked_skin_id_map`. `SM_Common_PlayerDetailData:IsCharacterSkinUnlocked`, строки 728–730 в `SM_Common_PlayerDetailData.decompiled.lua`, только делегирует этот вызов в CharacterDataSystem.
- Два UI callsite находятся в `c_UMG_CharacterSkin_Main`: `UpdateSelectAndMask` (строка 163) и `UpdateSkinChange` (около строки 338). Они используют `PlayerDetailDataModule:IsCharacterSkinUnlocked` только для отображения owned/locked и состояния кнопки.
- **Рекомендуемая точка локального UI allowlist:** только две owner-проверки в `c_UMG_CharacterSkin_Main` для SkinID `101501001` и `101501002`. Не менять глобальный `_unlocked_skin_id_map` и PDD `IsSkinUnlocked`: `GetCharacterSkinIDList` использует `IsSkinUnlocked` для разделения unlocked/locked списка, а глобальный override может затронуть прочие игровые экраны/системы. Это открывает штатный UI для проверки запроса, но не делает серверный unlock.
- Widget 160–209 рисует owner/locked overlays; widget 308–352 задаёт state index для текущего, unlocked и locked outfit.
- Widget 408–412 вызывает штатный `Request_CharacterChangeSkin` для выбранного SkinID.

## Запрос и применение

- PDD `Request_ChangeSkin`, 430–507: public SkinID переводится через `_ToProtocolSkinID`, затем отправляется `CS_CHARACTER_CHANGE_SKIN_REQ` с `inst_id`, protocol `skin_id` и `action_id`.
- PDD `_Response_ChangeSkin`, 508–529: только `result==0` обновляет `character_data.skin_id`, вызывает `_RefreshCharacterAssembleSkinID` и broadcast изменения. При ошибке идёт штатная обработка protocol error.
- PDD `GetCharacterPawnSkinID`, 2540–2547: SkinID сопоставляется с PawnSkinID из P_CharacterSkinTable.
- PDD `_RefreshCharacterAssembleSkinID`, 997–1009 → RoleManager / CharacterOperator `SetCharacterAssembleSkinID`, 2109–2116 → native `RoleManager:SetAssembleSkinID(PawnID,SkinID)`.
- Есть и другие функции `ApplyCharacterSkin` → `ApplyHeroSkin` и `SetActiveSkinIndex` → `SetAssembleSkinIndex`, но тождество их аргументов с PawnSkinID не доказано; подставлять эти числа в них без отдельной проверки нельзя.

## План минимального эксперимента

1. Точечно добавить локальный allowlist для SkinID 101501001 и 101501002 в проверку владения; не делать глобальный bypass.
2. Оставить штатные `Request_ChangeSkin`, network request и response handler. Ничего не писать в account inventory и не подделывать server unlock / response.
3. Логировать inst_id, public SkinID, protocol SkinID и server result. Успех фиксировать только при `result==0`, изменившемся current SkinID и видимой смене модели.
4. Если сервер отклоняет skin, не скрывать отказ. Отдельно проверить visual-only маршрут через `SetCharacterAssembleSkinID`; он может применяться локально и быть сброшен обновлением команды/персонажа.

## Различия поведения

Неофициальные справочники подтверждают привязку Character 1501 к Cinderella/Ashley и перечисляют те же две одежды: [Ashley / Cinderella](https://silverpalacegame.wiki/characters/ashley/). Второй источник указывает, что New Assistant предназначена для exploration и возвращает базовый образ в бою; Magic Night имеет специальные combat/transform/idle effects: [outfit guide](https://silvernia.dev/zh-tw/guides/after-story/). Это внешнее описание поведения, не доказательство серверной доступности на .46.

Поэтому New Assistant не следует принудительно удерживать в боевом состоянии. Два outfit должны тестироваться как отдельные штатные варианты.

## Что ещё не проверено

- Не установлен фактический server ownership validation для этих SkinID.
- Не проверялась экипировка в клиенте и ответ CS_CHARACTER_CHANGE_SKIN_RSP.
- Не подтверждено, что текущий сохранённый table/script snapshot точно соответствует загруженным ресурсам 1.0.0.46; отдельного core .46 нет.
- Lua/C++ patch и runtime test ещё не выполнены.

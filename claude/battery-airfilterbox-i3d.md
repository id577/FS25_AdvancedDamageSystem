# Аккумулятор и воздушный фильтр: предметы, pack-i3d, состояние детали

Проект: FS25_AdvancedDamageSystem (ADS). Моды-предметы: `objects/battery/battery.xml`
и `objects/airFilterBox/airFilterBox.xml`, тип `adsConsumablePack`
(`scripts/items/ADS_ConsumablePack.lua`).

## Предмет и конфигурации

На каждую деталь один store item с тремя конфигурациями:

| Конфигурация | Смысл | Маппинг |
| --- | --- | --- |
| `design` | типоразмер: 1=S, 2=M, 3=L | `ADS_Canisters.GRADE_BY_DESIGN_CONFIG` |
| `design2` | качество: 1=LIZARD, 2=ORIGINAL, 3=PREMIUM | `ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG` |
| `multipleItemPurchaseAmount` | количество; имя конфигурации = количество | `getAmount` (1..12) |

`ADS_ConsumablePack.getSelection(vehicle)` -> `gradeIndex, quality, amount`:
грейд и качество берутся только из конфигураций и на детали не хранятся.
Цену считает `ADS_Maintenance.getGradedConsumablePrice(targetId, grade, quality) x amount`
(ADS_Canisters), статическая цена в XML — запасной вариант.

- `amount == 1` — одиночная деталь, её можно взять в руку (G) через механизм канистры:
  ADS_Canisters паркует предмет и выдаёт прокси `objects/<part>/<part>Hand.xml`
  (`ADS_ConsumablePack.getHandToolFilename`, грейд и этикетка — `applyHandVisuals`).
- `amount > 1` — паллета (EUR) со стопкой; отдельного состояния по слотам нет,
  на паллете лежат только новые детали.

## Визуал (`<part>_pack.i3d`)

i3d держит все типоразмеры, слоты и этикетки; спека показывает только настроенные:
`grade(name,mass,single,singleLabels,singleCollision,stack)` + `slot(node,labels,collision)`,
общие узлы `palletNode` / `palletCollision` / `stacksNode`. Этикетки —
`..._label_<lizard|original|premium>` под `*_labels`, включается только совпавшая
(`setLabels`). Коллайдеры включаются через ADS_OilBarrels, масса компонента =
масса детали x min(amount, слотов) + 20 кг на паллету (`applyConfiguration`).

## Состояние детали (этап 1)

Одиночная деталь несёт своё состояние в `spec.state`; типоразмер и качество туда
не пишутся. Поля по видам детали (`STATE_FIELDS` в ADS_ConsumablePack, порядок
фиксированный — это порядок savegame/стрима):

- аккумулятор (`targetId = "battery"`): `health` (0..1, состояние), `soc` (0..1, заряд);
- фильтр (`targetId = "airFilter"`): `clogging` (0..1, загрязнение).

Значения новой детали из магазина: `health = 1`, `clogging = 0`,
`soc = ADS_Electrical.DEFAULTS.BATTERY_SOC` (единый источник, отдельной
константы нет). Старые сохранения без атрибутов получают эти же дефолты.

Жизненный цикл поля:

- дефолт в `onLoad(savegame)`;
- savegame: ключ `("vehicles.vehicle(?).%s.adsConsumablePack"):format(g_currentModName)`,
  атрибуты `#health`, `#soc`, `#clogging` (пишутся только поля своего вида);
  `saveToXMLFile` / чтение в `onLoad` из `savegame.key .. "." .. SAVE_KEY`;
- `onWriteStream` / `onReadStream` — безусловно, по `getStateFields` (float32);
- `onWriteUpdateStream` / `onReadUpdateStream` — bool dirty flag (`spec.dirtyFlag`)
  и затем состояние; направление только сервер -> клиент.

Публичный API (меняет только сервер):

- `ADS_ConsumablePack.getPartState(vehicle)` -> `{ targetId, grade ("S"/"M"/"L"),
  quality, health, soc, clogging }` (неприменимые поля вида — nil);
- `ADS_ConsumablePack.setPartState(vehicle, state)` — клампит 0..1 по полям вида,
  поднимает dirty flag; вызов с клиента отклоняется.

## Показ игроку

`ADS_ConsumablePack.getInfoLines(vehicle)` — единый источник строк
(`{ {title, value}, ... }`) для одиночной детали: размер, качество, у АКБ
заряд и состояние, у фильтра загрязнение (в процентах, округление).

- инфо-блок при взгляде на деталь: перегрузка `showInfo` (добавляет строки после
  базовых), паллета строк не показывает;
- HUD прокси в руке: `adsCanisterHandTool:onDraw`, ветка `canPour == false`
  печатает те же строки; канистра (`canPour == true`) работает как раньше.

## Установка и снятие детали (этап 2, ADS_Consumables)

Единое место правил и переноса состояния между деталью и техникой —
`ADS_Consumables` (без дублирования в GUI и событиях):

- `M.PART_BLOCK_REASONS` + `M.getPartBlockTextKey(reason)` — коды отказа и их
  l10n-ключи: `NOT_APPLICABLE` (техника не использует такую деталь),
  `WRONG_GRADE` (типоразмер детали != типоразмер техники,
  `ADS_VehicleProfile.getConsumableGrade`, сравнение регистронезависимое),
  `ENGINE_RUNNING`, `IGNITION_ON` (motorState != OFF), `NO_PERMISSION`
  (`accessHandler:canPlayerAccess`);
- `M.getPartInstallBlockReason(vehicle, key, partState)` -> код или nil — одни
  и те же правила для клиента (показ причины) и сервера (валидация);
- `M.extractPartState(vehicle, key)` -> `{ grade, quality, health, soc,
  clogging }` — снимок установленной детали: grade = грейд техники (другой
  установить нельзя), quality = `state.tier`, значения — из
  `consumables.battery/airFilter`; soc = `spec.batterySoc` до обнуления.
  Без установленной детали — nil;
- `M.installPart(vehicle, key, partState)` — сервер: базовая запись через
  существующий `replaceConsumable` (tier, installed, lastReplacementDate/Hours),
  затем перенесённые health/clogging; у АКБ заряд — `ADS_Electrical.rechargeBattery(vehicle, soc)`
  (soc и chargeAh = soc x эффективная ёмкость: `batteryCapacityAh x tier
  CAPACITY_MULTIPLIER x BATTERY_USABLE_CAPACITY_FACTOR x health x (2 - health)`,
  формула осталась в rechargeBattery), у фильтра — общий пересчёт
  `updateEngineAirSupplyLevel`. Старая деталь просто теряется. Dirty —
  существующий путь: `M.raiseDirty` (consumables) + `ADS_Electrical.markDirty`;
- `M.removePartToState(vehicle, key)` — сервер: снимок + существующий
  `dismantleConsumable` (installed = false, заряд -> 0, пересчёт подачи
  воздуха), возвращает снятую деталь.

`updateEngineAirSupplyLevel(spec)` — общая формула подачи воздуха
(`1 - max(clogging установленного фильтра, airIntakeClogging)`); ей переведены
dismantle, install и тик `updateAirSupplyState`. Известные оставшиеся дубликаты:
дебаг-команда `ADS_ConsoleCommands.lua` (~строка 585) и legacy-fallback в
`ADS_Consumables.loadState` (производная для старых сейвов) — не тронуты.

`ADS_Electrical.rechargeBattery(vehicle, batterySoc)` расширена необязательным
зарядом: без аргумента — полный заряд (прежнее поведение, вызовы из
replaceConsumable/restoreBattery не менялись).

## Установка детали из руки (этап 3)

ЛКМ (`InputAction.ACTIVATE_HANDTOOL`) с несомой деталью (прокси,
`spec.canPour == false`) = «Установить» (`ads_part_install_action`):

- `ADS_CanisterHandTool`: действие регистрируется вместо pour-действия;
  активность обновляет `updateInstallAction` (раз в 200 мс, raycast
  `ADS_Canisters.findInstallTarget` — цель под прицелом, к которой деталь
  применима); `onInstallAction` зовёт `ADS_Canisters.requestInstall`;
- `ADS_Canisters.requestInstall` (клиент): `getPartInstallBlockReason` ->
  отказ показывается через FEEDBACK-блок (`INSTALL_BLOCK_BASE + reason`,
  тексты из `ADS_Consumables.getPartBlockTextKey`); занятый слот
  (`isConsumableInstalled`) открывает `YesNoDialog.show`
  «Заменить %s? Старый будет уничтожен.» (имя детали из существующих
  `ads_ws_consumable_*`), пустой слот ставит сразу;
- событие `ADS_CanisterEvent.INSTALL_REQUEST` (payload: handTool, vehicle;
  `ACTION_NUM_BITS = 3` вмещает 6 действий, значения 1..6): игрок берётся из
  `mission.connectionsToPlayer[connection]`; `FEEDBACK_NUM_BITS` поднят до 5 —
  коды причин до 16;
- `ADS_Canisters.installServer` (сервер) повторяет все проверки: прокси держит
  этот игрок, `canPlayerAccess(vehicle, player)`, дистанция (как у заливки),
  `getPartInstallBlockReason`; затем `ADS_Consumables.installPart(vehicle, key,
  ADS_ConsumablePack.getPartState(detail))`, запаркованная деталь удаляется
  (`detail:delete()`), прокси завершается без возврата (`finishProxy`),
  владельцу уходит FEEDBACK (успех или причина), журнал получает запись
  «замена» без заказа (`addEntryToMaintenanceLog`, цена 0, + `LogEntrySync`),
  окна осмотра/мастерской обновляются (`ADS_ConsumableActionEvent.refreshDialogs`,
  теперь общий экспорт события).

l10n этапа 3: `ads_part_install_action`, `ads_part_install_confirm_title`,
`ads_part_install_confirm_message`, `ads_part_install_success`,
`ads_part_install_failed` — во всех 15 файлах (ru/uk/de/pl переведены).

## Отзыв к этапу 3 (2026-09-27)

- **Игрок в серверных вызовах.** API переноса (`getPartInstallBlockReason`,
  `installPart`, `removePartToState` — ADS_Consumables) принимает необязательного
  игрока и проверяет доступ как `canPlayerAccess(vehicle, player)`
  (`canPlayerWorkOn`); серверные события обязаны передавать отправителя запроса,
  иначе проверка пропустится. `ADS_Canisters.installServer` передаёт игрока из
  `mission.connectionsToPlayer` в `installPart(vehicle, key, partState, player)`;
  отдельная проверка доступа в installServer снята — правило `NO_PERMISSION`
  теперь покрывает её в одном месте. Будущие события замены/демонтажа обязаны
  делать так же.
- **Физика коллизий предмета.** `ADS_ConsumablePack.setCollisions` через
  ADS_OilBarrels зовёт `setIsCompoundChild` на уже созданном физическом теле —
  поведение движка непредсказуемо, требуется проверка в игре (взять/поставить
  деталь, паллета, сохранение).
- **Сообщения при взятии в руку.** Отказы для деталей больше не говорят о
  канистре: `FEEDBACK.PART_UNAVAILABLE` / `PART_HANDS_FULL` с текстами
  `ads_part_unavailable` / `ads_part_hands_full` (15 файлов, ru/uk/de/pl
  переведены); канстер-отказы используют прежние тексты.

## l10n

Ключи `ads_part_info_size`, `ads_part_info_quality`, `ads_part_info_charge`,
`ads_part_info_condition`, `ads_part_info_clogging` и ключи отказов установки
`ads_part_install_not_applicable`, `ads_part_install_wrong_grade`,
`ads_part_install_engine_running`, `ads_part_install_ignition_on`,
`ads_part_install_no_permission` — во всех 15 файлах `translations/`.
Переведены ru/uk/de/pl, в остальных английский текст; значение качества
берётся из существующих `ads_ws_quality_*`.

## Проверки (2026-09-27, этап 1)

- синтаксис Lua обоих изменённых файлов (luaparse 5.3) и XML well-formed
  (15 переводов + battery.xml/airFilterBox.xml/modDesc.xml);
- round trip в харнессе (`node tmp/lua-check/run-lua.js`, fengari): дефолты,
  `getPartState`/`setPartState` (клампинг, отказ клиента, dirty flag), сейв/лод
  (включая старый сейв без атрибутов), симметрия стримов (порядок float32/bool,
  пустой update без dirty), строки info/HUD для обоих видов деталей и паллеты,
  неизменность строки HUD канистры;
- существующий набор `tests/` прогнан: все зелёные, кроме
  `ADS_WorkshopNotificationEventTest` — до правки и без отношения к ней
  (глобальный `unpack` из Lua 5.1 в `ADS_VehicleChangeStatusEvent.lua:111`
  отсутствует в хосте fengari 5.3; в игре есть).

## Проверки (2026-09-27, этап 2)

- синтаксис Lua (ADS_Consumables, ADS_Electrical, тест), XML well-formed
  15 переводов, CRLF модульных файлов сохранён;
- юнит-тест `tests/ADS_PartInstallTest.lua`: снимки обоих видов деталей
  (и nil без установленной детали), все коды отказа и их тексты + приоритет
  правил, установка АКБ (теряющая старую деталь, перенос health/tier/дат,
  chargeAh = soc x эффективная ёмкость по формуле rechargeBattery, оба dirty
  флага), отказ без изменений, установка фильтра (clogging и пересчёт подачи
  воздуха), снятие обоих видов (снимок до обнуления заряда, пустой слот,
  повторное снятие = nil), обратная совместимость `rechargeBattery(vehicle)`;
- весь набор `tests/` прогнан целиком — зелёный (кроме упомянутого выше
  fengari-ограничения);
- sync-симметрия: перенос идёт только через существующие синхронизируемые
  поля (`consumables.*.installed/tier/health/clogging`,
  `spec.engineAirSupplyLevel`, `spec.batterySoc/batteryChargeAh`) и
  существующие dirty-пути (`M.raiseDirty`, `ADS_Electrical.markDirty`) —
  stream read/write модулей не менялись.

## Проверки (2026-09-27, этап 3)

- синтаксис Lua (событие, ADS_Canisters, ADS_CanisterHandTool,
  ADS_ConsumableActionEvent), XML well-formed 15 переводов, окончания строк
  сохранены (CRLF модулей, LF переводов);
- smoke установки (`node tmp/lua-check/run-lua.js`, fengari, удален после
  прогона): пустой слот ставит без диалога, занятый слот открывает YesNoDialog
  с именем детали (отказ — ничего не ставит, подтверждение — ставит), отказ
  правил показывает причину и не шлёт запрос; серверная последовательность
  (правила -> installPart(с переносом состояния) -> удаление детали -> конец
  прокси -> журнал + sync -> refreshDialogs -> FEEDBACK успех), отказ по грейду
  до мутации, работающий двигатель, дистанция, чужой игрок, нет доступа;
  коды причин помещаются в 5 бит FEEDBACK (..16);
- симметрия события: INSTALL_REQUEST пишет/читает (handTool, vehicle) в одном
  порядке, одна константа бит; весь набор `tests/` зелёный (кроме известных
  fengari-ограничений);
- игровые сценарии SP/MP (клиент ставит, второй игрок видит новое состояние
  через существующие dirty-пути ADS_Consumables/ADS_Electrical) в игре НЕ
  запускались — статические проверки и smoke; требуется игровой прогон.

## Проверки (2026-09-27, отзыв к этапу 3)

- smoke передачи игрока (fengari, удален после прогона): installServer
  передаёт отправителя запроса в `ADS_Consumables.installPart`, причина отказа
  от installPart показывается как block-код, деталь-отказы берут свои тексты
  (PART_UNAVAILABLE/PART_HANDS_FULL), канстер-отказы — прежние;
- синтаксис Lua, XML well-formed 15 переводов, CRLF модуля сохранён; весь
  набор `tests/` зелёный (кроме известного fengari-`unpack` в
  ADS_WorkshopNotificationEventTest).

## Известные ограничения / риски

- Сетевой протокол предмета расширен (состояние в stream) — клиенты со старой
  версией мода несовместимы с сервером новой (для внутренних тестов это норма).
- Сейвы, сделанные этой версией, читаются старой без ошибок (новые узлы
  игнорируются), состояние детали при этом теряется.
- Правило `NO_PERMISSION` использует `accessHandler:canPlayerAccess(vehicle)`
  без игрока (единая сигнатура правил) — на выделенном сервере проверка слабее,
  чем с конкретным игроком; если понадобится строгость, правило получит
  необязательного игрока.

## Следующие этапы

Интеграция переноса с UI и событиями (вызов `installPart`/`removePartToState`
из действия установки/демонтажа, показ причин через `getPartBlockTextKey`),
спавн предмета-детали со снятым состоянием при демонтаже и список доступных
деталей для установки.

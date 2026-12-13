# WORLD_ARCHITECTURE — Архитектура Universe «Рождественская Империя Сладостей»

**Версия 1.1 · 2026-12-11 · Этап 4**

Документ этапа 4. Отвечает на 8 вопросов: схема Universe, таблица Places, схема телепортации,
схема профиля, синхронизация событий, восстановление после сбоя, план карты, список расширений.

Детали в отдельных документах: [TELEPORT_FLOW.md](TELEPORT_FLOW.md) ·
[PROFILE_SCHEMA.md](PROFILE_SCHEMA.md) · [GLOBAL_EVENTS.md](GLOBAL_EVENTS.md) ·
[REGION_DESIGN.md](REGION_DESIGN.md) · [SECURITY_RULES.md](SECURITY_RULES.md) ·
[TEST_PLAN.md](TEST_PLAN.md) · [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md)

---

## 1. Архитектурная схема Universe

```
                       ОДИН Roblox Universe
                                │
        ┌───────────────────────┴─────────────────────────┐
        │                LobbyPlace                       │
        │  загрузка · выбор региона · статус телепорта    │
        │  RegionService · ProfileService · начало сессии │
        └───────────────────────┬─────────────────────────┘
                                │ TeleportService (server-side)
   ┌──────────┬──────────┬──────┴─────┬──────────┬──────────┬──────────┐
   │          │          │            │          │          │          │
 OldSnow   Caramel   Gingerbread  SugarDocks  Thousand   IcyGlaze  NewYear
 Fall      Market    Boulevard               Firs       Palace    Capital
 (регион 1) (2)       (3)          (4)        (5)        (6)       (7)
   │          │          │            │          │          │          │
   └──────────┴──────────┴────────────┴──────────┴──────────┴──────────┘
                                │
                         EventPlace (сезон/фестиваль, reserved)
```

Слои ответственности:

| Слой | Что делает | Где живёт |
|---|---|---|
| Конфигурация | PlaceId, требования, названия, темы, события | `ReplicatedStorage.Shared.Config` |
| Контракты | типы, схемы профиля, валидация | `ReplicatedStorage.Shared.World*` |
| Профиль | загрузка/сохранение/сессионная блокировка | `ServerScriptService.ServerWorld.ProfileService` |
| Переход | проверка прав, PendingTravel, телепорт | `...TeleportService`, `...RegionService` |
| События | сигнал + постоянное состояние | `...GlobalEventService` + `EventConfig` |
| Реестр | heartbeat серверов, TTL | `...ServerRegistryService` |
| Безопасность | rate limit, валидация, аудит операций | `...SecurityService` |
| Карта | процедурная рождественская среда региона | `...MapBuilder` |

Каждый сервер региона отвечает **только** за локальные NPC, клиентов, продажи, производство, декор,
задания, локальные события. Общие данные — только через DataStore / MemoryStore / MessagingService.

---

## 2. Таблица Places

| # | RegionId | Place (библиотека) | Русское название | Ранг | Портал-станция | Контент | Назначение |
|---|---|---|---|---|---|---|---|
| 0 | `Lobby` | `LobbyPlace` | Рождественский Вокзал | — | — | **Ready** | хаб, выбор региона, статус |
| 1 | `OldSnowfall` | `OldSnowfallPlace` | Старый Снегопад | 1 | Станция северных саней | **Ready** | старт: тележка, печь, склад |
| 2 | `CaramelMarket` | `CaramelMarketPlace` | Карамельная Ярмарка | 2 | Пряничные ворота | Stub | ярмарка, конкуренты |
| 3 | `GingerbreadBoulevard` | `GingerbreadBoulevardPlace` | Бульвар Пряничных Фонарей | 4 | Арка фонарей | Stub | кафе, VIP, офис бренда |
| 4 | `NorthernSugarDocks` | `NorthernSugarDocksPlace` | Северные Сахарные Доки | 7 | Ж/д терминал | Stub | фабрики, склады |
| 5 | `ThousandFirs` | `ThousandFirsPlace` | Площадь Тысячи Ёлок | 9 | Ледяная арка площади | Stub | фестиваль, массовые заказы |
| 6 | `IcyGlazePalace` | `IcyGlazePalacePlace` | Дворец Ледяной Глазури | 12 | Стеклянный мост | Planned | лаборатория, элита |
| 7 | `NewYearCapital` | `NewYearCapitalPlace` | Новогодняя Столица | 15 | Золотые двери | Planned | HQ, биржа, финальная фабрика |
| — | `Event` | `EventPlace` | Фестивальная Площадка | — | (EventServer) | Planned | сезонные события |

`ContentStatus`: **Ready** — карта в финальном качестве; **Stub** — визуальная
заглушка; **Planned** — только запись в конфиге.

**PlaceId на этапе 4 — заглушки.** В `RegionConfig` у каждого региона `PlaceId = 0`
(комментарий `TODO(PlaceId)`). `RegionConfig.IsPlaceConfigured(regionId)` возвращает
`false`, поэтому `RegionAccess.Check` отвечает `PlaceNotConfigured` и телепорт
физически не начинается. UI показывает «Регион готовится».

---

## 3. Схема телепортации

### 3.1 Последовательность (успешный путь)

```
Клиент                    Сервер A (текущий)                    Сервер B (принимающий)
  │  RequestRegionInfo          │                                        │
  │────────────────────────────>│ (RegionService: ранг, доступ)          │
  │<──── список регионов ───────│                                        │
  │  RequestTeleport(regionId)  │                                        │
  │────────────────────────────>│ 1. rate limit (SecurityService)        │
  │                             │ 2. проверка regionId ∈ WorldConfig     │
  │                             │ 3. проверка IsPlayable (PlaceId ≠ 0)   │
  │                             │ 4. проверка прав по профилю            │
  │                             │ 5. PendingTravel = {id, from, to, at}  │
  │                             │ 6. SAVE профиля (await)                │
  │                             │ 7. TeleportService:TeleportAsync       │
  │<─── TeleportStatus: Traveling                                        │
  │                                                    ────────────────> │ TeleportData (недоверенный)
  │                                                                      │ 8. загрузка профиля
  │                                                                      │ 9. повторная проверка прав
  │                                                                      │10. PendingTravel закрывается
  │                                                                      │11. спавн по SpawnName
```

### 3.2 PendingTravel (в профиле, раздел `Session`)

```lua
Session = {
    LastPlaceId       = 0,
    LastRegionId      = "OldSnowfall",
    PendingTravel     = nil,          -- или таблица ниже
}

PendingTravel = {
    Id          = "travel_<guid>",    -- уникален: защита от двойной награды
    FromRegion  = "OldSnowfall",
    ToRegion    = "CaramelMarket",
    RequestedAt = 1735689600,         -- os.time()
    ExpiresAt   = 1735689700,         -- +100 c
    Status      = "Pending",          -- Pending | Arrived | Failed | Expired | Aborted
}
```

Правила:

1. `PendingTravel` пишется **до** телепорта, после успешного сохранения профиля.
2. Принимающий сервер закрывает его статусом `Arrived` и записывает `CurrentRegionId`.
3. Награды за переход привязаны к `PendingTravel.Id`; повторная выдача невозможна, потому что
   статус уже `Arrived`/`Expired` (проверка и запись атомарны внутри `UpdateAsync`).
4. `TeleportData` содержит только `{ regionId, travelId, spawnName }` — исключительно для мгновенного
   показа загрузочного экрана. Все права перепроверяются по профилю.

### 3.3 Серверные режимы

| Режим | Как получить | Где используется |
|---|---|---|
| Public | обычный запуск Place | все регионы |
| Reserved | `TeleportService:ReserveServer(placeId)` | группа друзей, сюжет, фестиваль |
| Event | reserved + `EventPlace` | сезонные соревнования |
| Private | приватный сервер Roblox | владелец, если включено |

Наш сервис поддерживает `TravelToRegion(player, regionId, opts)` и
`TravelPartyToRegion(players, regionId, opts)`. Для группы: сначала `ReserveServer`, затем
один `TeleportAsync` со всем списком — все попадают в один JobId.

**Anti-farm:** новый сервер создаётся только под reserved/event. Обычные регионы — публичные
серверы с ограничением игроков (`WorldConfig.Server.MaxPlayers`), не «сервер на игрока».

---

## 4. Схема хранения профиля

### 4.1 Источник истины

DataStore `GoldenWinter_v1`, ключ `User_{UserId}` (RTBF-совместимый шаблон).
Один профиль на игрока, общий для всех Places.

```lua
Profile = {
    SchemaVersion = 1,
    Currencies   = { Coins = 0, PremiumCurrency = 0, EventCurrency = 0 },
    Progression  = { Rank = 1, XP = 0, Reputation = 0, HolidayFame = 0 },
    World        = {
        CurrentRegionId  = "OldSnowfall",
        UnlockedRegions  = { OldSnowfall = true },
        CompletedQuests  = {},
        ActiveQuests     = {},
        StoryChapter     = 1,
    },
    Recipes      = { Unlocked = {}, Levels = {} },
    Inventory    = { Ingredients = {}, Products = {}, GiftBoxes = {} },
    Businesses   = {},
    Staff        = {},
    Achievements = {},
    Statistics   = { ProductsSold = 0, ProductsCreated = 0, MoneyEarned = 0, CustomersServed = 0 },
    Session      = { LastPlaceId = 0, LastRegionId = "OldSnowfall", PendingTravel = nil },
    Settings     = { MusicEnabled = true, EffectsEnabled = true, ReducedParticles = false },
}
```

### 4.2 Жизненный цикл

```
PlayerAdded ──> SessionLock (DataStore, ключ Lock_User_{UserId}, TTL 60 c)
                      │ занят чужим сервером и не истёк → ожидание/кик с понятным текстом
                      ▼
                 UpdateAsync(User_{UserId})  ──> миграция схемы (SchemaVersion)
                      │
                      ▼
                 Профиль в памяти + репликация безопасного среза клиенту
                      │
        ┌─────────────┼──────────────┬────────────────┐
        ▼             ▼              ▼                ▼
   автосейв 45 c   перед телепортом  PlayerRemoving   BindToClose
        └─────────────┴──────┬───────┴────────────────┘
                             ▼
             UpdateAsync (атомарно, с аудитом операций)
                             ▼
                 SessionLockReleased
```

Совместимость со старой версией: существующий `Server.Profile` уже использует ключ
`User_{UserId}` и `UpdateAsync`. Новый `ServerWorld.ProfileService` расширяет ту же запись
полем `SchemaVersion` и разделом `World`, мигрируя старое плоское содержимое
(`money`, `fame`, `district`, …) внутрь новой схемы. Старые поля не удаляются — они остаются
источником для геймплея этапа 5, пока идёт перенос.

### 4.3 Правила

- Все изменения — на сервере, внутри `ProfileService:Update(player, fn)`.
- Клиент получает только read-only срез (`Currencies`, `Progression`, `World.UnlockedRegions`).
- Логирование всех денежных и наградных операций (`SecurityService:Audit`).
- `BindToClose` + `PlayerRemoving` + автосейв + блокировка сессии + повторные попытки сохранения.

---

## 5. Схема синхронизации глобальных событий

```
Планировщик/центральный сервер
      │ 1. генерирует EventId (eventId + scheduledAt)
      ▼
DataStore (постоянный источник): EventState_v1
      │ 2. записывает активное состояние (State = "Active")
      ▼
MessagingService: ChristmasEmpire_GlobalEvent_v1  ── только сигнал {EventId}
      │
      ├──> Сервер A: получил сигнал → читает EventState_v1 → локальные эффекты
      ├──> Сервер B: получил сигнал → читает EventState_v1 → локальные эффекты
      └──> Сервер C: пропустил сигнал → периодический опрос (30 c) находит активное событие
                                │
                                ▼
                   По завершении: State = "Completed" + список выданных EventId
```

Правила:

1. MessagingService **никогда** не хранит деньги, инвентарь, награды.
2. Потеря сигнала не критична: `GlobalEventService` сам опрашивает постоянное состояние.
3. Награда привязана к `EventId`; повторная выдача блокируется проверкой
   `Profile.World.CompletedQuests["event_" .. EventId]`.
4. Топики: `ChristmasEmpire_GlobalEvent_v1`, `ChristmasEmpire_Announcements_v1`,
   `ChristmasEmpire_ServerStatus_v1`, `ChristmasEmpire_SeasonState_v1`.
5. Подписка на топик — через `pcall`: MessagingService недоступен в Studio без публикации.

---

## 6. Схема восстановления после ошибки

| Сбой | Обнаружение | Действие сервера | Что видит игрок |
|---|---|---|---|
| Телепорт не удался (`TeleportInitFailed`) | событие TeleportService | профиль уже сохранён; `PendingTravel.Status = Failed`; попытка возврата в `LastRegionId`/Lobby; повтор только с новым `travelId` | «Не удалось отправить сани. Возвращаем вас» |
| Игрок вышел во время телепорта | `PlayerRemoving` | профиль сохраняется с `PendingTravel = nil`, `Status = Aborted` | — |
| Сервер закрылся (`BindToClose`) | сигнал завершения | финальное сохранение всех загруженных профилей, снятие lock | Новый сервер подхватывает профиль |
| Задержка сохранения / DataStore упал | pcall-ошибка | до 3 ретраев с backoff (1/2/4 c); при провале — отказ от телепорта (не теряем данные) | «Магазин ещё закрывает кассу…» |
| Повторный вход со старым lock | TTL истёк | lock перезаписывается, профиль перечитывается | обычная загрузка |
| Попытка войти в закрытый регион | клиентский запрос | отказ `Denied`, причина и требования | «Нужен ранг 7 и открытый предыдущий регион» |
| Двойная награда за событие/переход | `PendingTravel.Id` / `EventId` | награда уже отмечена → выдаётся один раз | без изменений |
| Профиль повреждён (не таблица) | миграция | создаётся дефолтный профиль, повреждённые данные уходят в `CorruptedBackup` | «Профиль восстановлен» |

Инварианты безопасности:

- **Валюта не теряется**: сохранение происходит до телепорта; при любом сбое валютные поля не сбрасываются.
- **Профиль не повреждается**: только `UpdateAsync` с миграцией и валидацией типов.
- **Возврат**: при неудаче — `LastRegionId` (если играбелен), иначе Lobby.
- **Повторный телепорт**: требует нового `travelId`; награда за первый `travelId` не дублируется.

---

## 7. План создания карты

### 7.0 Фактическое состояние (этап 4)

| RegionId | Файл карты | Состав |
|---|---|---|
| `Lobby` | `Map/LobbyMap.luau` | вокзал: ёлка, табло рейсов, часы, карта Сахарии, витрины, стойка, 7 станций |
| `OldSnowfall` | `Map/OldSnowfallMap.luau` | 8 домов, рынок (2 палатки), печь+стол, склад, доска заданий, станция саней, 10 зон, снегопад |
| остальные | `Map/StubMap.luau` | площадка темы, леса, табличка «в разработке», станция в лобби |

Общие примитивы: `Map/MapKit.luau`, постройки: `Map/MapStructures.luau`,
выбор и Streaming: `Map/MapLoader.luau`.

### 7.1 Единая структура каждого Place

```
Workspace
├── Map
│   ├── Terrain            (плоскость + сугробы, снег)
│   ├── Buildings          (дома, лавки, фабрики по теме региона)
│   ├── Roads              (улицы, мосты, рельсы)
│   ├── Decorations        (ёлки, гирлянды, фонари, подарки, венки, дым)
│   ├── InteractiveZones   (торговая, производственная, задания, событийная)
│   ├── Portals            (станции саней/арки/терминалы; атрибуты DestinationRegionId …)
│   ├── SpawnPoints        (MainSpawn, AfterTeleport, SafeZone)
│   ├── NPCPoints          (точки спавна NPC, лимит на сервер)
│   ├── CustomerPoints     (точки клиентов)
│   └── EventAreas         (площадки фестивалей)
├── Runtime
│   ├── NPCs               (создаются сервером по лимиту)
│   ├── Customers
│   ├── Production
│   └── TemporaryObjects
└── CameraMarkers          (кинематографичные ракурсы для меню/порталов)
```

Обязательные зоны региона: главный SpawnPoint, зона после телепорта, безопасная зона,
центральная площадь, магазин, производство, склад, доска заданий, портал, зона NPC,
зона клиентов, зона будущего расширения, скрытые декоративные места, визуальные ориентиры.

### 7.2 Как строится

- Контент описывается данными (`RegionConfig`): тема, размер карты, положение и тип порталов,
  количество зданий/ёлок/фонарей, лимит NPC, требования.
- `MapBuilder.BuildRegion(regionId)` создаёт **только** объекты своего региона.
- Всё, что нужно найти из кода, помечается тегом `CollectionService` **и** атрибутами;
  поиск объектов — по тегам, а не по `FindFirstChild` по именам.
- Декоративные детали объединяются в `Model` (для SLIM/LOD), статичные — `Anchored`.
- Частицы ограничены: не более `NPCBudget` NPC, `MaxParticles` эмиттеров на регион.

### 7.3 Атрибуты портала

| Атрибут | Тип | Смысл |
|---|---|---|
| `DestinationRegionId` | string | куда ведёт |
| `DestinationPlaceId` | number | id Place (сервер берёт из WorldConfig) |
| `RequiredRank` | number | минимальный ранг |
| `RequiredReputation` | number | минимальная репутация |
| `RequiredQuest` | string | обязательный квест |
| `IsUnlocked` | boolean | вычисляется сервером |
| `PortalType` | string | `SleighStation` / `IceArch` / `HolidayGate` / `RailTerminal` / `SkyDome` / `GoldenDoor` |
| `SpawnName` | string | в какой SpawnPoint появиться |

`DestinationPlaceId` и `IsUnlocked` клиент только читает; сервер всегда берёт значение
из `WorldConfig` по `DestinationRegionId`.

### 7.4 Оптимизация

- `Workspace.StreamingEnabled = true`, `StreamingMinRadius`, `StreamingTargetRadius` из `WorldConfig.Streaming`.
- Дальние объекты — `LevelOfDetail` (SLIM, если доступно), только целыми `Model`.
- Невидимые collision-прокси вместо сложной геометрии стен/заборов.
- Заранее подготовленные точки спавна вместо поиска позиций на лету.
- Минимум постоянных циклов: heartbeat 20 c, опрос событий 30 c, автосейв 45 c.
- NPC разделены: декоративные / интерактивные / клиенты / сюжетные / временные.

---

## 8. Список будущих расширений

1. **Этап 5 — RegionRuntime**: перенос геймплея (`Gameplay`) в региональные рантаймы с локальными
   клиентами, продажами и производственными объектами.
2. Производство и конвейеры (`ProductionTemplates` в `ServerStorage`), расстановка оборудования.
3. Реальные PlaceId, публикация всех Places, миграция игроков по `CurrentRegionId`.
4. Групповые поездки (`ReserveServer`) и «друзья в одном регионе» через `ServerRegistryService`.
5. Полноценные глобальные события (`EventConfig` → планировщик → награды с `EventId`).
6. Leaderboards (OrderedDataStore): капитал, репутация, бренд.
7. Сезонные EventPlace-активности и конкурсы кондитеров.
8. UI: кинематографичный выбор региона с ар-деко-анимацией, карта Universe.
9. Аудио: праздничный эмбиент по регионам, звон колокольчиков, щелчки продаж (Audio API).
10. Античит: Server Authority для движения, проверка скорости и телепортов.
11. Локализация: ru/en для всех `DisplayName` и текстов UI.
12. Аналитика: воронка регионов, длительность сессии по регионам.

---

## 9. Соответствие кода и документа

| Документ | Реализация |
|---|---|
| `RegionConfig` / `WorldConfig` | `src/shared/Config/` |
| проверка доступа (§3) | `Shared/Utilities/RegionAccess.luau`, `Services/RegionService.luau` |
| переход (§3–§4) | `Services/TeleportService.luau`, `Handlers/TravelHandler.luau` |
| профиль (§4) | `Services/ProfileService.luau`, `Shared/Utilities/ProfileSchema.luau` |
| события (§5) | `Services/GlobalEventService.luau`, `Config/EventConfig.luau` |
| карта (§7) | `ServerWorld/Map/*` |
| реестр серверов | `Services/ServerRegistryService.luau` |
| безопасность | `Services/SecurityService.luau`, `SECURITY_RULES.md` |
| восстановление (§6) | `TELEPORT_FLOW.md` §5, `TEST_PLAN.md` |

### Известные ограничения этапа 4

- Все `PlaceId = 0`: реальный межплейсный переход не выполняется.
- В Studio без публикации DataStore, MemoryStore и MessagingService недоступны:
  профиль живёт в памяти, реестр серверов пуст, событие хранится локально.
- `StreamingEnabled` задаётся свойствами Place; сервер только проверяет и
  предупреждает, если он выключен.
- Проверка доступности сервера всегда `true` (`ServerUnavailable` не срабатывает).
- Reserved Server выключен (`ShouldReserveServer = false`).

### Инструменты проверки

- `python tools/check_luau.py src` — баланс блоков, скобок, строк, дубли `return`.
- `rojo build -o build/Stage4.rbxlx` — проверка структуры проекта.
- Studio Output — реальные ошибки загрузки модулей и рантайма.

# CHANGELOG

Все заметные изменения проекта. Формат: версия · дата · что сделано.

---

## v0.5.0 — 2026-12-11 — Этапы 5–6: производство и поставки

### Добавлено

**Производство (этап 5)**
- `Shared/Config/ProductConfig.luau` — 6 категорий, **28 товаров** с полным
  набором полей: ингредиенты, время, цена, редкость, уровень рецепта,
  оборудование, шанс особого качества, визуальный эффект, репутация,
  улучшаемость. Плюс 5 градаций качества и хелперы `Cost`, `FinalPrice`,
  `Profit`, `ByCategory`.
- `Shared/Config/EquipmentConfig.luau` — 4 станка (печь тележки → фабричная
  линия), скорость, качество, слоты, доступные категории.
- `ServerWorld/Services/ProductionService.luau` — проверка требований,
  списание ресурсов в момент старта, серверное определение качества,
  сбор готового, улучшение рецептов (1–5), слоты оборудования.
- `ServerWorld/Handlers/CraftHandler.luau` — действия `catalog`, `start`,
  `jobs`, `collect`, `upgrade_recipe`, `suppliers`, `quote`, `buy`,
  `deliveries`, `collect_deliveries`, `sign_contract`, `stock`, `staff`.

**Поставки (этап 6)**
- `Shared/Config/ResourceConfig.luau` — 12 ресурсов, **8 поставщиков**
  с ценой/качеством/партией/задержкой/браком/оптом, 8 контрактов, сезонность.
- `ServerWorld/Services/SupplyService.luau` — расчёт цены (рынок, сезон,
  контракт, опт), лимит партии, ёмкость склада, случайные задержки,
  проверка качества партии с потерями, контракты.

**Персонал и клиенты (данные этапов 7–8)**
- `Shared/Config/StaffConfig.luau` — 12 ролей, 8 талантов, тренировка,
  7 систем автоматизации, хелперы зарплаты и скорости.
- `Shared/Config/CustomerConfig.luau` — 10 типов клиентов, 8 особых заданий,
  экономические параметры (налоги, аренда, инфляция, сезонный спрос),
  хелперы `WillingToPay` и `Satisfied`.

**Инфраструктура**
- `WorldRemotes.RequestCraft` — новый RemoteFunction.
- Лимиты частоты: `craft` (20/5 с), `supply` (10/5 с).
- `Bootstrap` — подключены `ProductionService`, `SupplyService`, `CraftHandler`,
  серверный цикл сбора готовой продукции и доставок (2 с).

**Документация**
- `PRODUCTION.md` — каталог, качество, оборудование, формулы, ограничения.
- `SUPPLY.md` — ресурсы, поставщики, цена, доставка, склад, контракты.
- `GAME_DESIGN_STAGES.md` — проектирование этапов 7–15.

### Проверено тестами в Studio
- 28 товаров, 6 категорий, нет дублей id, все ресурсы и оборудование валидны.
- 12 ресурсов, 8 поставщиков, тиры по возрастанию, предложения существуют.
- 4 станка; «Редкие» доступны только на фабричной линии; время растёт с тиром.
- 12 ролей, 8 талантов, 7 систем автоматизации, зарплата растёт с уровнем.
- 10 клиентов, 8 особых заданий; цена не превышает бюджет; критик требует
  «Безупречного», аристократ — «Безупречного».
- Себестоимость > 0, цена растёт с качеством и уровнем рецепта, прибыль > 0.
- Производство: неизвестный рецепт, неверное оборудование, нехватка ресурсов,
  списание ингредиентов, лимит слотов, улучшение рецепта — все ветки.
- Поставки: цитата, оптовая скидка, покупка со списанием денег, доставка
  в списке, лимит склада, чужой ресурс, ранговый замок поставщика.

### Исправлено при тестировании
- `qualityDemand` критика 0.90 → 0.80 (иначе он был недоволен даже
  «Безупречным» товаром — недостижимый порог).
- `qualityDemand` аристократа 0.95 → 0.90.

---

## v0.4.0 — 2026-12-11 — Этап 4: архитектура Universe и карты регионов

### Добавлено

**Конфигурация мира**
- `Shared/Config/WorldConfig.luau` — реестр Places, ключи DataStore, топики
  MessagingService, параметры серверов, Streaming, переходов.
- `Shared/Config/RegionConfig.luau` — 7 регионов + лобби: `PlaceId = 0` (TODO),
  `RequiredRank`, `RequiredReputation`, `RequiredQuest`, `Theme`, `SpawnName`,
  `TravelStationName`, `IsStartingRegion`, `IsAvailable`, `Maintenance`,
  `ContentStatus` (Ready / Stub / Planned), палитры и бюджеты.
- `Shared/Config/ProgressionConfig.luau` — 15 рангов по трём осям.
- `Shared/Config/EventConfig.luau` — каталог глобальных событий.

**Контракты и утилиты**
- `Shared/Types/WorldTypes.luau` — типы регионов, профиля, порталов, событий.
- `Shared/Utilities/ProfileSchema.luau` — схема профиля, миграция, срез клиенту.
- `Shared/Utilities/RegionAccess.luau` — 12 проверок с кодами причин.
- `Shared/Utilities/Validate.luau`, `Scheduler.luau`, `Logger.luau`, `WorldRemotes.luau`.

**Сервер**
- `Services/ProfileService.luau` — DataStore `User_{UserId}`, session lock,
  автосейв 45 с, `BindToClose`, аудит, восстановление повреждённого профиля.
- `Services/TeleportService.luau` — travel token, `PendingTravel`, `SaveAsync`
  до телепорта, `HandleArrival` со сверкой `TravelId`, откат при сбое.
- `Services/RegionService.luau` — `CanPlayerEnterRegion`, список регионов,
  `FallbackRegion`, `MarkArrived`, `UnlockRegion`.
- `Services/GlobalEventService.luau` — «Большой рождественский заказ»:
  агрегация вклада пачками, награда один раз, MessagingService как сигнал + опрос.
- `Services/ServerRegistryService.luau` — heartbeat серверов в MemoryStore с TTL.
- `Services/SecurityService.luau` — лимиты частоты и аудит.
- `Handlers/RegionHandler.luau`, `TravelHandler.luau`, `LobbyDecorator.luau`.
- `Bootstrap.luau` + `init.server.luau` с диагностикой запуска.

**Карты**
- `Map/MapKit.luau` — примитивы: части, свет, таблички, ёлки, сугробы,
  ледяные лужи, следы саней, спавн.
- `Map/MapStructures.luau` — деревянный дом, палатка, станция перехода
  (сани / ледяная арка / вокзал / золотые двери), доска заданий, печь, склад,
  забор, разметка зоны.
- `Map/LobbyMap.luau` — **финальное качество**: зал с ёлкой, табло рейсов, часы,
  карта Сахарии, витрины, стойка, 7 станций.
- `Map/OldSnowfallMap.luau` — **финальное качество**: все 10 зон, 8 домов,
  рынок, печь, склад, станция саней, зоны расширения/декора/обучения.
- `Map/StubMap.luau` — визуальные заглушки остальных регионов.
- `Map/MapLoader.luau` — выбор карты по региону, Streaming, обновление станций.

**Клиент**
- `client/init.client.luau` + `client/WorldClientModule/init.luau`:
  `LoadingScreen`, `RegionSelection`, `TeleportStatus`, `WorldHud`,
  `WorldNotifications`.

**Документация**
- `PROJECT_CONTEXT.md`, `WORLD_ARCHITECTURE.md`, `TELEPORT_FLOW.md`,
  `PROFILE_SCHEMA.md`, `GLOBAL_EVENTS.md`, `REGION_DESIGN.md`,
  `SECURITY_RULES.md`, `TEST_PLAN.md`, `CHANGELOG.md`, `TODO.md`.

**Инструменты**
- `tools/check_luau.py` — проверка баланса блоков, скобок, строк, дублей `return`.

### Изменено
- `default.project.json`: `ServerScriptService.ServerWorld`, `StarterPlayerScripts.WorldClient`,
  Workspace с StreamingEnabled.
- Legacy-код перенесён в `Shared/Legacy` и `ServerScriptService.ServerWorld/Legacy`
  (конфликт имён `Shared.Config` — папка и модуль).

### Исправлено в процессе проверки
- дубль `return MapKit` (ломало загрузку всех карт);
- неверные `require(script.Services.*)` → `script.Parent.Services.*`;
- `Workspace.StreamingEnabled` нельзя писать из скрипта → только проверка;
- `WorldConfig.CurrentRegionId` → `RegionConfig.CurrentRegionId`;
- `MapKit.folder` очищал контейнеры повторно → разделено на `folder` / `folderOnce`;
- `MessagingService:SubscribeAsync` и MemoryStore блокировали `Start` → вынесены в потоки;
- незакрытый `end` в `WorldClient.ShowTeleportStatus`;
- дубль `return Sakharia` в legacy-модуле;
- конфликт имени LocalScript/ModuleScript в `StarterPlayerScripts`.

### Известные ограничения
- Все `PlaceId = 0`: реальный межплейсный переход невозможен до публикации.
- Глобальное событие стартует программно, планировщик не включён.
- Reserved Server (группа друзей) архитектурно заложен, но выключен.
- Производство/экономика в регионах не реализованы (этап 5).

# PROJECT_CONTEXT — Рождественская Империя Сладостей

> Версия 1.2 · 2026-12-11 · Этапы 4–6 завершены.
> Единая точка правды о том, что за проект, что уже сделано и что менять нельзя.
> Связанные документы: [WORLD_ARCHITECTURE.md](WORLD_ARCHITECTURE.md) ·
> [TELEPORT_FLOW.md](TELEPORT_FLOW.md) · [PROFILE_SCHEMA.md](PROFILE_SCHEMA.md) ·
> [GLOBAL_EVENTS.md](GLOBAL_EVENTS.md) · [REGION_DESIGN.md](REGION_DESIGN.md) ·
> [PRODUCTION.md](PRODUCTION.md) · [SUPPLY.md](SUPPLY.md) ·
> [GAME_DESIGN_STAGES.md](GAME_DESIGN_STAGES.md) ·
> [SECURITY_RULES.md](SECURITY_RULES.md) · [TEST_PLAN.md](TEST_PLAN.md) ·
> [CHANGELOG.md](CHANGELOG.md) · [TODO.md](TODO.md)

## 1. Идентичность

| Параметр | Значение |
|---|---|
| Название (проект) | Snowglobe Sweets: Christmas Empire |
| Рабочее русское название | Рождественская Империя Сладостей |
| Внутренний бренд игры в коде/UI | **ЗЛАТОЗИМЬЕ / GOLDEN WINTER** (мир «Сахария») |
| Платформа | Roblox (Universe + несколько Places) |
| Язык | Luau |
| Жанр | Tycoon + Simulator + Adventure + Management |
| Текущий этап | **Этап 4 — архитектура Universe и карты регионов** |

Внутренние кодовые имена (`GoldenWinter`, `Sakharia`, `Config`) не переименовываются: это существующая база,
на ней держатся сохранения игроков (`GoldenWinter_v1`) и UI. Внешние названия регионов в игре — русские,
из `RegionConfig` (см. §6).

## 2. Фантазия прогрессии

Тележка на заснеженной улице → киоск → пряничная лавка → кафе → мастерская → фабрика →
производственная корпорация → мировая империя рождественских товаров.

Цикл игрока: ингредиенты → готовка → продажа клиентам → монеты → улучшения → рецепты → сотрудники →
бизнес → автоматизация → бренд → новые регионы → конкуренция → филиалы → корпорация.

## 3. Неизменяемые правила (не менять без согласования)

1. **Рождество — постоянная основа**, а не ивент. Снег, гирлянды, ёлки, фонари, подарки, венки,
   красно-зелёная гамма, тёплый свет, дым из труб, витрины, колокольчики, дерево, лёд, северное сияние.
2. **Визуальный язык**: сказочный ар-деко, премиальная кондитерская, золото, красный бархат, мрамор,
   стекло, латунь, шоколад, карамель, лёд, кинематографичный мягкий свет. Без лета, пляжа, тропиков
   и обычного современного города.
3. **Регион = отдельный Place.** Регионы не объединяются в одну огромную карту.
4. **Оригинальность.** Никаких франшиз, персонажей, логотипов и названий из чужих вселенных.
5. **Сервер — источник истины.** Клиент не влияет на деньги, прогресс, рецепты, регионы, награды.
6. **Один профиль на все Places** (DataStore, ключ `User_{UserId}`), без потерь при переходе.
7. **MessagingService — только сигнал.** Состояние читается из постоянного источника.
8. **TeleportData не доверяем.** Права перепроверяются на принимающем сервере.
9. Не смешивать клиентскую и серверную логику, не размещать ключи в LocalScript.

## 4. Что уже существует в коде (не переписывать без нужды)

| Компонент | Где | Роль на этапе 4 |
|---|---|---|
| `Shared.Legacy.Config` | `ReplicatedStorage.Shared.Legacy.Config` | палитра, рецепты, районы, апгрейды, баланс, ранги славы (этап 3) |
| `Shared.Legacy.Progression` | `ReplicatedStorage.Shared.Legacy.Progression` | 15 рангов, 12 достижений |
| `Shared.Legacy.Sakharia` | `ReplicatedStorage.Shared.Legacy.Sakharia` | 7 актов сюжета, 55 заданий, 35 NPC |
| `Shared.Config.*` | `ReplicatedStorage.Shared.Config` | **новое:** WorldConfig, RegionConfig, ProgressionConfig, EventConfig |
| `Shared.Utilities.*` | `ReplicatedStorage.Shared.Utilities` | ProfileSchema, RegionAccess, Validate, Scheduler, Logger, WorldRemotes |
| `Shared.Types.WorldTypes` | `ReplicatedStorage.Shared.Types` | типы мира и профиля |
| `ServerWorld.Bootstrap` | `ServerScriptService.ServerWorld` | сборка сервисов, карты и обработчиков |
| `ServerWorld.Services.*` | там же | Profile, Teleport, Region, GlobalEvent, ServerRegistry, Security |
| `ServerWorld.Handlers.*` | там же | RegionHandler, TravelHandler, LobbyDecorator |
| `ServerWorld.Map.*` | там же | MapKit, MapStructures, LobbyMap, OldSnowfallMap, StubMap, MapLoader |
| `ServerWorld.Legacy.World` | там же | процедурная сцена этапа 3 (не запускается) |
| `Shared.Config.ProductConfig` | `ReplicatedStorage.Shared.Config` | **этап 5:** 28 товаров, 6 категорий, качество |
| `Shared.Config.EquipmentConfig` | там же | **этап 5:** 4 станка, скорость, слоты |
| `Shared.Config.ResourceConfig` | там же | **этап 6:** 12 ресурсов, 8 поставщиков, контракты |
| `Shared.Config.StaffConfig` | там же | **этап 7 (данные):** 12 ролей, таланты, автоматизация |
| `Shared.Config.CustomerConfig` | там же | **этап 8 (данные):** 10 клиентов, экономика |
| `ServerWorld.Services.ProductionService` | там же | производство, качество, улучшение рецептов |
| `ServerWorld.Services.SupplyService` | там же | закупки, доставки, склады, контракты |
| `ServerWorld.Handlers.CraftHandler` | там же | remote-действия производства и поставок |
| `StarterPlayerScripts.WorldClient` | `StarterPlayerScripts` | LoadingScreen, RegionSelection, TeleportStatus, WorldHud, Notifications |

Старые модули (`Config`, `Progression`, `Sakharia`, `World`) перенесены в `Legacy`:
в Rojo папка `Shared/Config` и модуль `Shared/Config.luau` конфликтовали по имени.

## 5. Статус этапа 4

Готово и проверено в плейтесте:
- архитектура Universe и таблица Places (см. `WORLD_ARCHITECTURE.md`);
- **LobbyPlace** в финальном качестве (вокзал: ёлка, табло, часы, карта, витрины, 7 станций);
- **OldSnowfallPlace** в финальном качестве (все 10 зон из ТЗ);
- остальные регионы — визуальные заглушки + конфигурационные записи;
- профиль (`User_{UserId}`), безопасная загрузка, миграция, session lock, `BindToClose`;
- выбор региона, серверная проверка доступа (12 причин отказа), безопасный телепорт,
  travel token, обработка ошибки и возврат в лобби;
- глобальное событие «Большой рождественский заказ» с агрегацией вклада;
- StreamingEnabled, лимиты NPC/частиц, теги и атрибуты зон.

Ограничения: все `PlaceId = 0` (публикации не было), поэтому реальный межплейсный
переход не выполняется — сервер отвечает `PlaceNotConfigured`.

## 6. Соответствие названий (важно для контента)

| RegionId | Русское название в игре | Район в старом `Config.Districts` |
|---|---|---|
| `Lobby` | Вестибюль Праздника | — |
| `OldSnowfall` | Старый Снегопад | `old_snowfall` |
| `CaramelMarket` | Карамельная Ярмарка | `candy_fair` |
| `GingerbreadBoulevard` | Бульвар Пряничных Фонарей | `lantern_boulevard` |
| `NorthernSugarDocks` | Северные Сахарные Доки | `sugar_docks` |
| `ThousandFirs` | Площадь Тысячи Ёлок | `thousand_trees` |
| `IcyGlazePalace` | Дворец Ледяной Глазури | `glaze_palace` |
| `NewYearCapital` | Новогодняя Столица | `winter_capital` |
| `Event` | Фестивальная Площадка (события) | — |

## 7. Окружение

- Рабочая папка: `c:\Users\gottl\OneDrive\Desktop\Roblox`
- Rojo 7.7.1 (см. `rokit.toml`), сборка: `rojo build -o build/GoldenWinter.rbxlx`
- Открытый Studio-плейс: `Cristmas1.rbxl` (Place1, не опубликован) — здесь живёт рабочая версия игры.

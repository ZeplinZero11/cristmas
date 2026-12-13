# REGION_DESIGN — регионы мира

**Версия:** 1.0 · **Дата:** 2026-12-11 · **Этап:** 4

Один Place = один крупный регион. Никаких «всех районов в одной карте».

Связанное: [WORLD_ARCHITECTURE.md](WORLD_ARCHITECTURE.md) §2 · [TODO.md](TODO.md)

---

## 1. Статус контента

| RegionId | Название | ContentStatus | PlaceId | Ранг |
|---|---|---|---|---|
| `Lobby` | Рождественский Вокзал | **Ready** | 0 (TODO) | — |
| `OldSnowfall` | Старый Снегопад | **Ready** | 0 (TODO) | 1 |
| `CaramelMarket` | Карамельная Ярмарка | Stub | 0 (TODO) | 2 |
| `GingerbreadBoulevard` | Бульвар Пряничных Фонарей | Stub | 0 (TODO) | 4 |
| `NorthernSugarDocks` | Северные Сахарные Доки | Stub | 0 (TODO) | 7 |
| `ThousandFirs` | Площадь Тысячи Ёлок | Stub | 0 (TODO) | 9 |
| `IcyGlazePalace` | Дворец Ледяной Глазури | Planned | 0 (TODO) | 12 |
| `NewYearCapital` | Новогодняя Столица | Planned | 0 (TODO) | 15 |
| `Event` | Фестивальная Площадка | Planned | 0 (TODO) | — |

«Ready» — карта собрана в финальном качестве. «Stub» — площадка с названием,
станцией в лобби и праздничной рамкой. «Planned» — только запись в конфиге.

---

## 2. LobbyPlace — Рождественский Вокзал

**Файл карты:** `src/server/Map/LobbyMap.luau` · палитра `ChristmasTerminal`

### Функции
- загрузка профиля, показ ранга, денег, репутации, открытых регионов;
- выбор региона (UI + станции в мире);
- отображение глобального события на табло и часах;
- повторный вход в последний регион;
- обработка неудачного телепорта;
- экран загрузки.

### Состав сцены
| Элемент | Где |
|---|---|
| Мраморный пол, ковровая дорожка с золотой окантовкой | `Map.Terrain` |
| Огромная ёлка (scale 2.6) с 14 подарками и звездой-маяком | `Map.Decorations` |
| Табло рейсов (`DepartureBoard`, `BoardText`) | `Map.Decorations` |
| Часы обратного отсчёта (`HolidayClock`, `ClockText`) | `Map.Decorations` |
| Карта Сахарии (`WorldMapBoard`, `MapText`) | `Map.Decorations` |
| 4 витрины с образцами сладостей | `Map.Decorations` |
| Стойка информации + золотой указатель | `Map.Decorations` |
| 7 станций саней/арок (по одной на регион) | `Map.TravelStations` |
| Главный спавн + зона прибытия | `Map.SpawnPoints` |
| Площадка праздничного заказа | `Map.EventAreas` |

Производства нет: это навигация, а не бизнес-регион.

---

## 3. OldSnowfallPlace — Старый Снегопад

**Файл карты:** `src/server/Map/OldSnowfallMap.luau` · палитра `PoorChristmasDistrict`
Размер: **300 × 300** стадов (средний — быстрая загрузка на мобильных).

### 10 зон (реализованы)

| # | Зона | Тег CollectionService | Что стоит |
|---|---|---|---|
| 1 | `SpawnZone` | `RegionSpawn` | главный спавн + зона после телепорта |
| 2 | `StarterStreet` | `CustomerArea` | утоптанная улица, 6 точек клиентов |
| 3 | `SmallMarket` | `MarketArea` | 2 палатки, старые коробки, фонарь |
| 4 | `ProductionCorner` | `ProductionArea` | печь с паром, стол упаковки, штабель сырья |
| 5 | `StorageCorner` | `StorageArea` | сарай с ящиками |
| 6 | `QuestBoard` | `QuestBoard` | доска с бумагами |
| 7 | `TravelStation` | `TravelStation` | станция северных саней (1 направление: лобби) |
| 8 | `ExpansionArea` | `ExpansionArea` | пустая площадка, `IsActive = false` |
| 9 | `DecorationArea` | `DecorationArea` | площадка под декор игрока, `IsActive = false` |
| 10 | `TutorialArea` | `TutorialArea` | зона первых подсказок |

### Внешний вид
- 8 старых деревянных домов с перекосом крыши, заплатками, тёплыми окнами;
- провисшие гирлянды, венки на дверях, дым из труб (у части домов);
- небольшие ёлки (scale 0.7), никакого гигантского дерева — район бедный;
- ледяные лужи, следы саней, сугробы по периметру, заборы между домами;
- один эмиттер снегопада на регион (не на каждый объект);
- дешёвые материалы: `Snow`, `Wood`, `WoodPlanks`, `SmoothPlastic`, `Neon`.

### Бюджеты
`NPCBudget = 10`, `MaxParticles = 18`, `Buildings = 8`, `Trees = 10`, `Lamps = 10`.

---

## 4. Заглушки (Stub)

**Файл карты:** `src/server/Map/StubMap.luau`

- площадка цвета темы региона, сугробы, ёлки по кругу;
- 4 «строительных леса» полупрозрачные;
- большая табличка: название региона + «РЕГИОН В РАЗРАБОТКЕ» + требования;
- станция перехода «Золотые двери» → только в лобби;
- `Map.ContentStatus = "Stub"`, площадка события `IsActive = false`.

Серверный `RegionService:ListRegions` помечает такие регионы `LockReason = "Регион в разработке"`,
`IsOpen = false` — попасть туда нельзя даже при выполненном ранге.

---

## 5. Требования и последовательность

Регионы открываются по цепочке: предыдущий регион должен быть в `UnlockedRegions`.

| Регион | Ранг | Репутация | Квест |
|---|---|---|---|
| OldSnowfall | 1 | 0 | — |
| CaramelMarket | 2 | 5 | `OpenCaramelMarket` |
| GingerbreadBoulevard | 4 | 22 | `OpenGingerbreadBoulevard` |
| NorthernSugarDocks | 7 | 80 | `OpenNorthernSugarDocks` |
| ThousandFirs | 9 | 160 | `OpenThousandFirs` |
| IcyGlazePalace | 12 | 400 | `OpenIcyGlazePalace` |
| NewYearCapital | 15 | 900 | `OpenNewYearCapital` |

`RegionConfig` используется только для отображения. Окончательное решение —
`RegionAccess.Check` по профилю на сервере.

---

## 6. Общая структура любого Place

```
Workspace
├── Map
│   ├── Terrain, Buildings, Roads, Decorations
│   ├── InteractiveZones, TravelStations
│   ├── SpawnPoints, NPCPoints, CustomerPoints, EventAreas
├── Runtime { NPCs, Customers, Production, TemporaryObjects }
└── CameraMarkers
```

Атрибуты каждой зоны: `RegionId`, `ZoneId`, `InteractionType`, `RequiredRank`,
`IsActive`, `DisplayName`. Поиск объектов — только по тегам/атрибутам.

---

## 7. Ограничения

- Реальные `PlaceId` не заданы: `maintenance`/`TODO` в конфиге.
- Станции в OldSnowfall показывают одно направление (лобби); следующий регион
  появится после реализации CaramelMarket.
- `ExpansionArea`, `DecorationArea`, `TutorialArea` — разметка без интерактива.
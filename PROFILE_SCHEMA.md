# PROFILE_SCHEMA — структура профиля игрока

**Версия:** 2.0 · **Дата:** 2026-12-11 · **Этап:** 4

Один профиль на все Places. Источник истины — DataStore; клиент видит только срез.

Связанное: [WORLD_ARCHITECTURE.md](WORLD_ARCHITECTURE.md) · [SECURITY_RULES.md](SECURITY_RULES.md)

---

## 1. Ключи DataStore

| Ключ | Store | Назначение |
|---|---|---|
| `User_{UserId}` | `GoldenWinter_v1` | профиль игрока (RTBF-шаблон) |
| `Lock_User_{UserId}` | `GoldenWinter_Locks_v1` | сессионная блокировка, TTL 120 с |
| `active_event` | `GoldenWinter_Events_v1` | состояние сезонного события |
| `{RegionId}\|{JobId}` | `GoldenWinter_Registry_v1` (MemoryStore) | heartbeat сервера |

Шаблон `User_{UserId}` обязателен: Roblox удаляет такие ключи по запросу RTBF
автоматически. Ключи из ников или GUID запрещены.

---

## 2. Полная схема (SchemaVersion = 1)

```lua
Profile = {
    SchemaVersion = 1,

    Currencies   = { Coins = 60, PremiumCurrency = 0, EventCurrency = 0 },
    Progression  = { Rank = 1, XP = 0, Reputation = 0, HolidayFame = 0 },

    World = {
        CurrentRegionId  = "OldSnowfall",
        UnlockedRegions  = { OldSnowfall = true },
        CompletedQuests  = {},     -- ["event_great_christmas_order"] = true
        ActiveQuests     = {},
        EventContributions = {},   -- [EventId] = число
        StoryChapter     = 1,
    },

    Recipes      = { Unlocked = {}, Levels = {} },
    Inventory    = { Ingredients = {}, Products = {}, GiftBoxes = {} },
    Businesses   = {},
    Staff        = {},
    Achievements = {},

    Statistics   = {
        ProductsSold = 0, ProductsCreated = 0,
        MoneyEarned = 0, CustomersServed = 0,
    },

    Session = {
        LastPlaceId   = 0,
        LastRegionId  = "OldSnowfall",
        PendingTravel = nil,       -- см. §4
    },

    Settings = {
        MusicEnabled = true, EffectsEnabled = true, ReducedParticles = false,
    },

    CorruptedBackup = nil,         -- строка ≤4000 символов при восстановлении
}
```

---

## 3. Миграция

`ProfileSchema.Normalize(raw)` вызывается при **загрузке и сохранении**, поэтому
форма всегда одна. Поддерживаемые миграции:

| Старое поле | Новое поле |
|---|---|
| `money` | `Currencies.Coins` |
| `fame` | `Progression.Reputation` и `HolidayFame` |
| `rankIndex` | `Progression.Rank` |

Если данные не таблица или повреждены — создаётся дефолтный профиль, а исходник
уходит в `CorruptedBackup` (JSON, обрезка 4000 символов). Старые плоские поля
не удаляются: на них держится геймплей этапа 3.

---

## 4. PendingTravel

```lua
PendingTravel = {
    Id          = "travel_1735689600_a1b2c3d4e5f6",
    FromRegion  = "OldSnowfall",
    ToRegion    = "CaramelMarket",
    RequestedAt = 1735689600,
    ExpiresAt   = 1735689700,   -- +100 с
    Status      = "Pending",    -- Pending | Arrived | Failed | Expired | Aborted
}
```

Правила — в [TELEPORT_FLOW.md](TELEPORT_FLOW.md) §5.

---

## 5. Что уходит клиенту

Только `ProfileSchema.ToClient(profile)`:

```lua
{
    Currencies  = { Coins, PremiumCurrency, EventCurrency },
    Progression = { Rank, Reputation, HolidayFame },
    World       = { CurrentRegionId, UnlockedRegions, EventContributions, StoryChapter },
    Settings    = { MusicEnabled, EffectsEnabled, ReducedParticles },
}
```

Не уходят: `Session`, `PendingTravel`, `Statistics`, `Businesses`, `Staff`,
`Inventory`, `CorruptedBackup`.

---

## 6. Жизненный цикл

```
PlayerAdded
  → _acquireLock(UserId)            -- чужой живой lock → отказ
  → GetAsync(User_{UserId})         -- 3 попытки с backoff 1/2/4 с
  → ProfileSchema.Normalize         -- миграция + валидация
  → SaveAsync                        -- фиксируем форму и Lock
Профиль в памяти
  → автосейв каждые 45 с
  → перед телепортом (await)
  → PlayerRemoving / BindToClose
  → _releaseLock
```

---

## 7. Ограничения этапа 4

- DataStore в Studio без публикации недоступен: профиль живёт в памяти,
  `SaveAsync` возвращает `NoStore`. Это ожидаемо и не ломает плейтест.
- `Lock` в локальном файле не работает (`lockStore == nil` → `_acquireLock` = true).
- Реальная одновременная игра с двух серверов проверяется только после публикации.

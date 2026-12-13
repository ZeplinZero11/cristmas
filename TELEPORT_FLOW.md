# TELEPORT_FLOW — переход между регионами

**Версия:** 1.0 · **Дата:** 2026-12-11 · **Этап:** 4

Полный процесс перехода между Places: от нажатия кнопки до появления в регионе,
включая все точки отказа.

Связанное: [WORLD_ARCHITECTURE.md](WORLD_ARCHITECTURE.md) · [SECURITY_RULES.md](SECURITY_RULES.md) · [TEST_PLAN.md](TEST_PLAN.md)

---

## 1. Что клиент НЕ присылает никогда

- `PlaceId` — сервер берёт из `RegionConfig.GetPlaceId(regionId)`;
- деньги, ранг, репутацию, открытые регионы;
- `TeleportData` и параметры Reserved Server;
- подтверждение успешного перехода.

Клиент отправляет **только** `regionId` (строку) в `RequestTeleport`.

---

## 2. Успешный путь

```
Клиент                TeleportService          RegionService        ProfileService     Roblox
  │ InvokeServer              │                     │                    │              │
  │  ("teleport", regionId)   │                     │                    │              │
  │──────────────────────────>│                     │                    │              │
  │                           │ 1 rate limit        │                    │              │
  │                           │ 2 CanPlayerEnterRegion                   │              │
  │                           │────────────────────>│ проверка прав      │              │
  │                           │<────────────────────│   (по профилю)     │              │
  │                           │ 3 inFlight[player]  │                    │              │
  │                           │ 4 travelId          │                    │              │
  │                           │ 5 PendingTravel     │                    │              │
  │                           │  Update(...) ───────────────────────────>│              │
  │                           │<──────────────────────────────────────────│ SaveAsync    │
  │                           │ 6 TeleportAsync ───────────────────────────────────────>│
  │<── { Ok, Code="Started" } │                     │                    │              │
  │                                                                       │              │
  │        ── новый сервер, загрузка профиля ───────────────────────────────────────────>│
  │                                         HandleArrival:                │              │
  │                                         7 сверка TravelId             │              │
  │                                         8 повторная проверка прав     │              │
  │                                         9 MarkArrived                 │              │
  │<───────────────── TeleportStatus{State="Arrived"} ────────────────────│              │
  │<───────────────── ProfileSync{…} ─────────────────────────────────────│              │
```

### Шаги (номер = код в TeleportService)

1. `SecurityService:Allow("teleport", userId)` — не более 3 попыток за 10 с.
2. `RegionService:CanPlayerEnterRegion` → `RegionAccess.Check` (см. §4).
3. `inFlight[player]` — запрет второго параллельного перехода.
4. `newTravelId()` — `travel_<os.time()>_<hex>`: token перехода.
5. `PendingTravel` записывается в профиль и **сохраняется** (await).
6. `TeleportAsync` вынесен в `task.spawn`: RemoteFunction не держит ответ.
7. Принимающий сервер читает `player:GetJoinData().TeleportData`.
8. `RegionAccess.Check` повторно — по профилю, а не по TeleportData.
9. `MarkArrived` записывает `CurrentRegionId` и `UnlockedRegions`.

---

## 3. TeleportData

Разрешены только технические поля:

```lua
{
    TravelId = "travel_1735689600_a1b2c3d4e5f6",
    FromRegion = "OldSnowfall",
    DestinationRegion = "CaramelMarket",
    CreatedAt = 1735689600,
}
```

Назначение: показать загрузочный экран и сверить `PendingTravel.Id`.
Права по ним **не выдаются**.

---

## 4. Проверка доступа (RegionAccess)

| # | Проверка | Reason |
|---|---|---|
| 1 | регион существует | `RegionNotFound` |
| 2 | регион не на обслуживании | `Maintenance` |
| 3 | профиль загружен | `ProfileNotLoaded` |
| 4 | нет другого перехода | `AlreadyTeleporting` |
| 5 | не превышен лимит | `RateLimited` |
| 6 | `PlaceId` настроен | `PlaceNotConfigured` |
| 7 | сервер доступен | `ServerUnavailable` |
| 8 | предыдущий регион открыт | `RegionLocked` |
| 9 | ранг достаточен | `RequiredRank` |
| 10 | репутация достаточна | `RequiredRank` |
| 11 | задание выполнено | `RequiredQuest` |
| 12 | регион открыт в профиле | `RegionLocked` |

Возврат:

```lua
{ Allowed = false, Reason = "RequiredRank", RequiredRank = 4, CurrentRank = 2,
  Message = "Нужен ранг 4" }
```

---

## 5. Отказы и восстановление

| Ситуация | Что происходит | Прогресс |
|---|---|---|
| `TeleportInitFailed` | `_onTeleportFailed`: статус снят, `PendingTravel = nil`, клиенту `State="Failed"` + `CanRetry` | не меняется |
| Сервер назначения переполнен | `TeleportAsync` кидает ошибку → тот же путь | не меняется |
| Игрок отключился | `PlayerRemoving` → `ReleaseAsync`: `PendingTravel` → `Aborted` | сохранён |
| Сервер закрыт | `BindToClose` → сохранение всех профилей | сохранён |
| Сохранение упало | `Travel` возвращает `SaveFailed`, телепорт **не** начинается | не меняется |
| Профиль не загрузился | игрок кикнут с понятным текстом | не меняется |
| `PlaceId = 0` | `PlaceNotConfigured` до любых сохранений | не меняется |
| `TravelId` не совпал | `HandleArrival` возвращает `nil`, доступ не меняется | не меняется |
| `TravelId` уже `Arrived` | повтор игнорируется, наград нет | не меняется |

Инварианты:

- **Валюта не теряется**: сохранение идёт до телепорта, поля валют не сбрасываются.
- **Нет двойных наград**: за переход награды не начисляются вообще.
- **Повтор**: новая попытка — новый `travelId` (см. `TEST_PLAN.md` №18).

---

## 6. Возврат в лобби

- Кнопка HUD «В ЛОББИ» → `RequestTeleport("teleport", "Lobby")`.
- `RegionService:FallbackRegion(profile)` — последний валидный регион или лобби.
- Из заглушки региона станция ведёт только в лобби.

---

## 7. Ограничения этапа 4

- Реальные `PlaceId` не заданы (везде `0`), поэтому переход технически
  невозможен до публикации мест — осознанное ограничение.
- Reserved Server (группа друзей) подготовлен архитектурно, но выключен:
  `options.ShouldReserveServer = false`.
- Проверка переполнения сервера не реализована: `serverAvailable` всегда `true`.

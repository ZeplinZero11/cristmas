# SECURITY_RULES — правила безопасности

**Версия:** 1.0 · **Дата:** 2026-12-11 · **Этап:** 4

Коротко: **сервер — источник истины, клиент — только отображение и запросы.**

Связанное: [TELEPORT_FLOW.md](TELEPORT_FLOW.md) · [PROFILE_SCHEMA.md](PROFILE_SCHEMA.md)

---

## 1. Десять правил

1. Клиент не может изменить деньги, ранг, рецепты, инвентарь, регионы.
2. Клиент не присылает `PlaceId`, `TeleportData`, награды, цены.
3. Любое действие клиента проходит проверку типа, длины и лимита частоты.
4. Право на регион проверяется по **профилю**, а не по конфигу или атрибутам.
5. `TeleportData` — недоверенный ввод; права по нему не выдаются.
6. Награды и переходы идемпотентны: уникальный `TravelId` / `EventId`.
7. Сохранение — только `UpdateAsync`, с валидацией и миграцией.
8. Сессионная блокировка не даёт двум серверам писать один профиль.
9. Все денежные и наградные операции попадают в аудит.
10. Секретов и ключей в `LocalScript` нет вообще.

---

## 2. Remote-объекты

| Remote | Тип | Аргументы | Проверки |
|---|---|---|---|
| `RequestRegionInfo` | RemoteFunction | — | `Allow("regionInfo")`: 12 запросов / 5 с |
| `RequestTeleport` | RemoteFunction | `action`, `payload` | `action` из белого списка, `payload` — строка |
| `TeleportStatus` | RemoteEvent | сервер → клиент | только отправка |
| `GlobalEventSignal` | RemoteEvent | сервер → клиент | только отправка |
| `WorldNotice` | RemoteEvent | сервер → клиент | только отправка |
| `ProfileSync` | RemoteEvent | сервер → клиент | только срез |

`RequestTeleport` принимает `action`:
`teleport` · `return_last` · `contribute` · `claim_event`.
Любое другое значение → `UnknownAction`, без побочных эффектов.

---

## 3. Лимиты частоты

`SecurityService.BUCKETS`:

| Действие | Лимит | Окно |
|---|---|---|
| `teleport` | 3 | 10 с |
| `regionInfo` | 12 | 5 с |
| `eventClaim` | 5 | 10 с |

Превышение → `RateLimited` с понятным текстом. Счётчики на игрока и на действие.

---

## 4. Проверка перехода

Порядок в `TeleportService:Travel` (нарушать нельзя):

```
player.Parent?
inFlight[player]?                     → AlreadyTeleporting
SecurityService:Allow("teleport")     → RateLimited
regionId ∈ RegionConfig?              → RegionNotFound
profile загружен?                     → ProfileNotLoaded
regionId ≠ текущий регион             → SameRegion
RegionAccess.Check(profile)           → конкретная причина
PlaceId > 0?                          → PlaceNotConfigured
PendingTravel + SaveAsync (await)     → SaveFailed (телепорт не начинается)
TeleportAsync
```

---

## 5. Принимающий сервер

`HandleArrival` не доверяет ничему из `TeleportData`:

1. поля — строки ожидаемой длины;
2. регион существует;
3. профиль есть;
4. `PendingTravel.Id == TravelId`;
5. `PendingTravel.Status == "Pending"` (иначе повтор игнорируется);
6. `ExpiresAt` не истёк;
7. `RegionAccess.Check` повторно;
8. только затем `MarkArrived`.

---

## 6. Данные профиля

- Ключ `User_{UserId}` — обязателен для RTBF; имена и GUID запрещены.
- `UpdateAsync` с проверкой `SchemaVersion`: старая версия не затирает новую.
- `userIds = { player.UserId }` передаётся третьим аргументом.
- Клиент получает `ProfileSchema.ToClient`, без `Session`, `Inventory`, `Staff`.
- `CorruptedBackup` тоже не уходит клиенту.

---

## 7. Аудит

`SecurityService:Audit(kind, userId, detail)` фиксирует:

`travel_request`, `travel_start`, `travel_arrival`, `travel_denied`,
`travel_init_failed`, `travel_save_failed`, `event_reward`, `region_unlock`,
`profile_error`, `shutdown`.

Хранится последние 200 записей в памяти сервера. Персональные данные
(ник, почта) не пишутся — только `UserId`.

---

## 8. Логи

- Studio: подробно (`Logger.minLevel = Debug`).
- Продакшн: только `Info` и выше, плюс всегда пишутся теги
  `travel_error`, `teleport_failed`, `security`, `profile_error`.

---

## 9. Что НЕ защищено на этапе 4 (честно)

| Риск | Причина | План |
|---|---|---|
| Подделка вклада в событие | нет привязки к реальному производству | этап 5: вклад только из серверного производства |
| Спам `EventInactive`/`NoReward` ответами | дёшево, но не критично | оставить |
| `serverAvailable` всегда `true` | нет запроса реестра серверов | этап 5 |
| Отсутствие проверки скорости игрока | нет movement-античита | Server Authority, этап 6 |
| `PlaceId` не заданы | места не опубликованы | при публикации |

Эти пункты заведены в [TODO.md](TODO.md).
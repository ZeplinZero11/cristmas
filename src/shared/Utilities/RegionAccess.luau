--[[
	RegionAccess — единственное место, где решается «можно ли игроку в регион».
	Возвращает не просто true/false, а таблицу с причиной отказа:

		{
			Allowed = false,
			Reason = "RequiredRank",
			RequiredRank = 4,
			CurrentRank = 2,
			Message = "Нужен ранг 4",
		}

	Коды причин:
		RegionNotFound, PlaceNotConfigured, RegionLocked, RequiredRank,
		RequiredQuest, AlreadyTeleporting, ServerUnavailable, Maintenance,
		RateLimited, ProfileNotLoaded

	Конфигурация (RegionConfig) используется только для отображения.
	Источник истины по правам — профиль игрока на сервере.
]]

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local RegionAccess = {}

RegionAccess.Reasons = {
	Ok = "Ok",
	RegionNotFound = "RegionNotFound",
	PlaceNotConfigured = "PlaceNotConfigured",
	RegionLocked = "RegionLocked",
	RequiredRank = "RequiredRank",
	RequiredQuest = "RequiredQuest",
	AlreadyTeleporting = "AlreadyTeleporting",
	ServerUnavailable = "ServerUnavailable",
	Maintenance = "Maintenance",
	RateLimited = "RateLimited",
	ProfileNotLoaded = "ProfileNotLoaded",
}

local function deny(reason, message, extra)
	local result = { Allowed = false, Reason = reason, Message = message }
	if extra then
		for key, value in pairs(extra) do
			result[key] = value
		end
	end
	return result
end

local function allow(regionId)
	return { Allowed = true, Reason = RegionAccess.Reasons.Ok, Message = "Ok", RegionId = regionId }
end

-- Проверка доступа по данным профиля. Не ходит в DataStore и не ждёт.
-- data = {
--     regionId, profile, isTeleporting, isRateLimited, serverAvailable
-- }
function RegionAccess.Check(data)
	local regionId = data.regionId

	if type(regionId) ~= "string" or RegionConfig.Get(regionId) == nil then
		return deny(RegionAccess.Reasons.RegionNotFound, "Такого региона нет на карте")
	end

	local definition = RegionConfig.Get(regionId)

	-- Лобби — служебное место: доступно всегда, требований нет, кроме PlaceId.
	if definition.Id == "Lobby" then
		if data.profile == nil then
			return deny(RegionAccess.Reasons.ProfileNotLoaded, "Профиль ещё загружается")
		end
		if data.isTeleporting then
			return deny(RegionAccess.Reasons.AlreadyTeleporting, "Сани уже в пути")
		end
		if data.isRateLimited then
			return deny(RegionAccess.Reasons.RateLimited, "Слишком много попыток — подождите немного")
		end
		if not RegionConfig.IsPlaceConfigured("Lobby") then
			return deny(RegionAccess.Reasons.PlaceNotConfigured, "Лобби ещё готовится: PlaceId не настроен")
		end
		return allow("Lobby")
	end

	if definition.Maintenance then
		return deny(RegionAccess.Reasons.Maintenance, "Регион на техническом обслуживании")
	end

	if data.profile == nil then
		return deny(RegionAccess.Reasons.ProfileNotLoaded, "Профиль ещё загружается")
	end

	if data.isTeleporting then
		return deny(RegionAccess.Reasons.AlreadyTeleporting, "Сани уже в пути")
	end

	if data.isRateLimited then
		return deny(RegionAccess.Reasons.RateLimited, "Слишком много попыток — подождите немного")
	end

	if data.serverAvailable == false then
		return deny(RegionAccess.Reasons.ServerUnavailable, "Все сани заняты — попробуйте через минуту")
	end

	local profile = data.profile
	local world = profile.World or {}
	local unlocked = world.UnlockedRegions or {}

	-- Последовательное открытие: без предыдущего региона дальше не пускаем.
	local prevRegion = definition.PrevRegion
	if prevRegion and not unlocked[prevRegion] then
		local prevDefinition = RegionConfig.Get(prevRegion)
		local prevName = prevDefinition and prevDefinition.DisplayName or prevRegion
		return deny(RegionAccess.Reasons.RegionLocked, "Сначала откройте регион «" .. prevName .. "»", {
			RequiredRegion = prevRegion,
		})
	end

	local currentRank = (profile.Progression and profile.Progression.Rank) or 1
	local requiredRank = definition.RequiredRank or 1
	if currentRank < requiredRank then
		return deny(RegionAccess.Reasons.RequiredRank, string.format("Нужен ранг %d", requiredRank), {
			RequiredRank = requiredRank,
			CurrentRank = currentRank,
		})
	end

	local currentRep = (profile.Progression and profile.Progression.Reputation) or 0
	local requiredRep = definition.RequiredReputation or 0
	if currentRep < requiredRep then
		return deny(RegionAccess.Reasons.RequiredRank, string.format("Нужна репутация %d", requiredRep), {
			RequiredRank = requiredRank,
			CurrentRank = currentRank,
			RequiredReputation = requiredRep,
			CurrentReputation = currentRep,
		})
	end

	local requiredQuest = definition.RequiredQuest
	if requiredQuest then
		local completed = world.CompletedQuests or {}
		if not completed[requiredQuest] then
			return deny(RegionAccess.Reasons.RequiredQuest, "Нужно выполнить задание «" .. requiredQuest .. "»", {
				RequiredQuest = requiredQuest,
			})
		end
	end

	-- Регион должен быть явно открыт в профиле. Стартовый открыт по умолчанию.
	if not unlocked[regionId] and not definition.IsStartingRegion then
		return deny(RegionAccess.Reasons.RegionLocked, "Регион закрыт — откройте его по сюжету")
	end

	-- Технические причины проверяем ПОСЛЕ прав: игрок должен видеть «нужен ранг»,
	-- а не «PlaceId не настроен», если он ещё и не дошёл до региона.
	if not RegionConfig.IsPlaceConfigured(regionId) then
		return deny(RegionAccess.Reasons.PlaceNotConfigured, "Регион ещё готовится: PlaceId не настроен")
	end

	return allow(regionId)
end

-- Короткая форма для мест, где нужен только флаг.
function RegionAccess.CanEnter(data)
	return RegionAccess.Check(data).Allowed
end

return RegionAccess
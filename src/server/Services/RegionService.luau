--[[
	RegionService — серверная логика регионов.
	Собирает данные для проверки доступа (профиль, флаг телепорта, rate limit)
	и отдаёт клиенту безопасный список регионов.

	Проверка прав выполняется только здесь и только по профилю игрока.
	Атрибуты порталов и RegionConfig — для отображения, не для решения.
]]

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local RegionAccess = require(game.ReplicatedStorage.Shared.Utilities.RegionAccess)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local RegionService = {}

RegionService.__index = RegionService

function RegionService.new(profileService, securityService)
	local self = setmetatable({}, RegionService)
	self.profileService = profileService
	self.security = securityService
	self.teleporting = {} -- [player] = true, пока идёт переход
	return self
end

function RegionService:IsTeleporting(player)
	return self.teleporting[player] == true
end

function RegionService:SetTeleporting(player, value)
	if value then
		self.teleporting[player] = true
	else
		self.teleporting[player] = nil
	end
end

-- Полная проверка допуска игрока в регион.
function RegionService:CanPlayerEnterRegion(player, regionId)
	local profile = player and self.profileService:Get(player) or nil

	local result = RegionAccess.Check({
		regionId = regionId,
		profile = profile,
		isTeleporting = self:IsTeleporting(player),
		isRateLimited = player ~= nil and not self.security:Allow("teleport", player.UserId),
		serverAvailable = true,
	})

	if not result.Allowed then
		Logger.Debug("region_access", "отказ", {
			userId = player and player.UserId or 0,
			region = tostring(regionId),
			reason = result.Reason,
		})
	end

	return result
end

-- Проверка без списания лимита (для отрисовки списка регионов).
function RegionService:PeekAccess(profile, regionId)
	return RegionAccess.Check({
		regionId = regionId,
		profile = profile,
		isTeleporting = false,
		isRateLimited = false,
		serverAvailable = true,
	})
end

-- Список регионов для клиента: только безопасные поля.
function RegionService:ListRegions(profile)
	local currentRegion = RegionConfig.CurrentRegionId()
	local regions = {}

	for _, regionId in ipairs(RegionConfig.OrderedIds()) do
		local definition = RegionConfig.Get(regionId)
		if definition then
			local access = self:PeekAccess(profile, regionId)
			local contentReady = RegionConfig.IsContentReady(regionId)

			local lockReason
			if not access.Allowed then
				lockReason = access.Message
			elseif not contentReady then
				lockReason = "Регион в разработке"
			end

			table.insert(regions, {
				Id = regionId,
				DisplayName = definition.DisplayName,
				Subtitle = definition.Subtitle,
				RequiredRank = definition.RequiredRank,
				RequiredReputation = definition.RequiredReputation,
				RequiredQuest = definition.RequiredQuest,
				Requirements = RegionConfig.RequirementsText(regionId),
				IsUnlocked = access.Allowed,
				IsPlayable = RegionConfig.IsPlaceConfigured(regionId),
				IsOpen = access.Allowed and contentReady and RegionConfig.IsPlaceConfigured(regionId),
				IsCurrent = regionId == currentRegion,
				LockReason = lockReason,
				Theme = definition.Theme,
				ContentStatus = definition.ContentStatus,
			})
		end
	end

	return regions
end

-- Куда вернуть игрока при сбое: последний валидный регион, иначе лобби.
function RegionService:FallbackRegion(profile)
	local world = (profile and profile.World) or {}
	local lastRegion = (profile and profile.Session and profile.Session.LastRegionId) or world.CurrentRegionId

	if lastRegion and lastRegion ~= WorldConfig.LobbyRegionId then
		local access = self:PeekAccess(profile, lastRegion)
		if access.Allowed and RegionConfig.IsPlaceConfigured(lastRegion) then
			return lastRegion
		end
	end

	return WorldConfig.LobbyRegionId
end

-- Единственное место, где меняется текущий регион после прибытия.
function RegionService:MarkArrived(profile, regionId)
	profile.World = profile.World or {}
	profile.Session = profile.Session or {}
	profile.World.CurrentRegionId = regionId
	profile.Session.LastRegionId = regionId
	profile.Session.LastPlaceId = game.PlaceId

	if type(profile.World.UnlockedRegions) ~= "table" then
		profile.World.UnlockedRegions = {}
	end
	if regionId ~= WorldConfig.LobbyRegionId then
		profile.World.UnlockedRegions[regionId] = true
	end
end

-- Открыть регион по правилам (для этапа 5: сюжет/квесты).
function RegionService:UnlockRegion(profile, regionId)
	local definition = RegionConfig.Get(regionId)
	if not definition then
		return false, "Регион не найден"
	end
	local access = self:PeekAccess(profile, regionId)
	if not access.Allowed and access.Reason ~= RegionAccess.Reasons.RegionLocked then
		return false, access.Message
	end
	profile.World = profile.World or {}
	profile.World.UnlockedRegions = profile.World.UnlockedRegions or {}
	profile.World.UnlockedRegions[regionId] = true
	Logger.Info("region_unlock", "регион открыт", { userId = profile.UserId, region = regionId })
	return true, "Открыто"
end

return RegionService
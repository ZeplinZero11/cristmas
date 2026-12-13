--[[
	RegionHandler — обработчики запросов клиента по регионам и переходам.
	Все аргументы проверяются: тип, длина, известность региона.
	Клиент не может передать PlaceId, деньги, ранг или TeleportData.
]]

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local WorldRemotes = require(game.ReplicatedStorage.Shared.Utilities.WorldRemotes)
local Validate = require(game.ReplicatedStorage.Shared.Utilities.Validate)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local MapLoader = require(game.ServerScriptService.ServerWorld.Map.MapLoader)

local RegionHandler = {}

RegionHandler.__index = RegionHandler

function RegionHandler.new(ctx)
	local self = setmetatable({}, RegionHandler)
	self.profileService = ctx.profileService
	self.regionService = ctx.regionService
	self.teleportService = ctx.teleportService
	self.security = ctx.security
	self.eventService = ctx.eventService
	self.remotes = ctx.remotes
	return self
end

-- Список регионов + состояние профиля + событие: один ответ для лобби.
function RegionHandler:HandleRegionInfo(player)
	if not self.security:Allow("regionInfo", player.UserId) then
		return { Ok = false, Reason = "RateLimited", Regions = {} }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Regions = {} }
	end

	local regions = self.regionService:ListRegions(profile)
	local clientProfile = self.profileService:ToClient(player)
	local eventState = self.eventService:GetClientState(player, profile)
	local accessFn = function(regionId)
		return self.regionService:PeekAccess(profile, regionId).Allowed
	end

	return {
		Ok = true,
		Regions = regions,
		Profile = clientProfile,
		Event = eventState,
		CurrentRegionId = RegionConfig.CurrentRegionId(),
		Directions = MapLoader.GetDirections(accessFn),
		LastRegionId = profile.Session and profile.Session.LastRegionId,
	}
end

-- Запрос перехода. Единственный вход в TeleportService.
function RegionHandler:HandleTeleport(player, regionId)
	if not Validate.IsString(regionId, 48) then
		Logger.Warn("security", "некорректный regionId от клиента", { userId = player.UserId })
		return { Ok = false, Code = "Denied", Reason = "RegionNotFound", Message = "Некорректный регион" }
	end

	local result = self.teleportService:Travel(player, regionId)

	if result.Ok then
		self.security:Audit("travel_request", player.UserId, {
			region = regionId,
			travelId = result.TravelId,
		})
	else
		Logger.Info("travel_denied", "переход отклонён", {
			userId = player.UserId,
			region = regionId,
			reason = result.Reason,
		})
	end

	-- Наружу отдаём только то, что нужно UI.
	return {
		Ok = result.Ok,
		Code = result.Code,
		Reason = result.Reason,
		Message = result.Message,
		RegionId = result.RegionId,
		RequiredRank = result.RequiredRank,
		CurrentRank = result.CurrentRank,
	}
end

-- Вклад в глобальное событие. Только для активного события и разумных чисел.
function RegionHandler:HandleContribution(player, amount)
	if not self.security:Allow("eventClaim", player.UserId) then
		return { Ok = false, Reason = "RateLimited", Message = "Слишком часто" }
	end
	return self.eventService:AddContribution(player, amount)
end

-- Награда за событие: один раз на EventId.
function RegionHandler:HandleClaimReward(player)
	if not self.security:Allow("eventClaim", player.UserId) then
		return { Ok = false, Reason = "RateLimited", Message = "Слишком часто" }
	end
	return self.eventService:ClaimReward(player)
end

-- Повторный вход в последний регион.
function RegionHandler:HandleReturnToLast(player)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end
	local lastRegion = profile.Session and profile.Session.LastRegionId
	if type(lastRegion) ~= "string" or not RegionConfig.IsWorldRegion(lastRegion) then
		return { Ok = false, Reason = "RegionNotFound", Message = "Нет последнего региона" }
	end
	local result = self.teleportService:Travel(player, lastRegion)
	return {
		Ok = result.Ok,
		Code = result.Code,
		Reason = result.Reason,
		Message = result.Message,
		RegionId = result.RegionId,
	}
end

function RegionHandler:Bind()
	local infoRemote = self.remotes.RequestRegionInfo
	local teleportRemote = self.remotes.RequestTeleport

	infoRemote.OnServerInvoke = function(player)
		return self:HandleRegionInfo(player)
	end

	teleportRemote.OnServerInvoke = function(player, action, payload)
		if action == "teleport" then
			return self:HandleTeleport(player, payload)
		elseif action == "return_last" then
			return self:HandleReturnToLast(player)
		elseif action == "contribute" then
			return self:HandleContribution(player, payload)
		elseif action == "claim_event" then
			return self:HandleClaimReward(player)
		end
		return { Ok = false, Reason = "UnknownAction", Message = "Неизвестное действие" }
	end

	Logger.Debug("handler", "RegionHandler подключён", {})
end

return RegionHandler
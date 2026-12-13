--[[
	TravelHandler — серверная сторона прибытия и уведомлений о переходе.
	Срабатывает после загрузки профиля:
		1. читаем TeleportData (только технические поля);
		2. сверяем PendingTravel и TravelId;
		3. повторно проверяем доступ;
		4. ставим CurrentRegion;
		5. сообщаем клиенту, что можно убирать загрузочный экран.

	Награды за переход здесь не выдаются вовсе — это исключает дублирование.
]]

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local TravelHandler = {}

TravelHandler.__index = TravelHandler

function TravelHandler.new(ctx)
	local self = setmetatable({}, TravelHandler)
	self.profileService = ctx.profileService
	self.teleportService = ctx.teleportService
	self.regionService = ctx.regionService
	self.remotes = ctx.remotes
	return self
end

-- Вызывать после того, как профиль загружен.
function TravelHandler:OnPlayerReady(player)
	local arrival = self.teleportService:HandleArrival(player)

	if arrival then
		self.remotes.TeleportStatus:FireClient(player, {
			State = "Arrived",
			RegionId = arrival.RegionId,
			FromRegion = arrival.FromRegion,
			SpawnName = arrival.SpawnName,
			Message = "Добро пожаловать в регион «" .. ((RegionConfig.Get(arrival.RegionId) or {}).DisplayName or arrival.RegionId) .. "»",
		})
	else
		-- Обычный вход без перехода: сообщаем, где игрок находится.
		self.remotes.TeleportStatus:FireClient(player, {
			State = "Idle",
			RegionId = RegionConfig.CurrentRegionId(),
			Message = "",
		})
	end

	-- Профиль для HUD: безопасный срез, не сырые данные.
	local clientProfile = self.profileService:ToClient(player)
	if clientProfile then
		self.remotes.ProfileSync:FireClient(player, clientProfile)
	end

	Logger.Info("player_ready", "игрок готов", {
		userId = player.UserId,
		region = RegionConfig.CurrentRegionId(),
		arrived = arrival ~= nil,
	})
end

function TravelHandler:Bind()
	-- Клиент не присылает подтверждений о переходе: только сервер решает.
end

return TravelHandler
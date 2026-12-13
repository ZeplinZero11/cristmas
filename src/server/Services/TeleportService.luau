--[[
	TeleportService — безопасный переход между Places.

	Клиент присылает ТОЛЬКО regionId. PlaceId, права, награды и TravelData
	формируются на сервере. TeleportData содержит только технические поля
	и не является источником прав.

	Порядок:
	  1. rate limit;
	  2. CanPlayerEnterRegion (RegionService -> RegionAccess);
	  3. статус Teleporting;
	  4. PendingTravel записывается в профиль + сохранение (await);
	  5. серверный travel token;
	  6. TeleportAsync с минимальными данными;
	  7. при ошибке — статус снят, PendingTravel отменён, причина в лог,
	     клиент получает возможность повторить.
]]

local RobloxTeleportService = game:GetService("TeleportService")

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local TeleportService = {}

TeleportService.__index = TeleportService

local function newTravelId()
	local bytes = {}
	for index = 1, WorldConfig.Travel.TokenLength do
		bytes[index] = string.format("%02x", math.random(0, 255))
	end
	return "travel_" .. os.time() .. "_" .. table.concat(bytes)
end

function TeleportService.new(profileService, regionService, securityService)
	local self = setmetatable({}, TeleportService)
	self.profileService = profileService
	self.regionService = regionService
	self.security = securityService
	self.inFlight = {}
	self.statusRemote = nil

	RobloxTeleportService.TeleportInitFailed:Connect(function(player, _result, errorMessage)
		self:_onTeleportFailed(player, errorMessage)
	end)

	return self
end

function TeleportService:SetStatusRemote(remote)
	self.statusRemote = remote
end

local function sendStatus(self, player, payload)
	if self.statusRemote and player and player.Parent then
		self.statusRemote:FireClient(player, payload)
	end
end

-- Основной вход. Возвращает { Ok, Code, Reason, Message, RegionId, TravelId }.
function TeleportService:Travel(player, regionId)
	if not player or not player.Parent then
		return { Ok = false, Code = "Denied", Reason = "PlayerGone", Message = "Игрок не найден" }
	end

	if self.inFlight[player] then
		return {
			Ok = false,
			Code = "Denied",
			Reason = "AlreadyTeleporting",
			Message = "Сани уже в пути",
		}
	end

	local access = self.regionService:CanPlayerEnterRegion(player, regionId)
	if not access.Allowed then
		return {
			Ok = false,
			Code = access.Reason == "RateLimited" and "Throttled" or "Denied",
			Reason = access.Reason,
			Message = access.Message,
			RequiredRank = access.RequiredRank,
			CurrentRank = access.CurrentRank,
			RegionId = regionId,
		}
	end

	local currentRegion = RegionConfig.CurrentRegionId()
	if regionId == currentRegion then
		return {
			Ok = false,
			Code = "Denied",
			Reason = "SameRegion",
			Message = "Вы уже в этом регионе",
			RegionId = regionId,
		}
	end

	local placeId = RegionConfig.GetPlaceId(regionId)
	local definition = RegionConfig.Get(regionId)
	local travelId = newTravelId()
	local now = os.time()

	self.inFlight[player] = { travelId = travelId, regionId = regionId, startedAt = now }
	self.regionService:SetTeleporting(player, true)

	local saved, saveError = self.profileService:Update(player, function(profile)
		profile.Session = profile.Session or {}
		profile.Session.PendingTravel = {
			Id = travelId,
			FromRegion = currentRegion,
			ToRegion = regionId,
			RequestedAt = now,
			ExpiresAt = now + WorldConfig.Travel.PendingTimeout,
			Status = "Pending",
		}
		profile.Session.LastPlaceId = game.PlaceId
		profile.Session.LastRegionId = currentRegion
	end)

	if not saved then
		self.inFlight[player] = nil
		self.regionService:SetTeleporting(player, false)
		Logger.Error("travel_error", "не удалось сохранить профиль перед переходом", {
			userId = player.UserId,
			region = regionId,
			error = tostring(saveError),
		})
		return {
			Ok = false,
			Code = "SaveFailed",
			Reason = "ProfileNotLoaded",
			Message = "Не удалось сохранить прогресс — прогресс не потерян, попробуйте ещё раз",
			RegionId = regionId,
		}
	end

	local teleportData = {
		TravelId = travelId,
		FromRegion = currentRegion,
		DestinationRegion = regionId,
		CreatedAt = now,
	}

	Logger.Info("travel_start", "переход начат", {
		userId = player.UserId,
		from = currentRegion,
		to = regionId,
		placeId = placeId,
		travelId = travelId,
	})

	sendStatus(self, player, {
		State = "Traveling",
		RegionId = regionId,
		RegionName = definition and definition.DisplayName or regionId,
		Message = "Сани отправляются…",
	})

	task.spawn(function()
		local options = Instance.new("TeleportOptions")
		options.ShouldReserveServer = false
		options:SetTeleportData(teleportData)

		local ok, result = pcall(function()
			return RobloxTeleportService:TeleportAsync(placeId, { player }, options)
		end)

		if not ok then
			self:_onTeleportFailed(player, tostring(result))
			return
		end

		task.delay(6, function()
			if self.inFlight[player] then
				self.inFlight[player] = nil
				self.regionService:SetTeleporting(player, false)
			end
		end)
	end)

	return {
		Ok = true,
		Code = "Started",
		Reason = "Ok",
		Message = "Переход в регион «" .. ((definition and definition.DisplayName) or regionId) .. "»",
		RegionId = regionId,
		TravelId = travelId,
	}
end

-- Неудачный переход: прогресс не трогаем, статус снимаем, даём повторить.
function TeleportService:_onTeleportFailed(player, errorMessage)
	if not player then
		return
	end

	local state = self.inFlight[player]
	self.inFlight[player] = nil
	self.regionService:SetTeleporting(player, false)

	local failedRegion = state and state.regionId or nil

	Logger.Error("teleport_failed", "телепорт не удался", {
		userId = player.UserId,
		region = tostring(failedRegion),
		error = tostring(errorMessage),
	})

	-- PendingTravel отменяем: деньги, инвентарь и открытые регионы не менялись.
	if player.Parent then
		local profile = self.profileService:Get(player)
		if profile then
			self.profileService:Update(player, function(data)
				data.Session = data.Session or {}
				local pending = data.Session.PendingTravel
				if type(pending) == "table" and pending.Status == "Pending" then
					pending.Status = "Failed"
				end
				data.Session.PendingTravel = nil
			end)
		end

		local fallback = profile and self.regionService:FallbackRegion(profile) or WorldConfig.LobbyRegionId
		sendStatus(self, player, {
			State = "Failed",
			RegionId = failedRegion,
			FallbackRegionId = fallback,
			CanRetry = true,
			Message = "Сани не доехали. Прогресс сохранён — можно попробовать снова",
		})
	end
end

-- Прибытие на новый сервер: читаем TeleportData, сверяем PendingTravel,
-- повторно проверяем доступ. Награды за переход не выдаются вовсе.
function TeleportService:HandleArrival(player)
	local ok, teleportData = pcall(function()
		return player:GetJoinData().TeleportData
	end)

	if not ok or type(teleportData) ~= "table" then
		Logger.Debug("travel_arrival", "нет TeleportData", { userId = player.UserId })
		return nil
	end

	local travelId = teleportData.TravelId
	local destination = teleportData.DestinationRegion

	if type(travelId) ~= "string" or type(destination) ~= "string" then
		Logger.Warn("travel_arrival", "некорректный TeleportData", { userId = player.UserId })
		return nil
	end

	if not RegionConfig.IsWorldRegion(destination) then
		Logger.Warn("travel_arrival", "неизвестный регион в TeleportData", {
			userId = player.UserId,
			region = destination,
		})
		return nil
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return nil
	end

	local pending = profile.Session and profile.Session.PendingTravel
	if type(pending) ~= "table" then
		Logger.Debug("travel_arrival", "PendingTravel отсутствует", {
			userId = player.UserId,
			travelId = travelId,
		})
		return nil
	end

	-- TravelId должен совпадать: иначе это чужой/повторный переход.
	if pending.Id ~= travelId then
		Logger.Warn("travel_arrival", "TravelId не совпадает — переход игнорируется", {
			userId = player.UserId,
			expected = tostring(pending.Id),
			received = travelId,
		})
		return nil
	end

	-- Повтор уже использованного TravelId: ничего не награждаем и не меняем.
	if pending.Status ~= "Pending" then
		Logger.Warn("travel_arrival", "TravelId уже использован", {
			userId = player.UserId,
			status = tostring(pending.Status),
		})
		return nil
	end

	if (tonumber(pending.ExpiresAt) or 0) < os.time() then
		Logger.Warn("travel_arrival", "PendingTravel истёк", { userId = player.UserId })
		self.profileService:Update(player, function(data)
			data.Session = data.Session or {}
			data.Session.PendingTravel = nil
		end)
		return nil
	end

	-- Повторная серверная проверка: TeleportData не считается доверенным.
	local access = self.regionService:PeekAccess(profile, destination)
	if not access.Allowed then
		Logger.Warn("travel_arrival", "доступ не подтверждён на новом сервере", {
			userId = player.UserId,
			region = destination,
			reason = access.Reason,
		})
		self.profileService:Update(player, function(data)
			data.Session = data.Session or {}
			data.Session.PendingTravel = nil
		end)
		return nil
	end

	local arrivedRegion = destination
	self.profileService:Update(player, function(data)
		data.Session = data.Session or {}
		local record = data.Session.PendingTravel
		if type(record) == "table" then
			record.Status = "Arrived"
		end
		data.Session.PendingTravel = nil
		self.regionService:MarkArrived(data, arrivedRegion)
	end)

	Logger.Info("travel_arrival", "переход завершён", {
		userId = player.UserId,
		from = tostring(pending.FromRegion),
		to = arrivedRegion,
		travelId = travelId,
	})

	return {
		TravelId = travelId,
		FromRegion = pending.FromRegion,
		RegionId = arrivedRegion,
		SpawnName = (RegionConfig.Get(arrivedRegion) or {}).SpawnName,
	}
end

-- Возврат в безопасный регион (кнопка «Вернуться» в лобби).
function TeleportService:ReturnToFallback(player)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Message = "Профиль ещё загружается" }
	end
	local fallback = self.regionService:FallbackRegion(profile)
	if fallback == RegionConfig.CurrentRegionId() then
		return { Ok = false, Message = "Вы уже здесь" }
	end
	return self:Travel(player, fallback)
end

return TeleportService

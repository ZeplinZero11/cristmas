--[[
	ServerRegistryService — реестр активных серверов в MemoryStore.
	Каждый сервер публикует heartbeat (RegionId, PlaceId, JobId, игроки, режим)
	с TTL. Устаревшие записи игнорируются и не считаются живыми серверами.

	MemoryStore — временные данные: реестр нельзя использовать как источник
	истины о прогрессе игрока.
]]

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local Scheduler = require(game.ReplicatedStorage.Shared.Utilities.Scheduler)

local ServerRegistryService = {}

ServerRegistryService.__index = ServerRegistryService

function ServerRegistryService.new()
	local self = setmetatable({}, ServerRegistryService)
	self.sortedMap = nil
	self.scheduler = Scheduler.new("ServerRegistryService")
	self.regionId = RegionConfig.CurrentRegionId()
	self.placeId = game.PlaceId
	self.jobId = game.JobId ~= "" and game.JobId or "studio"
	self.serverMode = "Public"
	self.started = false
	return self
end

function ServerRegistryService:_map()
	if self.sortedMap then
		return self.sortedMap
	end
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap(WorldConfig.Server.RegistryStoreName)
	end)
	if not ok then
		warn("[ServerRegistryService] MemoryStore недоступен: " .. tostring(map))
		return nil
	end
	self.sortedMap = map
	return map
end

function ServerRegistryService:GetEntry()
	return {
		RegionId = self.regionId,
		PlaceId = self.placeId,
		JobId = self.jobId,
		PlayerCount = #Players:GetPlayers(),
		MaxPlayers = WorldConfig.Server.MaxPlayers,
		ServerMode = self.serverMode,
		Available = #Players:GetPlayers() < WorldConfig.Server.MaxPlayers,
		LastHeartbeat = os.time(),
	}
end

function ServerRegistryService:PublishHeartbeat()
	local map = self:_map()
	if not map then
		return false
	end
	local entry = self:GetEntry()
	local key = string.format("%s|%s", self.regionId, self.jobId)
	local ok, err = pcall(function()
		map:SetAsync(key, entry, WorldConfig.Server.RegistryTtl, entry.LastHeartbeat)
	end)
	if not ok then
		warn("[ServerRegistryService] heartbeat не отправлен: " .. tostring(err))
		return false
	end
	return true
end

-- Список серверов региона; устаревшие записи отбрасываются.
function ServerRegistryService:ListServers(regionId)
	local map = self:_map()
	if not map then
		return {}
	end

	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Descending, 50, nil, os.time())
	end)
	if not ok then
		warn("[ServerRegistryService] список серверов недоступен: " .. tostring(items))
		return {}
	end

	local now = os.time()
	local servers = {}
	for _, item in ipairs(items or {}) do
		local entry = item.value
		if type(entry) == "table" then
			local fresh = (tonumber(entry.LastHeartbeat) or 0) + WorldConfig.Server.RegistryTtl >= now
			local matches = (regionId == nil) or entry.RegionId == regionId
			if fresh and matches then
				table.insert(servers, {
					RegionId = entry.RegionId,
					PlaceId = entry.PlaceId,
					JobId = entry.JobId,
					PlayerCount = entry.PlayerCount,
					MaxPlayers = entry.MaxPlayers,
					ServerMode = entry.ServerMode,
					Available = entry.Available,
					LastHeartbeat = entry.LastHeartbeat,
				})
			end
		end
	end

	return servers
end

function ServerRegistryService:Start()
	if self.started then
		return
	end
	self.started = true

	self.scheduler:Every(WorldConfig.Server.HeartbeatInterval, function()
		task.spawn(function()
			self:PublishHeartbeat()
		end)
	end)
	self.scheduler:Start()

	-- Первый heartbeat сразу, не ждём интервал. Отдельный поток: MemoryStore
	-- в Studio без публикации может отвечать медленно.
	task.spawn(function()
		self:PublishHeartbeat()
	end)

	Players.PlayerAdded:Connect(function()
		task.delay(2, function()
			task.spawn(function()
				self:PublishHeartbeat()
			end)
		end)
	end)
end

function ServerRegistryService:Stop()
	self.scheduler:Stop()
	local map = self:_map()
	if not map then
		return
	end
	local key = string.format("%s|%s", self.regionId, self.jobId)
	pcall(function()
		map:RemoveAsync(key)
	end)
end

return ServerRegistryService
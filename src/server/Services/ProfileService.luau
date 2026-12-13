--[[
	ProfileService — источник истины для данных игрока.
	DataStore: ключ User_{UserId} (RTBF-совместимо), UpdateAsync для записи,
	сессионная блокировка Lock_User_{UserId} с TTL, автосейв, BindToClose.
	Все изменения проходят через Update(player, fn) — на сервере, не на клиенте.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local ProfileSchema = require(game.ReplicatedStorage.Shared.Utilities.ProfileSchema)

local ProfileService = {}

ProfileService.__index = ProfileService

local function tryGetStore(name)
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	if not ok then
		warn("[ProfileService] недоступен DataStore " .. name .. ": " .. tostring(store))
		return nil
	end
	return store
end

-- В Studio у опубликованного плейса DataStore отвечает 403, пока в настройках
-- игры не включён доступ к API. Это не повод выкидывать тестера: работаем
-- без сохранений, как в неопубликованном файле.
local function isStudioApiDenied(err)
	if not RunService:IsStudio() then
		return false
	end
	local text = tostring(err)
	return string.find(text, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(text, "API access", 1, true) ~= nil
		or string.find(text, "403", 1, true) ~= nil
end

local function retry(attempts, fn)
	local lastError
	for attempt = 1, attempts or 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		-- Отказ доступа к API в Studio не пройдёт от повтора: не ждём зря.
		if isStudioApiDenied(result) then
			break
		end
		if attempt < (attempts or 3) then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

function ProfileService:_goOffline(reason)
	if self.store or self.lockStore then
		warn("[ProfileService] Studio без доступа к API: профили не сохраняются. "
			.. "Включите Game Settings → Security → Enable Studio Access to API Services. (" .. tostring(reason) .. ")")
	end
	self.store = nil
	self.lockStore = nil
end

function ProfileService.new()
	local self = setmetatable({}, ProfileService)
	self.profiles = {}
	self.locks = {}
	self.store = tryGetStore(WorldConfig.ProfileStoreName)
	self.lockStore = tryGetStore(WorldConfig.SessionLockStoreName)
	self.jobId = game.JobId ~= "" and game.JobId or "studio"
	self.started = false
	return self
end

local function profileKey(userId)
	return WorldConfig.ProfileKeyPrefix .. tostring(userId)
end

local function lockKey(userId)
	return WorldConfig.SessionLockKeyPrefix .. tostring(userId)
end

-- Сессионная блокировка: один сервер владеет профилем одновременно.
-- В Studio без публикации DataStore недоступен — тогда работаем без блокировки,
-- чтобы локальный тест не зависал.
function ProfileService:_acquireLock(userId)
	if not self.lockStore then
		return true
	end

	local now = os.time()
	local ok, result = retry(WorldConfig.Server.SaveRetries, function()
		return self.lockStore:UpdateAsync(lockKey(userId), function(current)
			if type(current) == "table" then
				local owner = tostring(current.JobId or "")
				local expiresAt = tonumber(current.ExpiresAt) or 0
				if owner ~= self.jobId and expiresAt > now then
					return nil -- чужой живой lock, не перезаписываем
				end
			end
			return { JobId = self.jobId, ExpiresAt = now + WorldConfig.SessionLockTtl }
		end, { userId })
	end)

	if not ok then
		if isStudioApiDenied(result) then
			self:_goOffline(result)
			return true
		end
		warn("[ProfileService] lock не получен для " .. tostring(userId) .. ": " .. tostring(result))
		return false, "LockFailed"
	end
	-- Если lock живой и чужой, UpdateAsync ничего не пишет и возвращает текущий
	-- (чужой) lock: раньше это ошибочно считалось успехом.
	if type(result) ~= "table" or tostring(result.JobId) ~= self.jobId then
		return false, "SessionLocked"
	end
	self.locks[userId] = true
	return true
end

function ProfileService:_releaseLock(userId)
	if not self.locks[userId] then
		return
	end
	self.locks[userId] = nil
	if not self.lockStore then
		return
	end
	pcall(function()
		self.lockStore:RemoveAsync(lockKey(userId))
	end)
end

-- Загрузка профиля: lock -> чтение -> нормализация -> кэш.
function ProfileService:LoadAsync(player)
	if self.profiles[player] then
		return self.profiles[player]
	end

	local userId = player.UserId
	local locked, lockError = self:_acquireLock(userId)
	if not locked then
		return nil, lockError or "SessionLocked"
	end

	local raw
	if self.store then
		local ok, result = retry(WorldConfig.Server.SaveRetries, function()
			return self.store:GetAsync(profileKey(userId))
		end)
		if not ok and isStudioApiDenied(result) then
			self:_goOffline(result)
		elseif not ok then
			warn("[ProfileService] чтение профиля не удалось: " .. tostring(result))
			self:_releaseLock(userId)
			return nil, "LoadFailed"
		else
			raw = result
		end
	end

	local corruptedBackup
	local profile, repaired = ProfileSchema.Normalize(raw)

	if repaired and raw ~= nil then
		local okJson, encoded = pcall(function()
			return HttpService:JSONEncode(raw)
		end)
		if okJson then
			corruptedBackup = string.sub(encoded, 1, 4000)
		end
	end

	if corruptedBackup then
		profile.CorruptedBackup = corruptedBackup
		warn("[ProfileService] профиль " .. tostring(userId) .. " восстановлен, данные сохранены в CorruptedBackup")
	end

	self.profiles[player] = profile
	self:_touchSession(player, profile)

	local ok, err = self:SaveAsync(player)
	if not ok then
		warn("[ProfileService] первичное сохранение не удалось: " .. tostring(err))
	end

	return profile
end

-- Обновление профиля одной функцией: чтение, изменение, атомарный сейв.
function ProfileService:Update(player, mutate)
	local profile = self.profiles[player]
	if not profile then
		return false, "NoProfile"
	end
	local ok, err = pcall(mutate, profile)
	if not ok then
		warn("[ProfileService] Update упал: " .. tostring(err))
		return false, "CallbackFailed"
	end
	return self:SaveAsync(player)
end

function ProfileService:Get(player)
	return self.profiles[player]
end

function ProfileService:SaveAsync(player)
	local profile = self.profiles[player]
	if not profile then
		return false, "NoProfile"
	end
	if not self.store then
		return false, "NoStore"
	end

	local userId = player.UserId
	local snapshot = ProfileSchema.Normalize(profile)
	-- Отвязываем снимок от живого профиля: DataStore сериализует таблицу
	-- уже после возврата, и изменения «на лету» не должны попадать в сейв.
	local okCopy, detached = pcall(function()
		return HttpService:JSONDecode(HttpService:JSONEncode(snapshot))
	end)
	if okCopy and type(detached) == "table" then
		snapshot = detached
	end
	local ok, err = retry(WorldConfig.Server.SaveRetries, function()
		return self.store:UpdateAsync(profileKey(userId), function(current)
			-- Чужой сервер уже сохранил более новую версию — не затираем её.
			if type(current) == "table" and tonumber(current.SchemaVersion or 0) > tonumber(snapshot.SchemaVersion or 0) then
				return nil
			end
			return snapshot
		end, { userId })
	end)

	if not ok then
		warn("[ProfileService] сохранение не удалось: " .. tostring(err))
		return false, "SaveFailed"
	end
	return true
end

function ProfileService:ToClient(player)
	local profile = self.profiles[player]
	if not profile then
		return nil
	end
	return ProfileSchema.ToClient(profile)
end

-- Сессия: фиксируем, где игрок находится. Вызывается при загрузке и переходе.
function ProfileService:_touchSession(player, profile)
	profile.Session = profile.Session or {}
	profile.Session.LastPlaceId = game.PlaceId
	profile.Session.LastRegionId = RegionConfig.CurrentRegionId()
	if profile.World and profile.World.CurrentRegionId == nil then
		profile.World.CurrentRegionId = profile.Session.LastRegionId
	end
end

function ProfileService:ReleaseAsync(player, _reason)
	local profile = self.profiles[player]
	if profile == nil then
		self:_releaseLock(player.UserId)
		return
	end

	local pending = profile.Session and profile.Session.PendingTravel
	if pending and pending.Status == "Pending" then
		-- Игрок ушёл, не доехав: переход отменяется, валюта и прогресс уже сохранены.
		pending.Status = "Aborted"
		profile.Session.PendingTravel = nil
	end

-- Сохраняем всегда: и при выходе, и при переходе, и при выключении сервера.
	self:SaveAsync(player)

	self.profiles[player] = nil
	self:_releaseLock(player.UserId)
end

function ProfileService:Start()
	if self.started then
		return
	end
	self.started = true

	Players.PlayerRemoving:Connect(function(player)
		local ok, err = pcall(function()
			self:ReleaseAsync(player, "leaving")
		end)
		if not ok then
			warn("[ProfileService] ошибка при выходе: " .. tostring(err))
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in pairs(self.profiles) do
			pending += 1
			task.spawn(function()
				pcall(function()
					self:ReleaseAsync(player, "shutdown")
				end)
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
			pending = 0
			for _ in pairs(self.profiles) do
				pending += 1
			end
		end
	end)

	task.spawn(function()
		while RunService:IsRunning() do
			task.wait(WorldConfig.Server.AutosaveInterval)
			for player in pairs(self.profiles) do
				if player.Parent then
					local ok, err = pcall(function()
						self:SaveAsync(player)
					end)
					if not ok then
						warn("[ProfileService] автосейв упал: " .. tostring(err))
					end
				end
			end
		end
	end)
end

return ProfileService


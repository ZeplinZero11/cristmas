--[[
	GlobalEventService — сезонное событие «Большой рождественский заказ»,
	видимое во всех Places.

	Источник истины: постоянное состояние (DataStore или MemoryStore).
	MessagingService — только сигнал «состояние обновилось».

	Массовые вклады агрегируются на сервере: локальная сумма копится в памяти
	и сбрасывается в хранилище пачками (BatchInterval), а не на каждую сладость.
	Это защищает от лимитов DataStore.

	Награда привязана к EventId и выдаётся один раз: отметка хранится
	в профиле игрока (World.CompletedQuests["event_"..EventId]).
]]

local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")

local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)
local Scheduler = require(game.ReplicatedStorage.Shared.Utilities.Scheduler)

local GlobalEventService = {}

GlobalEventService.__index = GlobalEventService

-- Описание сезонного события. Значения можно менять без правки кода карт.
GlobalEventService.SeasonEvent = {
	Id = "great_christmas_order",
	Name = "Большой рождественский заказ",
	Description = "Городу нужны подарочные наборы. Каждый регион вносит свой вклад.",
	Goal = 100000,
	Duration = 3 * 24 * 60 * 60,
	BatchInterval = 15,
	Rewards = {
		{ Contribution = 10, Coins = 500 },
		{ Contribution = 50, Coins = 2500, EventCurrency = 25 },
		{ Contribution = 200, Coins = 10000, EventCurrency = 100 },
	},
}

function GlobalEventService.new(profileService)
	local self = setmetatable({}, GlobalEventService)
	self.profileService = profileService
	self.store = nil
	self.memoryStore = nil
	self.state = nil
	self.pendingContribution = 0
	self.pendingByUser = {}
	self.scheduler = Scheduler.new("GlobalEventService")
	self.started = false
	self.onStateChanged = nil
	return self
end

local STATE_KEY = "season_event_state"

function GlobalEventService:_ensureStores()
	if not self.store then
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore(WorldConfig.EventStateStoreName)
		end)
		self.store = ok and store or nil
		if not ok then
			Logger.Warn("event", "DataStore событий недоступен", { error = tostring(store) })
		end
	end
	if not self.memoryStore then
		local ok, map = pcall(function()
			return game:GetService("MemoryStoreService"):GetHashMap("GoldenWinter_EventState_v1")
		end)
		self.memoryStore = ok and map or nil
	end
end

local function defaultState()
	local now = os.time()
	return {
		EventId = GlobalEventService.SeasonEvent.Id,
		Name = GlobalEventService.SeasonEvent.Name,
		Description = GlobalEventService.SeasonEvent.Description,
		State = "Scheduled",
		Goal = GlobalEventService.SeasonEvent.Goal,
		Progress = 0,
		StartsAt = now,
		EndsAt = now + GlobalEventService.SeasonEvent.Duration,
		UpdatedAt = now,
	}
end

local function normalizeState(raw)
	if type(raw) ~= "table" then
		return defaultState()
	end
	local state = defaultState()
	for key, value in pairs(raw) do
		state[key] = value
	end
	state.Goal = math.max(1, tonumber(state.Goal) or GlobalEventService.SeasonEvent.Goal)
	state.Progress = math.max(0, tonumber(state.Progress) or 0)
	state.StartsAt = tonumber(state.StartsAt) or os.time()
	state.EndsAt = tonumber(state.EndsAt) or (os.time() + GlobalEventService.SeasonEvent.Duration)
	state.EventId = GlobalEventService.SeasonEvent.Id
	return state
end

-- Чтение состояния: DataStore, затем MemoryStore, иначе локальный дефолт.
function GlobalEventService:ReadState()
	self:_ensureStores()

	if self.store then
		local ok, raw = pcall(function()
			return self.store:GetAsync(STATE_KEY)
		end)
		if ok and type(raw) == "table" then
			self.state = normalizeState(raw)
			return self.state
		end
	end

	if self.memoryStore then
		local ok, raw = pcall(function()
			return self.memoryStore:GetAsync(STATE_KEY)
		end)
		if ok and type(raw) == "table" then
			self.state = normalizeState(raw)
			return self.state
		end
	end

	if not self.state then
		self.state = defaultState()
	end
	return self.state
end

-- Запись состояния: DataStore (истина) + MemoryStore (быстрый кэш).
function GlobalEventService:WriteState(state)
	self.state = normalizeState(state)
	self.state.UpdatedAt = os.time()
	self:_ensureStores()

	local written = false
	if self.store then
		local ok, err = pcall(function()
			self.store:SetAsync(STATE_KEY, self.state)
		end)
		written = ok
		if not ok then
			Logger.Warn("event", "запись состояния не удалась", { error = tostring(err) })
		end
	end

	if self.memoryStore then
		pcall(function()
			self.memoryStore:SetAsync(STATE_KEY, self.state, 3600)
		end)
	end

	return written
end

-- Публичное состояние для клиента (без служебных полей).
function GlobalEventService:GetClientState(player, profile)
	local state = self.state or self:ReadState()
	local contribution = 0
	if profile and profile.World and profile.World.EventContributions then
		contribution = tonumber(profile.World.EventContributions[state.EventId]) or 0
	end

	local claimed = false
	if profile and profile.World and profile.World.CompletedQuests then
		claimed = profile.World.CompletedQuests["event_" .. state.EventId] == true
	end

	return {
		EventId = state.EventId,
		Name = state.Name,
		Description = state.Description,
		State = state.State,
		Goal = state.Goal,
		Progress = state.Progress,
		EndsAt = state.EndsAt,
		MyContribution = contribution,
		RewardClaimed = claimed,
		IsActive = self:IsActive(state),
		ServerTime = os.time(),
	}
end

function GlobalEventService:IsActive(state)
	local current = state or self.state
	if not current then
		return false
	end
	if current.State ~= "Active" then
		return false
	end
	return (tonumber(current.EndsAt) or 0) > os.time()
end

-- Приём вклада. Клиент присылает только количество уже созданных товаров,
-- сервер проверяет разумность числа и копит сумму локально.
-- Профиль меняется сразу (индивидуальный вклад), глобальное состояние — пачкой.
function GlobalEventService:AddContribution(player, amount)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	local state = self.state or self:ReadState()
	if state.State ~= "Active" then
		return { Ok = false, Reason = "EventInactive", Message = "Праздничный заказ ещё не открыт" }
	end

	local count = tonumber(amount)
	if not count or count ~= count or count <= 0 or count % 1 ~= 0 then
		return { Ok = false, Reason = "InvalidAmount", Message = "Некорректный вклад" }
	end
	-- Разумный верхний предел за один вызов: защита от подделки.
	if count > 1000 then
		return { Ok = false, Reason = "InvalidAmount", Message = "Слишком большой вклад за раз" }
	end

	profile.World = profile.World or {}
	local contributions = profile.World.EventContributions
	if type(contributions) ~= "table" then
		contributions = {}
		profile.World.EventContributions = contributions
	end

	local eventId = state.EventId
	local previous = tonumber(contributions[eventId]) or 0
	contributions[eventId] = previous + count

	self.pendingContribution += count
	local userId = player.UserId
	self.pendingByUser[userId] = (self.pendingByUser[userId] or 0) + count

	-- Сохраняем личный вклад сразу: это данные игрока, не глобальная агрегация.
	self.profileService:SaveAsync(player)

	Logger.Debug("event", "вклад принят", {
		userId = userId,
		amount = count,
		total = contributions[eventId],
	})

	return {
		Ok = true,
		Amount = count,
		MyContribution = contributions[eventId],
		Progress = state.Progress + self.pendingContribution,
	}
end

-- Сброс накопленного вклада в постоянное состояние.
function GlobalEventService:FlushContribution()
	if self.pendingContribution <= 0 then
		return false
	end

	local delta = self.pendingContribution
	self.pendingContribution = 0

	local ok = self:_applyGlobalProgress(delta)
	if not ok then
		-- Не потеряли данные: возвращаем сумму в очередь до следующего раза.
		self.pendingContribution += delta
		return false
	end

	self.pendingByUser = {}
	return true
end

function GlobalEventService:_applyGlobalProgress(delta)
	self:_ensureStores()

	if not self.store then
		-- Без DataStore (Studio без публикации) держим прогресс локально.
		local state = self.state or defaultState()
		state.Progress = (tonumber(state.Progress) or 0) + delta
		state.State = "Active"
		if state.Progress >= state.Goal then
			state.State = "Completed"
		end
		self.state = state
		self:_notifyChanged()
		return true
	end

	local ok, err = pcall(function()
		self.store:UpdateAsync(STATE_KEY, function(current)
			local state = normalizeState(current)
			state.State = "Active"
			state.Progress = (tonumber(state.Progress) or 0) + delta
			if state.Progress >= state.Goal then
				state.State = "Completed"
			end
			state.UpdatedAt = os.time()
			self.state = state
			return state
		end)
	end)

	if not ok then
		Logger.Warn("event", "агрегация прогресса не удалась", { error = tostring(err) })
		return false
	end

	self:_notifyChanged()
	self:Broadcast()
	return true
end

-- Выдача награды. Один EventId — одна выдача, отметка живёт в профиле.
function GlobalEventService:ClaimReward(player)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	local state = self.state or self:ReadState()
	local eventId = state.EventId

	profile.World = profile.World or {}
	profile.World.CompletedQuests = profile.World.CompletedQuests or {}
	local claimKey = "event_" .. eventId
	if profile.World.CompletedQuests[claimKey] then
		return { Ok = false, Reason = "AlreadyClaimed", Message = "Награда уже получена" }
	end

	local contribution = 0
	if type(profile.World.EventContributions) == "table" then
		contribution = tonumber(profile.World.EventContributions[eventId]) or 0
	end

	if contribution <= 0 then
		return { Ok = false, Reason = "NoContribution", Message = "Вы ещё не участвовали в заказе" }
	end

	-- Награда соответствует уровню личного вклада.
	local reward = nil
	for _, tier in ipairs(GlobalEventService.SeasonEvent.Rewards) do
		if contribution >= tier.Contribution then
			reward = tier
		end
	end
	if not reward then
		return { Ok = false, Reason = "NoReward", Message = "Пока нечего награждать" }
	end

	profile.Currencies = profile.Currencies or {}
	profile.Currencies.Coins = (tonumber(profile.Currencies.Coins) or 0) + (reward.Coins or 0)
	profile.Currencies.EventCurrency = (tonumber(profile.Currencies.EventCurrency) or 0) + (reward.EventCurrency or 0)
	profile.World.CompletedQuests[claimKey] = true

	self.profileService:SaveAsync(player)

	Logger.Info("event_reward", "награда выдана", {
		userId = player.UserId,
		eventId = eventId,
		contribution = contribution,
		coins = reward.Coins or 0,
	})

	return {
		Ok = true,
		Coins = reward.Coins or 0,
		EventCurrency = reward.EventCurrency or 0,
		Message = "Награда за праздничный заказ получена",
	}
end

function GlobalEventService:_notifyChanged()
	if self.onStateChanged and self.state then
		task.spawn(function()
			local ok, err = pcall(self.onStateChanged, self.state)
			if not ok then
				Logger.Warn("event", "обработчик изменения упал", { error = tostring(err) })
			end
		end)
	end
end

-- Сигнал всем серверам. Данные в сообщении не используются как источник истины.
function GlobalEventService:Broadcast()
	local state = self.state
	if not state then
		return
	end
	local ok, err = pcall(function()
		return MessagingService:PublishAsync(WorldConfig.Topics.GlobalEvent, {
			Kind = "SeasonEvent",
			EventId = state.EventId,
			Progress = state.Progress,
			State = state.State,
			SentAt = os.time(),
		})
	end)
	if not ok then
		-- В Studio без публикации это нормально: серверы сами опрашивают состояние.
		Logger.Debug("event", "сигнал не отправлен", { error = tostring(err) })
	end
end

-- Подписка на сигнал: получив его, сервер перечитывает состояние из DataStore.
function GlobalEventService:Start()
	if self.started then
		return
	end
	self.started = true

	self.scheduler:Every(GlobalEventService.SeasonEvent.BatchInterval, function()
		self:FlushContribution()
	end)

	-- Опрос: сервер, пропустивший сигнал, всё равно получит актуальное состояние.
	self.scheduler:Every(WorldConfig.Server.EventPollInterval, function()
		local state = self:ReadState()
		if state and self._lastProgress ~= state.Progress then
			self._lastProgress = state.Progress
			self:_notifyChanged()
		end
	end)

	self.scheduler:Start()

	-- Сеть (DataStore / MessagingService) может «зависнуть» в Studio без публикации,
	-- поэтому первое чтение и подписка уходят в отдельные потоки: Start не блокируется.
	task.spawn(function()
		local state = self:ReadState()
		self._lastProgress = state and state.Progress or nil
		self:_notifyChanged()
	end)

	task.spawn(function()
		local ok, err = pcall(function()
			return MessagingService:SubscribeAsync(WorldConfig.Topics.GlobalEvent, function(message)
				local payload = message and message.Data
				if type(payload) ~= "table" or payload.Kind ~= "SeasonEvent" then
					return
				end
				-- Сообщение — повод перечитать истину, а не сама истина.
				local state = self:ReadState()
				self._lastProgress = state and state.Progress or nil
				self:_notifyChanged()
			end)
		end)
		if not ok then
			Logger.Debug("event", "подписка недоступна", { error = tostring(err) })
		end
	end)
end

function GlobalEventService:Stop()
	self:FlushContribution()
	self.scheduler:Stop()
end

return GlobalEventService

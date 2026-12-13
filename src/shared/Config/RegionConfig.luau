--[[
	RegionConfig — единая конфигурация регионов мира.

	ВАЖНО: этот модуль используется для ОТОБРАЖЕНИЯ (названия, требования,
	тема, станция, спавн). Окончательная проверка доступа выполняется на сервере
	по профилю игрока (Services/RegionAccess.luau). Клиентским данным не верим.

	ContentStatus:
		"Ready"   — карта собрана в финальном качестве (Lobby, OldSnowfall);
		"Stub"    — визуальная заглушка;
		"Planned" — только запись в конфиге, карты нет.
]]

local RegionConfig = {}

RegionConfig.SchemaVersion = 1

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

RegionConfig.Regions = {
	OldSnowfall = {
		Id = "OldSnowfall",
		DisplayName = "Старый Снегопад",
		Subtitle = "Заснеженный переулок, тележка и первый какао",
		PlaceId = 119067855779380, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 1,
		RequiredReputation = 0,
		RequiredQuest = nil,
		PrevRegion = nil,
		Theme = "PoorChristmasDistrict",
		SpawnName = "OldSnowfallSpawn",
		TravelStationName = "OldSnowfallStation",
		IsStartingRegion = true,
		IsAvailable = true,
		Maintenance = false,
		ContentStatus = "Ready",
		Palette = { base = rgb(96, 78, 62), accent = rgb(201, 206, 214), secondary = rgb(74, 44, 29) },
		Affinity = "Старт",
		NPCBudget = 10,
		MaxParticles = 18,
		Buildings = 8,
		Trees = 10,
		Lamps = 10,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "StarterStreet", label = "Главная улица", tag = "CustomerArea" },
			{ name = "SmallMarket", label = "Маленький рынок", tag = "MarketArea" },
			{ name = "ProductionCorner", label = "Печь и стол", tag = "ProductionArea" },
			{ name = "StorageCorner", label = "Небольшой склад", tag = "StorageArea" },
			{ name = "QuestBoard", label = "Доска заданий", tag = "QuestBoard" },
			{ name = "TravelStation", label = "Станция северных саней", tag = "TravelStation" },
			{ name = "ExpansionArea", label = "Зона расширения", tag = "ExpansionArea" },
			{ name = "DecorationArea", label = "Декор игрока", tag = "DecorationArea" },
			{ name = "TutorialArea", label = "Первые подсказки", tag = "TutorialArea" },
		},
	},

	CaramelMarket = {
		Id = "CaramelMarket",
		DisplayName = "Карамельная Ярмарка",
		Subtitle = "Полосатые навесы, колокольчики и первый конкурент",
		PlaceId = 88736437521547, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 2,
		RequiredReputation = 5,
		RequiredQuest = "OpenCaramelMarket",
		PrevRegion = "OldSnowfall",
		Theme = "ChristmasMarket",
		SpawnName = "CaramelMarketSpawn",
		TravelStationName = "CaramelMarketStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Stub",
		Palette = { base = rgb(163, 22, 33), accent = rgb(240, 214, 132), secondary = rgb(24, 62, 50) },
		Affinity = "Ярмарка",
		NPCBudget = 6,
		MaxParticles = 12,
		Buildings = 4,
		Trees = 6,
		Lamps = 6,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "MarketRows", label = "Торговые ряды", tag = "MarketArea" },
			{ name = "TravelStation", label = "Пряничные ворота", tag = "TravelStation" },
		},
	},

	GingerbreadBoulevard = {
		Id = "GingerbreadBoulevard",
		DisplayName = "Бульвар Пряничных Фонарей",
		Subtitle = "Витрины, мрамор и красный бархат",
		PlaceId = 83190271259323, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 4,
		RequiredReputation = 22,
		RequiredQuest = "OpenGingerbreadBoulevard",
		PrevRegion = "CaramelMarket",
		Theme = "LuxuryGingerbreadDistrict",
		SpawnName = "GingerbreadBoulevardSpawn",
		TravelStationName = "GingerbreadBoulevardStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Stub",
		Palette = { base = rgb(74, 44, 29), accent = rgb(212, 175, 55), secondary = rgb(92, 26, 36) },
		Affinity = "Премиум",
		NPCBudget = 6,
		MaxParticles = 14,
		Buildings = 5,
		Trees = 5,
		Lamps = 8,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "Boulevard", label = "Бульвар", tag = "MarketArea" },
			{ name = "TravelStation", label = "Ледяная арка", tag = "TravelStation" },
		},
	},

	NorthernSugarDocks = {
		Id = "NorthernSugarDocks",
		DisplayName = "Северные Сахарные Доки",
		Subtitle = "Фабрики, пар и латунные механизмы",
		PlaceId = 74534666910539, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 7,
		RequiredReputation = 80,
		RequiredQuest = "OpenNorthernSugarDocks",
		PrevRegion = "GingerbreadBoulevard",
		Theme = "SugarDocks",
		SpawnName = "NorthernSugarDocksSpawn",
		TravelStationName = "NorthernSugarDocksStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Stub",
		Palette = { base = rgb(96, 154, 178), accent = rgb(201, 139, 75), secondary = rgb(18, 26, 44) },
		Affinity = "Производство",
		NPCBudget = 5,
		MaxParticles = 10,
		Buildings = 5,
		Trees = 3,
		Lamps = 6,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "Docks", label = "Доки", tag = "ProductionArea" },
			{ name = "TravelStation", label = "Вокзал подарочных поездов", tag = "TravelStation" },
		},
	},

	ThousandFirs = {
		Id = "ThousandFirs",
		DisplayName = "Площадь Тысячи Ёлок",
		Subtitle = "Центральная ёлка, сцена и фестивали",
		PlaceId = 104416166873203, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 9,
		RequiredReputation = 160,
		RequiredQuest = "OpenThousandFirs",
		PrevRegion = "NorthernSugarDocks",
		Theme = "ThousandFirsSquare",
		SpawnName = "ThousandFirsSpawn",
		TravelStationName = "ThousandFirsStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Stub",
		Palette = { base = rgb(24, 62, 50), accent = rgb(206, 46, 54), secondary = rgb(212, 175, 55) },
		Affinity = "Фестиваль",
		NPCBudget = 7,
		MaxParticles = 16,
		Buildings = 3,
		Trees = 16,
		Lamps = 8,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "FestivalStage", label = "Фестивальная сцена", tag = "GlobalEventArea" },
			{ name = "TravelStation", label = "Арка площади", tag = "TravelStation" },
		},
	},

	IcyGlazePalace = {
		Id = "IcyGlazePalace",
		DisplayName = "Дворец Ледяной Глазури",
		Subtitle = "Стеклянные мосты и северное сияние",
		PlaceId = 105241480130335, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 12,
		RequiredReputation = 400,
		RequiredQuest = "OpenIcyGlazePalace",
		PrevRegion = "ThousandFirs",
		Theme = "IcyGlazePalace",
		SpawnName = "IcyGlazePalaceSpawn",
		TravelStationName = "IcyGlazePalaceStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Planned",
		Palette = { base = rgb(168, 220, 232), accent = rgb(212, 175, 55), secondary = rgb(96, 154, 178) },
		Affinity = "Элита",
		NPCBudget = 4,
		MaxParticles = 10,
		Buildings = 3,
		Trees = 4,
		Lamps = 6,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "TravelStation", label = "Лифт в облачный дворец", tag = "TravelStation" },
		},
	},

	NewYearCapital = {
		Id = "NewYearCapital",
		DisplayName = "Новогодняя Столица",
		Subtitle = "Штаб-квартира корпорации и биржа ингредиентов",
		PlaceId = 113590800908711, -- опубликован 2026-12-13 (игра «Златозимье»)
		RequiredRank = 15,
		RequiredReputation = 900,
		RequiredQuest = "OpenNewYearCapital",
		PrevRegion = "IcyGlazePalace",
		Theme = "NewYearCapital",
		SpawnName = "NewYearCapitalSpawn",
		TravelStationName = "NewYearCapitalStation",
		IsStartingRegion = false,
		IsAvailable = false,
		Maintenance = false,
		ContentStatus = "Planned",
		Palette = { base = rgb(18, 26, 44), accent = rgb(212, 175, 55), secondary = rgb(255, 255, 255) },
		Affinity = "Корпорация",
		NPCBudget = 5,
		MaxParticles = 12,
		Buildings = 4,
		Trees = 6,
		Lamps = 8,
		Roads = true,
		Zones = {
			{ name = "SpawnZone", label = "Зона появления", tag = "RegionSpawn" },
			{ name = "TravelStation", label = "Золотой корпоративный терминал", tag = "TravelStation" },
		},
	},
}

-- Лобби — тоже Place, но не «регион мира» для выбора игрока.
RegionConfig.Lobby = {
	Id = "Lobby",
	DisplayName = "Рождественский Вокзал",
	Subtitle = "Зал с ёлкой, станции волшебных саней и табло рейсов",
	PlaceId = 79542611889373, -- стартовый плейс игры «Златозимье»
	Theme = "ChristmasTerminal",
	SpawnName = "LobbySpawn",
	TravelStationName = "LobbyStation",
	ContentStatus = "Ready",
	Palette = { base = rgb(74, 44, 29), accent = rgb(212, 175, 55), secondary = rgb(92, 26, 36) },
	Affinity = "Хаб",
	NPCBudget = 4,
	MaxParticles = 16,
	Buildings = 1,
	Trees = 3,
	Lamps = 10,
	Roads = false,
	Zones = {
		{ name = "SpawnZone", label = "Главный зал", tag = "RegionSpawn" },
		{ name = "TravelStation", label = "Станции волшебных саней", tag = "TravelStation" },
		{ name = "GlobalEventArea", label = "Табло праздничного заказа", tag = "GlobalEventArea" },
	},
}

-- Хелперы ------------------------------------------------------------

function RegionConfig.Get(regionId)
	if type(regionId) ~= "string" then
		return nil
	end
	if regionId == "Lobby" then
		return RegionConfig.Lobby
	end
	return RegionConfig.Regions[regionId]
end

function RegionConfig.IsWorldRegion(regionId)
	return RegionConfig.Regions[regionId] ~= nil
end

-- PlaceId настроен (не заглушка 0). Без него телепорт физически невозможен.
function RegionConfig.GetPlaceId(regionId)
	local entry = RegionConfig.Get(regionId)
	return entry and entry.PlaceId or 0
end

function RegionConfig.IsPlaceConfigured(regionId)
	return RegionConfig.GetPlaceId(regionId) > 0
end

-- Контент региона собран в финальном качестве.
function RegionConfig.IsContentReady(regionId)
	local entry = RegionConfig.Get(regionId)
	return entry ~= nil and entry.ContentStatus == "Ready"
end

function RegionConfig.RegionForPlaceId(placeId)
	if type(placeId) ~= "number" or placeId <= 0 then
		return nil
	end
	if RegionConfig.Lobby.PlaceId == placeId then
		return RegionConfig.Lobby.Id
	end
	for regionId, entry in pairs(RegionConfig.Regions) do
		if entry.PlaceId == placeId then
			return regionId
		end
	end
	return nil
end

-- Где мы сейчас: по PlaceId. Если id не зарегистрирован — считаем лобби,
-- чтобы код не принял случайный плейс за игровой регион.
-- В локальном файле Studio PlaceId = 0, поэтому допускается явное переопределение
-- атрибутом Workspace.WorldRegionId (его ставит загрузчик карты).
function RegionConfig.CurrentRegionId()
	local world = game:GetService("Workspace")
	local override = world:GetAttribute("WorldRegionId")
	if type(override) == "string" and RegionConfig.Get(override) then
		return override
	end
	local regionId = RegionConfig.RegionForPlaceId(game.PlaceId)
	return regionId or RegionConfig.Lobby.Id
end

function RegionConfig.IsLobby()
	return RegionConfig.CurrentRegionId() == RegionConfig.Lobby.Id
end

-- Список RegionId в порядке открытия мира (без лобби).
function RegionConfig.OrderedIds()
	local ids = {}
	for regionId in pairs(RegionConfig.Regions) do
		table.insert(ids, regionId)
	end
	table.sort(ids, function(a, b)
		local ra = RegionConfig.Regions[a].RequiredRank or 1
		local rb = RegionConfig.Regions[b].RequiredRank or 1
		if ra == rb then
			return a < b
		end
		return ra < rb
	end)
	return ids
end

-- Текст требований для UI (сервер проверяет те же поля по профилю).
function RegionConfig.RequirementsText(regionId)
	local entry = RegionConfig.Get(regionId)
	if not entry then
		return "Неизвестный регион"
	end
	if entry.Maintenance then
		return "Техническое обслуживание"
	end
	local parts = {}
	if (entry.RequiredRank or 1) > 1 then
		table.insert(parts, string.format("ранг %d", entry.RequiredRank))
	end
	if (entry.RequiredReputation or 0) > 0 then
		table.insert(parts, string.format("репутация %d", entry.RequiredReputation))
	end
	if entry.RequiredQuest then
		-- RequiredQuest — служебный ID (OpenCaramelMarket), игроку его не показываем.
		if entry.RequiredQuestTitle then
			table.insert(parts, "задание «" .. tostring(entry.RequiredQuestTitle) .. "»")
		else
			table.insert(parts, "сюжетное задание")
		end
	end
	if #parts == 0 then
		return "Открыто для всех"
	end
	return table.concat(parts, " · ")
end

return RegionConfig
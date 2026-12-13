--[[
	LobbyMap — карта LobbyPlace: огромный рождественский вокзал.

	Состав:
		главный зал с ёлкой и часами обратного отсчёта,
		станции волшебных саней (по одной на регион),
		праздничное табло рейсов,
		карта Сахарии на стене,
		золотые указатели,
		витрины с образцами сладостей.

	Никакого производства: только навигация и выбор региона.
]]

local MapKit = require(script.Parent.MapKit)
local MapStructures = require(script.Parent.MapStructures)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local LobbyMap = {}

local P = MapKit.Palette

LobbyMap.Size = { x = 240, z = 200 }

local function buildHall(mapRoot, definition)
	local terrain = MapKit.folderOnce(mapRoot, "Terrain")

	-- Тёплый мраморный пол вокзала.
	MapKit.part(terrain, {
		Name = "Floor",
		Size = Vector3.new(LobbyMap.Size.x, 2, LobbyMap.Size.z),
		Position = Vector3.new(0, -1, 0),
		Material = Enum.Material.Marble,
		Color = P.marble,
	}, { MapKit.Tags.Decoration })

	-- Невидимые бортики зала.
	for _, item in ipairs({
		{ Vector3.new(LobbyMap.Size.x + 8, 26, 3), Vector3.new(0, 13, LobbyMap.Size.z / 2) },
		{ Vector3.new(LobbyMap.Size.x + 8, 26, 3), Vector3.new(0, 13, -LobbyMap.Size.z / 2) },
		{ Vector3.new(3, 26, LobbyMap.Size.z + 8), Vector3.new(LobbyMap.Size.x / 2, 13, 0) },
		{ Vector3.new(3, 26, LobbyMap.Size.z + 8), Vector3.new(-LobbyMap.Size.x / 2, 13, 0) },
	}) do
		MapKit.part(terrain, {
			Name = "Bounds",
			Size = item[1],
			Position = item[2],
			Transparency = 1,
			CanCollide = true,
			Material = Enum.Material.SmoothPlastic,
		})
	end

	-- Ковровая дорожка от входа к ёлке.
	MapKit.part(terrain, {
		Name = "Carpet",
		Size = Vector3.new(18, 0.4, LobbyMap.Size.z * 0.7),
		Position = Vector3.new(0, 0.25, LobbyMap.Size.z * 0.16),
		Material = Enum.Material.Fabric,
		Color = P.ruby,
	}, { MapKit.Tags.Decoration })

	-- Золотая окантовка дорожки.
	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(terrain, {
			Name = "CarpetTrim",
			Size = Vector3.new(1, 0.5, LobbyMap.Size.z * 0.7),
			Position = Vector3.new(side * 9, 0.3, LobbyMap.Size.z * 0.16),
			Material = Enum.Material.Metal,
			Color = P.gold,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end

	return definition
end

-- Гигантская ёлка в центре зала.
local function buildMainTree(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")
	local tree = MapKit.fir(decorations, "Lobby", Vector3.new(0, 0, -30), 1, 2.6)

	-- Подарки под ёлкой.
	-- Каждый подарок стоит на полу (Y = половина высоты) и не врезается в соседние.
	local random = Random.new(777)
	local placed = {}
	for index = 1, 14 do
		local size = Vector3.new(random:NextNumber(2.5, 5), random:NextNumber(2.5, 5), random:NextNumber(2.5, 5))
		local spot
		for _ = 1, 24 do
			local angle = random:NextNumber(0, math.pi * 2)
			local radius = random:NextNumber(12, 26)
			local candidate = Vector3.new(math.cos(angle) * radius, 0, -30 + math.sin(angle) * radius)
			-- Ковровую дорожку не загораживаем: подарок на её краю врезался в ковёр.
			local free = not (math.abs(candidate.X) < 13 and candidate.Z > -42)
			for _, other in ipairs(placed) do
				if (other - candidate).Magnitude < 7.5 then
					free = false
					break
				end
			end
			if free then
				spot = candidate
				break
			end
		end
		if spot then
			table.insert(placed, spot)
			MapKit.part(decorations, {
				Name = "Gift" .. index,
				Size = size,
				CFrame = CFrame.new(spot + Vector3.new(0, size.Y / 2, 0))
					* CFrame.Angles(0, random:NextNumber(0, math.pi), 0),
				Material = Enum.Material.SmoothPlastic,
				Color = index % 3 == 0 and P.gold or (index % 2 == 0 and P.ruby or P.fir),
			}, { MapKit.Tags.Decoration })
		end
	end

	-- Золотая звезда на макушке — маяк зала. Ставится на вершину ёлки
	-- (высота ствола случайная), маленькая звезда ёлки заменяется большой.
	local treeStar = tree:FindFirstChild("Star")
	local starPosition = treeStar and (treeStar.Position + Vector3.new(0, 1.5, 0)) or Vector3.new(0, 70, -30)
	if treeStar then
		treeStar:Destroy()
	end
	local star = MapKit.part(decorations, {
		Name = "GrandStar",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(6, 6, 6),
		CFrame = CFrame.new(starPosition),
		Material = Enum.Material.Neon,
		Color = P.gold,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
	MapKit.light(star, P.gold, 60, 2.2)
end

-- Праздничное табло рейсов: список регионов и статус.
local function buildDepartureBoard(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")

	local board = MapKit.part(decorations, {
		Name = "DepartureBoard",
		Size = Vector3.new(56, 26, 1.2),
		CFrame = CFrame.new(0, 30, -LobbyMap.Size.z * 0.42),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(24, 30, 42),
	}, { MapKit.Tags.Decoration })
	board:SetAttribute("BoardType", "Departures")

	-- Опоры табло: без них табло и рама висели в воздухе.
	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(decorations, {
			Name = "BoardPost",
			Size = Vector3.new(2, 17, 2),
			CFrame = CFrame.new(side * 26, 8.5, -LobbyMap.Size.z * 0.42 - 1.6),
			Material = Enum.Material.Metal,
			Color = P.goldDeep,
		}, { MapKit.Tags.Decoration })
	end

	-- Игроки смотрят на табло со стороны зала (+Z), это грань Back.
	local gui, label = MapKit.surfaceLabel(board, Enum.NormalId.Back,
		"ТАБЛО РЕЙСОВ\nЗагрузка расписания…", P.goldLight or P.cream)
	gui.Name = "BoardGui"
	label.Name = "BoardText"
	board:SetAttribute("RegionId", "Lobby")

	-- Рама.
	MapKit.part(decorations, {
		Name = "BoardFrame",
		Size = Vector3.new(60, 30, 0.6),
		CFrame = CFrame.new(0, 30, -LobbyMap.Size.z * 0.42 - 0.8),
		Material = Enum.Material.Metal,
		Color = P.gold,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })

	-- Часы обратного отсчёта до праздника.
	local clock = MapKit.part(decorations, {
		Name = "HolidayClock",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 18, 18),
		-- Ось цилиндра — вдоль Z: циферблат стоит вертикально, грань Right смотрит в зал.
		CFrame = CFrame.new(-44, 34, -LobbyMap.Size.z * 0.42) * CFrame.Angles(0, math.rad(-90), 0),
		Material = Enum.Material.Metal,
		Color = P.goldDeep,
	}, { MapKit.Tags.Decoration })
	clock:SetAttribute("ClockType", "HolidayCountdown")

	-- Колонна часов: часы стоят на ней, а не парят в воздухе.
	MapKit.part(decorations, {
		Name = "ClockColumn",
		Size = Vector3.new(3, 25, 3),
		CFrame = CFrame.new(-44, 12.5, -LobbyMap.Size.z * 0.42 - 2),
		Material = Enum.Material.Marble,
		Color = P.marble,
	}, { MapKit.Tags.Decoration })
	local clockGui, clockLabel = MapKit.surfaceLabel(clock, Enum.NormalId.Right, "00:00", P.cream)
	clockGui.Name = "ClockGui"
	clockLabel.Name = "ClockText"
	clockLabel.TextScaled = true

	return board, clock
end

-- Карта Сахарии на стене: золотые указатели и рамка.
local function buildWorldMapBoard(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")

	local board = MapKit.part(decorations, {
		Name = "WorldMapBoard",
		Size = Vector3.new(46, 22, 1),
		CFrame = CFrame.new(64, 28, -LobbyMap.Size.z * 0.42),
		Material = Enum.Material.WoodPlanks,
		Color = P.woodDark,
	}, { MapKit.Tags.Decoration })

	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(decorations, {
			Name = "MapFrame",
			Size = Vector3.new(1.2, 45, 1.4),
			CFrame = CFrame.new(64 + side * 23.5, 17.5 + 5, -LobbyMap.Size.z * 0.42),
			Material = Enum.Material.Metal,
			Color = P.gold,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end

	local gui, label = MapKit.surfaceLabel(board, Enum.NormalId.Back,
		"КАРТА САХАРИИ\nрегионы открываются по мере роста империи", P.cream)
	gui.Name = "MapGui"
	label.Name = "MapText"

	return board
end

-- Витрины с образцами сладостей: витрина-стекло + подсветка.
local function buildDisplayCases(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")

	for index = 1, 4 do
		local x = -66 + (index - 1) * 44
		local z = LobbyMap.Size.z * 0.34

		MapKit.part(decorations, {
			Name = "DisplayCase" .. index,
			Size = Vector3.new(16, 14, 8),
			CFrame = CFrame.new(x, 7, z),
			Material = Enum.Material.Glass,
			Color = P.ice,
			Transparency = 0.35,
		}, { MapKit.Tags.Decoration })

		MapKit.part(decorations, {
			Name = "CaseLight" .. index,
			Size = Vector3.new(13, 0.6, 5),
			CFrame = CFrame.new(x, 12.4, z),
			Material = Enum.Material.Neon,
			Color = P.warm,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })

		-- Образцы: три цветных «конфеты» на витрине.
		for sweetIndex = 1, 3 do
			MapKit.part(decorations, {
				Name = "Sample",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.4, 2.4, 2.4),
				CFrame = CFrame.new(x - 4 + (sweetIndex - 1) * 4, 4.2, z),
				Material = Enum.Material.SmoothPlastic,
				Color = sweetIndex % 2 == 0 and P.ruby or P.gold,
				CanCollide = false,
			}, { MapKit.Tags.Decoration })
		end
	end
end

-- Стойки администрации: здесь игрок смотрит ранг, деньги и прогресс.
local function buildInfoCounter(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")

	local counter = MapKit.part(decorations, {
		Name = "InfoCounter",
		Size = Vector3.new(30, 5, 6),
		CFrame = CFrame.new(0, 2.5, LobbyMap.Size.z * 0.3),
		Material = Enum.Material.Marble,
		Color = P.marble,
	}, { MapKit.Tags.Decoration })
	counter:SetAttribute("CounterType", "PlayerInfo")

	MapKit.part(decorations, {
		Name = "CounterTrim",
		Size = Vector3.new(31, 0.6, 7),
		CFrame = CFrame.new(0, 5.2, LobbyMap.Size.z * 0.3),
		Material = Enum.Material.Metal,
		Color = P.gold,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })

	-- Золотой указатель над стойкой.
	local sign = MapKit.part(decorations, {
		Name = "GoldSign",
		Size = Vector3.new(24, 6, 0.6),
		CFrame = CFrame.new(0, 14, LobbyMap.Size.z * 0.3),
		Material = Enum.Material.Metal,
		Color = P.gold,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
	-- Стойки вывески: держат её над стойкой.
	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(decorations, {
			Name = "SignPost",
			Size = Vector3.new(0.8, 6.4, 0.8),
			CFrame = CFrame.new(side * 11, 5.5 + 3.2, LobbyMap.Size.z * 0.3),
			Material = Enum.Material.Metal,
			Color = P.goldDeep,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end

	local gui, label = MapKit.surfaceLabel(sign, Enum.NormalId.Front, "ВАШ БИЛЕТ В ИМПЕРИЮ", P.woodDark)
	gui.Name = "SignGui"
	label.Name = "SignText"
	-- Вывеска стоит посреди зала: надпись видна с обеих сторон.
	local backGui = MapKit.surfaceLabel(sign, Enum.NormalId.Back, "ВАШ БИЛЕТ В ИМПЕРИЮ", P.woodDark)
	backGui.Name = "SignGuiBack"

	return counter
end

-- Станции волшебных саней: по одной на каждый регион мира.
local function buildStations(mapRoot, definition)
	local portals = MapKit.folderOnce(mapRoot, "TravelStations")
	local ids = RegionConfig.OrderedIds()

	for index, regionId in ipairs(ids) do
		local target = RegionConfig.Regions[regionId]
		if target then
			-- Станции вдоль боковых стен зала: нечётные слева, чётные справа,
			-- шаг 44 стада, подиумы (радиус 16) не перекрывают друг друга,
			-- спавн, ковёр, стойку и витрины. Портал смотрит в центр зала.
			local side = index % 2 == 1 and -1 or 1
			local row = math.ceil(index / 2)
			local position = Vector3.new(side * (LobbyMap.Size.x / 2 - 22), 0, -66 + (row - 1) * 44)

			local station = MapStructures.travelStation(
				portals,
				"Lobby",
				position,
				"Station_" .. regionId,
				index % 2 == 0 and "IceArch" or "SleighStation",
				target,
				Vector3.new(-side, 0, 0)
			)
			station:SetAttribute("DestinationRegionId", regionId)
			station:SetAttribute("DestinationPlaceId", RegionConfig.GetPlaceId(regionId))
			station:SetAttribute("RequiredRank", target.RequiredRank or 1)
			station:SetAttribute("SpawnName", target.SpawnName)
			station:SetAttribute("IsUnlocked", false)
		end
	end

	return portals
end

-- Свет и атмосфера вокзала.
local function configureLighting(definition)
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 18.2
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(96, 84, 76)
	Lighting.OutdoorAmbient = Color3.fromRGB(126, 118, 110)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 224, 182)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 700
	Lighting.FogStart = 200
	Lighting.FogColor = Color3.fromRGB(72, 64, 66)

	local existing = Lighting:FindFirstChild("WorldAtmosphere")
	if existing then
		existing:Destroy()
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "WorldAtmosphere"
	atmosphere.Density = 0.18
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(232, 220, 208)
	atmosphere.Decay = Color3.fromRGB(120, 96, 92)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 0.8
	atmosphere.Parent = Lighting

	local existingBloom = Lighting:FindFirstChild("WorldBloom")
	if existingBloom then
		existingBloom:Destroy()
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WorldBloom"
	bloom.Intensity = 0.5
	bloom.Size = 26
	bloom.Threshold = 1.1
	bloom.Parent = Lighting

	local existingColor = Lighting:FindFirstChild("WorldColor")
	if existingColor then
		existingColor:Destroy()
	end
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "WorldColor"
	color.Brightness = 0.02
	color.Contrast = 0.08
	color.Saturation = 0.12
	color.TintColor = Color3.fromRGB(255, 248, 240)
	color.Parent = Lighting
end

function LobbyMap.Build(mapRoot, regionId)
	local definition = RegionConfig.Lobby
	configureLighting(definition)

	buildHall(mapRoot, definition)
	buildMainTree(mapRoot)
	buildDepartureBoard(mapRoot)
	buildWorldMapBoard(mapRoot)
	buildDisplayCases(mapRoot)
	buildInfoCounter(mapRoot)
	buildStations(mapRoot, definition)

	-- Точки появления: главный зал у стойки и зона прибытия у ёлки.
	local spawnFolder = MapKit.folderOnce(mapRoot, "SpawnPoints")
	local mainSpawn = MapKit.spawnPoint(spawnFolder, definition.SpawnName, Vector3.new(0, 0, LobbyMap.Size.z * 0.16), regionId, true)
	MapKit.spawnPoint(spawnFolder, "LobbyArrival", Vector3.new(0, 0, LobbyMap.Size.z * 0.06), regionId, false)

	-- Площадка глобального события (табло праздничного заказа).
	local eventFolder = MapKit.folderOnce(mapRoot, "EventAreas")
	local eventPad = MapKit.part(eventFolder, {
		Name = "GlobalEventArea",
		Size = Vector3.new(40, 0.2, 20),
		CFrame = CFrame.new(-44, 0.15, LobbyMap.Size.z * 0.2),
		Material = Enum.Material.Ice,
		Color = P.ice,
		Transparency = 0.35,
		CanCollide = false,
	})
	eventPad:SetAttribute("RegionId", regionId)
	eventPad:SetAttribute("ZoneId", "GlobalEventArea")
	eventPad:SetAttribute("InteractionType", "GlobalEventArea")
	eventPad:SetAttribute("DisplayName", "Табло праздничного заказа")
	eventPad:SetAttribute("IsActive", true)
	MapKit.tag(eventPad, { MapKit.Tags.GlobalEventArea })

	-- Точки NPC и клиентов (в лобби мало: это хаб, не торговая зона).
	local npcFolder = MapKit.folderOnce(mapRoot, "NPCPoints")
	for index = 1, 4 do
		local angle = (index / 4) * math.pi * 2
		local point = MapKit.part(npcFolder, {
			Name = "NPCPoint" .. index,
			Size = Vector3.new(3, 1, 3),
			CFrame = CFrame.new(math.cos(angle) * 60, 0.6, math.sin(angle) * 50),
			Material = Enum.Material.Snow,
			Color = P.snowShade,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, { MapKit.Tags.NPCPoint })
		point:SetAttribute("RegionId", regionId)
		point:SetAttribute("Kind", index <= 2 and "Story" or "Decor")
		point:SetAttribute("PointIndex", index)
	end
	MapKit.folderOnce(mapRoot, "CustomerPoints")

	return {
		RegionId = regionId,
		MainSpawn = mainSpawn,
		Size = LobbyMap.Size,
	}
end

return LobbyMap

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
local ChristmasTree = require(script.Parent.ChristmasTree)
local FairytaleKit = require(script.Parent.FairytaleKit)
local MapStructures = require(script.Parent.MapStructures)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local LobbyMap = {}

local P = MapKit.Palette

LobbyMap.Size = { x = 240, z = 200 }

local function buildHall(mapRoot, definition)
	local terrain = MapKit.folderOnce(mapRoot, "Terrain")

	-- Мраморный пол шахматкой: светлый и розово-золотой мрамор.
	local TILE = 20
	local tilesX, tilesZ = LobbyMap.Size.x / TILE, LobbyMap.Size.z / TILE
	for ix = 0, tilesX - 1 do
		for iz = 0, tilesZ - 1 do
			MapKit.part(terrain, {
				Name = "Floor",
				Size = Vector3.new(TILE, 2, TILE),
				Position = Vector3.new(-LobbyMap.Size.x / 2 + TILE * (ix + 0.5), -1, -LobbyMap.Size.z / 2 + TILE * (iz + 0.5)),
				Material = Enum.Material.Marble,
				Color = (ix + iz) % 2 == 0 and P.marble or Color3.fromRGB(206, 176, 146),
			}, { MapKit.Tags.Decoration })
		end
	end

	-- Розетка под ёлкой: золотые и рубиновые кольца, инкрустированные в пол.
	for index, ring in ipairs({
		{ 31, Enum.Material.Metal, P.gold },
		{ 29.6, Enum.Material.Marble, P.ruby },
		{ 27.4, Enum.Material.Metal, P.gold },
		{ 26.6, Enum.Material.Marble, Color3.fromRGB(30, 44, 86) },
	}) do
		MapKit.part(terrain, {
			Name = "FloorRosette",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.04 + index * 0.01, ring[1] * 2, ring[1] * 2),
			CFrame = CFrame.new(0, 0.01 + index * 0.005, -30) * CFrame.Angles(0, 0, math.rad(90)),
			Material = ring[2],
			Color = ring[3],
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		}, { MapKit.Tags.Decoration })
	end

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
	-- Модель из Blender + игрушки, которые показывают прогресс общего заказа.
	ChristmasTree.Build(decorations, Vector3.new(0, 0, -30), 1.1)

	-- Подарки под ёлкой.
	-- Каждый подарок стоит на полу (Y = половина высоты) и не врезается в соседние.
	local random = Random.new(777)
	local placed = {}
	for index = 1, 14 do
		local size = Vector3.new(random:NextNumber(2.5, 5), random:NextNumber(2.5, 5), random:NextNumber(2.5, 5))
		local spot
		for _ = 1, 24 do
			local angle = random:NextNumber(0, math.pi * 2)
			local radius = random:NextNumber(15, 25)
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
end

-- Праздничное табло рейсов: список регионов и статус.
local function buildDepartureBoard(mapRoot)
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")

	local board = MapKit.part(decorations, {
		Name = "DepartureBoard",
		Size = Vector3.new(56, 26, 1.2),
		CFrame = CFrame.new(0, 30, -LobbyMap.Size.z * 0.42),
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(20, 28, 58),
	}, { MapKit.Tags.Decoration })
	board:SetAttribute("BoardType", "Departures")

	-- Опоры табло: резные балясины (или простые стойки без ассетов).
	for _, side in ipairs({ -1, 1 }) do
		local postPosition = Vector3.new(side * 26, 0, -LobbyMap.Size.z * 0.42 - 1.6)
		if not FairytaleKit.Place("Post", decorations, CFrame.new(postPosition), { collide = true, name = "BoardPost" }) then
			MapKit.part(decorations, {
				Name = "BoardPost",
				Size = Vector3.new(2, 17, 2),
				CFrame = CFrame.new(postPosition + Vector3.new(0, 8.5, 0)),
				Material = Enum.Material.Metal,
				Color = P.goldDeep,
			}, { MapKit.Tags.Decoration })
		end
	end

	-- Игроки смотрят на табло со стороны зала (+Z), это грань Back.
	local gui, label = MapKit.surfaceLabel(board, Enum.NormalId.Back,
		"ТАБЛО РЕЙСОВ\nЗагрузка расписания…", P.goldLight or P.cream)
	gui.Name = "BoardGui"
	label.Name = "BoardText"
	board:SetAttribute("RegionId", "Lobby")

	-- Резная золотая рама с гребнем и звездой.
	if not FairytaleKit.Place("Frame_Board", decorations,
		CFrame.new(0, 30, -LobbyMap.Size.z * 0.42) * CFrame.Angles(0, math.pi, 0), { name = "BoardFrame" }) then
		MapKit.part(decorations, {
			Name = "BoardFrame",
			Size = Vector3.new(60, 30, 0.6),
			CFrame = CFrame.new(0, 30, -LobbyMap.Size.z * 0.42 - 0.8),
			Material = Enum.Material.Metal,
			Color = P.gold,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end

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
	if not FairytaleKit.Place("Column", decorations, CFrame.new(-44, 0, -LobbyMap.Size.z * 0.42 - 2),
		{ scale = 25 / 34, collide = true, name = "ClockColumn" }) then
		MapKit.part(decorations, {
			Name = "ClockColumn",
			Size = Vector3.new(3, 25, 3),
			CFrame = CFrame.new(-44, 12.5, -LobbyMap.Size.z * 0.42 - 2),
			Material = Enum.Material.Marble,
			Color = P.marble,
		}, { MapKit.Tags.Decoration })
	end
	-- Золотой обод циферблата.
	MapKit.part(decorations, {
		Name = "ClockRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 20.4, 20.4),
		CFrame = CFrame.new(-44, 34, -LobbyMap.Size.z * 0.42 - 0.4) * CFrame.Angles(0, math.rad(-90), 0),
		Material = Enum.Material.Metal,
		Color = P.gold,
		CanCollide = false,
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

	local framed = FairytaleKit.Place("Frame_Map", decorations,
		CFrame.new(64, 28, -LobbyMap.Size.z * 0.42) * CFrame.Angles(0, math.pi, 0), { name = "MapFrame" })
	for _, side in ipairs({ -1, 1 }) do
		local postPosition = Vector3.new(64 + side * 20, 0, -LobbyMap.Size.z * 0.42 - 1.4)
		if not (framed and FairytaleKit.Place("Post", decorations, CFrame.new(postPosition), { collide = true, name = "MapPost" })) then
			MapKit.part(decorations, {
				Name = "MapFrame",
				Size = Vector3.new(1.2, 45, 1.4),
				CFrame = CFrame.new(64 + side * 23.5, 17.5 + 5, -LobbyMap.Size.z * 0.42),
				Material = Enum.Material.Metal,
				Color = P.gold,
				CanCollide = false,
			}, { MapKit.Tags.Decoration })
		end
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

		-- Резной шкафчик-основание с золотой каймой.
		MapKit.part(decorations, {
			Name = "CaseCabinet",
			Size = Vector3.new(16.6, 4, 8.6),
			CFrame = CFrame.new(x, 2, z),
			Material = Enum.Material.WoodPlanks,
			Color = P.woodDark,
		}, { MapKit.Tags.Decoration })
		MapKit.part(decorations, {
			Name = "CaseTrim",
			Size = Vector3.new(17, 0.5, 9),
			CFrame = CFrame.new(x, 4.1, z),
			Material = Enum.Material.Metal,
			Color = P.gold,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
		MapKit.part(decorations, {
			Name = "DisplayCase" .. index,
			Size = Vector3.new(16, 9, 8),
			CFrame = CFrame.new(x, 8.85, z),
			Material = Enum.Material.Glass,
			Color = P.ice,
			Transparency = 0.6,
		}, { MapKit.Tags.Decoration })
		MapKit.part(decorations, {
			Name = "CaseRoof",
			Size = Vector3.new(17, 0.8, 9),
			CFrame = CFrame.new(x, 13.7, z),
			Material = Enum.Material.Metal,
			Color = P.gold,
		}, { MapKit.Tags.Decoration })

		MapKit.part(decorations, {
			Name = "CaseLight" .. index,
			Size = Vector3.new(13, 0.6, 5),
			CFrame = CFrame.new(x, 12.4, z),
			Material = Enum.Material.Neon,
			Color = P.warm,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })

		-- Образцы: леденцовая трость в центре, по бокам — конфеты в фольге.
		for sweetIndex = 1, 3 do
			local spot = Vector3.new(x - 4.5 + (sweetIndex - 1) * 4.5, 4.35, z)
			local cane = sweetIndex == 2
				and FairytaleKit.Place("CandyCane", decorations, CFrame.new(spot), { scale = 0.7, name = "Sample" })
			if not cane then
				MapKit.part(decorations, {
					Name = "Sample",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(2.4, 2.4, 2.4),
					CFrame = CFrame.new(spot + Vector3.new(0, 1.2, 0)),
					Material = Enum.Material.Foil,
					Color = sweetIndex % 2 == 0 and P.ruby or P.gold,
					CanCollide = false,
				}, { MapKit.Tags.Decoration })
			end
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
		Material = Enum.Material.WoodPlanks,
		Color = P.woodDark,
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
		Material = Enum.Material.Fabric,
		Color = P.ruby,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
	FairytaleKit.Place("Frame_Sign", decorations, CFrame.new(0, 14, LobbyMap.Size.z * 0.3), { name = "SignFrame" })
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

	local gui, label = MapKit.surfaceLabel(sign, Enum.NormalId.Front, "ВАШ БИЛЕТ В ИМПЕРИЮ", P.warm)
	gui.Name = "SignGui"
	label.Name = "SignText"
	-- Вывеска стоит посреди зала: надпись видна с обеих сторон.
	local backGui = MapKit.surfaceLabel(sign, Enum.NormalId.Back, "ВАШ БИЛЕТ В ИМПЕРИЮ", P.warm)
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

-- Высота купола над точкой на расстоянии r от центра (повторяет ребро из Blender).
local function domeHeight(r)
	local s = math.clamp((110 - r) / 98, 0, 1)
	local c = math.sqrt(1 - s * s)
	return 40 + 38 * (1 - c) ^ 0.8
end

-- Стены, окна, колонны, купол, люстры, фонари и скамейки: убранство вокзала.
local function buildInterior(mapRoot)
	local interior = MapKit.folderOnce(mapRoot, "Interior")
	local halfX, halfZ = LobbyMap.Size.x / 2, LobbyMap.Size.z / 2
	local WALL_H, WAINSCOT_H = 40, 8
	local royal = Color3.fromRGB(38, 54, 104)

	-- Стены: деревянные панели внизу, королевская синяя штукатурка выше,
	-- золотые пояса и мраморный карниз.
	local walls = {
		{ Vector3.new(0, 0, -halfZ - 1), Vector3.new(LobbyMap.Size.x + 4, 0, 2) },
		{ Vector3.new(0, 0, halfZ + 1), Vector3.new(LobbyMap.Size.x + 4, 0, 2) },
		{ Vector3.new(-halfX - 1, 0, 0), Vector3.new(2, 0, LobbyMap.Size.z) },
		{ Vector3.new(halfX + 1, 0, 0), Vector3.new(2, 0, LobbyMap.Size.z) },
	}
	for _, wall in ipairs(walls) do
		local center, size = wall[1], wall[2]
		MapKit.part(interior, {
			Name = "Wainscot",
			Size = Vector3.new(size.X, WAINSCOT_H, size.Z),
			CFrame = CFrame.new(center + Vector3.new(0, WAINSCOT_H / 2, 0)),
			Material = Enum.Material.WoodPlanks,
			Color = P.woodDark,
		}, { MapKit.Tags.Decoration })
		MapKit.part(interior, {
			Name = "Wall",
			Size = Vector3.new(size.X, WALL_H - WAINSCOT_H, size.Z),
			CFrame = CFrame.new(center + Vector3.new(0, WAINSCOT_H + (WALL_H - WAINSCOT_H) / 2, 0)),
			Material = Enum.Material.Plaster,
			Color = royal,
		}, { MapKit.Tags.Decoration })
		for _, rail in ipairs({ { WAINSCOT_H, 0.8, P.gold }, { WALL_H - 0.6, 1.6, P.marble } }) do
			MapKit.part(interior, {
				Name = "WallRail",
				Size = Vector3.new(size.X + (size.X > 2 and 0 or 1.6), rail[2], size.Z + (size.Z > 2 and 0 or 1.6)),
				CFrame = CFrame.new(center + Vector3.new(0, rail[1], 0)),
				Material = rail[3] == P.gold and Enum.Material.Metal or Enum.Material.Marble,
				Color = rail[3],
				CanCollide = false,
			}, { MapKit.Tags.Decoration })
		end
	end

	-- Окна: «лунный» свет снаружи. Боковые стены — между станциями,
	-- передняя стена — по обе стороны от парадной арки.
	local windowSpots = {}
	for _, z in ipairs({ -88, -44, 0, 44, 88 }) do
		table.insert(windowSpots, { Vector3.new(-halfX, 0, z), -math.pi / 2 })
		table.insert(windowSpots, { Vector3.new(halfX, 0, z), math.pi / 2 })
	end
	for _, x in ipairs({ -90, -60, -30, 30, 60, 90 }) do
		table.insert(windowSpots, { Vector3.new(x, 0, halfZ), 0 })
	end
	for _, spot in ipairs(windowSpots) do
		-- Окно смотрит «лицом» (-Z) в зал.
		local cf = CFrame.new(spot[1] + Vector3.new(0, WAINSCOT_H + 1.2, 0)) * CFrame.Angles(0, spot[2], 0)
		local window = FairytaleKit.Place("Window", interior, cf * CFrame.new(0, 0, -0.2), {
			scale = 1.3,
			looks = FairytaleKit.Themes.Glow,
		})
		if window then
			-- Стекло меша одностороннее: вместо него за рамой светятся
			-- прямоугольник и полукруг арки (видны с любой стороны).
			local glass = window:FindFirstChild("Window_Glass")
			if glass then
				glass.Transparency = 1
			end
			local moon = Color3.fromRGB(120, 160, 236)
			local s = 1.3
			local pane = MapKit.part(interior, {
				Name = "WindowPane",
				Size = Vector3.new(10 * s, 13 * s, 0.2),
				CFrame = cf * CFrame.new(0, 6.5 * s, -0.05),
				Material = Enum.Material.Neon,
				Color = moon,
				Transparency = 0.25,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			}, { MapKit.Tags.Decoration })
			MapKit.part(interior, {
				Name = "WindowPaneTop",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.2, 10 * s, 10 * s),
				CFrame = cf * CFrame.new(0, 13 * s, -0.05) * CFrame.Angles(0, math.rad(90), 0),
				Material = Enum.Material.Neon,
				Color = moon,
				Transparency = 0.25,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			}, { MapKit.Tags.Decoration })
			MapKit.light(pane, moon, 18, 0.5)
		end
	end

	-- Парадный вход: большая арка с тёмными дверями на передней стене.
	local entrance = CFrame.new(0, 0, halfZ - 1.2) * CFrame.Angles(0, math.pi, 0)
	if FairytaleKit.Place("Arch", interior, entrance, { scale = 1.2, collide = true, name = "EntranceArch" }) then
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(interior, {
				Name = "EntranceDoor",
				Size = Vector3.new(11.6, 21.6, 0.8),
				CFrame = CFrame.new(side * 6, 10.8, halfZ - 0.2),
				Material = Enum.Material.WoodPlanks,
				Color = P.woodDark,
			}, { MapKit.Tags.Decoration })
			MapKit.part(interior, {
				Name = "DoorHandle",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(side * 1.4, 10, halfZ - 0.8),
				Material = Enum.Material.Metal,
				Color = P.gold,
				CanCollide = false,
			}, { MapKit.Tags.Decoration })
		end
		FairytaleKit.Place("Wreath", interior, CFrame.new(0, 24, halfZ - 1.6) * CFrame.Angles(0, math.pi, 0), { scale = 1.4 })
	end

	-- Колонны с венками: углы, передняя стена между окнами, задняя стена по краям.
	local columnSpots = {
		Vector3.new(-halfX + 4, 0, -halfZ + 4), Vector3.new(halfX - 4, 0, -halfZ + 4),
		Vector3.new(-halfX + 4, 0, halfZ - 4), Vector3.new(halfX - 4, 0, halfZ - 4),
		Vector3.new(-100, 0, -halfZ + 3.5), Vector3.new(100, 0, -halfZ + 3.5),
	}
	for _, x in ipairs({ -105, -75, -45, 45, 75, 105 }) do
		table.insert(columnSpots, Vector3.new(x, 0, halfZ - 3.5))
	end
	local frontColumns = {}
	for _, spot in ipairs(columnSpots) do
		if FairytaleKit.Place("Column", interior, CFrame.new(spot), { scale = WALL_H / 34, collide = true }) then
			-- Венок на «лицевой» стороне колонны (к центру зала).
			local inward = Vector3.new(-spot.X, 0, -spot.Z).Unit
			local wreathAt = spot + inward * 3.4 + Vector3.new(0, 22, 0)
			FairytaleKit.Place("Wreath", interior, CFrame.lookAt(wreathAt, wreathAt + inward), { scale = 0.9 })
			if math.abs(spot.Z - (halfZ - 3.5)) < 0.1 then
				table.insert(frontColumns, spot)
			end
		end
	end
	-- Гирлянды-провисы между колоннами передней стены.
	table.sort(frontColumns, function(a, b)
		return a.X < b.X
	end)
	for index = 1, #frontColumns - 1 do
		local a, b = frontColumns[index], frontColumns[index + 1]
		-- Над парадной аркой гирлянду не тянем.
		if (b - a).Magnitude > 40 then
			continue
		end
		FairytaleKit.Swag(interior, a + Vector3.new(0, 33, -3), b + Vector3.new(0, 33, -3), {
			count = 14,
			sag = 4,
			indexOffset = index * 20,
		})
	end

	-- Стеклянный купол: 16 мраморных рёбер с золотыми шарами и корона наверху.
	local dome = MapKit.folderOnce(interior, "Dome")
	for index = 0, 15 do
		FairytaleKit.Place("DomeRib", dome, CFrame.Angles(0, index / 16 * math.pi * 2, 0), {
			looks = { Iron = FairytaleKit.Looks.Marble },
		})
	end
	FairytaleKit.Place("DomeCrown", dome, CFrame.identity)

	-- Опорное кольцо купола (r = 110) и балки от каждого ребра до стены:
	-- в зале 240×200, поэтому у боковых стен ребро иначе обрывалось бы в воздухе.
	local RING_R, RING_Y = 110, 39.4
	if dome:FindFirstChild("DomeCrown") then
		local segments = 48
		for index = 0, segments - 1 do
			local a0 = index / segments * math.pi * 2
			local a1 = (index + 1) / segments * math.pi * 2
			local p0 = Vector3.new(math.cos(a0) * RING_R, RING_Y, math.sin(a0) * RING_R)
			local p1 = Vector3.new(math.cos(a1) * RING_R, RING_Y, math.sin(a1) * RING_R)
			MapKit.part(dome, {
				Name = "DomeRing",
				Size = Vector3.new(2, 1.6, (p1 - p0).Magnitude + 0.2),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
				Material = Enum.Material.Marble,
				Color = P.marble,
				CanCollide = false,
				CanQuery = false,
			}, { MapKit.Tags.Decoration })
		end
		for index = 0, 15 do
			local angle = index / 16 * math.pi * 2
			local direction = Vector3.new(-math.sin(angle), 0, -math.cos(angle))
			local toWall = math.min(
				math.abs(direction.X) > 1e-3 and halfX / math.abs(direction.X) or math.huge,
				math.abs(direction.Z) > 1e-3 and halfZ / math.abs(direction.Z) or math.huge
			)
			if toWall > RING_R + 0.5 then
				local from = direction * RING_R + Vector3.new(0, RING_Y, 0)
				local to = direction * (toWall + 0.5) + Vector3.new(0, RING_Y, 0)
				MapKit.part(dome, {
					Name = "DomeBeam",
					Size = Vector3.new(1.6, 1.6, (to - from).Magnitude),
					CFrame = CFrame.lookAt((from + to) / 2, to),
					Material = Enum.Material.Marble,
					Color = P.marble,
					CanCollide = false,
					CanQuery = false,
				}, { MapKit.Tags.Decoration })
			end
		end
	end

	-- Люстры со свечами на золотых цепях.
	for _, spot in ipairs({
		Vector3.new(-56, 0, -34), Vector3.new(56, 0, -34),
		Vector3.new(-56, 0, 40), Vector3.new(56, 0, 40),
	}) do
		local scale = 1.7
		local bottom = 25
		if FairytaleKit.Chandelier(interior, spot + Vector3.new(0, bottom, 0), { scale = scale, range = 40 }) then
			local chainBottom = bottom + 6.5 * scale
			local chainTop = domeHeight(Vector3.new(spot.X, 0, spot.Z).Magnitude)
			MapKit.part(interior, {
				Name = "ChandelierChain",
				Size = Vector3.new(0.4, chainTop - chainBottom, 0.4),
				CFrame = CFrame.new(spot.X, (chainTop + chainBottom) / 2, spot.Z),
				Material = Enum.Material.Metal,
				Color = P.gold,
				CanCollide = false,
				CanQuery = false,
			}, { MapKit.Tags.Decoration })
		end
	end

	-- Фонари вдоль ковровой дорожки и скамейки по сторонам.
	for _, z in ipairs({ 8, 30, 50, 84 }) do
		for _, side in ipairs({ -1, 1 }) do
			FairytaleKit.Lamp(interior, Vector3.new(side * 13.5, 0, z))
		end
	end
	for _, z in ipairs({ 4, 36 }) do
		for _, side in ipairs({ -1, 1 }) do
			-- Скамейка смотрит на дорожку.
			FairytaleKit.Place("Bench", interior,
				CFrame.new(side * 22, 0, z) * CFrame.Angles(0, side * math.pi / 2, 0), { collide = true })
		end
	end

	-- Огромные леденцовые трости у входа и у ёлки.
	for _, item in ipairs({
		{ Vector3.new(-14, 0, halfZ - 8), 0 },
		{ Vector3.new(14, 0, halfZ - 8), math.pi },
		{ Vector3.new(-34, 0, -12), math.pi * 0.25 },
		{ Vector3.new(34, 0, -12), math.pi * 0.75 },
	}) do
		FairytaleKit.Place("CandyCane", interior, CFrame.new(item[1]) * CFrame.Angles(0, item[2], 0),
			{ scale = 1.6, collide = true })
	end
end

-- Свет и атмосфера вокзала.
local function configureLighting(definition)
	local Lighting = game:GetService("Lighting")
	-- Ночь: сквозь стеклянный купол видны звёзды, зал освещают люстры и фонари.
	Lighting.ClockTime = 21
	Lighting.Brightness = 1.4
	Lighting.Ambient = Color3.fromRGB(112, 98, 104)
	Lighting.OutdoorAmbient = Color3.fromRGB(104, 104, 136)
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
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(96, 104, 150)
	atmosphere.Decay = Color3.fromRGB(60, 52, 86)
	atmosphere.Glare = 0
	atmosphere.Haze = 0.3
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
	buildInterior(mapRoot)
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

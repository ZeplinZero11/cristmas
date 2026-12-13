--[[
	OldSnowfallMap — карта OldSnowfallPlace: бедный заснеженный район.

	Зоны (по ТЗ):
		1. SpawnZone          — появление после телепорта
		2. StarterStreet      — главная улица с NPC и первыми клиентами
		3. SmallMarket        — маленький рынок (палатки)
		4. ProductionCorner   — первая печь и стол производства
		5. StorageCorner      — небольшой склад
		6. QuestBoard         — доска заданий
		7. TravelStation      — станция северных саней
		8. ExpansionArea      — территория будущего расширения
		9. DecorationArea     — место для декора игрока
	   10. TutorialArea       — зона первых подсказок

	Внешний вид: старые деревянные дома, неровные дороги, тёплый свет,
	повреждённые гирлянды, сугробы, ледяные лужи, следы саней, дым из труб.
	Материалы дешёвые, карта среднего размера (быстрая загрузка на мобильных).
]]

local MapKit = require(script.Parent.MapKit)
local MapStructures = require(script.Parent.MapStructures)
local FairytaleKit = require(script.Parent.FairytaleKit)
local ChristmasTree = require(script.Parent.ChristmasTree)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local OldSnowfallMap = {}

local P = MapKit.Palette

OldSnowfallMap.Size = { x = 300, z = 300 }

local function zoneByName(definition, name)
	for _, zone in ipairs(definition.Zones or {}) do
		if zone.name == name then
			return zone
		end
	end
	return { name = name, label = name }
end

local function buildGround(mapRoot, definition)
	local terrain = MapKit.folderOnce(mapRoot, "Terrain")
	local size = OldSnowfallMap.Size

	MapKit.part(terrain, {
		Name = "Ground",
		Size = Vector3.new(size.x, 2, size.z),
		Position = Vector3.new(0, -1, 0),
		Material = Enum.Material.Snow,
		Color = P.snow,
	}, { MapKit.Tags.Decoration })

	-- Невидимые бортики.
	for _, item in ipairs({
		{ Vector3.new(size.x + 8, 14, 4), Vector3.new(0, 6, size.z / 2) },
		{ Vector3.new(size.x + 8, 14, 4), Vector3.new(0, 6, -size.z / 2) },
		{ Vector3.new(4, 14, size.z + 8), Vector3.new(size.x / 2, 6, 0) },
		{ Vector3.new(4, 14, size.z + 8), Vector3.new(-size.x / 2, 6, 0) },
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

	-- Утоптанная улица: чуть темнее снега, чтобы читалась как дорога.
	MapKit.part(terrain, {
		Name = "StarterStreet",
		Size = Vector3.new(size.x * 0.86, 0.3, 26),
		Position = Vector3.new(0, 0.2, 20),
		Material = Enum.Material.Snow,
		Color = P.snowShade,
	}, { MapKit.Tags.CustomerArea })

	MapKit.part(terrain, {
		Name = "CrossStreet",
		Size = Vector3.new(22, 0.3, size.z * 0.55),
		Position = Vector3.new(-52, 0.22, 0),
		Material = Enum.Material.Snow,
		Color = P.snowShade,
	}, { MapKit.Tags.Decoration })

	-- Лужи льда и следы саней: оживляют плоскость.
	MapKit.icePuddle(terrain, Vector3.new(-30, 0, 34), 9, 3)
	MapKit.icePuddle(terrain, Vector3.new(46, 0, 12), 7, 5)
	MapKit.icePuddle(terrain, Vector3.new(8, 0, -46), 11, 7)
	MapKit.sledTracks(terrain, Vector3.new(-70, 0.4, 60), Vector3.new(60, 0.4, -60))
	MapKit.sledTracks(terrain, Vector3.new(60, 0.4, 50), Vector3.new(-40, 0.4, -20))

	-- Сугробы по периметру.
	for index = 1, 14 do
		local angle = (index / 14) * math.pi * 2
		local radius = math.min(size.x, size.z) * 0.44
		MapKit.snowDrift(terrain, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), 18 + (index % 4) * 4, index)
	end

	return terrain
end

local function buildBuildings(mapRoot, definition)
	local buildings = MapKit.folderOnce(mapRoot, "Buildings")

	-- Дома вдоль главной улицы: ряд по левой и правой стороне.
	local positions = {
		Vector3.new(-96, 0, 60),
		Vector3.new(-48, 0, 66),
		Vector3.new(0, 0, 68),
		Vector3.new(48, 0, 66),
		Vector3.new(96, 0, 60),
		Vector3.new(-110, 0, -30),
		Vector3.new(-58, 0, -64),
		Vector3.new(74, 0, -34),
	}

	for index, position in ipairs(positions) do
		MapStructures.woodenHouse(buildings, "OldSnowfall", position, index, {
			color = index % 3 == 0 and P.wood or P.woodOld,
			litWindows = index % 2 == 0 and 3 or 2,
			smoke = index <= 5,
			-- Дома северного ряда смотрят дверью на главную улицу (на юг).
			yaw = position.Z > 40 and math.pi or 0,
		})
	end

	-- Заборы между домами: район выглядит обжитым, но бедным.
	MapStructures.fence(buildings, Vector3.new(-120, 0, 44), Vector3.new(-24, 0, 44), 4)
	MapStructures.fence(buildings, Vector3.new(24, 0, 44), Vector3.new(120, 0, 44), 4)
	MapStructures.fence(buildings, Vector3.new(-124, 0, -8), Vector3.new(-124, 0, -80), 4)

	return buildings
end

-- Маленький рынок: две дешёвые палатки и ящики.
local function buildMarket(mapRoot, definition)
	local market = MapKit.folderOnce(mapRoot, "Buildings")
	local zone = zoneByName(definition, "SmallMarket")

	MapStructures.tent(market, "OldSnowfall", Vector3.new(-34, 0, -18), 1, zone)
	MapStructures.tent(market, "OldSnowfall", Vector3.new(14, 0, -18), 2, {
		name = "SmallMarket",
		label = "Палатка сладостей",
		tag = "MarketArea",
	})

	-- Старые подарочные коробки у палаток: выцветшие, но праздничные.
	local random = Random.new(2024)
	for index = 1, 8 do
		local giftSize = Vector3.new(random:NextNumber(2, 3.6), random:NextNumber(2, 3.6), random:NextNumber(2, 3.6))
		MapKit.part(market, {
			Name = "OldGift" .. index,
			Size = giftSize,
			CFrame = CFrame.new(-24 + random:NextNumber(-14, 14), giftSize.Y / 2, -8 + random:NextNumber(-6, 6))
				* CFrame.Angles(0, random:NextNumber(0, math.pi), 0),
			Material = Enum.Material.SmoothPlastic,
			Color = index % 2 == 0 and P.ruby:Lerp(P.stone, 0.35) or P.goldDeep:Lerp(P.stone, 0.3),
		}, { MapKit.Tags.Decoration })
	end

	-- Фонарный столб над рынком: кованый фонарь из набора или простой столб.
	if FairytaleKit.Lamp(market, Vector3.new(-10, 0, -6)) then
		-- Леденцовые трости у входа на рынок.
		for _, item in ipairs({ { Vector3.new(-48, 0, -6), 0 }, { Vector3.new(2, 0, -6), math.pi } }) do
			FairytaleKit.Place("CandyCane", market, CFrame.new(item[1]) * CFrame.Angles(0, item[2], 0), { collide = true })
		end
		return market
	end
	local lamp = MapKit.part(market, {
		Name = "MarketLamp",
		Size = Vector3.new(0.8, 10, 0.8),
		CFrame = CFrame.new(-10, 5, -6),
		Material = Enum.Material.Metal,
		Color = P.woodDark,
	}, { MapKit.Tags.Decoration })
	local lampHead = MapKit.part(market, {
		Name = "MarketLampHead",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(-10, 10.4, -6),
		Material = Enum.Material.Neon,
		Color = P.warm,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
	MapKit.light(lampHead, P.warm, 20, 1)
	lamp:SetAttribute("Lamp", true)

	return market
end
-- Сказочное убранство улицы: кованые фонари с гирляндами-провисами,
-- скамейки и маленькая нарядная ёлка, которую жители украшают сами.
local function decorateTown(mapRoot)
	if not FairytaleKit.IsAvailable() then
		return
	end
	local decor = MapKit.folderOnce(mapRoot, "Decorations")

	-- Фонари по южному краю главной улицы (улица: z = 7..33).
	local lampXs = { -110, -80, -20, 20, 80, 110 }
	local previous
	for index, x in ipairs(lampXs) do
		FairytaleKit.Lamp(decor, Vector3.new(x, 0, 5), { scale = 0.85, range = 26 })
		local top = Vector3.new(x, 11.4, 5)
		-- Гирлянда между соседними фонарями, кроме разрыва над переулком.
		if previous and (top - previous).Magnitude < 70 then
			FairytaleKit.Swag(decor, previous, top, { count = 16, sag = 2.5, bulbSize = 0.6, indexOffset = index * 20 })
		end
		previous = top
	end
	for _, x in ipairs({ -110, 110 }) do
		FairytaleKit.Lamp(decor, Vector3.new(x, 0, 36), { scale = 0.85, range = 26 })
	end

	-- Скамейки у зоны первых шагов: смотрят на улицу.
	for _, x in ipairs({ -14, 14 }) do
		FairytaleKit.Place("Bench", decor, CFrame.new(x, 0, 44), { collide = true })
	end

	-- Маленькая ёлка района: те же игрушки и гирлянда, что у главной.
	ChristmasTree.Build(decor, Vector3.new(100, 0, -12), 0.3)
end

-- Производственный уголок: печь, стол упаковки, штабель сырья.
local function buildProduction(mapRoot, definition)
	local production = MapKit.folderOnce(mapRoot, "Production")
	local zone = zoneByName(definition, "ProductionCorner")

	MapStructures.stove(production, "OldSnowfall", Vector3.new(-44, 0, 30), zone)

	-- Стол упаковки.
	local packingTable = MapKit.part(production, {
		Name = "PackingTable",
		Size = Vector3.new(12, 1, 8),
		CFrame = CFrame.new(-20, 4, 30),
		Material = Enum.Material.WoodPlanks,
		Color = P.wood,
	}, { MapKit.Tags.ProductionArea })
	packingTable:SetAttribute("RegionId", "OldSnowfall")
	packingTable:SetAttribute("ZoneId", "ProductionCorner")
	packingTable:SetAttribute("InteractionType", "ProductionArea")
	packingTable:SetAttribute("DisplayName", "Стол упаковки")
	packingTable:SetAttribute("IsActive", true)

	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(production, {
			Name = "TableLeg",
			Size = Vector3.new(1, 4, 1),
			CFrame = CFrame.new(-20 + side * 5, 2, 30),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		})
	end

	MapKit.billboard(packingTable, "Стол упаковки", P.cream, Vector3.new(0, 4, 0))

	-- Штабель сырья: ящики в два яруса.
	local random = Random.new(88)
	for index = 1, 5 do
		MapKit.part(production, {
			Name = "RawCrate" .. index,
			Size = Vector3.new(3, 3, 3),
			CFrame = CFrame.new(-58 + random:NextNumber(-4, 4), 1.5 + (index > 3 and 3 or 0), 22 + random:NextNumber(-3, 3))
				* CFrame.Angles(0, random:NextNumber(0, 1), 0),
			Material = Enum.Material.WoodPlanks,
			Color = P.woodOld,
		}, { MapKit.Tags.ProductionArea })
	end

	return production
end

-- Склад: сарай с ящиками.
local function buildStorage(mapRoot, definition)
	local storage = MapKit.folderOnce(mapRoot, "Buildings")
	local zone = zoneByName(definition, "StorageCorner")
	MapStructures.warehouse(storage, "OldSnowfall", Vector3.new(52, 0, 28), zone)
	return storage
end

-- Станция северных саней: переход в другие регионы.
local function buildTravelStation(mapRoot, definition)
	local portals = MapKit.folderOnce(mapRoot, "TravelStations")
	local station = MapStructures.travelStation(
		portals,
		"OldSnowfall",
		Vector3.new(0, 0, -96),
		definition.TravelStationName,
		"SleighStation",
		definition
	)
	-- Направления заполняет сервер из RegionConfig.
	station:SetAttribute("DestinationRegionId", "")
	station:SetAttribute("IsUnlocked", true)
	return station
end

-- Зоны будущего: расширение, декор, обучение.
local function buildFutureZones(mapRoot, definition)
	local zones = MapKit.folderOnce(mapRoot, "InteractiveZones")

	local expansion = MapStructures.zonePad(zones, "OldSnowfall", Vector3.new(84, 0, -62), 44, zoneByName(definition, "ExpansionArea"))
	expansion:SetAttribute("IsActive", false)
	expansion:SetAttribute("Purpose", "Будущее расширение бизнеса")

	local decoration = MapStructures.zonePad(zones, "OldSnowfall", Vector3.new(-84, 0, -62), 32, zoneByName(definition, "DecorationArea"))
	decoration:SetAttribute("IsActive", false)
	decoration:SetAttribute("Purpose", "Декор игрока")

	local tutorial = MapStructures.zonePad(zones, "OldSnowfall", Vector3.new(0, 0, 62), 30, zoneByName(definition, "TutorialArea"))
	MapKit.billboard(tutorial, "Первые шаги", P.gold, Vector3.new(0, 8, 0))

	return zones
end

-- Свет бедного, но уютного района: низкое солнце, тёплые окна, морозный туман.
local function configureLighting()
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 17.1
	Lighting.Brightness = 1.9
	Lighting.Ambient = Color3.fromRGB(84, 88, 104)
	Lighting.OutdoorAmbient = Color3.fromRGB(118, 124, 140)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 216, 186)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 620
	Lighting.FogStart = 120
	Lighting.FogColor = Color3.fromRGB(126, 136, 158)

	local existing = Lighting:FindFirstChild("WorldAtmosphere")
	if existing then
		existing:Destroy()
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "WorldAtmosphere"
	atmosphere.Density = 0.38
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(214, 224, 240)
	atmosphere.Decay = Color3.fromRGB(112, 96, 106)
	atmosphere.Glare = 0.1
	atmosphere.Haze = 1.7
	atmosphere.Parent = Lighting

	local existingBloom = Lighting:FindFirstChild("WorldBloom")
	if existingBloom then
		existingBloom:Destroy()
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WorldBloom"
	bloom.Intensity = 0.45
	bloom.Size = 24
	bloom.Threshold = 1.15
	bloom.Parent = Lighting

	local existingColor = Lighting:FindFirstChild("WorldColor")
	if existingColor then
		existingColor:Destroy()
	end
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "WorldColor"
	color.Brightness = -0.01
	color.Contrast = 0.1
	color.Saturation = 0.05
	color.TintColor = Color3.fromRGB(252, 250, 246)
	color.Parent = Lighting
end

-- Снегопад: один эмиттер на весь регион, а не на каждый объект.
local function buildSnowfall(mapRoot)
	local anchors = MapKit.folderOnce(mapRoot, "Weather")
	local anchor = MapKit.part(anchors, {
		Name = "SnowAnchor",
		Size = Vector3.new(4, 4, 4),
		CFrame = CFrame.new(0, 120, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Material = Enum.Material.SmoothPlastic,
	}, { MapKit.Tags.Decoration })

	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snowfall"
	snow.Texture = "rbxasset://textures/particles/snowflake.dds"
	snow.Rate = 220
	snow.Lifetime = NumberRange.new(6, 9)
	snow.Speed = NumberRange.new(6, 12)
	snow.SpreadAngle = Vector2.new(12, 12)
	snow.Size = NumberSequence.new(0.9, 0.5)
	snow.Transparency = NumberSequence.new(0.35, 0.85)
	snow.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	snow.Acceleration = Vector3.new(0, -6, 0)
	snow.LightEmission = 0.15
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Parent = anchor
	anchor:SetAttribute("EmitterType", "Snowfall")
	return anchor
end

function OldSnowfallMap.Build(mapRoot, regionId)
	local definition = RegionConfig.Get(regionId)
	configureLighting()

	buildGround(mapRoot, definition)
	buildBuildings(mapRoot, definition)
	buildMarket(mapRoot, definition)
	buildProduction(mapRoot, definition)
	buildStorage(mapRoot, definition)
	buildTravelStation(mapRoot, definition)
	buildFutureZones(mapRoot, definition)
	decorateTown(mapRoot)
	buildSnowfall(mapRoot)

	-- Ёлки: небольшие, по краям. Большого дерева нет — район бедный.
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")
	-- Ёлка не должна вырастать внутри дома или забора: если место занято,
	-- она сдвигается по кругу, пока не найдёт свободную точку.
	local blockers = OverlapParams.new()
	blockers.FilterType = Enum.RaycastFilterType.Include
	blockers.FilterDescendantsInstances = { mapRoot:FindFirstChild("Buildings"), mapRoot:FindFirstChild("TravelStations") }
	local radius = math.min(OldSnowfallMap.Size.x, OldSnowfallMap.Size.z) * 0.4
	for index = 1, 10 do
		local baseAngle = ((index - 1) / 10) * math.pi * 2 + math.rad(11)
		local position
		for attempt = 0, 8 do
			local angle = baseAngle + math.rad(attempt * 4) * (attempt % 2 == 0 and 1 or -1)
			local candidate = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local hits = workspace:GetPartBoundsInRadius(candidate + Vector3.new(0, 4, 0), 7, blockers)
			if #hits == 0 then
				position = candidate
				break
			end
		end
		if position then
			ChristmasTree.Plain(decorations, regionId, position, index, 0.7)
		end
	end

	-- Доска заданий у главной улицы.
	local questFolder = MapKit.folderOnce(mapRoot, "InteractiveZones")
	MapStructures.questBoard(questFolder, regionId, Vector3.new(30, 0, 40), zoneByName(definition, "QuestBoard"))

	-- Точки NPC: по бюджету региона.
	local npcFolder = MapKit.folderOnce(mapRoot, "NPCPoints")
	local npcBudget = definition.NPCBudget or 10
	for index = 1, npcBudget do
		local angle = ((index - 1) / npcBudget) * math.pi * 2
		local radius = math.min(OldSnowfallMap.Size.x, OldSnowfallMap.Size.z) * 0.26
		local point = MapKit.part(npcFolder, {
			Name = "NPCPoint" .. index,
			Size = Vector3.new(3, 1, 3),
			CFrame = CFrame.new(math.cos(angle) * radius, 0.6, math.sin(angle) * radius),
			Material = Enum.Material.Snow,
			Color = P.snowShade,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, { MapKit.Tags.NPCPoint })
		point:SetAttribute("RegionId", regionId)
		point:SetAttribute("Kind", index <= 3 and "Story" or (index <= 7 and "Interactive" or "Decor"))
		point:SetAttribute("PointIndex", index)
	end

	-- Точки клиентов: вдоль улицы.
	local customerFolder = MapKit.folderOnce(mapRoot, "CustomerPoints")
	for index = 1, 6 do
		local t = (index - 1) / 5
		local point = MapKit.part(customerFolder, {
			Name = "CustomerPoint" .. index,
			Size = Vector3.new(3, 1, 3),
			CFrame = CFrame.new(-70 + t * 140, 0.6, 20 + (index % 2 == 0 and 10 or -10)),
			Material = Enum.Material.Snow,
			Color = P.cream,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, { MapKit.Tags.CustomerPoint })
		point:SetAttribute("RegionId", regionId)
		point:SetAttribute("PointIndex", index)
	end

	-- Площадка глобального события.
	local eventFolder = MapKit.folderOnce(mapRoot, "EventAreas")
	local eventPad = MapKit.part(eventFolder, {
		Name = "GlobalEventArea",
		Size = Vector3.new(36, 0.2, 24),
		CFrame = CFrame.new(-96, 0.15, 6),
		Material = Enum.Material.Ice,
		Color = P.ice,
		Transparency = 0.4,
		CanCollide = false,
	})
	eventPad:SetAttribute("RegionId", regionId)
	eventPad:SetAttribute("ZoneId", "GlobalEventArea")
	eventPad:SetAttribute("InteractionType", "GlobalEventArea")
	eventPad:SetAttribute("DisplayName", "Праздничная площадка")
	eventPad:SetAttribute("IsActive", true)
	MapKit.tag(eventPad, { MapKit.Tags.GlobalEventArea })

	-- Точки появления: главный спавн и зона после телепорта.
	local spawnFolder = MapKit.folderOnce(mapRoot, "SpawnPoints")
	local mainSpawn = MapKit.spawnPoint(spawnFolder, definition.SpawnName, Vector3.new(0, 0, 30), regionId, true)
	MapKit.spawnPoint(spawnFolder, "OldSnowfallArrival", Vector3.new(0, 0, -70), regionId, false)

	return {
		RegionId = regionId,
		MainSpawn = mainSpawn,
		Size = OldSnowfallMap.Size,
	}
end

return OldSnowfallMap

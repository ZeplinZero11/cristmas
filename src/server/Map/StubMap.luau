--[[
	StubMap — визуальная заглушка региона, который ещё не собран в финальном качестве.

	Заглушка даёт: площадку с названием региона и его темой, спавн, станцию
	перехода обратно в лобби, рождественскую рамку (ёлки, сугробы, свет)
	и атрибут ContentStatus = "Stub" для всех систем.
	Производства и экономики здесь нет.
]]

local MapKit = require(script.Parent.MapKit)
local MapStructures = require(script.Parent.MapStructures)
local FairytaleKit = require(script.Parent.FairytaleKit)
local ChristmasTree = require(script.Parent.ChristmasTree)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local StubMap = {}

local P = MapKit.Palette

StubMap.Size = { x = 220, z = 220 }

-- Точки по кругу без проходов: к станции (+Z) и к центральной ёлке (-Z).
local function ringSpots(radius, count, offsetDegrees)
	local spots = {}
	for index = 0, count - 1 do
		local degrees = (offsetDegrees or 0) + index * 360 / count
		local d = degrees % 360
		local nearStation = math.abs(d - 90) < 22
		local nearTree = math.abs(d - 270) < 16
		if not nearStation and not nearTree then
			local angle = math.rad(degrees)
			table.insert(spots, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
		end
	end
	return spots
end

local function facingCenter(position)
	return CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
end

-- Сказочное убранство площади: у каждой темы свои детали из Blender.
local THEME_DECOR = {
	ChristmasMarket = function(folder)
		for _, spot in ipairs(ringSpots(62, 8, 20)) do
			FairytaleKit.Place("CandyCane", folder, facingCenter(spot), { scale = 1.4, collide = true })
		end
	end,
	LuxuryGingerbreadDistrict = function(folder)
		for _, spot in ipairs(ringSpots(64, 6, 0)) do
			FairytaleKit.Place("Arch", folder, facingCenter(spot), { scale = 0.8, collide = true })
		end
	end,
	SugarDocks = function(folder)
		for _, spot in ipairs(ringSpots(62, 5, 10)) do
			FairytaleKit.Place("Sleigh", folder, facingCenter(spot) * CFrame.Angles(0, math.rad(90), 0), {
				looks = {
					Ruby = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(46, 92, 168) },
					Gold = FairytaleKit.Themes.Silver.Gold,
				},
				collide = true,
			})
		end
	end,
	ThousandFirsSquare = function(folder)
		for _, spot in ipairs(ringSpots(60, 8, 22.5)) do
			FairytaleKit.Place("Wreath", folder, facingCenter(spot + Vector3.new(0, 4, 0)), { scale = 1.5 })
			FairytaleKit.Place("Post", folder, facingCenter(spot) * CFrame.new(0, 0, 1.2), { scale = 0.9, collide = true })
		end
	end,
	IcyGlazePalace = function(folder)
		for _, spot in ipairs(ringSpots(64, 6, 0)) do
			FairytaleKit.Place("Arch", folder, facingCenter(spot), { scale = 0.8, collide = true, looks = FairytaleKit.Themes.Ice })
		end
	end,
	NewYearCapital = function(folder)
		local tops = {}
		for _, spot in ipairs(ringSpots(60, 12, 15)) do
			if FairytaleKit.Place("Column", folder, CFrame.new(spot), { scale = 0.8, collide = true }) then
				table.insert(tops, spot + Vector3.new(0, 26, 0))
			end
		end
		for index = 1, #tops - 1 do
			if (tops[index + 1] - tops[index]).Magnitude < 40 then
				FairytaleKit.Swag(folder, tops[index], tops[index + 1], { count = 12, sag = 3, indexOffset = index * 20 })
			end
		end
	end,
}

local function decoratePlaza(mapRoot, regionId, definition)
	if not FairytaleKit.IsAvailable() then
		return
	end
	local folder = MapKit.folderOnce(mapRoot, "Decorations")
	local palette = definition.Palette or {}

	-- Золотой бордюр площади.
	MapKit.part(folder, {
		Name = "PlazaRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.1, 113, 113),
		CFrame = CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Metal,
		Color = palette.accent or P.gold,
	}, { MapKit.Tags.Decoration })

	-- Нарядная ёлка за табличкой.
	ChristmasTree.Build(folder, Vector3.new(0, 1.2, -44), 0.5)

	-- Кованые фонари по краю площади, между ними гирлянды.
	local lamps = ringSpots(50, 8, 0)
	for _, spot in ipairs(lamps) do
		FairytaleKit.Lamp(folder, spot + Vector3.new(0, 1.2, 0), { scale = 0.9, range = 28 })
	end
	for index = 1, #lamps do
		local a, b = lamps[index], lamps[index % #lamps + 1]
		if (b - a).Magnitude < 45 then
			FairytaleKit.Swag(folder, a + Vector3.new(0, 13.5, 0), b + Vector3.new(0, 13.5, 0), {
				count = 14,
				sag = 3,
				indexOffset = 100 + index * 20,
			})
		end
	end

	-- Скамейки у таблички.
	for _, x in ipairs({ -26, 26 }) do
		FairytaleKit.Place("Bench", folder, CFrame.new(x, 1.2, -6), { collide = true })
	end

	local themed = THEME_DECOR[definition.Theme]
	if themed then
		themed(folder)
	end
end


function StubMap.Build(mapRoot, regionId)
	local definition = RegionConfig.Get(regionId)
	if not definition then
		return nil
	end

	local size = StubMap.Size
	local palette = definition.Palette or {}
	local accent = palette.accent or P.gold

	-- Свет: праздничный вечер, тон региона.
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 17.4
	Lighting.Brightness = 1.9
	Lighting.Ambient = Color3.fromRGB(88, 92, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(122, 128, 146)
	Lighting.FogEnd = 560
	Lighting.FogStart = 140
	Lighting.FogColor = (palette.base or P.snowShade):Lerp(P.snowShade, 0.5)

	local atmosphere = Lighting:FindFirstChild("WorldAtmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "WorldAtmosphere"
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.35
	atmosphere.Haze = 1.5
	atmosphere.Color = Color3.fromRGB(216, 224, 240)
	atmosphere.Decay = Color3.fromRGB(118, 100, 110)

	-- Земля и бортики.
	local terrain = MapKit.folderOnce(mapRoot, "Terrain")
	MapKit.part(terrain, {
		Name = "Ground",
		Size = Vector3.new(size.x, 2, size.z),
		Position = Vector3.new(0, -1, 0),
		Material = Enum.Material.Snow,
		Color = P.snow,
	}, { MapKit.Tags.Decoration })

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

	-- Центральная площадка цвета темы региона.
	MapKit.part(terrain, {
		Name = "StubPlaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 110, 110),
		CFrame = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Marble,
		Color = (palette.base or P.marble):Lerp(P.marble, 0.7),
	}, { MapKit.Tags.Decoration })

	for index = 1, 10 do
		local angle = (index / 10) * math.pi * 2
		local radius = math.min(size.x, size.z) * 0.42
		MapKit.snowDrift(terrain, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), 16 + (index % 3) * 4, index)
	end

	-- Ёлки по кругу.
	local decorations = MapKit.folderOnce(mapRoot, "Decorations")
	local treeCount = math.max(4, definition.Trees or 6)
	for index = 1, treeCount do
		local angle = ((index - 1) / treeCount) * math.pi * 2
		local radius = math.min(size.x, size.z) * 0.33
		ChristmasTree.Plain(decorations, regionId, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), index, 0.85)
	end

	decoratePlaza(mapRoot, regionId, definition)

	-- Запакованные участки: честно показывают, что регион в разработке.
	local buildings = MapKit.folderOnce(mapRoot, "Buildings")
	for index = 1, 4 do
		local angle = ((index - 1) / 4) * math.pi * 2 + math.rad(30)
		local radius = math.min(size.x, size.z) * 0.24
		local position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)

		-- Будущая постройка «запакована» в огромный подарок с лентами и бантом:
		-- регион честно закрыт, но выглядит празднично (раньше здесь были леса).
		local gift = MapKit.model(buildings, "WrappedLot" .. index, { RegionId = regionId, Kind = "WrappedLot" })
		MapKit.tag(gift, { MapKit.Tags.Building })
		local boxColor = index % 2 == 0 and (palette.secondary or P.ruby) or (palette.base or P.fir)
		local ribbon = palette.accent or P.gold
		local h = 16 + (index % 2) * 4
		local spin = CFrame.new(position) * CFrame.Angles(0, math.rad(index * 23), 0)
		MapKit.part(gift, {
			Name = "GiftBox",
			Size = Vector3.new(14, h, 14),
			CFrame = spin * CFrame.new(0, h / 2, 0),
			Material = Enum.Material.SmoothPlastic,
			Color = boxColor,
		})
		MapKit.part(gift, {
			Name = "GiftLid",
			Size = Vector3.new(15.2, 2.4, 15.2),
			CFrame = spin * CFrame.new(0, h + 1.2, 0),
			Material = Enum.Material.SmoothPlastic,
			Color = boxColor:Lerp(Color3.new(1, 1, 1), 0.12),
		})
		for _, axis in ipairs({ 0, 90 }) do
			MapKit.part(gift, {
				Name = "GiftRibbon",
				Size = Vector3.new(2.6, h + 2.6, 15.4),
				CFrame = spin * CFrame.Angles(0, math.rad(axis), 0) * CFrame.new(0, (h + 2.6) / 2, 0),
				Material = Enum.Material.Foil,
				Color = ribbon,
				CanCollide = false,
			})
		end
		-- Бант: две петли и узел.
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(gift, {
				Name = "GiftBowLoop",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(6, 3.4, 3),
				CFrame = spin * CFrame.new(side * 2.8, h + 3.6, 0) * CFrame.Angles(0, 0, math.rad(side * -28)),
				Material = Enum.Material.Foil,
				Color = ribbon,
				CanCollide = false,
			})
		end
		MapKit.part(gift, {
			Name = "GiftBowKnot",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 2.6,
			CFrame = spin * CFrame.new(0, h + 3.2, 0),
			Material = Enum.Material.Foil,
			Color = ribbon,
			CanCollide = false,
		})
	end

	-- Табличка «регион в разработке».
	local sign = MapKit.part(decorations, {
		Name = "StubSign",
		Size = Vector3.new(40, 12, 1.2),
		CFrame = CFrame.new(0, 14, -20),
		Material = Enum.Material.WoodPlanks,
		Color = P.woodDark,
	}, { MapKit.Tags.Decoration })
	-- Надпись с обеих сторон: игрок видит табличку и от спавна (грань Back),
	-- и от станции (грань Front). Раньше текст был только с дальней стороны.
	local signText = string.format("%s\nРЕГИОН В РАЗРАБОТКЕ\n%s", definition.DisplayName, RegionConfig.RequirementsText(regionId))
	local gui, label = MapKit.surfaceLabel(sign, Enum.NormalId.Back, signText, P.cream)
	gui.Name = "StubSignGui"
	label.Name = "StubSignText"
	local backGui = MapKit.surfaceLabel(sign, Enum.NormalId.Front, signText, P.cream)
	backGui.Name = "StubSignGuiFront"

	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(decorations, {
			Name = "SignPost",
			Size = Vector3.new(1.4, 14, 1.4),
			CFrame = CFrame.new(side * 18, 7, -20),
			Material = Enum.Material.Wood,
			Color = P.woodOld,
		}, { MapKit.Tags.Decoration })
	end

	-- Станция перехода обратно в лобби: единственное, что работает в заглушке.
	local portals = MapKit.folderOnce(mapRoot, "TravelStations")
	local lobbyDefinition = RegionConfig.Lobby
	local station = MapStructures.travelStation(
		portals,
		regionId,
		Vector3.new(0, 0, 78),
		definition.TravelStationName,
		"GoldenDoor",
		lobbyDefinition
	)
	station:SetAttribute("DestinationRegionId", "Lobby")
	station:SetAttribute("DestinationPlaceId", RegionConfig.GetPlaceId("Lobby"))
	station:SetAttribute("IsUnlocked", true)

	-- Точки появления.
	local spawnFolder = MapKit.folderOnce(mapRoot, "SpawnPoints")
	local mainSpawn = MapKit.spawnPoint(spawnFolder, definition.SpawnName, Vector3.new(0, 1.2, 34), regionId, true)
	MapKit.spawnPoint(spawnFolder, regionId .. "Arrival", Vector3.new(0, 1.2, 52), regionId, false)

	-- Минимум точек: заглушка не тратит ресурсы сервера.
	MapKit.folderOnce(mapRoot, "NPCPoints")
	MapKit.folderOnce(mapRoot, "CustomerPoints")

	local eventFolder = MapKit.folderOnce(mapRoot, "EventAreas")
	local eventPad = MapKit.part(eventFolder, {
		Name = "GlobalEventArea",
		Size = Vector3.new(26, 0.2, 18),
		CFrame = CFrame.new(-80, 0.15, 20),
		Material = Enum.Material.Ice,
		Color = accent,
		Transparency = 0.45,
		CanCollide = false,
	})
	eventPad:SetAttribute("RegionId", regionId)
	eventPad:SetAttribute("ZoneId", "GlobalEventArea")
	eventPad:SetAttribute("InteractionType", "GlobalEventArea")
	eventPad:SetAttribute("DisplayName", "Площадка события")
	eventPad:SetAttribute("IsActive", false)
	MapKit.tag(eventPad, { MapKit.Tags.GlobalEventArea })

	mapRoot:SetAttribute("ContentStatus", "Stub")

	return {
		RegionId = regionId,
		MainSpawn = mainSpawn,
		Size = size,
	}
end

return StubMap
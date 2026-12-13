--[[
	StubMap — визуальная заглушка региона, который ещё не собран в финальном качестве.

	Заглушка даёт: площадку с названием региона и его темой, спавн, станцию
	перехода обратно в лобби, рождественскую рамку (ёлки, сугробы, свет)
	и атрибут ContentStatus = "Stub" для всех систем.
	Производства и экономики здесь нет.
]]

local MapKit = require(script.Parent.MapKit)
local MapStructures = require(script.Parent.MapStructures)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)

local StubMap = {}

local P = MapKit.Palette

StubMap.Size = { x = 220, z = 220 }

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
		Color = (palette.base or P.marble):Lerp(P.marble, 0.45),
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
		MapKit.fir(decorations, regionId, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), index, 0.85)
	end

	-- Строительные леса: честно показывают, что регион в разработке.
	local buildings = MapKit.folderOnce(mapRoot, "Buildings")
	for index = 1, 4 do
		local angle = ((index - 1) / 4) * math.pi * 2 + math.rad(30)
		local radius = math.min(size.x, size.z) * 0.24
		local position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)

		-- Каркас лесов: стойки по углам и три настила. Раньше здесь был
		-- сплошной полупрозрачный блок 14×22×14, похожий на стеклянную коробку.
		local scaffold = MapKit.model(buildings, "Scaffold" .. index, { RegionId = regionId, Kind = "Scaffold" })
		MapKit.tag(scaffold, { MapKit.Tags.Building })
		for _, corner in ipairs({ Vector3.new(-6.5, 0, -6.5), Vector3.new(6.5, 0, -6.5), Vector3.new(-6.5, 0, 6.5), Vector3.new(6.5, 0, 6.5) }) do
			MapKit.part(scaffold, {
				Name = "ScaffoldPost",
				Size = Vector3.new(1, 22, 1),
				CFrame = CFrame.new(position + corner + Vector3.new(0, 11, 0)),
				Material = Enum.Material.Wood,
				Color = P.woodOld,
			})
		end
		for level = 1, 3 do
			MapKit.part(scaffold, {
				Name = "ScaffoldDeck",
				Size = Vector3.new(14, 0.6, 14),
				CFrame = CFrame.new(position + Vector3.new(0, level * 7.2, 0)),
				Material = Enum.Material.WoodPlanks,
				Color = P.wood,
			})
		end

		MapKit.part(buildings, {
			Name = "ScaffoldCap" .. index,
			Size = Vector3.new(16, 1.4, 16),
			CFrame = CFrame.new(position + Vector3.new(0, 22.6, 0)),
			Material = Enum.Material.Snow,
			Color = P.snow,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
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
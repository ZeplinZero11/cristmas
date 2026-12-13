--[[
	MapKit — примитивы сборки карт: части, свет, таблички, ёлки, дома,
	сугробы, гирлянды. Используется LobbyMap, OldSnowfallMap и StubMap.

	Правила:
	  - всё статичное anchored;
	  - декор помечается тегами CollectionService и атрибутами;
	  - частиц минимум (по MaxParticles из RegionConfig);
	  - материалы дешёвые: Snow, Wood, WoodPlanks, SmoothPlastic, Neon.
]]

local CollectionService = game:GetService("CollectionService")

local MapKit = {}

-- Шрифт надписей в мире: с кириллицей (в FredokaOne её нет).
MapKit.Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

MapKit.Palette = {
	snow = Color3.fromRGB(246, 249, 255),
	snowShade = Color3.fromRGB(214, 226, 242),
	ice = Color3.fromRGB(168, 220, 232),
	iceDeep = Color3.fromRGB(96, 154, 178),
	wood = Color3.fromRGB(112, 76, 48),
	woodDark = Color3.fromRGB(74, 44, 29),
	woodOld = Color3.fromRGB(96, 78, 62),
	stone = Color3.fromRGB(148, 146, 152),
	marble = Color3.fromRGB(238, 234, 226),
	gold = Color3.fromRGB(212, 175, 55),
	goldDeep = Color3.fromRGB(150, 116, 32),
	ruby = Color3.fromRGB(163, 22, 33),
	fir = Color3.fromRGB(24, 62, 50),
	firDeep = Color3.fromRGB(14, 38, 31),
	cream = Color3.fromRGB(245, 233, 211),
	warm = Color3.fromRGB(255, 214, 128),
	brass = Color3.fromRGB(186, 148, 74),
}

MapKit.Tags = {
	MapRoot = "WorldMap",
	Building = "WorldBuilding",
	Decoration = "WorldDecoration",
	SpawnPoint = "RegionSpawn",
	TravelStation = "TravelStation",
	QuestBoard = "QuestBoard",
	ProductionArea = "ProductionArea",
	StorageArea = "StorageArea",
	CustomerArea = "CustomerArea",
	MarketArea = "MarketArea",
	DecorationArea = "DecorationArea",
	ExpansionArea = "ExpansionArea",
	TutorialArea = "TutorialArea",
	StoryNPC = "StoryNPC",
	GlobalEventArea = "GlobalEventArea",
	NPCPoint = "WorldNPCPoint",
	CustomerPoint = "WorldCustomerPoint",
	CameraMarker = "WorldCameraMarker",
}

function MapKit.tag(instance, tags)
	for _, tagName in ipairs(tags or {}) do
		CollectionService:AddTag(instance, tagName)
	end
	return instance
end

function MapKit.part(parent, props, tags)
	local instance = Instance.new("Part")
	instance.Anchored = true
	instance.Material = Enum.Material.Snow
	instance.Color = MapKit.Palette.snow
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props or {}) do
		instance[key] = value
	end
	instance.Parent = parent
	return MapKit.tag(instance, tags)
end

function MapKit.model(parent, name, attributes)
	local model = Instance.new("Model")
	model.Name = name
	if type(attributes) == "table" then
		for key, value in pairs(attributes) do
			model:SetAttribute(key, value)
		end
	end
	model.Parent = parent
	return model
end

-- Папка с очисткой содержимого: повторная сборка карты не плодит дубли.
-- Используется ОДИН раз на контейнер, в самом начале сборки.
function MapKit.folder(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		existing:ClearAllChildren()
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

-- Папка без очистки: чтобы несколько билдеров могли добавлять в один контейнер.
function MapKit.folderOnce(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

function MapKit.light(parent, color, range, brightness)
	local pointLight = Instance.new("PointLight")
	pointLight.Color = color or MapKit.Palette.warm
	pointLight.Range = range or 24
	pointLight.Brightness = brightness or 1.4
	pointLight.Shadows = false
	pointLight.Parent = parent
	return pointLight
end

function MapKit.billboard(parent, text, color, studsOffset)
	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = false
	gui.Size = UDim2.fromScale(14, 4)
	gui.StudsOffset = studsOffset or Vector3.new(0, 4, 0)
	gui.MaxDistance = 150
	gui.LightInfluence = 0
	gui.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = MapKit.Font
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = color or MapKit.Palette.cream
	label.TextStrokeTransparency = 0.35
	label.Text = text or ""
	label.Parent = gui

	return gui, label
end

function MapKit.surfaceLabel(parent, face, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(600, 200)
	gui.LightInfluence = 0
	gui.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = MapKit.Font
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = color or MapKit.Palette.cream
	label.Text = text or ""
	label.Parent = gui

	return gui, label
end

-- Спавн: SpawnLocation вровень с полом + тонкий светящийся круг поверх.
-- position — точка на уровне земли (Y = верх пола). Платформа поднимается
-- над полом всего на 0.6, поэтому на неё заходят без прыжка, а персонаж
-- не появляется внутри других коллайдеров.
function MapKit.spawnPoint(parent, name, position, regionId, isMain)
	local SPAWN_HEIGHT = 0.6

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = name .. "_Spawn"
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(18, SPAWN_HEIGHT, 18)
	spawnLocation.CFrame = CFrame.new(position + Vector3.new(0, SPAWN_HEIGHT / 2, 0))
	spawnLocation.Material = Enum.Material.Marble
	spawnLocation.Color = isMain and MapKit.Palette.cream or MapKit.Palette.snowShade
	spawnLocation.TopSurface = Enum.SurfaceType.Smooth
	spawnLocation.BottomSurface = Enum.SurfaceType.Smooth
	spawnLocation.CanCollide = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Enabled = isMain
	spawnLocation.Parent = parent
	spawnLocation:SetAttribute("RegionId", regionId)
	spawnLocation:SetAttribute("SpawnName", name)
	MapKit.tag(spawnLocation, { MapKit.Tags.SpawnPoint })

	-- Декоративный круг: лежит на платформе, не коллайдит и не ловит лучи.
	local pad = MapKit.part(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 16, 16),
		CFrame = CFrame.new(position + Vector3.new(0, SPAWN_HEIGHT + 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.SmoothPlastic,
		Color = isMain and MapKit.Palette.gold or MapKit.Palette.ice,
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, { MapKit.Tags.SpawnPoint })
	pad:SetAttribute("RegionId", regionId)
	pad:SetAttribute("SpawnName", name)
	pad:SetAttribute("InteractionType", "Spawn")
	pad:SetAttribute("IsActive", true)
	pad:SetAttribute("DisplayName", "Зона появления")
	MapKit.light(pad, MapKit.Palette.warm, 16, 0.5)

	return spawnLocation, pad
end

-- Окружение ----------------------------------------------------------

-- Ёлка из ярусов-цилиндров. Дешёвая, но читаемая: ствол + 3 яруса + гирлянда.
function MapKit.fir(parent, regionId, position, index, scale)
	scale = scale or 1
	local random = Random.new(index * 53 + 11)
	local trunkHeight = random:NextNumber(4, 7) * scale
	local model = MapKit.model(parent, "Fir" .. index, { RegionId = regionId, Kind = "Fir" })
	MapKit.tag(model, { MapKit.Tags.Decoration })

	MapKit.part(model, {
		Name = "Trunk",
		Size = Vector3.new(3 * scale, trunkHeight, 3 * scale),
		CFrame = CFrame.new(position + Vector3.new(0, trunkHeight / 2, 0)),
		Material = Enum.Material.Wood,
		Color = MapKit.Palette.woodOld,
	})

	local top = trunkHeight
	for tier = 1, 3 do
		local tierHeight = (12 - tier * 2) * scale
		local tierWidth = (16 - tier * 3) * scale
		local tierCenter = top + tierHeight * 0.45
		MapKit.part(model, {
			Name = "Tier" .. tier,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(tierHeight, tierWidth, tierWidth),
			CFrame = CFrame.new(position + Vector3.new(0, tierCenter, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Grass,
			Color = tier % 2 == 0 and MapKit.Palette.fir or MapKit.Palette.firDeep,
			CanCollide = false,
		})
		top = tierCenter + tierHeight * 0.35
	end

	-- Гирлянда: маленькие неоновые шарики по спирали.
	for bulbIndex = 1, 5 do
		local angle = (bulbIndex / 5) * math.pi * 2
		-- Верхние лампочки висят на втором ярусе, он уже первого:
		-- с прежним радиусом 6 они болтались в воздухе рядом с ёлкой.
		local radius = (bulbIndex * 2.4 < 8) and 6 * scale or 4.7 * scale
		MapKit.part(model, {
			Name = "FirLight",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.2, 1.2, 1.2) * scale,
			CFrame = CFrame.new(position + Vector3.new(math.cos(angle) * radius, trunkHeight + bulbIndex * 2.4 * scale, math.sin(angle) * radius)),
			Material = Enum.Material.Neon,
			Color = bulbIndex % 2 == 0 and MapKit.Palette.warm or MapKit.Palette.gold,
			CanCollide = false,
		})
	end

	MapKit.part(model, {
		Name = "Star",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.4, 2.4, 2.4) * scale,
		CFrame = CFrame.new(position + Vector3.new(0, top + 1.5 * scale, 0)),
		Material = Enum.Material.Neon,
		Color = MapKit.Palette.gold,
		CanCollide = false,
	})

	return model
end

-- Сугроб: полусфера + снежный нанос. CanCollide = false, чтобы не мешать ходьбе.
function MapKit.snowDrift(parent, position, size, seed)
	local random = Random.new((seed or 1) * 37 + 5)
	MapKit.part(parent, {
		Name = "SnowDrift",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size * 0.35, size * random:NextNumber(0.7, 1.2)),
		CFrame = CFrame.new(position + Vector3.new(0, size * 0.06, 0)),
		Material = Enum.Material.Snow,
		Color = MapKit.Palette.snowShade,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
end

-- Ледяная лужа: тёмное пятно, чтобы дорога не была плоской.
function MapKit.icePuddle(parent, position, size, seed)
	local random = Random.new((seed or 1) * 19 + 3)
	-- Лужа ложится на ту поверхность, что под ней (снег или утоптанная улица),
	-- а не на фиксированную высоту 0.45: на голом снегу она висела в воздухе.
	local surfaceY = position.Y
	local hit = workspace:Raycast(position + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0))
	if hit then
		surfaceY = hit.Position.Y
	end
	MapKit.part(parent, {
		Name = "IcePuddle",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, size, size * random:NextNumber(0.6, 1)),
		CFrame = CFrame.new(position.X, surfaceY + 0.06, position.Z) * CFrame.Angles(0, random:NextNumber(0, math.pi), math.rad(90)),
		Material = Enum.Material.Ice,
		Color = MapKit.Palette.iceDeep,
		Transparency = 0.35,
		CanCollide = false,
	}, { MapKit.Tags.Decoration })
end

-- Следы саней: две светлые полосы на снегу.
function MapKit.sledTracks(parent, from, to, seed)
	local direction = (to - from)
	local length = direction.Magnitude
	if length < 1 then
		return
	end
	local midpoint = from + direction * 0.5
	local right = direction.Unit:Cross(Vector3.new(0, 1, 0)).Unit
	for offsetIndex = -1, 1, 2 do
		MapKit.part(parent, {
			Name = "SledTrack",
			Size = Vector3.new(0.8, 0.16, length),
			CFrame = CFrame.lookAt(midpoint + right * (offsetIndex * 2.6), to),
			Material = Enum.Material.Snow,
			Color = MapKit.Palette.snowShade,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end
end

return MapKit

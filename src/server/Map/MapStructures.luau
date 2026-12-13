--[[
	MapStructures — функциональные постройки регионов: дома, палатки,
	станции перехода, доски заданий, печь, склад, заборы, витрины.

	Каждая постройка возвращает Model с атрибутами:
		RegionId, ZoneId, InteractionType, RequiredRank, IsActive, DisplayName
	и тегом CollectionService. Скрипты ищут объекты по тегам и атрибутам,
	а не по именам в Workspace.
]]

local MapKit = require(script.Parent.MapKit)
local FairytaleKit = require(script.Parent.FairytaleKit)

local MapStructures = {}

local P = MapKit.Palette

-- Общий проход по атрибутам зоны.
local function applyZoneAttributes(model, regionId, zone)
	model:SetAttribute("RegionId", regionId)
	model:SetAttribute("ZoneId", zone.name)
	model:SetAttribute("DisplayName", zone.label or zone.name)
	model:SetAttribute("InteractionType", zone.tag or "Decor")
	model:SetAttribute("RequiredRank", zone.requiredRank or 1)
	model:SetAttribute("IsActive", true)
	return model
end

-- Деревянный дом «небогатого квартала».
-- Неидеальность: перекос крыши, разные окна, заплатка на стене.
function MapStructures.woodenHouse(parent, regionId, position, index, options)
	options = options or {}
	local random = Random.new(index * 97 + 13)
	local width = options.width or random:NextNumber(16, 24)
	local depth = options.depth or random:NextNumber(12, 18)
	local height = options.height or random:NextNumber(14, 24)
	local baseColor = options.color or P.woodOld
	local litWindows = options.litWindows or 3

	local model = MapKit.model(parent, "House" .. index, { RegionId = regionId, Kind = "House" })
	MapKit.tag(model, { MapKit.Tags.Building, MapKit.Tags.Decoration })

	local tilt = random:NextNumber(-1.5, 1.5)
	-- Все детали фасада ставятся в системе координат повёрнутого корпуса:
	-- раньше окна, дверь и гирлянда не учитывали поворот и висели у стены.
	-- options.yaw разворачивает дом фасадом (дверью, +Z) к нужной стороне.
	local frame = CFrame.new(position) * CFrame.Angles(0, math.rad(tilt) + (options.yaw or 0), 0)

	MapKit.part(model, {
		Name = "Body",
		Size = Vector3.new(width, height, depth),
		CFrame = frame * CFrame.new(0, height / 2, 0),
		Material = Enum.Material.WoodPlanks,
		Color = baseColor,
	})

	MapKit.part(model, {
		Name = "Foundation",
		Size = Vector3.new(width + 2, 3, depth + 2),
		CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0)),
		Material = Enum.Material.Sandstone,
		Color = P.stone,
	})

	-- Заплатка: серая деревянная доска, чуть светлее стены.
	MapKit.part(model, {
		Name = "Patch",
		Size = Vector3.new(width * 0.4, height * 0.28, 0.6),
		CFrame = frame * CFrame.new(width * 0.12, height * 0.6, depth / 2 + 0.2),
		Material = Enum.Material.Wood,
		Color = baseColor:Lerp(Color3.new(1, 1, 1), 0.18),
		CanCollide = false,
	})

	-- Снежная шапка с небольшим перекосом: крыша «не идеальна».
	MapKit.part(model, {
		Name = "RoofSnow",
		Size = Vector3.new(width + 3, 2, depth + 3),
		CFrame = frame * CFrame.new(0, height + 1, 0) * CFrame.Angles(math.rad(random:NextNumber(-2, 2)), 0, math.rad(random:NextNumber(-2, 2))),
		Material = Enum.Material.Snow,
		Color = P.snow,
		CanCollide = false,
	})

	-- Окна: часть горит тёплым светом, часть тёмная.
	for windowIndex = 1, 3 do
		local isLit = windowIndex <= litWindows
		local window = MapKit.part(model, {
			Name = "Window" .. windowIndex,
			Size = Vector3.new(3.2, 4, 0.5),
			CFrame = frame * CFrame.new(-width * 0.28 + (windowIndex - 1) * width * 0.28, height * 0.55, depth / 2 + 0.2),
			Material = isLit and Enum.Material.Neon or Enum.Material.Glass,
			Color = isLit and P.warm or Color3.fromRGB(70, 84, 104),
			Transparency = isLit and 0.1 or 0.45,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
		if isLit then
			MapKit.light(window, P.warm, 12, 0.6)
		end
	end

	-- Дверь и венок.
	MapKit.part(model, {
		Name = "Door",
		Size = Vector3.new(5, 9, 0.6),
		CFrame = frame * CFrame.new(0, 4.5, depth / 2 + 0.25),
		Material = Enum.Material.Wood,
		Color = P.woodDark,
		CanCollide = false,
	})

	-- Венок с бантом из набора (или простой зелёный диск без ассетов)
	-- и кованый фонарик у двери.
	local wreath = FairytaleKit.Place("Wreath", model,
		frame * CFrame.new(0, 6.4, depth / 2 + 0.7) * CFrame.Angles(0, math.pi, 0), { scale = 0.6 })
	if wreath then
		FairytaleKit.Lamp(model, (frame * CFrame.new(4, 0, depth / 2 + 2.2)).Position, {
			scale = 0.55,
			rotation = CFrame.Angles(0, math.rad(tilt) + (options.yaw or 0), 0),
			range = 14,
		})
	else
		MapKit.part(model, {
			Name = "Wreath",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, 3.4, 3.4),
			CFrame = frame * CFrame.new(0, 8.6, depth / 2 + 0.8) * CFrame.Angles(0, math.rad(90), 0),
			Material = Enum.Material.Grass,
			Color = P.fir,
			CanCollide = false,
		})
	end

	-- Провисшая гирлянда над входом: 6 лампочек с разной высотой.
	for bulbIndex = 1, 6 do
		local t = (bulbIndex - 1) / 5
		local sag = math.sin(t * math.pi) * 1.2
		MapKit.part(model, {
			Name = "Garland",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.9, 0.9, 0.9),
			CFrame = frame * CFrame.new(-width / 2 + t * width, height + 1.6 - sag, depth / 2 + 0.5),
			Material = Enum.Material.Neon,
			Color = bulbIndex % 2 == 0 and P.ruby or P.gold,
			CanCollide = false,
		})
	end

	-- Труба с дымом (только у части домов: партиклы дорогие).
	if index % 2 == 1 then
		local chimney = MapKit.part(model, {
			Name = "Chimney",
			Size = Vector3.new(2.6, 7, 2.6),
			CFrame = frame * CFrame.new(width * 0.3, height + 4, -depth * 0.22),
			Material = Enum.Material.Brick,
			Color = P.woodDark,
		})
		chimney:SetAttribute("Chimney", true)
		if options.smoke ~= false then
			local smoke = Instance.new("ParticleEmitter")
			smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
			smoke.Rate = 2.5
			smoke.Lifetime = NumberRange.new(2.5, 4)
			smoke.Speed = NumberRange.new(1.1, 2)
			smoke.SpreadAngle = Vector2.new(9, 9)
			smoke.Size = NumberSequence.new(1.4, 3)
			smoke.Transparency = NumberSequence.new(0.7, 1)
			smoke.Color = ColorSequence.new(Color3.fromRGB(226, 232, 242))
			smoke.Parent = chimney
		end
	end

	return model
end

-- Дешёвая торговая палатка: каркас, полосатый навес, прилавок.
function MapStructures.tent(parent, regionId, position, index, zone)
	local model = MapKit.model(parent, "Tent" .. index, { RegionId = regionId, Kind = "Tent" })
	MapKit.tag(model, { MapKit.Tags.MarketArea, MapKit.Tags.Building })
	applyZoneAttributes(model, regionId, zone or { name = "SmallMarket", label = "Палатка", tag = "MarketArea" })

	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(model, {
			Name = "Pole",
			Size = Vector3.new(0.8, 12, 0.8),
			CFrame = CFrame.new(position + Vector3.new(side * 7, 6, -6)),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		})
		MapKit.part(model, {
			Name = "Pole",
			Size = Vector3.new(0.8, 9, 0.8),
			CFrame = CFrame.new(position + Vector3.new(side * 7, 4.5, 6)),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		})
	end

	-- Навес с наклоном: задняя сторона (стойки 12) выше передней (стойки 9).
	-- Прежний угол -9° наклонял его наоборот: передние стойки не доставали
	-- до навеса, а задние протыкали его насквозь.
	MapKit.part(model, {
		Name = "Awning",
		Size = Vector3.new(16, 0.5, 14),
		CFrame = CFrame.new(position + Vector3.new(0, 10.75, 0)) * CFrame.Angles(math.atan(3 / 14), 0, 0),
		Material = Enum.Material.Fabric,
		Color = P.ruby,
	})

	-- Полосатая кайма.
	for stripeIndex = 1, 4 do
		MapKit.part(model, {
			Name = "Stripe",
			Size = Vector3.new(3.2, 0.7, 0.7),
			CFrame = CFrame.new(position + Vector3.new(-6 + (stripeIndex - 1) * 4, 8.75, 6.85)),
			Material = Enum.Material.Fabric,
			Color = P.cream,
			CanCollide = false,
		})
	end

	-- Прилавок.
	MapKit.part(model, {
		Name = "Counter",
		Size = Vector3.new(14, 3.2, 3),
		CFrame = CFrame.new(position + Vector3.new(0, 1.6, 5)),
		Material = Enum.Material.WoodPlanks,
		Color = P.wood,
	})

	-- Фонарь на столбе.
	local lantern = MapKit.part(model, {
		Name = "Lantern",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(position + Vector3.new(7, 11.4, -6)),
		Material = Enum.Material.Neon,
		Color = P.warm,
		CanCollide = false,
	})
	MapKit.light(lantern, P.warm, 16, 0.9)

	MapKit.billboard(model, (zone and zone.label) or "Палатка", P.cream, Vector3.new(0, 14, 0))

	return model
end

-- Станция перехода: тип зависит от региона (сани, арка, вокзал, терминал).
-- Все данные доступа — атрибуты. Направления добавляет сервер из RegionConfig.
function MapStructures.travelStation(parent, regionId, position, stationName, stationType, definition, facing)
	local model = MapKit.model(parent, stationName or "TravelStation", {
		RegionId = regionId,
		ZoneId = "TravelStation",
		InteractionType = "TravelStation",
		DisplayName = (definition and definition.DisplayName) or "Станция перехода",
		RequiredRank = 1,
		IsActive = true,
		StationType = stationType or "SleighStation",
	})
	MapKit.tag(model, { MapKit.Tags.TravelStation })

	local accent = (definition and definition.Palette and definition.Palette.accent) or P.gold

	-- Станция смотрит «лицом» (-Z локально) к центру карты или в заданную сторону,
	-- поэтому все детали задаются в локальных координатах станции.
	local lookTarget
	if typeof(facing) == "Vector3" then
		lookTarget = position + Vector3.new(facing.X, 0, facing.Z)
	else
		lookTarget = Vector3.new(0, position.Y, 0)
	end
	if (lookTarget - position).Magnitude < 0.1 then
		lookTarget = position + Vector3.new(0, 0, -1)
	end
	local base = CFrame.lookAt(position, Vector3.new(lookTarget.X, position.Y, lookTarget.Z))
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end

	-- Подиум станции: невысокая ступень, на которую игрок заходит без прыжка.
	local PLATFORM_HEIGHT = 1
	local PLATFORM_RADIUS = 16
	local top = PLATFORM_HEIGHT
	MapKit.part(model, {
		Name = "Platform",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(PLATFORM_HEIGHT, PLATFORM_RADIUS * 2, PLATFORM_RADIUS * 2),
		CFrame = at(0, PLATFORM_HEIGHT / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Marble,
		Color = P.marble,
	})

	-- Полотно портала стоит в задней части подиума, между опорами.
	local fieldZ = 5
	local fieldBottom = top + 0.1
	local fieldHeight = 14
	local fieldWidth = 16
	local labelHeight = 24

	-- Золотой обод подиума.
	MapKit.part(model, {
		Name = "PlatformRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, PLATFORM_RADIUS * 2 + 1.2, PLATFORM_RADIUS * 2 + 1.2),
		CFrame = at(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Metal,
		Color = P.gold,
	})

	local kitStation = (stationType == "IceArch" or stationType == "SleighStation") and FairytaleKit.IsAvailable()

	if kitStation then
		-- Сказочная станция из Blender: арка с колоннами, резные сани, фонари.
		local isIce = stationType == "IceArch"
		FairytaleKit.Place("Arch", model, at(0, top, fieldZ), {
			collide = true,
			looks = isIce and FairytaleKit.Themes.Ice or nil,
			name = isIce and "IceArch" or "StationArch",
		})
		FairytaleKit.Place("Sleigh", model, at(0, top, -7.5), {
			looks = isIce and {
				Gold = FairytaleKit.Themes.Silver.Gold,
				Ruby = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(46, 92, 168) },
				Velvet = { material = Enum.Material.Fabric, color = Color3.fromRGB(226, 236, 250) },
			} or nil,
		})
		-- Простой невидимый корпус саней для столкновений.
		MapKit.part(model, {
			Name = "SleighCollider",
			Size = Vector3.new(7.4, 4.5, 13),
			CFrame = at(0, top + 2.25, -8),
			Transparency = 1,
			Material = Enum.Material.SmoothPlastic,
		})
		for _, side in ipairs({ -1, 1 }) do
			FairytaleKit.Lamp(model, at(side * 13, top, -5).Position, {
				scale = 0.8,
				color = accent,
				range = 16,
			})
		end
		local bell = MapKit.part(model, {
			Name = "Bell",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, 2.6, 2.2),
			CFrame = at(0, top + 24, fieldZ - 0.4),
			Material = Enum.Material.Metal,
			Color = accent,
			CanCollide = false,
		})
		bell:SetAttribute("Bell", true)
		MapKit.light(bell, accent, 20, 1.1)
		fieldHeight = 17.8
		fieldWidth = 19.4
		labelHeight = 38
	elseif stationType == "IceArch" then
		-- Ледяная арка: две ледяные стойки и перекладина.
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(model, {
				Name = "IceColumn",
				Size = Vector3.new(4, 22, 4),
				CFrame = at(side * 10, top + 11, fieldZ),
				Material = Enum.Material.Ice,
				Color = P.ice,
				Transparency = 0.15,
			})
		end
		MapKit.part(model, {
			Name = "IceBeam",
			Size = Vector3.new(24, 3, 4),
			CFrame = at(0, top + 23.5, fieldZ),
			Material = Enum.Material.Ice,
			Color = P.ice,
			Transparency = 0.15,
		})
		fieldHeight = 21.6
	elseif stationType == "RailTerminal" then
		-- Вокзал подарочных поездов: навес, рельсы, семафор.
		MapKit.part(model, {
			Name = "Canopy",
			Size = Vector3.new(30, 1, 18),
			CFrame = at(0, top + 16.5, 0),
			Material = Enum.Material.Metal,
			Color = P.brass,
		})
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(model, {
				Name = "CanopyPost",
				Size = Vector3.new(1, 16, 1),
				CFrame = at(side * 14, top + 8, 8),
				Material = Enum.Material.Metal,
				Color = P.woodDark,
			})
			MapKit.part(model, {
				Name = "RailTrack",
				Size = Vector3.new(24, 0.3, 1),
				CFrame = at(0, top + 0.15, -6 + side * 3),
				Material = Enum.Material.Metal,
				Color = Color3.fromRGB(58, 58, 66),
				CanCollide = false,
			})
		end
		MapKit.part(model, {
			Name = "Signal",
			Size = Vector3.new(1, 14, 1),
			CFrame = at(-11, top + 7, -10),
			Material = Enum.Material.Metal,
			Color = P.woodDark,
		})
		local signalLamp = MapKit.part(model, {
			Name = "SignalLamp",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.8, 1.8, 1.8),
			CFrame = at(-11, top + 14.9, -10),
			Material = Enum.Material.Neon,
			Color = P.ruby,
			CanCollide = false,
		})
		MapKit.light(signalLamp, P.ruby, 12, 0.8)
	else
		-- Станция северных саней: сани перед аркой, дуга с колокольчиком над порталом.
		MapKit.part(model, {
			Name = "SleighBody",
			Size = Vector3.new(9, 3, 11),
			CFrame = at(0, top + 1 + 1.5, -7.5),
			Material = Enum.Material.WoodPlanks,
			Color = P.ruby,
		})
		MapKit.part(model, {
			Name = "SleighBack",
			Size = Vector3.new(9, 6, 1.2),
			CFrame = at(0, top + 1 + 3, -1.4),
			Material = Enum.Material.WoodPlanks,
			Color = P.ruby,
		})
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(model, {
				Name = "Runner",
				Size = Vector3.new(0.8, 1, 13),
				CFrame = at(side * 3.6, top + 0.5, -7.3),
				Material = Enum.Material.Metal,
				Color = P.brass,
			})
		end
		-- Дуга с колокольчиком.
		for _, side in ipairs({ -1, 1 }) do
			MapKit.part(model, {
				Name = "ArchPost",
				Size = Vector3.new(1, 16, 1),
				CFrame = at(side * 9, top + 8, fieldZ),
				Material = Enum.Material.Wood,
				Color = P.woodDark,
			})
		end
		MapKit.part(model, {
			Name = "ArchBeam",
			Size = Vector3.new(19, 1.4, 1.4),
			CFrame = at(0, top + 16.7, fieldZ),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		})
		local bell = MapKit.part(model, {
			Name = "Bell",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, 2.6, 2.2),
			CFrame = at(0, top + 14.7, fieldZ - 1.6),
			Material = Enum.Material.Metal,
			Color = accent,
			CanCollide = false,
		})
		bell:SetAttribute("Bell", true)
		MapKit.light(bell, accent, 20, 1.1)
		fieldHeight = 15.4
	end

	-- Полотно портала: светящийся прямоугольник, статус меняет сервер.
	local field = MapKit.part(model, {
		Name = "PortalField",
		Size = Vector3.new(fieldWidth, fieldHeight, 0.6),
		CFrame = at(0, fieldBottom + fieldHeight / 2, fieldZ),
		Material = Enum.Material.ForceField,
		Color = accent,
		Transparency = 0.4,
		CanCollide = false,
	})
	field:SetAttribute("PortalField", true)

	-- Подсказка у переднего края подиума (со стороны зала): сани стоят
	-- перед порталом, поэтому к самому полотну спереди не подойти.
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "TravelPromptPoint"
	promptPoint.Parent = field
	promptPoint.WorldPosition = at(0, top + 3, -(PLATFORM_RADIUS - 2)).Position

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TravelPrompt"
	prompt.ActionText = "Выбрать направление"
	prompt.ObjectText = (definition and definition.DisplayName) or "Станция саней"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TravelStation", true)
	prompt.Parent = promptPoint

	local snow = Instance.new("ParticleEmitter")
	snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snow.Rate = 10
	snow.Lifetime = NumberRange.new(1.2, 2.2)
	snow.Speed = NumberRange.new(0.6, 1.6)
	snow.SpreadAngle = Vector2.new(24, 24)
	snow.Size = NumberSequence.new(0.8, 0)
	snow.Transparency = NumberSequence.new(0.25, 1)
	snow.Color = ColorSequence.new(accent)
	snow.LightEmission = 0.8
	snow.Parent = field
	MapKit.light(field, accent, 26, 1.3)

	MapKit.billboard(model, (definition and definition.DisplayName) or "Станция перехода", P.cream, Vector3.new(0, labelHeight, 0))

	return model
end

-- Доска заданий: щит с бумагами на столбах.
function MapStructures.questBoard(parent, regionId, position, zone)
	local model = MapKit.model(parent, "QuestBoard", { RegionId = regionId, Kind = "QuestBoard" })
	MapKit.tag(model, { MapKit.Tags.QuestBoard })
	applyZoneAttributes(model, regionId, zone or { name = "QuestBoard", label = "Доска заданий", tag = "QuestBoard" })

	for _, side in ipairs({ -1, 1 }) do
		MapKit.part(model, {
			Name = "Post",
			Size = Vector3.new(0.8, 12, 0.8),
			CFrame = CFrame.new(position + Vector3.new(side * 7, 6, 0)),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		})
	end

	MapKit.part(model, {
		Name = "Board",
		Size = Vector3.new(16, 9, 0.7),
		CFrame = CFrame.new(position + Vector3.new(0, 8, 0)),
		Material = Enum.Material.WoodPlanks,
		Color = P.wood,
	})

	-- Бумаги на доске.
	local random = Random.new(41)
	for paperIndex = 1, 4 do
		MapKit.part(model, {
			Name = "Paper",
			Size = Vector3.new(3, 3.6, 0.2),
			CFrame = CFrame.new(position + Vector3.new(-5.4 + (paperIndex - 1) * 3.6, 8 + random:NextNumber(-0.6, 0.6), 0.5))
				* CFrame.Angles(0, 0, math.rad(random:NextNumber(-6, 6))),
			Material = Enum.Material.SmoothPlastic,
			Color = P.cream,
			CanCollide = false,
		})
	end

	MapKit.billboard(model, "Доска заданий", P.cream, Vector3.new(0, 14, 0))

	return model
end

-- Печь с паром: место первой готовки.
function MapStructures.stove(parent, regionId, position, zone)
	local model = MapKit.model(parent, "Stove", { RegionId = regionId, Kind = "Production" })
	MapKit.tag(model, { MapKit.Tags.ProductionArea })
	applyZoneAttributes(model, regionId, zone or { name = "ProductionCorner", label = "Печь", tag = "ProductionArea" })

	MapKit.part(model, {
		Name = "Base",
		Size = Vector3.new(10, 6, 8),
		CFrame = CFrame.new(position + Vector3.new(0, 3, 0)),
		Material = Enum.Material.Brick,
		Color = Color3.fromRGB(104, 92, 88),
	})

	MapKit.part(model, {
		Name = "Pipe",
		Size = Vector3.new(2.4, 10, 2.4),
		CFrame = CFrame.new(position + Vector3.new(2.6, 11, -1.6)),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(72, 70, 76),
	})

	local fire = MapKit.part(model, {
		Name = "Fire",
		Size = Vector3.new(6, 2.4, 0.6),
		CFrame = CFrame.new(position + Vector3.new(0, 2.2, 4.1)),
		Material = Enum.Material.Neon,
		Color = P.warm,
		CanCollide = false,
	})
	MapKit.light(fire, P.warm, 16, 1.2)

	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Rate = 5
	steam.Lifetime = NumberRange.new(1.6, 2.8)
	steam.Speed = NumberRange.new(1.2, 2.4)
	steam.SpreadAngle = Vector2.new(12, 12)
	steam.Size = NumberSequence.new(1, 2.4)
	steam.Transparency = NumberSequence.new(0.6, 1)
	steam.Color = ColorSequence.new(Color3.fromRGB(240, 244, 252))
	steam.Parent = fire

	MapKit.billboard(model, "Печь", P.cream, Vector3.new(0, 9, 0))

	return model
end

-- Склад: деревянный сарай с ящиками.
function MapStructures.warehouse(parent, regionId, position, zone)
	local model = MapKit.model(parent, "Warehouse", { RegionId = regionId, Kind = "Storage" })
	MapKit.tag(model, { MapKit.Tags.StorageArea })
	applyZoneAttributes(model, regionId, zone or { name = "StorageCorner", label = "Склад", tag = "StorageArea" })

	MapKit.part(model, {
		Name = "Body",
		Size = Vector3.new(18, 12, 14),
		CFrame = CFrame.new(position + Vector3.new(0, 6, 0)),
		Material = Enum.Material.WoodPlanks,
		Color = P.woodOld,
	})

	MapKit.part(model, {
		Name = "Roof",
		Size = Vector3.new(20, 1.6, 16),
		CFrame = CFrame.new(position + Vector3.new(0, 12.6, 0)),
		Material = Enum.Material.Snow,
		Color = P.snow,
		CanCollide = false,
	})

	MapKit.part(model, {
		Name = "Door",
		Size = Vector3.new(8, 9, 0.6),
		CFrame = CFrame.new(position + Vector3.new(0, 4.5, 7.2)),
		Material = Enum.Material.Wood,
		Color = P.woodDark,
		CanCollide = false,
	})

	-- Ящики у входа.
	local random = Random.new(59)
	for boxIndex = 1, 4 do
		MapKit.part(model, {
			Name = "Crate",
			Size = Vector3.new(3.2, 3.2, 3.2),
			CFrame = CFrame.new(position + Vector3.new(-8 + (boxIndex - 1) * 2.2, 1.6, 9 + random:NextNumber(0, 2)))
				* CFrame.Angles(0, math.rad(random:NextNumber(0, 30)), 0),
			Material = Enum.Material.WoodPlanks,
			Color = P.wood,
		})
	end

	MapKit.billboard(model, "Склад", P.cream, Vector3.new(0, 15, 0))

	return model
end

-- Забор из штакетника: дешёвый, но создаёт границу района.
function MapStructures.fence(parent, from, to, height)
	local direction = to - from
	local length = direction.Magnitude
	if length < 1 then
		return
	end
	local count = math.max(2, math.floor(length / 4))
	local boardHeight = height or 5

	for index = 0, count do
		local point = from + direction * (index / count)
		MapKit.part(parent, {
			Name = "FencePost",
			Size = Vector3.new(0.7, boardHeight, 0.7),
			CFrame = CFrame.new(point + Vector3.new(0, boardHeight / 2, 0)),
			Material = Enum.Material.Wood,
			Color = P.woodDark,
		}, { MapKit.Tags.Decoration })
	end

	-- Две перекладины по всей длине.
	for row = 1, 2 do
		MapKit.part(parent, {
			Name = "FenceRail",
			Size = Vector3.new(0.4, 0.9, length),
			CFrame = CFrame.lookAt(from + direction * 0.5 + Vector3.new(0, boardHeight * (0.3 + row * 0.3), 0), to),
			Material = Enum.Material.WoodPlanks,
			Color = P.woodOld,
			CanCollide = false,
		}, { MapKit.Tags.Decoration })
	end
end

-- Размеченная зона: тонкая площадка + столбик с табличкой.
function MapStructures.zonePad(parent, regionId, position, size, zone)
	local model = MapKit.model(parent, "Zone_" .. tostring(zone.name), { RegionId = regionId })
	MapKit.tag(model, { zone.tag or "WorldZone" })
	applyZoneAttributes(model, regionId, zone)

	MapKit.part(model, {
		Name = "Pad",
		Size = Vector3.new(size, 0.6, size),
		CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)),
		Material = Enum.Material.Snow,
		Color = P.cream,
		Transparency = 0.55,
		CanCollide = false,
	})

	local marker = MapKit.part(model, {
		Name = "Marker",
		Size = Vector3.new(0.8, 9, 0.8),
		CFrame = CFrame.new(position + Vector3.new(0, 5, 0)),
		Material = Enum.Material.Metal,
		Color = P.gold,
		CanCollide = false,
	})
	MapKit.billboard(marker, zone.label or zone.name, P.cream, Vector3.new(0, 6, 0))

	return model
end

return MapStructures

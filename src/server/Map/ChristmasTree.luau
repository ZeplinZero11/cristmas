--[[
	ChristmasTree — главная ёлка лобби.

	Модель (ствол, хвоя, снег, звезда) сделана в Blender
	(tools/blender/christmas_tree.py) и лежит в ServerStorage.Assets.ChristmasTree.
	Игрушки и гирлянду ставит этот модуль по точкам из ChristmasTreeLayout:
	точки найдены лучами к поверхности хвои, поэтому ничего не висит в воздухе.

	Функция ёлки — индикатор общего заказа сервера. Часть игрушек висит
	всегда, остальные появляются снизу вверх по мере прогресса события;
	на 100 % звезда разгорается и сыплет искры. Мигание гирлянды —
	на клиенте (GarlandAnimator), сервер только помечает лампочки тегом.
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local MapKit = require(script.Parent.MapKit)
local Layout = require(script.Parent.ChristmasTreeLayout)

local P = MapKit.Palette

local ChristmasTree = {}

ChristmasTree.BulbTag = "GarlandBulb"
ChristmasTree.Tag = "ChristmasTree"
-- Сколько игрушек висит всегда, даже в начале события: ёлка не должна быть голой.
ChristmasTree.BaseOrnamentShare = 0.4

local ORNAMENT_STYLES = {
	{ color = P.ruby, material = Enum.Material.SmoothPlastic, reflectance = 0.25 },
	{ color = P.gold, material = Enum.Material.Foil, reflectance = 0.1 },
	{ color = Color3.fromRGB(206, 214, 228), material = Enum.Material.Foil, reflectance = 0.15 },
	{ color = Color3.fromRGB(34, 70, 150), material = Enum.Material.SmoothPlastic, reflectance = 0.3 },
	{ color = Color3.fromRGB(120, 24, 76), material = Enum.Material.SmoothPlastic, reflectance = 0.25 },
	{ color = Color3.fromRGB(240, 196, 120), material = Enum.Material.Glass, reflectance = 0.2 },
}

-- Внешний вид частей модели: в FBX нет материалов, они задаются здесь.
local PART_LOOK = {
	Trunk = { material = Enum.Material.Wood, color = Color3.fromRGB(86, 58, 40), collide = true },
	Core = { material = Enum.Material.Grass, color = Color3.fromRGB(14, 40, 28) },
	Inner = { material = Enum.Material.Grass, color = Color3.fromRGB(24, 68, 44) },
	Tips = { material = Enum.Material.Grass, color = Color3.fromRGB(40, 98, 60) },
	Snow = { material = Enum.Material.Snow, color = P.snow },
	Star = { material = Enum.Material.Neon, color = P.gold },
}

local function lookFor(name)
	return PART_LOOK[name] or PART_LOOK[(name:gsub("%d+$", ""))]
end

local function dressModel(model)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local look = lookFor(part.Name)
			part.Anchored = true
			if look then
				part.Material = look.material
				part.Color = look.color
				part.CanCollide = look.collide == true
			else
				part.CanCollide = false
			end
			-- Хвоя не ловит лучи и касания: сквозь неё работают подсказки
			-- и камера не упирается в ветки.
			part.CanQuery = look ~= nil and look.collide == true
			part.CanTouch = false
		end
	end
end

-- Запасной вариант, если ассета нет (например, сборка без папки assets).
local function fallbackTree(parent, position, scale)
	local model = MapKit.fir(parent, "Lobby", position, 1, 2.6 * scale)
	model.Name = "ChristmasTree"
	return model, model:FindFirstChild("Star")
end

local function buildOrnaments(model, origin, scale)
	local folder = Instance.new("Folder")
	folder.Name = "Ornaments"
	folder.Parent = model

	for index, data in ipairs(Layout.Ornaments) do
		local style = ORNAMENT_STYLES[(index * 7) % #ORNAMENT_STYLES + 1]
		local radius = data.Radius * scale
		local center = origin + data.Position * scale
		local ball = MapKit.part(folder, {
			Name = "Ornament" .. index,
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * radius * 2,
			CFrame = CFrame.new(center),
			Material = style.material,
			Color = style.color,
			Reflectance = style.reflectance,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		ball:SetAttribute("OrnamentIndex", index)
		ball:SetAttribute("VisibleTransparency", style.material == Enum.Material.Glass and 0.15 or 0)
		-- Колпачок с петелькой: шар «подвешен», а не приклеен.
		MapKit.part(ball, {
			Name = "Cap",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(radius * 0.35, radius * 0.5, radius * 0.5),
			CFrame = CFrame.new(center + Vector3.new(0, radius * 0.95, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Metal,
			Color = P.goldDeep,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
end

local function buildGarland(model, origin, scale)
	local folder = Instance.new("Folder")
	folder.Name = "Garland"
	folder.Parent = model

	local previous = nil
	for index, position in ipairs(Layout.Bulbs) do
		local bulb = MapKit.part(folder, {
			Name = "Bulb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.75 * scale,
			CFrame = CFrame.new(origin + position * scale),
			Material = Enum.Material.Neon,
			Color = P.warm,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}, { ChristmasTree.BulbTag })
		bulb:SetAttribute("BulbIndex", index)

		local attachment = Instance.new("Attachment")
		attachment.Parent = bulb
		-- Провод между соседними лампочками, с небольшим провисанием.
		if previous then
			local wire = Instance.new("Beam")
			wire.Name = "Wire"
			wire.Attachment0 = previous
			wire.Attachment1 = attachment
			wire.Width0 = 0.12 * scale
			wire.Width1 = 0.12 * scale
			wire.CurveSize0 = -0.4
			wire.CurveSize1 = 0.4
			wire.Color = ColorSequence.new(Color3.fromRGB(30, 46, 30))
			wire.LightInfluence = 1
			wire.FaceCamera = true
			wire.Segments = 4
			wire.Parent = bulb
		end
		previous = attachment
	end
end

local function decorateStar(star)
	star.CanCollide = false
	star.CanQuery = false
	MapKit.light(star, P.gold, 60, 2.2)

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(P.warm)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(1.2, 0)
	sparkles.Lifetime = NumberRange.new(1.5, 2.5)
	sparkles.Speed = NumberRange.new(3, 7)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rate = 0
	sparkles.Parent = star
	return sparkles
end

function ChristmasTree.Build(parent, position, scale)
	scale = scale or 1
	local assets = ServerStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("ChristmasTree")
	if not template then
		local model = fallbackTree(parent, position, scale)
		return model
	end

	local model = template:Clone()
	model:SetAttribute("RegionId", "Lobby")
	model:SetAttribute("Kind", "ChristmasTree")
	MapKit.tag(model, { MapKit.Tags.Decoration })
	dressModel(model)
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	-- Точка опоры модели — основание ствола (выставлена при сохранении ассета).
	model:PivotTo(CFrame.new(position))
	model.Parent = parent

	local star = model:FindFirstChild("Star")
	if star then
		decorateStar(star)
	end

	-- Тёплая подсветка изнутри: ночью хвоя не превращается в чёрный силуэт.
	for _, height in ipairs({ 0.22, 0.5, 0.78 }) do
		local glow = Instance.new("Attachment")
		glow.Name = "InnerGlow"
		glow.Position = Vector3.new(0, Layout.Height * height * scale, 0)
		glow.Parent = model.Trunk
		glow.WorldPosition = position + Vector3.new(0, Layout.Height * height * scale, 0)
		MapKit.light(glow, P.warm, 26 * scale, 1.1)
	end

	-- Невидимый барьер вокруг ствола: игроки не проходят сквозь густые лапы.
	MapKit.part(model, {
		Name = "TreeBarrier",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(12, 26 * scale, 26 * scale),
		CFrame = CFrame.new(position + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
	})

	buildOrnaments(model, position, scale)
	buildGarland(model, position, scale)

	CollectionService:AddTag(model, ChristmasTree.Tag)
	ChristmasTree.SetProgress(0)
	return model
end

-- Простая ёлка без игрушек и гирлянды: для улиц и окраин регионов.
-- scale задаётся как у MapKit.fir (1 ≈ ёлка высотой 24 стада).
function ChristmasTree.Plain(parent, regionId, position, index, scale)
	scale = scale or 1
	local assets = ServerStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("ChristmasTree")
	if not template then
		return MapKit.fir(parent, regionId, position, index, scale)
	end
	local random = Random.new(index * 53 + 11)
	local model = template:Clone()
	model.Name = "Fir" .. index
	model:SetAttribute("RegionId", regionId)
	model:SetAttribute("Kind", "Fir")
	MapKit.tag(model, { MapKit.Tags.Decoration })
	dressModel(model)
	local star = model:FindFirstChild("Star")
	if star then
		star:Destroy()
	end
	model:ScaleTo(0.4 * scale * random:NextNumber(0.85, 1.15))
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0))
	model.Parent = parent
	return model
end

-- progress: доля общего заказа сервера, 0..1.
-- Состояние хранится в самих объектах (теги и атрибуты), а не в модуле:
-- после перестройки карты ёлка найдётся заново.
function ChristmasTree.SetProgress(progress)
	progress = math.clamp(tonumber(progress) or 0, 0, 1)
	for _, model in ipairs(CollectionService:GetTagged(ChristmasTree.Tag)) do
		local folder = model:FindFirstChild("Ornaments")
		local balls = folder and folder:GetChildren() or {}
		local total = #balls
		local base = math.floor(total * ChristmasTree.BaseOrnamentShare)
		local shown = base + math.floor((total - base) * progress + 0.0001)
		for _, ball in ipairs(balls) do
			local visible = (ball:GetAttribute("OrnamentIndex") or math.huge) <= shown
			ball.Transparency = visible and (ball:GetAttribute("VisibleTransparency") or 0) or 1
			local cap = ball:FindFirstChild("Cap")
			if cap then
				cap.Transparency = visible and 0 or 1
			end
		end

		model:SetAttribute("OrderProgress", progress)
		model:SetAttribute("OrnamentsShown", shown)

		local star = model:FindFirstChild("Star")
		if star then
			local light = star:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = 1.4 + progress * 2.6
			end
			local sparkles = star:FindFirstChild("Sparkles")
			if sparkles then
				-- На 100 % звезда сыплет искрами: общий заказ выполнен.
				sparkles.Rate = progress >= 1 and 30 or progress * 6
			end
		end
	end
end

return ChristmasTree

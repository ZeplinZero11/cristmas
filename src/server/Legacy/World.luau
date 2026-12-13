--[[
	World — процедурная постройка Златозимья.
	Глобальная сцена: заснеженная улица, деревянные дома с тёплым светом,
	гирлянды, ёлки, костры, сани, фабрика с паром, северное сияние и часы.
	Плюс персональные участки игроков с тележкой, печью и витриной.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(game.ReplicatedStorage.Shared.Legacy.Config)

local P = Config.Palette

local World = {}
World.Tag = "GoldenWinter"
World.Plots = {}

-- утилиты ------------------------------------------------------------

local function tag(instance)
	CollectionService:AddTag(instance, World.Tag)
	return instance
end

local function part(parent, props)
	local instance = Instance.new("Part")
	instance.Anchored = true
	instance.Material = Enum.Material.SmoothPlastic
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		instance[key] = value
	end
	instance.Parent = parent
	return tag(instance)
end

local function emitter(parent, texture, props)
	local particle = Instance.new("ParticleEmitter")
	particle.Texture = texture
	particle.Enabled = true
	for key, value in pairs(props) do
		particle[key] = value
	end
	particle.Parent = parent
	return particle
end

local function smoke(parent)
	emitter(parent, "rbxasset://textures/particles/smoke_main.dds", {
		Rate = 6,
		Lifetime = NumberRange.new(2.4, 4),
		Speed = NumberRange.new(1.4, 2.6),
		SpreadAngle = Vector2.new(12, 12),
		Size = NumberSequence.new(1.2, 3.4),
		Transparency = NumberSequence.new(0.55, 1),
		Color = ColorSequence.new(Color3.fromRGB(232, 236, 244)),
		Acceleration = Vector3.new(0, 2.2, 0),
		LightEmission = 0.1,
	})
end

local function fire(parent)
	emitter(parent, "rbxasset://textures/particles/fire_main.dds", {
		Rate = 18,
		Lifetime = NumberRange.new(0.5, 1.1),
		Speed = NumberRange.new(1.5, 3.4),
		SpreadAngle = Vector2.new(18, 18),
		Size = NumberSequence.new(1.6, 0),
		Transparency = NumberSequence.new(0.2, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 214, 128)),
		LightEmission = 0.9,
	})
end

local function glow(parent, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 26
	light.Brightness = brightness or 1.6
	light.Shadows = false
	light.Parent = parent
	return light
end

local function label(parent, props)
	local text = Instance.new("BillboardGui")
	text.AlwaysOnTop = false
	text.Size = UDim2.fromScale(10, 3)
	text.StudsOffset = Vector3.new(0, 3, 0)
	text.MaxDistance = 90
	text.LightInfluence = 0
	for key, value in pairs(props) do
		text[key] = value
	end
	text.Parent = parent
	return text
end

-- окружение ----------------------------------------------------------

function World.SetupLighting()
	Lighting.ClockTime = 16.9
	Lighting.Brightness = 2.1
	Lighting.Ambient = Color3.fromRGB(58, 66, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(96, 112, 146)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	Lighting.Technology = Enum.Technology.Future
	Lighting.FogEnd = 1200

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") or child:IsA("BloomEffect") or child:IsA("ColorCorrectionEffect") then
			child:Destroy()
		end
	end

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Haze = 1.2
	atmosphere.Glare = 0.12
	atmosphere.Color = Color3.fromRGB(226, 236, 255)
	atmosphere.Decay = Color3.fromRGB(120, 132, 178)
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.9
	bloom.Size = 32
	bloom.Threshold = 1.05
	bloom.Parent = Lighting

	local color = Instance.new("ColorCorrectionEffect")
	color.Brightness = 0.01
	color.Contrast = 0.1
	color.Saturation = 0.08
	color.TintColor = Color3.fromRGB(255, 244, 228)
	color.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.SkyboxBk = ""
		sky.SkyboxDn = ""
		sky.SkyboxFt = ""
		sky.SkyboxLf = ""
		sky.SkyboxRt = ""
		sky.SkyboxUp = ""
	end
end

-- атмосфера: снегопад, сияние, гирлянды -------------------------------

local function buildAurora(root)
	for band = 1, 4 do
		local ribbon = part(root, {
			Name = "AuroraRibbon",
			Size = Vector3.new(340, 26, 1),
			CFrame = CFrame.new(0, 96 + band * 14, -260 - band * 26)
				* CFrame.Angles(math.rad(-12), 0, math.rad(math.sin(band) * 4)),
			Color = (band % 2 == 0) and P.aurora or P.ice,
			Material = Enum.Material.Neon,
			Transparency = 0.72,
			CanCollide = false,
			CastShadow = false,
		})
		ribbon.CanQuery = false
		local tweenInfo = TweenInfo.new(9 + band, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(ribbon, tweenInfo, {
			Transparency = 0.9,
			CFrame = ribbon.CFrame * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(2)),
		}):Play()
	end

	local glowPart = part(root, {
		Name = "AuroraGlow",
		Size = Vector3.new(60, 40, 2),
		CFrame = CFrame.new(0, 120, -280),
		Color = P.aurora,
		Material = Enum.Material.Neon,
		Transparency = 0.82,
		CanCollide = false,
	})
	glowPart.CanQuery = false
end

local function buildSnowfall(root)
	local snowVolume = part(root, {
		Name = "SnowVolume",
		Size = Vector3.new(700, 200, 500),
		CFrame = CFrame.new(0, 90, 30),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	emitter(snowVolume, "rbxasset://textures/particles/sparkles_main.dds", {
		Rate = 320,
		Lifetime = NumberRange.new(9, 16),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(90, 90),
		Size = NumberSequence.new(0.14, 0.34),
		Transparency = NumberSequence.new(0.15, 0.65),
		Color = ColorSequence.new(P.snow),
		Acceleration = Vector3.new(0.6, -3.4, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-30, 30),
		LightEmission = 0.35,
	})
end

local function buildGarland(parent, from, to, count, color)
	for index = 0, count do
		local alpha = index / count
		local position = from:Lerp(to, alpha)
		local sag = math.sin(alpha * math.pi) * 2.4
		position = position - Vector3.new(0, sag, 0)
		local bulb = part(parent, {
			Name = "Bulb",
			Size = Vector3.new(0.85, 0.85, 0.85),
			CFrame = CFrame.new(position),
			Color = (index % 3 == 0) and P.gold or color,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CastShadow = false,
		})
		bulb.CanQuery = false
		if index % 4 == 0 then
			glow(bulb, color, 10, 0.7)
		end
	end
end

local function buildPine(parent, position, height, decorated)
	local trunk = part(parent, {
		Name = "Trunk",
		Size = Vector3.new(2.4, height * 0.35, 2.4),
		CFrame = CFrame.new(position + Vector3.new(0, height * 0.17, 0)),
		Color = P.chocolate,
		Material = Enum.Material.Wood,
	})

	for tier = 1, 4 do
		local tierHeight = height * (0.34 - tier * 0.04)
		local radius = (height * 0.32) * (1 - (tier - 1) * 0.2)
		local y = height * 0.28 + (tier - 1) * height * 0.19
		part(parent, {
			Name = "Tier",
			Size = Vector3.new(radius * 1.8, tierHeight, radius * 1.8),
			CFrame = CFrame.new(position + Vector3.new(0, y, 0)),
			Color = P.fir,
			Material = Enum.Material.Grass,
		})
	end

	part(parent, {
		Name = "SnowCap",
		Size = Vector3.new(height * 0.2, 1.1, height * 0.2),
		CFrame = CFrame.new(position + Vector3.new(0, height * 0.94, 0)),
		Color = P.snow,
		Material = Enum.Material.Snow,
	})

	if decorated then
		local top = position + Vector3.new(0, height * 1.02, 0)
		local star = part(parent, {
			Name = "Star",
			Size = Vector3.new(2.4, 2.4, 0.5),
			CFrame = CFrame.new(top) * CFrame.Angles(0, 0, math.rad(45)),
			Color = P.gold,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		glow(star, P.gold, 24, 1.6)

		for index = 1, 8 do
			local angle = (index / 8) * math.pi * 2
			local radius = height * 0.22
			part(parent, {
				Name = "Ornament",
				Size = Vector3.new(0.9, 0.9, 0.9),
				CFrame = CFrame.new(position + Vector3.new(math.cos(angle) * radius, height * (0.4 + (index % 4) * 0.1), math.sin(angle) * radius)),
				Color = (index % 2 == 0) and P.rubyBright or P.goldLight,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
			})
		end
	end

	return trunk
end

local function buildHouse(parent, position, width, height, depth, color)
	local house = Instance.new("Model")
	house.Name = "House"
	house.Parent = parent

	part(house, {
		Name = "Walls",
		Size = Vector3.new(width, height, depth),
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)),
		Color = color,
		Material = Enum.Material.WoodPlanks,
	})

	part(house, {
		Name = "SnowRoof",
		Size = Vector3.new(width + 2, 1.4, depth + 2),
		CFrame = CFrame.new(position + Vector3.new(0, height + 1.5, 0)),
		Color = P.snow,
		Material = Enum.Material.Snow,
	})

	part(house, {
		Name = "Roof",
		Size = Vector3.new(width + 1.4, 2.6, depth + 1.4),
		CFrame = CFrame.new(position + Vector3.new(0, height + 0.4, 0)),
		Color = P.burgundy,
		Material = Enum.Material.Slate,
	})

	for row = 0, math.max(0, math.floor(height / 9) - 1) do
		for column = -1, 1 do
			local window = part(house, {
				Name = "Window",
				Size = Vector3.new(3.2, 3.2, 0.5),
				CFrame = CFrame.new(position + Vector3.new(column * (width / 3.4), 5 + row * 8, depth / 2 + 0.2)),
				Color = Color3.fromRGB(255, 206, 128),
				Material = Enum.Material.Neon,
				Transparency = 0.1,
				CanCollide = false,
			})
			glow(window, Color3.fromRGB(255, 190, 110), 18, 1.1)
			part(house, {
				Name = "WindowFrame",
				Size = Vector3.new(3.8, 3.8, 0.2),
				CFrame = CFrame.new(position + Vector3.new(column * (width / 3.4), 5 + row * 8, depth / 2 + 0.05)),
				Color = P.goldDeep,
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
		end
	end

	part(house, {
		Name = "Door",
		Size = Vector3.new(4, 7, 0.6),
		CFrame = CFrame.new(position + Vector3.new(0, 3.5, depth / 2 + 0.3)),
		Color = P.chocolate,
		Material = Enum.Material.Wood,
	})
	part(house, {
		Name = "Wreath",
		Size = Vector3.new(0.5, 2.6, 2.6),
		CFrame = CFrame.new(position + Vector3.new(0, 5.4, depth / 2 + 0.7)),
		Color = P.firLight,
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	part(house, {
		Name = "WreathBow",
		Size = Vector3.new(1.1, 1.1, 0.4),
		CFrame = CFrame.new(position + Vector3.new(0, 4.4, depth / 2 + 0.8)),
		Color = P.ruby,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})

	local chimney = part(house, {
		Name = "Chimney",
		Size = Vector3.new(2, 6, 2),
		CFrame = CFrame.new(position + Vector3.new(width * 0.3, height + 3.6, -depth * 0.2)),
		Color = P.chocolate,
		Material = Enum.Material.Brick,
	})
	smoke(chimney)

	buildGarland(
		house,
		position + Vector3.new(-width / 2, height * 0.72, depth / 2 + 0.6),
		position + Vector3.new(width / 2, height * 0.72, depth / 2 + 0.6),
		10,
		P.goldLight
	)

	return house
end

local function buildClockTower(parent, position)
	local tower = Instance.new("Model")
	tower.Name = "CountdownClock"
	tower.Parent = parent

	part(tower, {
		Name = "Base",
		Size = Vector3.new(16, 46, 16),
		CFrame = CFrame.new(position + Vector3.new(0, 23, 0)),
		Color = P.firDeep,
		Material = Enum.Material.Marble,
	})

	for level = 1, 3 do
		part(tower, {
			Name = "Band",
			Size = Vector3.new(17, 1.4, 17),
			CFrame = CFrame.new(position + Vector3.new(0, level * 13, 0)),
			Color = P.gold,
			Material = Enum.Material.Metal,
		})
	end

	local face = part(tower, {
		Name = "Face",
		Size = Vector3.new(11, 11, 1),
		CFrame = CFrame.new(position + Vector3.new(0, 36, 8.4)),
		Color = P.cream,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
	})
	glow(face, P.goldLight, 40, 2)

	part(tower, {
		Name = "HandHour",
		Size = Vector3.new(0.8, 4.2, 0.4),
		CFrame = CFrame.new(position + Vector3.new(0, 37.6, 9.1)),
		Color = P.chocolate,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	part(tower, {
		Name = "HandMinute",
		Size = Vector3.new(0.6, 5.4, 0.4),
		CFrame = CFrame.new(position + Vector3.new(1.6, 36.8, 9.2)) * CFrame.Angles(0, 0, math.rad(58)),
		Color = P.ruby,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})

	local roof = part(tower, {
		Name = "Spire",
		Size = Vector3.new(13, 13, 13),
		CFrame = CFrame.new(position + Vector3.new(0, 52, 0)) * CFrame.Angles(0, math.rad(45), 0),
		Color = P.burgundy,
		Material = Enum.Material.Slate,
	})
	roof.Shape = Enum.PartType.Wedge

	local star = part(tower, {
		Name = "TowerStar",
		Size = Vector3.new(3.4, 3.4, 0.8),
		CFrame = CFrame.new(position + Vector3.new(0, 62, 0)) * CFrame.Angles(0, 0, math.rad(45)),
		Color = P.gold,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	glow(star, P.gold, 60, 3)

	buildGarland(tower, position + Vector3.new(-8, 46, 0), position + Vector3.new(8, 46, 0), 12, P.goldLight)
	return tower
end

local function buildFactory(parent, position)
	local factory = Instance.new("Model")
	factory.Name = "NorthFactory"
	factory.Parent = parent

	part(factory, {
		Name = "Hull",
		Size = Vector3.new(70, 34, 48),
		CFrame = CFrame.new(position + Vector3.new(0, 17, 0)),
		Color = P.fir,
		Material = Enum.Material.Metal,
	})

	for index = 0, 6 do
		local window = part(factory, {
			Name = "FactoryWindow",
			Size = Vector3.new(6, 8, 0.6),
			CFrame = CFrame.new(position + Vector3.new(-27 + index * 9, 22, 24.2)),
			Color = Color3.fromRGB(255, 198, 118),
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			CanCollide = false,
		})
		glow(window, Color3.fromRGB(255, 180, 100), 22, 0.9)
	end

	for index = 1, 3 do
		local chimney = part(factory, {
			Name = "Stack",
			Size = Vector3.new(6, 46, 6),
			CFrame = CFrame.new(position + Vector3.new(-20 + index * 18, 40, -10)),
			Color = P.burgundy,
			Material = Enum.Material.Brick,
		})
		part(factory, {
			Name = "StackBand",
			Size = Vector3.new(6.8, 2, 6.8),
			CFrame = CFrame.new(position + Vector3.new(-20 + index * 18, 60, -10)),
			Color = P.gold,
			Material = Enum.Material.Metal,
		})
		smoke(chimney)
	end

	local wheel = part(factory, {
		Name = "GoldenGear",
		Size = Vector3.new(1.2, 14, 14),
		CFrame = CFrame.new(position + Vector3.new(24, 20, 25)),
		Color = P.gold,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
	})
	TweenService:Create(wheel, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {
		CFrame = wheel.CFrame * CFrame.Angles(math.rad(360), 0, 0),
	}):Play()

	return factory
end

-- уличная сцена -----------------------------------------------------

local function buildGround(root)
	part(root, {
		Name = "SnowField",
		Size = Vector3.new(900, 2, 640),
		CFrame = CFrame.new(0, -1.4, -60),
		Color = P.snow,
		Material = Enum.Material.Snow,
	})

	part(root, {
		Name = "Street",
		Size = Vector3.new(760, 2, 90),
		CFrame = CFrame.new(0, -0.8, 62),
		Color = Color3.fromRGB(206, 214, 226),
		Material = Enum.Material.Snow,
	})

	part(root, {
		Name = "Sidewalk",
		Size = Vector3.new(760, 2.6, 26),
		CFrame = CFrame.new(0, -0.2, 116),
		Color = Color3.fromRGB(178, 188, 202),
		Material = Enum.Material.Cobblestone,
	})

	-- следы санных полозьев
	for index = -14, 14 do
		part(root, {
			Name = "SleighTrack",
			Size = Vector3.new(6, 0.1, 3),
			CFrame = CFrame.new(index * 24, 0.25, 62),
			Color = Color3.fromRGB(160, 172, 190),
			Material = Enum.Material.Snow,
			CanCollide = false,
			CanQuery = false,
		})
	end

	-- ледяные лужи с отражением огней
	for index = 1, 10 do
		local patch = part(root, {
			Name = "IcePatch",
			Size = Vector3.new(12, 0.16, 8),
			CFrame = CFrame.new(-300 + index * 60, 0.24, 78 + (index % 3) * 6),
			Color = P.ice,
			Material = Enum.Material.Ice,
			Transparency = 0.25,
			CanCollide = false,
			CanQuery = false,
		})
		patch.Reflectance = 0.25
	end
end

local function buildProps(root)
	-- жаровни и костры
	for index = 1, 7 do
		local x = -300 + index * 90
		local barrel = part(root, {
			Name = "Brazier",
			Size = Vector3.new(4, 4, 4),
			CFrame = CFrame.new(x, 2, 100),
			Color = P.firDeep,
			Material = Enum.Material.CorrodedMetal,
		})
		local bowl = part(root, {
			Name = "BrazierBowl",
			Size = Vector3.new(5, 1.2, 5),
			CFrame = CFrame.new(x, 4.4, 100),
			Color = P.goldDeep,
			Material = Enum.Material.Metal,
		})
		fire(bowl)
		glow(bowl, Color3.fromRGB(255, 176, 96), 34, 2.2)
		barrel.Name = "BrazierStand"
	end

	-- снежные фонари
	for index = 1, 9 do
		local x = -320 + index * 78
		part(root, {
			Name = "LanternPole",
			Size = Vector3.new(0.7, 13, 0.7),
			CFrame = CFrame.new(x, 6.5, 122),
			Color = P.firDeep,
			Material = Enum.Material.Metal,
		})
		local lamp = part(root, {
			Name = "SnowLantern",
			Size = Vector3.new(2.8, 3.4, 2.8),
			CFrame = CFrame.new(x, 14, 122),
			Color = Color3.fromRGB(255, 208, 138),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
		})
		glow(lamp, Color3.fromRGB(255, 196, 120), 30, 1.8)
		buildGarland(root, Vector3.new(x, 12.4, 122), Vector3.new(x + 78, 12.4, 122), 8, P.goldLight)
	end

	-- подарочные коробки у домов
	for index = 1, 10 do
		local x = -290 + index * 64
		local size = 3 + (index % 3)
		part(root, {
			Name = "GiftBox",
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(x, size / 2, 108) * CFrame.Angles(0, math.rad(index * 17), 0),
			Color = (index % 2 == 0) and P.ruby or P.fir,
			Material = Enum.Material.Fabric,
		})
		part(root, {
			Name = "GiftRibbon",
			Size = Vector3.new(size + 0.2, 0.6, 1.2),
			CFrame = CFrame.new(x, size / 2, 108) * CFrame.Angles(0, math.rad(index * 17), 0),
			Color = P.gold,
			Material = Enum.Material.Foil,
			CanCollide = false,
		})
	end

	-- сани и украшенные повозки
	for index = 1, 3 do
		local x = -220 + index * 200
		local sleigh = Instance.new("Model")
		sleigh.Name = "Sleigh"
		sleigh.Parent = root
		part(sleigh, {
			Name = "Body",
			Size = Vector3.new(7, 3.4, 14),
			CFrame = CFrame.new(x, 4.2, 86),
			Color = P.ruby,
			Material = Enum.Material.WoodPlanks,
		})
		part(sleigh, {
			Name = "Seat",
			Size = Vector3.new(6.4, 1.2, 5),
			CFrame = CFrame.new(x, 6.3, 88),
			Color = P.cream,
			Material = Enum.Material.Fabric,
		})
		for _, side in ipairs({ -3.2, 3.2 }) do
			part(sleigh, {
				Name = "Runner",
				Size = Vector3.new(0.6, 0.8, 16),
				CFrame = CFrame.new(x + side, 1.4, 86),
				Color = P.silver,
				Material = Enum.Material.Metal,
			})
		end
		part(sleigh, {
			Name = "SleighBow",
			Size = Vector3.new(4, 2, 2),
			CFrame = CFrame.new(x, 6.4, 80),
			Color = P.gold,
			Material = Enum.Material.Foil,
			CanCollide = false,
		})
	end
end

-- участки игроков ---------------------------------------------------

local function buildPlotCart(plot, index)
	local origin = plot.Origin
	local cart = Instance.new("Model")
	cart.Name = "Cart"
	cart.Parent = plot.Root

	-- деревянная тележка с заплатанной тканью
	part(cart, {
		Name = "Counter",
		Size = Vector3.new(16, 1.6, 4.6),
		CFrame = CFrame.new(origin + Vector3.new(0, 2.8, 5)),
		Color = P.cream,
		Material = Enum.Material.WoodPlanks,
	})

	part(cart, {
		Name = "CounterFront",
		Size = Vector3.new(16, 3.2, 0.7),
		CFrame = CFrame.new(origin + Vector3.new(0, 1.5, 7.4)),
		Color = P.caramel,
		Material = Enum.Material.Wood,
	})

	for _, x in ipairs({ -7.2, 7.2 }) do
		for _, z in ipairs({ 3.2, 7 }) do
			part(cart, {
				Name = "Leg",
				Size = Vector3.new(0.7, 2.8, 0.7),
				CFrame = CFrame.new(origin + Vector3.new(x, 1.4, z)),
				Color = P.chocolate,
				Material = Enum.Material.Wood,
			})
		end
	end

	for _, x in ipairs({ -7.6, 7.6 }) do
		part(cart, {
			Name = "Wheel",
			Size = Vector3.new(0.6, 3, 3),
			CFrame = CFrame.new(origin + Vector3.new(x, 1.3, 5)),
			Color = P.chocolate,
			Material = Enum.Material.Rubber,
			Shape = Enum.PartType.Cylinder,
		})
	end

	-- полосатый тент
	for step = 0, 7 do
		part(cart, {
			Name = "Awning",
			Size = Vector3.new(2.1, 0.55, 6.4),
			CFrame = CFrame.new(origin + Vector3.new(-7.35 + step * 2.1, 8, 5)) * CFrame.Angles(math.rad(-16), 0, 0),
			Color = (step % 2 == 0) and P.cream or P.ruby,
			Material = Enum.Material.Fabric,
		})
	end

	for _, x in ipairs({ -7.4, 7.4 }) do
		part(cart, {
			Name = "Pole",
			Size = Vector3.new(0.45, 5.6, 0.45),
			CFrame = CFrame.new(origin + Vector3.new(x, 5.2, 7.6)),
			Color = P.chocolate,
			Material = Enum.Material.Wood,
		})
	end

	-- гирлянда на тент
	buildGarland(cart, origin + Vector3.new(-7, 7.2, 8.6), origin + Vector3.new(7, 7.2, 8.6), 10, P.goldLight)

	-- вывеска с именем игрока
	local sign = part(cart, {
		Name = "Sign",
		Size = Vector3.new(9, 2.4, 0.4),
		CFrame = CFrame.new(origin + Vector3.new(0, 10.4, 6.6)),
		Color = P.firDeep,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
	})
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.CanvasSize = Vector2.new(450, 120)
	signGui.Parent = sign
	local signText = Instance.new("TextLabel")
	signText.Size = UDim2.fromScale(1, 1)
	signText.BackgroundTransparency = 1
	signText.Font = Enum.Font.FredokaOne
	signText.TextColor3 = P.goldLight
	signText.TextScaled = true
	signText.Text = plot.OwnerName or "Сладкая лавка"
	signText.Parent = signGui

	plot.Cart = cart
	plot.SignLabel = signText
end

local function buildPlotStations(plot)
	local origin = plot.Origin
	local stations = Instance.new("Model")
	stations.Name = "Stations"
	stations.Parent = plot.Root

	-- ящик сырья
	local crate = part(stations, {
		Name = "IngredientCrate",
		Size = Vector3.new(6, 5, 6),
		CFrame = CFrame.new(origin + Vector3.new(-13, 2.5, 3)),
		Color = P.chocolate,
		Material = Enum.Material.WoodPlanks,
	})
	part(stations, {
		Name = "CrateSnow",
		Size = Vector3.new(6.4, 0.9, 6.4),
		CFrame = CFrame.new(origin + Vector3.new(-13, 5.3, 3)),
		Color = P.snow,
		Material = Enum.Material.Snow,
		CanCollide = false,
	})
	plot.Crate = crate

	-- печь
	local oven = part(stations, {
		Name = "Oven",
		Size = Vector3.new(8, 7, 7),
		CFrame = CFrame.new(origin + Vector3.new(13, 3.5, 3)),
		Color = P.burgundy,
		Material = Enum.Material.Brick,
	})
	local mouth = part(stations, {
		Name = "OvenMouth",
		Size = Vector3.new(4.4, 3, 0.5),
		CFrame = CFrame.new(origin + Vector3.new(13, 3, 6.6)),
		Color = Color3.fromRGB(255, 170, 90),
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
	})
	fire(mouth)
	glow(mouth, Color3.fromRGB(255, 170, 90), 24, 1.8)
	part(stations, {
		Name = "OvenHood",
		Size = Vector3.new(8.6, 1, 7.6),
		CFrame = CFrame.new(origin + Vector3.new(13, 7.4, 3)),
		Color = P.goldDeep,
		Material = Enum.Material.Metal,
	})
	plot.Oven = oven

	-- стеллаж с коробками подарков
	for step = 0, 2 do
		part(stations, {
			Name = "ShelfBoard",
			Size = Vector3.new(10, 0.6, 3),
			CFrame = CFrame.new(origin + Vector3.new(0, 4 + step * 3, -6)),
			Color = P.chocolate,
			Material = Enum.Material.Wood,
		})
		part(stations, {
			Name = "GiftStack",
			Size = Vector3.new(2.4, 2.4, 2.4),
			CFrame = CFrame.new(origin + Vector3.new(-3 + step * 3, 5.4 + step * 3, -6)),
			Color = (step % 2 == 0) and P.ruby or P.gold,
			Material = Enum.Material.Fabric,
		})
	end

	-- ёлка у участка
	buildPine(plot.Root, origin + Vector3.new(-19, 0, -8), 22, true)
end

function World.CreatePlot(player, index)
	World.Plots[player] = World.Plots[player] or {}
	local plot = World.Plots[player]
	plot.Origin = Vector3.new((index - 1) * Config.PlotSpacing, 0, 0)
	plot.Slots = {}
	plot.OwnerName = player.DisplayName
	plot.Player = player

	local root = Instance.new("Model")
	root.Name = string.format("Plot_%s", player.Name)
	root.Parent = Workspace
	tag(root)
	plot.Root = root

	-- основание участка
	part(root, {
		Name = "Platform",
		Size = Vector3.new(46, 1, 34),
		CFrame = CFrame.new(plot.Origin + Vector3.new(0, 0.3, 0)),
		Color = Color3.fromRGB(222, 230, 240),
		Material = Enum.Material.Snow,
	})

	part(root, {
		Name = "SugarPath",
		Size = Vector3.new(46, 0.3, 6),
		CFrame = CFrame.new(plot.Origin + Vector3.new(0, 0.9, 12)),
		Color = P.caramel,
		Material = Enum.Material.Sand,
		CanCollide = false,
	})

	buildPlotCart(plot, index)
	buildPlotStations(plot)
	World.BuildScene()
	return plot
end

return World

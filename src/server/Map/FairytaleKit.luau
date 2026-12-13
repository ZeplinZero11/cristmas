--[[
	FairytaleKit — сказочные детали из Blender (tools/blender/fairytale_kit.py):
	арка станции, резные рамы, балясины, кованые фонари, сани, колонны,
	скамейки, люстры, леденцовые трости, венки, арочные окна, рёбра купола.

	Модели лежат в ServerStorage.Assets.FairytaleKit (assets/FairytaleKit.rbxm).
	У каждой детали точка опоры — середина основания, «лицо» смотрит в -Z.
	Материал части задаёт атрибут KitMaterial; цвета можно переопределить
	(например, ледяная арка вместо мраморной).

	Если ассета нет (сборка без папки assets), Place возвращает nil, и
	вызывающий код оставляет простую геометрию.
]]

local ServerStorage = game:GetService("ServerStorage")

local MapKit = require(script.Parent.MapKit)
local Layout = require(script.Parent.FairytaleKitLayout)

local FairytaleKit = {}

local P = MapKit.Palette

FairytaleKit.Layout = Layout

-- Материал по умолчанию для каждого KitMaterial.
FairytaleKit.Looks = {
	Gold = { material = Enum.Material.Metal, color = Color3.fromRGB(222, 178, 64) },
	Marble = { material = Enum.Material.Marble, color = P.marble },
	Iron = { material = Enum.Material.Metal, color = Color3.fromRGB(38, 38, 46) },
	Wood = { material = Enum.Material.Wood, color = Color3.fromRGB(132, 88, 54) },
	WoodDark = { material = Enum.Material.Wood, color = P.woodDark },
	Ruby = { material = Enum.Material.SmoothPlastic, color = P.ruby },
	Glass = { material = Enum.Material.Neon, color = P.warm },
	Leaves = { material = Enum.Material.Grass, color = Color3.fromRGB(28, 84, 50) },
	White = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(250, 248, 244) },
	Velvet = { material = Enum.Material.Fabric, color = Color3.fromRGB(112, 14, 38) },
}

-- Готовые наборы переопределений.
FairytaleKit.Themes = {
	Ice = {
		Marble = { material = Enum.Material.Glass, color = Color3.fromRGB(176, 226, 246), transparency = 0.15 },
		Gold = { material = Enum.Material.Metal, color = Color3.fromRGB(214, 228, 240) },
	},
	Silver = {
		Gold = { material = Enum.Material.Metal, color = Color3.fromRGB(214, 228, 240) },
	},
	Glow = {
		Glass = { material = Enum.Material.Neon, color = Color3.fromRGB(150, 192, 255), transparency = 0.15 },
	},
}

local function source()
	local assets = ServerStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("FairytaleKit")
end

function FairytaleKit.IsAvailable()
	return source() ~= nil
end

--[[
	Ставит деталь.
	options:
		scale      — масштаб (1 = как в Blender, 1 стад = 1 единица);
		collide    — сталкивается ли игрок с деталью (по умолчанию нет);
		looks      — переопределения { KitMaterial = { material, color, transparency } };
		name       — имя модели в мире.
]]
function FairytaleKit.Place(kind, parent, cframe, options)
	options = options or {}
	local kit = source()
	local template = kit and kit:FindFirstChild(kind)
	if not template then
		return nil
	end

	local model = template:Clone()
	model.Name = options.name or kind
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local key = part:GetAttribute("KitMaterial")
			local look = (options.looks and options.looks[key]) or FairytaleKit.Looks[key]
			part.Anchored = true
			if look then
				part.Material = look.material
				part.Color = look.color
				part.Transparency = look.transparency or 0
			end
			part.CanCollide = options.collide == true
			part.CanQuery = options.collide == true
			part.CanTouch = false
			part.CastShadow = key ~= "Glass"
		end
	end
	if options.scale and options.scale ~= 1 then
		model:ScaleTo(options.scale)
	end
	model:PivotTo(cframe)
	model.Parent = parent
	MapKit.tag(model, { MapKit.Tags.Decoration })
	return model
end

-- Кованый фонарь с тёплым светом в стекле.
function FairytaleKit.Lamp(parent, position, options)
	options = options or {}
	local scale = options.scale or 1
	local model = FairytaleKit.Place("Lamp", parent, CFrame.new(position) * (options.rotation or CFrame.identity), {
		scale = scale,
		collide = true,
		looks = options.looks,
	})
	if not model then
		return nil
	end
	local glass = model:FindFirstChild("Lamp_Glass")
	if glass then
		MapKit.light(glass, options.color or P.warm, options.range or 22, options.brightness or 1.2)
	end
	return model
end

-- Люстра со свечами: огоньки — неоновые капли со светом.
function FairytaleKit.Chandelier(parent, position, options)
	options = options or {}
	local scale = options.scale or 1
	local base = CFrame.new(position)
	local model = FairytaleKit.Place("Chandelier", parent, base, { scale = scale })
	if not model then
		return nil
	end
	for index, offset in ipairs(Layout.ChandelierCandles) do
		local candle = MapKit.part(model, {
			Name = "Candle",
			Size = Vector3.new(0.5, 1.4, 0.5) * scale,
			CFrame = base * CFrame.new((offset + Vector3.new(0, 0.7, 0)) * scale),
			Material = Enum.Material.SmoothPlastic,
			Color = P.cream,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		local flame = MapKit.part(model, {
			Name = "Flame",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.45, 0.7, 0.45) * scale,
			CFrame = candle.CFrame * CFrame.new(0, 1.0 * scale, 0),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 196, 96),
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		-- Свет даёт только каждая вторая свеча: восемь источников на люстру лишние.
		if index % 2 == 0 then
			MapKit.light(flame, P.warm, options.range or 30, options.brightness or 0.6)
		end
	end
	return model
end

-- Гирлянда-провис из лампочек между двумя точками (анимирует GarlandAnimator).
function FairytaleKit.Swag(parent, from, to, options)
	options = options or {}
	local count = options.count or 12
	local sag = options.sag or 3
	local folder = Instance.new("Folder")
	folder.Name = "Swag"
	folder.Parent = parent

	local previous = nil
	for index = 0, count do
		local t = index / count
		local point = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local bulb = MapKit.part(folder, {
			Name = "Bulb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (options.bulbSize or 0.7),
			CFrame = CFrame.new(point),
			Material = Enum.Material.Neon,
			Color = P.warm,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}, { "GarlandBulb" })
		bulb:SetAttribute("BulbIndex", (options.indexOffset or 0) + index)
		local attachment = Instance.new("Attachment")
		attachment.Parent = bulb
		if previous then
			local wire = Instance.new("Beam")
			wire.Name = "Wire"
			wire.Attachment0 = previous
			wire.Attachment1 = attachment
			wire.Width0 = 0.5
			wire.Width1 = 0.5
			wire.CurveSize0 = -0.3
			wire.CurveSize1 = 0.3
			-- Хвойная ветка вместо голого провода.
			wire.Color = ColorSequence.new(Color3.fromRGB(32, 86, 52))
			wire.LightInfluence = 1
			wire.FaceCamera = true
			wire.Segments = 4
			wire.Parent = bulb
		end
		previous = attachment
	end
	return folder
end

return FairytaleKit

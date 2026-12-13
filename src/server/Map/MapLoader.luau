--[[
	MapLoader — выбор и сборка карты текущего Place.

	Один Place = один регион. Загрузчик смотрит на RegionConfig.CurrentRegionId()
	(PlaceId или атрибут Workspace.WorldRegionId) и строит ТОЛЬКО этот регион:
		Lobby            -> LobbyMap (финальное качество)
		OldSnowfall      -> OldSnowfallMap (финальное качество)
		остальные        -> StubMap (визуальная заглушка)

	Также настраивает StreamingEnabled и обновляет станции перехода
	под профиль конкретного игрока.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local MapKit = require(script.Parent.MapKit)
local LobbyMap = require(script.Parent.LobbyMap)
local OldSnowfallMap = require(script.Parent.OldSnowfallMap)
local StubMap = require(script.Parent.StubMap)

local MapLoader = {}

function MapLoader.ConfigureStreaming()
	-- StreamingEnabled задаётся в свойствах Place (default.project.json -> Workspace).
	-- Серверный скрипт не может менять сам флаг (нет capability PluginOrOpenCloud),
	-- поэтому проверяем состояние и пишем предупреждение, если он выключен.
	if not Workspace.StreamingEnabled then
		Logger.Warn("map", "StreamingEnabled выключен — включите его в свойствах Workspace")
		return
	end

	pcall(function()
		Workspace.StreamingMinRadius = WorldConfig.Streaming.MinRadius
		Workspace.StreamingTargetRadius = WorldConfig.Streaming.TargetRadius
	end)
	pcall(function()
		Workspace.StreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
	end)
end

-- Определяет регион этого Place. Атрибут Workspace.WorldRegionId нужен,
-- пока PlaceId = 0 (локальные файлы Studio и заглушки).
function MapLoader.ResolveRegionId()
	local override = Workspace:GetAttribute("WorldRegionId")
	if type(override) == "string" and RegionConfig.Get(override) then
		return override
	end
	return RegionConfig.CurrentRegionId()
end

-- Собирает карту региона. Возвращает data сборки или nil.
function MapLoader.BuildRegion(regionId)
	if not RegionConfig.Get(regionId) then
		Logger.Error("map", "неизвестный регион", { region = tostring(regionId) })
		return nil
	end

	MapLoader.ConfigureStreaming()

	-- Старая карта сносится целиком: один Place — один регион.
	local existing = Workspace:FindFirstChild("Map")
	if existing then
		existing:Destroy()
	end

	local mapRoot = Instance.new("Folder")
	mapRoot.Name = "Map"
	mapRoot.Parent = Workspace
	mapRoot:SetAttribute("RegionId", regionId)
	mapRoot:SetAttribute("ContentStatus", (RegionConfig.Get(regionId) or {}).ContentStatus or "Stub")
	MapKit.tag(mapRoot, { MapKit.Tags.MapRoot })

	-- Runtime: контейнеры для того, что создаётся в рантайме.
	local runtime = Workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = Workspace
	end
	for _, name in ipairs({ "NPCs", "Customers", "Production", "TemporaryObjects" }) do
		MapKit.folderOnce(runtime, name)
	end

	-- CameraMarkers обновляем, чтобы кинематографичные ракурсы не копились.
	local markers = Workspace:FindFirstChild("CameraMarkers")
	if markers then
		markers:ClearAllChildren()
	end

	local builder
	if regionId == "Lobby" then
		builder = LobbyMap
	elseif regionId == "OldSnowfall" then
		builder = OldSnowfallMap
	else
		builder = StubMap
	end

	local started = os.clock()
	local buildData = builder.Build(mapRoot, regionId)

	Logger.Info("map", "карта собрана", {
		region = regionId,
		builder = builder == LobbyMap and "Lobby" or (builder == OldSnowfallMap and "OldSnowfall" or "Stub"),
		children = #mapRoot:GetChildren(),
		ms = math.floor((os.clock() - started) * 1000),
	})

	return buildData
end

-- Все станции перехода текущей карты.
function MapLoader.GetStations()
	local mapRoot = Workspace:FindFirstChild("Map")
	if not mapRoot then
		return {}
	end
	return CollectionService:GetTagged(MapKit.Tags.TravelStation)
end

-- Обновляет визуальное состояние станций под профиль игрока.
-- Клиент рисует свой список; это серверный «светофор» в мире.
function MapLoader.RefreshStations(regionAccess)
	local stations = MapLoader.GetStations()
	local currentRegion = MapLoader.ResolveRegionId()

	for _, station in ipairs(stations) do
		local destination = station:GetAttribute("DestinationRegionId")
		local field = station:FindFirstChild("PortalField")

		if type(destination) == "string" and destination ~= "" and RegionConfig.Get(destination) then
			station:SetAttribute("DestinationPlaceId", RegionConfig.GetPlaceId(destination))
			local allowed = regionAccess and regionAccess(destination) or false
			local sameRegion = destination == currentRegion
			local open = allowed and not sameRegion
			station:SetAttribute("IsUnlocked", open)

			if field and field:IsA("BasePart") then
				field.Transparency = open and 0.4 or 0.85
				field.Material = open and Enum.Material.ForceField or Enum.Material.Glass
			end

			-- Требования пишем в атрибут: сервер — источник, клиент только читает.
			station:SetAttribute("RequirementsText", RegionConfig.RequirementsText(destination))
		else
			station:SetAttribute("IsUnlocked", false)
		end
	end

	return #stations
end

-- Список направлений станции текущего региона (для клиентского UI станции).
function MapLoader.GetDirections(regionAccess)
	local directions = {}
	local currentRegion = MapLoader.ResolveRegionId()

	-- Из лобби — во все регионы мира, из региона — в лобби и соседние.
	if currentRegion == "Lobby" then
		for _, regionId in ipairs(RegionConfig.OrderedIds()) do
			local definition = RegionConfig.Get(regionId)
			local allowed = regionAccess and regionAccess(regionId) or false
			table.insert(directions, {
				RegionId = regionId,
				DisplayName = definition.DisplayName,
				Requirements = RegionConfig.RequirementsText(regionId),
				IsUnlocked = allowed,
				IsCurrent = false,
				PlaceConfigured = RegionConfig.IsPlaceConfigured(regionId),
			})
		end
	else
		local lobby = RegionConfig.Lobby
		table.insert(directions, {
			RegionId = "Lobby",
			DisplayName = lobby.DisplayName,
			Requirements = "Всегда открыто",
			IsUnlocked = true,
			IsCurrent = false,
			PlaceConfigured = RegionConfig.IsPlaceConfigured("Lobby"),
		})

		local definition = RegionConfig.Get(currentRegion)
		if definition and definition.PrevRegion then
			local prev = RegionConfig.Get(definition.PrevRegion)
			table.insert(directions, {
				RegionId = definition.PrevRegion,
				DisplayName = prev.DisplayName,
				Requirements = RegionConfig.RequirementsText(definition.PrevRegion),
				IsUnlocked = regionAccess and regionAccess(definition.PrevRegion) or false,
				IsCurrent = false,
				PlaceConfigured = RegionConfig.IsPlaceConfigured(definition.PrevRegion),
			})
		end

		local order = RegionConfig.OrderedIds()
		for index, regionId in ipairs(order) do
			if regionId == currentRegion then
				local nextId = order[index + 1]
				if nextId then
					local nextDefinition = RegionConfig.Get(nextId)
					table.insert(directions, {
						RegionId = nextId,
						DisplayName = nextDefinition.DisplayName,
						Requirements = RegionConfig.RequirementsText(nextId),
						IsUnlocked = regionAccess and regionAccess(nextId) or false,
						IsCurrent = false,
						PlaceConfigured = RegionConfig.IsPlaceConfigured(nextId),
					})
				end
				break
			end
		end
	end

	return directions
end

return MapLoader
--[[
	Bootstrap — точка сборки серверного мира.

	Порядок запуска:
		1. Remote-объекты (единый список в WorldRemotes);
		2. SecurityService (лимиты и аудит);
		3. ProfileService (DataStore, session lock, автосейв, BindToClose);
		4. RegionService (проверка доступа) и TeleportService (переходы);
		5. GlobalEventService (сезонный заказ);
		6. ServerRegistryService (heartbeat в MemoryStore);
		7. карта текущего Place (MapLoader: Lobby / OldSnowfall / заглушка);
		8. обработчики RemoteEvent/RemoteFunction.

	Один Place = один регион. Все решения о правах — на сервере.
]]

local Players = game:GetService("Players")

local WorldConfig = require(game.ReplicatedStorage.Shared.Config.WorldConfig)
local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local WorldRemotes = require(game.ReplicatedStorage.Shared.Utilities.WorldRemotes)
local Logger = require(game.ReplicatedStorage.Shared.Utilities.Logger)

local SecurityService = require(script.Parent.Services.SecurityService)
local ProfileService = require(script.Parent.Services.ProfileService)
local RegionService = require(script.Parent.Services.RegionService)
local TeleportService = require(script.Parent.Services.TeleportService)
local GlobalEventService = require(script.Parent.Services.GlobalEventService)
local ServerRegistryService = require(script.Parent.Services.ServerRegistryService)
local ProductionService = require(script.Parent.Services.ProductionService)
local SupplyService = require(script.Parent.Services.SupplyService)

local MapLoader = require(script.Parent.Map.MapLoader)
local RegionHandler = require(script.Parent.Handlers.RegionHandler)
local TravelHandler = require(script.Parent.Handlers.TravelHandler)
local LobbyDecorator = require(script.Parent.Handlers.LobbyDecorator)
local CraftHandler = require(script.Parent.Handlers.CraftHandler)

local Bootstrap = {}

Bootstrap.started = false
Bootstrap.readyPlayers = {}

function Bootstrap.Start()
	if Bootstrap.started then
		return
	end
	Bootstrap.started = true

	local regionId = MapLoader.ResolveRegionId()
	-- Атрибут нужен, пока PlaceId = 0: все системы читают регион отсюда.
	game.Workspace:SetAttribute("WorldRegionId", regionId)

	Logger.Info("bootstrap", "запуск мира", {
		region = regionId,
		placeId = game.PlaceId,
		jobId = game.JobId ~= "" and game.JobId or "studio",
		placeConfigured = RegionConfig.IsPlaceConfigured(regionId),
	})

	local remotes = WorldRemotes.Ensure()

	local security = SecurityService.new()
	local profileService = ProfileService.new()
	profileService:Start()

	local regionService = RegionService.new(profileService, security)
	local teleportService = TeleportService.new(profileService, regionService, security)
	teleportService:SetStatusRemote(remotes.TeleportStatus)

	local eventService = GlobalEventService.new(profileService)
	eventService.onStateChanged = function(state)
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = profileService:Get(player)
			if profile then
				remotes.GlobalEventSignal:FireClient(player, eventService:GetClientState(player, profile))
			end
		end
	end
	eventService:Start()

	local registry = ServerRegistryService.new()
	registry:Start()

	-- Производство и поставки (этапы 5–6).
	local productionService = ProductionService.new(profileService, security)
	local supplyService = SupplyService.new(profileService, security)

	-- Карта региона собирается до появления игроков.
	local buildData = MapLoader.BuildRegion(regionId)

	local ctx = {
		remotes = remotes,
		security = security,
		profileService = profileService,
		regionService = regionService,
		teleportService = teleportService,
		eventService = eventService,
		registry = registry,
		productionService = productionService,
		supplyService = supplyService,
		mapData = buildData,
	}

	Bootstrap.ctx = ctx

	local regionHandler = RegionHandler.new(ctx)
	regionHandler:Bind()

	local travelHandler = TravelHandler.new(ctx)
	travelHandler:Bind()
	Bootstrap.travelHandler = travelHandler

	local craftHandler = CraftHandler.new(ctx)
	craftHandler:Bind(remotes)

	Bootstrap._startCollectLoop(ctx)
	Bootstrap._startWorldRefreshLoop(ctx)
	Bootstrap._connectPlayers(ctx)
	Bootstrap._connectShutdown(ctx)

	Logger.Info("bootstrap", "мир готов", {
		region = regionId,
		stations = #MapLoader.GetStations(),
	})
end

-- Автоматический сбор готовой продукции и доставок: сервер сам снимает
-- результаты по таймеру, чтобы клиент не мог «выпросить» товар раньше времени.
function Bootstrap._startCollectLoop(ctx)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in ipairs(Players:GetPlayers()) do
				if ctx.profileService:Get(player) then
					local ok, produced = pcall(function()
						return ctx.productionService:Collect(player)
					end)
					if ok and produced and produced.Count > 0 then
						ctx.remotes.WorldNotice:FireClient(player, {
							Kind = "Success",
							Text = string.format("Готово: %d шт.", produced.Count),
						})
					end

					local okDelivery, arrived = pcall(function()
						return ctx.supplyService:CollectDeliveries(player)
					end)
					if okDelivery and arrived and arrived.Count > 0 then
						ctx.remotes.WorldNotice:FireClient(player, {
							Kind = "Info",
							Text = string.format("Доставка прибыла: %d шт.", arrived.Count),
						})
					end
				end
			end
		end
	end)
end

-- Ставит персонажа на конкретную точку появления региона.
function Bootstrap._placeAtSpawn(player, spawnName)
	if not spawnName then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	-- Ищем именно SpawnLocation: у декоративного круга спавна повёрнутый CFrame
	-- (цилиндр лежит на боку), и персонаж, поставленный по нему, падал на бок.
	local target
	for _, instance in ipairs(game.Workspace:GetDescendants()) do
		if instance:IsA("BasePart") and instance:GetAttribute("SpawnName") == spawnName then
			if instance:IsA("SpawnLocation") then
				target = instance
				break
			end
			target = target or instance
		end
	end
	if target then
		local _, yaw = root.CFrame:ToOrientation()
		root.CFrame = CFrame.new(target.Position + Vector3.new(0, target.Size.Y / 2 + 3, 0)) * CFrame.Angles(0, yaw, 0)
	end
end

-- Общий для всех игроков вид мира: станции, табло рейсов и часы.
-- Раньше они перерисовывались по профилю последнего вошедшего игрока,
-- и на сервере с несколькими игроками все видели чужой прогресс.
-- Личный статус регионов показывает клиент (список «Куда отправятся сани?»).
function Bootstrap._sharedRegionList()
	local regions = {}
	for _, regionId in ipairs(RegionConfig.OrderedIds()) do
		local definition = RegionConfig.Get(regionId)
		local configured = RegionConfig.IsPlaceConfigured(regionId)
		table.insert(regions, {
			Id = regionId,
			DisplayName = definition.DisplayName,
			RequiredRank = definition.RequiredRank or 1,
			Requirements = RegionConfig.RequirementsText(regionId),
			IsOpen = configured,
			LockReason = (not configured) and "Регион ещё готовится" or nil,
		})
	end
	return regions
end

function Bootstrap._refreshSharedWorld(ctx)
	MapLoader.RefreshStations(function(regionId)
		return RegionConfig.IsPlaceConfigured(regionId)
	end)
	LobbyDecorator.Refresh(Bootstrap._sharedRegionList(), ctx.eventService:GetClientState(nil, nil))
end

-- Личное состояние события — только этому игроку.
function Bootstrap._refreshWorldFor(ctx, player)
	local profile = ctx.profileService:Get(player)
	if not profile then
		return
	end
	ctx.remotes.GlobalEventSignal:FireClient(player, ctx.eventService:GetClientState(player, profile))
end

-- Часы праздника и табло обновляются сами, а не только при входе игрока.
function Bootstrap._startWorldRefreshLoop(ctx)
	task.spawn(function()
		while true do
			local ok, err = pcall(Bootstrap._refreshSharedWorld, ctx)
			if not ok then
				Logger.Warn("map", "обновление мира упало", { error = tostring(err) })
			end
			task.wait(20)
		end
	end)
end

function Bootstrap._connectPlayers(ctx)
	local function onPlayer(player)
		task.spawn(function()
			local profile, err = ctx.profileService:LoadAsync(player)

			if not profile then
				local reason = err == "SessionLocked"
					and "Профиль уже открыт на другом сервере. Подождите минуту и зайдите снова."
					or "Не удалось загрузить профиль. Попробуйте перезайти."
				Logger.Warn("profile_error", "профиль не загружен", {
					userId = player.UserId,
					error = tostring(err),
				})
				ctx.remotes.WorldNotice:FireClient(player, { Kind = "Error", Text = reason })
				task.wait(3)
				player:Kick(reason)
				return
			end

			Bootstrap.readyPlayers[player] = true

			-- Прибытие: сверка PendingTravel и постановка на нужный спавн.
			Bootstrap.travelHandler:OnPlayerReady(player)

			-- Если игрок пришёл переходом, ставим его на точку прибытия.
			local arrivalSpawn
			local session = profile.Session or {}
			if session.LastRegionId == RegionConfig.CurrentRegionId() then
				arrivalSpawn = (RegionConfig.Get(RegionConfig.CurrentRegionId()) or {}).SpawnName
			end
			task.delay(1, function()
				if player.Parent then
					Bootstrap._placeAtSpawn(player, arrivalSpawn)
				end
			end)

			Bootstrap._refreshWorldFor(ctx, player)

			-- Первый вход: подсказка, что делать.
			if profile.World and profile.World.StoryChapter == 1 and RegionConfig.CurrentRegionId() == "Lobby" then
				ctx.remotes.WorldNotice:FireClient(player, {
					Kind = "Info",
					Text = "Выберите регион на табло или подойдите к станции саней",
				})
			end
		end)
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayer, player)
	end
end

function Bootstrap._connectShutdown(ctx)
	game:BindToClose(function()
		Logger.Info("shutdown", "сервер закрывается", { region = RegionConfig.CurrentRegionId() })
		-- Профили сохраняет ProfileService в своём BindToClose.
		pcall(function()
			ctx.eventService:Stop()
		end)
		pcall(function()
			ctx.registry:Stop()
		end)
	end)
end

return Bootstrap
--[[
	WorldClient — клиентский слой этапа 4.
	Только отображение и запросы: клиент не меняет деньги, прогресс и права.

	Экраны:
		LoadingScreen   — пока грузится профиль;
		RegionSelection — список регионов с требованиями (лобби и станция);
		TeleportStatus  — «Сани в пути» / ошибка / повтор;
		Notifications   — короткие уведомления.

	Данные приходят от сервера: ProfileSync, GlobalEventSignal, TeleportStatus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local WorldRemotes = require(ReplicatedStorage.Shared.Utilities.WorldRemotes)
local RegionConfig = require(ReplicatedStorage.Shared.Config.RegionConfig)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Client = {}

Client.state = {
	profile = nil,
	regions = {},
	event = nil,
	travel = { State = "Idle" },
	ready = false,
}

local ui

-- Палитра (совпадает с серверной MapKit, но клиенту нужен свой экземпляр).
local P = {
	firDeep = Color3.fromRGB(14, 38, 31),
	fir = Color3.fromRGB(24, 62, 50),
	ruby = Color3.fromRGB(163, 22, 33),
	gold = Color3.fromRGB(212, 175, 55),
	goldLight = Color3.fromRGB(240, 214, 132),
	cream = Color3.fromRGB(245, 233, 211),
	night = Color3.fromRGB(18, 26, 44),
	ice = Color3.fromRGB(168, 220, 232),
}

-- Примитивы UI -------------------------------------------------------

-- В FredokaOne нет кириллицы: русский текст рисовался запасным шрифтом,
-- а латиница и цифры — FredokaOne, и строки выглядели «разношёрстно».
-- Montserrat содержит кириллицу, весь интерфейс — одним шрифтом.
local UI_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
local UI_FONT_HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local function corner(parent, radius)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius or 12)
	item.Parent = parent
	return item
end

local function stroke(parent, color, thickness)
	local item = Instance.new("UIStroke")
	item.Color = color or P.gold
	item.Thickness = thickness or 2
	item.Transparency = 0.3
	item.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	item.Parent = parent
	return item
end

local function frame(parent, props)
	local item = Instance.new("Frame")
	item.BorderSizePixel = 0
	item.BackgroundColor3 = P.firDeep
	for key, value in pairs(props or {}) do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function label(parent, props)
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = UI_FONT
	item.TextColor3 = P.cream
	item.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in pairs(props or {}) do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function button(parent, props, onClick)
	local item = Instance.new("TextButton")
	item.BorderSizePixel = 0
	item.AutoButtonColor = false
	item.FontFace = UI_FONT
	item.TextColor3 = P.goldLight
	item.BackgroundColor3 = P.ruby
	-- TextScaled игнорировал TextSize: «Закрыто» и «В путь» были огромными.
	item.TextScaled = false
	item.TextWrapped = true
	for key, value in pairs(props or {}) do
		item[key] = value
	end
	item.Parent = parent
	corner(item, 10)
	if onClick then
		item.Activated:Connect(onClick)
	end
	return item
end

local function screenGui(name, displayOrder)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = displayOrder or 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	return gui
end

-- Загрузочный экран --------------------------------------------------

local function buildLoadingScreen()
	local gui = screenGui("LoadingScreen", 100)
	local root = frame(gui, {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = P.firDeep,
	})

	local title = label(root, {
		Name = "Title",
		Text = "ЗЛАТОЗИМЬЕ",
		FontFace = UI_FONT_HEAVY,
		TextColor3 = P.gold,
		TextSize = 64,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 80),
		Position = UDim2.new(0, 0, 0.34, 0),
	})

	label(root, {
		Name = "Subtitle",
		Text = "Рождественская Империя Сладостей",
		TextColor3 = P.cream,
		TextSize = 22,
		TextTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 0.34, 84),
	})

	local bar = frame(root, {
		Name = "Bar",
		Size = UDim2.new(0, 320, 0, 6),
		Position = UDim2.new(0.5, -160, 0.56, 0),
		BackgroundColor3 = P.ruby,
	})
	corner(bar, 3)

	local fill = frame(bar, {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = P.gold,
	})
	corner(fill, 3)

	local status = label(root, {
		Name = "Status",
		Text = "Загрузка профиля…",
		TextSize = 16,
		TextTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.new(0, 0, 0.56, 14),
	})

	return gui, { title = title, bar = bar, fill = fill, status = status }
end

-- Статус перехода ----------------------------------------------------

local function buildTeleportStatus()
	local gui = screenGui("TeleportStatus", 90)
	local panel = frame(gui, {
		Name = "Panel",
		Size = UDim2.new(0, 460, 0, 150),
		Position = UDim2.new(0.5, -230, 0.5, -75),
		BackgroundColor3 = P.firDeep,
		Visible = false,
	})
	corner(panel, 16)
	stroke(panel, P.gold, 3)

	local title = label(panel, {
		Name = "Title",
		Text = "Сани отправляются…",
		TextSize = 28,
		TextColor3 = P.gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -32, 0, 34),
		Position = UDim2.new(0, 16, 0, 18),
	})

	local message = label(panel, {
		Name = "Message",
		Text = "",
		TextSize = 17,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -32, 0, 40),
		Position = UDim2.new(0, 16, 0, 56),
	})

	local retry = button(panel, {
		Name = "Retry",
		Text = "Попробовать снова",
		TextSize = 18,
		Size = UDim2.new(0, 200, 0, 40),
		Position = UDim2.new(0.5, -200, 1, -52),
		Visible = false,
	})

	local lobby = button(panel, {
		Name = "Lobby",
		Text = "В лобби",
		TextSize = 18,
		BackgroundColor3 = P.fir,
		Size = UDim2.new(0, 180, 0, 40),
		Position = UDim2.new(0.5, 8, 1, -52),
		Visible = false,
	})

	return gui, {
		panel = panel,
		title = title,
		message = message,
		retry = retry,
		lobby = lobby,
	}
end

-- Экран выбора региона -----------------------------------------------

local function buildRegionSelection(onSelect)
	local gui = screenGui("RegionSelection", 50)
	gui.Enabled = false

	-- Панель тянется под экран (телефон), но не больше 760×520.
	local panel = frame(gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0.94, 0, 0.86, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = P.firDeep,
		BackgroundTransparency = 0.06,
	})
	corner(panel, 18)
	stroke(panel, P.gold, 3)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(760, 520)
	sizeLimit.Parent = panel

	local title = label(panel, {
		Name = "Title",
		Text = "КУДА ОТПРАВЯТСЯ САНИ?",
		TextSize = 30,
		TextColor3 = P.gold,
		Size = UDim2.new(1, -40, 0, 40),
		Position = UDim2.new(0, 20, 0, 16),
	})

	local close = button(panel, {
		Name = "Close",
		-- Символа «✕» нет в шрифте: кнопка была пустым квадратом.
		Text = "X",
		TextSize = 20,
		BackgroundColor3 = P.ruby,
		Size = UDim2.new(0, 36, 0, 36),
		Position = UDim2.new(1, -52, 0, 16),
	})

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.new(1, -40, 1, -96)
	list.Position = UDim2.new(0, 20, 0, 66)
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = P.gold
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local function render(regions)
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextButton") then
				child:Destroy()
			end
		end

		for index, region in ipairs(regions or {}) do
			local card = frame(list, {
				Name = region.Id,
				Size = UDim2.new(1, -12, 0, 84),
				BackgroundColor3 = region.IsCurrent and P.fir or P.firDeep,
				LayoutOrder = index,
			})
			corner(card, 12)
			stroke(card, region.IsOpen and P.gold or P.ruby, 2)

			label(card, {
				Name = "Name",
				Text = region.DisplayName,
				TextSize = 22,
				TextColor3 = region.IsOpen and P.goldLight or P.cream,
				Size = UDim2.new(1, -180, 0, 26),
				Position = UDim2.new(0, 14, 0, 10),
			})

			label(card, {
				Name = "Subtitle",
				Text = region.Subtitle or "",
				TextSize = 14,
				TextTransparency = 0.3,
				TextWrapped = true,
				Size = UDim2.new(1, -180, 0, 20),
				Position = UDim2.new(0, 14, 0, 36),
			})

			local statusText
			if region.IsOpen then
				statusText = "Открыто"
			elseif region.IsCurrent then
				statusText = "Вы здесь"
			elseif region.LockReason then
				statusText = region.LockReason
			else
				statusText = region.Requirements
			end

			label(card, {
				Name = "Status",
				Text = statusText,
				TextSize = 13,
				TextColor3 = region.IsOpen and P.ice or P.ruby,
				TextWrapped = true,
				Size = UDim2.new(1, -180, 0, 22),
				Position = UDim2.new(0, 14, 0, 58),
			})

			if region.IsCurrent then
				label(card, {
					Name = "Here",
					Text = "ВЫ ЗДЕСЬ",
					TextSize = 16,
					TextColor3 = P.gold,
					TextXAlignment = Enum.TextXAlignment.Right,
					Size = UDim2.new(0, 150, 0, 24),
					Position = UDim2.new(1, -164, 0, 30),
				})
			else
				local action = button(card, {
					Name = "Travel",
					Text = region.IsOpen and "В путь" or "Закрыто",
					TextSize = 18,
					BackgroundColor3 = region.IsOpen and P.ruby or P.fir,
					Size = UDim2.new(0, 150, 0, 44),
					Position = UDim2.new(1, -164, 0.5, -22),
				})
				if region.IsOpen then
					action.Activated:Connect(function()
						onSelect(region.Id)
					end)
				else
					action.TextTransparency = 0.35
				end
			end
		end
	end

	close.Activated:Connect(function()
		gui.Enabled = false
	end)

	return gui, { panel = panel, list = list, render = render, title = title }
end

-- HUD: ранг, деньги, репутация, регион, кнопки ------------------------

local function buildHud(onOpenRegions, onReturnLobby)
	local gui = screenGui("WorldHud", 30)

	local bar = frame(gui, {
		Name = "Bar",
		Size = UDim2.new(0, 560, 0, 74),
		Position = UDim2.new(0.5, -280, 0, 8),
		BackgroundColor3 = P.firDeep,
		BackgroundTransparency = 0.12,
	})
	corner(bar, 14)
	stroke(bar, P.gold, 2)

	local region = label(bar, {
		Name = "Region",
		Text = "—",
		TextSize = 20,
		TextColor3 = P.gold,
		Size = UDim2.new(0, 260, 0, 24),
		Position = UDim2.new(0, 14, 0, 8),
	})

	local rank = label(bar, {
		Name = "Rank",
		Text = "Ранг 1",
		TextSize = 14,
		TextTransparency = 0.2,
		Size = UDim2.new(0, 260, 0, 18),
		Position = UDim2.new(0, 14, 0, 32),
	})

	local coins = label(bar, {
		Name = "Coins",
		Text = "0 златников",
		TextSize = 18,
		TextColor3 = P.goldLight,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0, 200, 0, 24),
		Position = UDim2.new(1, -214, 0, 8),
	})

	local reputation = label(bar, {
		Name = "Reputation",
		Text = "Репутация 0",
		TextSize = 14,
		TextTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0, 200, 0, 18),
		Position = UDim2.new(1, -214, 0, 32),
	})

	local progress = frame(bar, {
		Name = "Progress",
		Size = UDim2.new(1, -28, 0, 6),
		Position = UDim2.new(0, 14, 1, -16),
		BackgroundColor3 = P.ruby,
	})
	corner(progress, 3)

	local fill = frame(progress, {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = P.gold,
	})
	corner(fill, 3)

	-- Кнопки действий.
	local regionsButton = button(gui, {
		Name = "OpenRegions",
		Text = "РЕГИОНЫ",
		TextSize = 18,
		Size = UDim2.new(0, 170, 0, 44),
		Position = UDim2.new(0, 16, 1, -60),
	})

	local lobbyButton = button(gui, {
		Name = "ReturnLobby",
		Text = "В ЛОББИ",
		TextSize = 18,
		BackgroundColor3 = P.fir,
		Size = UDim2.new(0, 150, 0, 44),
		Position = UDim2.new(0, 196, 1, -60),
	})

	local eventPanel = frame(gui, {
		Name = "EventPanel",
		Size = UDim2.new(0, 300, 0, 84),
		Position = UDim2.new(1, -316, 1, -96),
		BackgroundColor3 = P.firDeep,
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	corner(eventPanel, 12)
	stroke(eventPanel, P.gold, 2)

	local eventName = label(eventPanel, {
		Name = "EventName",
		Text = "Праздничный заказ",
		TextSize = 15,
		TextColor3 = P.gold,
		Size = UDim2.new(1, -20, 0, 20),
		Position = UDim2.new(0, 10, 0, 8),
	})

	local eventProgress = label(eventPanel, {
		Name = "EventProgress",
		Text = "0 / 0",
		TextSize = 14,
		TextTransparency = 0.2,
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.new(0, 10, 0, 30),
	})

	local eventBar = frame(eventPanel, {
		Name = "Bar",
		Size = UDim2.new(1, -20, 0, 6),
		Position = UDim2.new(0, 10, 0, 52),
		BackgroundColor3 = P.ruby,
	})
	corner(eventBar, 3)

	local eventFill = frame(eventBar, {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = P.gold,
	})
	corner(eventFill, 3)

	local mine = label(eventPanel, {
		Name = "Mine",
		Text = "Ваш вклад: 0",
		TextSize = 12,
		TextTransparency = 0.35,
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.new(0, 10, 0, 62),
	})

	regionsButton.Activated:Connect(onOpenRegions)
	lobbyButton.Activated:Connect(onReturnLobby)

	return gui, {
		bar = bar,
		region = region,
		rank = rank,
		coins = coins,
		reputation = reputation,
		fill = fill,
		eventPanel = eventPanel,
		eventName = eventName,
		eventProgress = eventProgress,
		eventFill = eventFill,
		mine = mine,
		lobbyButton = lobbyButton,
	}
end
-- Уведомления --------------------------------------------------------

local function buildNotifications()
	local gui = screenGui("WorldNotifications", 80)
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Size = UDim2.new(0, 380, 1, -160)
	list.Position = UDim2.new(1, -400, 0, 96)
	list.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = list

	local function push(text, kind)
		local card = frame(list, {
			Name = "Notice",
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = kind == "Error" and P.ruby or P.firDeep,
			BackgroundTransparency = 0.1,
		})
		corner(card, 10)
		stroke(card, kind == "Error" and P.ruby or P.gold, 2)

		label(card, {
			Text = tostring(text),
			TextSize = 15,
			TextWrapped = true,
			Size = UDim2.new(1, -20, 1, -12),
			Position = UDim2.new(0, 10, 0, 6),
		})

		task.delay(6, function()
			if card.Parent then
				card:Destroy()
			end
		end)
	end

	return gui, push
end

-- Логика клиента -----------------------------------------------------

local function updateHud(profile, currentRegionId)
	if not ui then
		return
	end
	local parts = ui.hudParts

	local definition = RegionConfig.Get(currentRegionId or (profile and profile.World and profile.World.CurrentRegionId))
	parts.region.Text = definition and definition.DisplayName or "—"

	if profile then
		local coins = (profile.Currencies and profile.Currencies.Coins) or 0
		local rank = (profile.Progression and profile.Progression.Rank) or 1
		local reputation = (profile.Progression and profile.Progression.Reputation) or 0
		parts.coins.Text = string.format("%d златников", coins)
		parts.rank.Text = string.format("Ранг %d", rank)
		parts.reputation.Text = string.format("Репутация %d", reputation)

		-- Полоса: грубая оценка прогресса к следующему рангу (капитал).
		local thresholds = { 500, 2500, 8000, 20000, 50000, 120000, 250000, 500000, 1000000 }
		local nextThreshold = thresholds[rank] or 1000000
		parts.fill.Size = UDim2.fromScale(math.clamp(coins / nextThreshold, 0, 1), 1)
	end
end

local function updateEventHud(event)
	if not ui then
		return
	end
	local parts = ui.hudParts
	if not event or not event.EventId then
		parts.eventPanel.Visible = false
		return
	end

	parts.eventPanel.Visible = true
	parts.eventName.Text = event.Name or "Праздничный заказ"
	parts.eventProgress.Text = string.format("%d / %d", event.Progress or 0, event.Goal or 0)
	parts.eventFill.Size = UDim2.fromScale(math.clamp((event.Progress or 0) / math.max(1, event.Goal or 1), 0, 1), 1)
	parts.mine.Text = string.format("Ваш вклад: %d", event.MyContribution or 0)
end

function Client.HideLoading()
	if ui and ui.loading then
		if ui.loadingParts then
			ui.loadingParts.fill.Size = UDim2.fromScale(1, 1)
		end
		task.delay(0.4, function()
			if ui.loading then
				ui.loading.Enabled = false
			end
		end)
	end
end

function Client.ShowTeleportStatus(payload)
	if not ui then
		return
	end
	local parts = ui.teleportParts
	local state = payload and payload.State or "Idle"

	if state == "Traveling" then
		parts.panel.Visible = true
		parts.title.Text = "Сани в пути…"
		parts.title.TextColor3 = P.gold
		parts.message.Text = payload.Message or ("Переход в регион «" .. tostring(payload.RegionName or "") .. "»")
		parts.retry.Visible = false
		parts.lobby.Visible = false
	elseif state == "Failed" then
		parts.panel.Visible = true
		parts.title.Text = "Сани не доехали"
		parts.title.TextColor3 = P.ruby
		parts.message.Text = payload.Message or "Прогресс сохранён"
		parts.retry.Visible = true
		parts.lobby.Visible = true
	else
		parts.panel.Visible = false
	end
end

function Client.RefreshRegions()
	if not ui then
		return
	end
	task.spawn(function()
		local remote = WorldRemotes.Get("RequestRegionInfo")
		if not remote then
			return
		end
		local ok, result = pcall(function()
			return remote:InvokeServer()
		end)
		-- Профиль ещё грузится на сервере (или запрос слишком частый):
		-- пока экран загрузки открыт, просто спрашиваем ещё раз.
		if ok and type(result) == "table" and not result.Ok and not Client.state.ready
			and (result.Reason == "ProfileNotLoaded" or result.Reason == "RateLimited") then
			task.delay(1, Client.RefreshRegions)
			return
		end
		if not ok or type(result) ~= "table" or not result.Ok then
			if ui.push then
				ui.push("Не удалось получить список регионов", "Error")
			end
			return
		end

		Client.state.regions = result.Regions or {}
		Client.state.profile = result.Profile
		Client.state.event = result.Event
		Client.state.ready = true

		ui.selectionParts.render(Client.state.regions)
		updateHud(result.Profile, result.CurrentRegionId)
		updateEventHud(result.Event)

		-- Кнопка «В лобби» нужна только вне лобби.
		ui.hudParts.lobbyButton.Visible = (result.CurrentRegionId ~= "Lobby")
		Client.HideLoading()
	end)
end

function Client.RequestTravel(regionId)
	task.spawn(function()
		local remote = WorldRemotes.Get("RequestTeleport")
		if not remote then
			return
		end
		local ok, result = pcall(function()
			return remote:InvokeServer("teleport", regionId)
		end)
		if not ok then
			if ui and ui.push then
				ui.push("Сервер не ответил на запрос перехода", "Error")
			end
			return
		end
		if type(result) ~= "table" then
			return
		end
		if result.Ok then
			if ui then
				ui.selection.Enabled = false
			end
			Client.ShowTeleportStatus({ State = "Traveling", RegionId = regionId, Message = result.Message })
		else
			if ui and ui.push then
				ui.push(result.Message or "Переход недоступен", "Error")
			end
			Client.ShowTeleportStatus({ State = "Failed", Message = result.Message })
			Client.RefreshRegions()
		end
	end)
end

-- Подписки на серверные события.
function Client.BindRemotes(remotes)
	remotes.TeleportStatus.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.State == "Arrived" then
			if ui and ui.push then
				ui.push(payload.Message or "Добро пожаловать", "Info")
			end
			Client.ShowTeleportStatus({ State = "Idle" })
			Client.RefreshRegions()
		else
			Client.ShowTeleportStatus(payload)
		end
	end)

	remotes.GlobalEventSignal.OnClientEvent:Connect(function(eventState)
		if type(eventState) == "table" then
			Client.state.event = eventState
			updateEventHud(eventState)
		end
	end)

	remotes.ProfileSync.OnClientEvent:Connect(function(profile)
		if type(profile) == "table" then
			Client.state.profile = profile
			updateHud(profile)
		end
	end)

	remotes.WorldNotice.OnClientEvent:Connect(function(payload)
		if not ui or type(payload) ~= "table" then
			return
		end
		ui.push(payload.Text or "", payload.Kind or "Info")
	end)

	-- Кнопки экрана статуса перехода.
	if ui then
		ui.teleportParts.retry.Activated:Connect(function()
			Client.RefreshRegions()
			ui.selection.Enabled = true
			Client.ShowTeleportStatus({ State = "Idle" })
		end)
		ui.teleportParts.lobby.Activated:Connect(function()
			Client.RequestTravel("Lobby")
		end)
	end
end
-- Запуск клиента.
function Client.Start()
	local remotes = {
		RequestRegionInfo = WorldRemotes.Get("RequestRegionInfo"),
		RequestTeleport = WorldRemotes.Get("RequestTeleport"),
		TeleportStatus = WorldRemotes.Get("TeleportStatus"),
		GlobalEventSignal = WorldRemotes.Get("GlobalEventSignal"),
		WorldNotice = WorldRemotes.Get("WorldNotice"),
		ProfileSync = WorldRemotes.Get("ProfileSync"),
	}

	if not remotes.RequestRegionInfo or not remotes.RequestTeleport then
		warn("[WorldClient] remote-объекты не найдены — сервер не запущен")
		return
	end

	local loadingGui, loading = buildLoadingScreen()
	local teleportGui, teleport = buildTeleportStatus()
	local selectionGui, selection = buildRegionSelection(function(regionId)
		Client.RequestTravel(regionId)
	end)
	local notificationsGui, push = buildNotifications()

	local hudGui, hud = buildHud(function()
		selectionGui.Enabled = true
		Client.RefreshRegions()
	end, function()
		Client.RequestTravel("Lobby")
	end)

	ui = {
		loading = loadingGui,
		loadingParts = loading,
		teleport = teleportGui,
		teleportParts = teleport,
		selection = selectionGui,
		selectionParts = selection,
		notifications = notificationsGui,
		hud = hudGui,
		hudParts = hud,
		push = push,
	}

	-- Прогресс загрузки: полоса идёт, пока профиль не пришёл.
	task.spawn(function()
		local t = 0
		while not Client.state.ready and loadingGui.Parent do
			t = math.min(0.9, t + 0.06)
			loading.fill.Size = UDim2.fromScale(t, 1)
			task.wait(0.2)
		end
	end)

	-- Станция саней в мире: подсказка «E — Выбрать направление» открывает
	-- тот же список регионов, что и кнопка «РЕГИОНЫ».
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("TravelStation") then
			selectionGui.Enabled = true
			Client.RefreshRegions()
		end
	end)

	Client.BindRemotes(remotes)
	Client.RefreshRegions()
end

return Client

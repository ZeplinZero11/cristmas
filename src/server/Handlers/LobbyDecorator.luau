--[[
	LobbyDecorator — наполняет карту живыми данными: табло рейсов,
	часы праздника. Работает только в лобби и только для отображения.

	Клиент не может изменить содержимое табло: его пишет сервер по профилю.
]]

local CollectionService = game:GetService("CollectionService")

local RegionConfig = require(game.ReplicatedStorage.Shared.Config.RegionConfig)
local ChristmasTree = require(script.Parent.Parent.Map.ChristmasTree)

local LobbyDecorator = {}

local function findFirstByName(parent, name)
	if not parent then
		return nil
	end
	for _, child in ipairs(parent:GetDescendants()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

-- Табло рейсов: каждый регион отдельной строкой со статусом.
function LobbyDecorator.UpdateBoard(regions)
	local mapRoot = game.Workspace:FindFirstChild("Map")
	if not mapRoot then
		return
	end

	local board = findFirstByName(mapRoot, "BoardText")
	if not board then
		return
	end

	local lines = { "ТАБЛО РЕЙСОВ" }
	local sorted = {}
	for _, region in ipairs(regions or {}) do
		table.insert(sorted, region)
	end
	table.sort(sorted, function(a, b)
		return (a.RequiredRank or 1) < (b.RequiredRank or 1)
	end)

	-- Табло общее для всех игроков: показывает, ходят ли сани в регион
	-- и с какого ранга он открывается. Личный доступ — в клиентском списке.
	for _, region in ipairs(sorted) do
		local status = region.IsOpen and "ОТПРАВЛЕНИЕ" or "ГОТОВИТСЯ"
		table.insert(lines, string.format("%s — %s · ранг %d", region.DisplayName, status, region.RequiredRank or 1))
	end

	board.Text = table.concat(lines, "\n")
end

-- Часы праздника: обратный отсчёт до конца сезонного события.
function LobbyDecorator.UpdateClock(eventState)
	local mapRoot = game.Workspace:FindFirstChild("Map")
	if not mapRoot then
		return
	end

	local clockText = findFirstByName(mapRoot, "ClockText")
	if not clockText then
		return
	end

	if not eventState or not eventState.EndsAt then
		clockText.Text = "--:--"
		return
	end

	local remaining = math.max(0, (tonumber(eventState.EndsAt) or 0) - os.time())
	local days = math.floor(remaining / 86400)
	local hours = math.floor((remaining % 86400) / 3600)
	local minutes = math.floor((remaining % 3600) / 60)

	if days > 0 then
		clockText.Text = string.format("%dд %02dч", days, hours)
	else
		clockText.Text = string.format("%02d:%02d", hours, minutes)
	end
end

-- Подписи станций: название региона + требование. Пишет сервер.
function LobbyDecorator.UpdateStations(regions)
	local stations = CollectionService:GetTagged("TravelStation")
	local byId = {}
	for _, region in ipairs(regions or {}) do
		byId[region.Id] = region
	end

	for _, station in ipairs(stations) do
		local destination = station:GetAttribute("DestinationRegionId")
		local region = byId[destination]
		if region then
			station:SetAttribute("DisplayName", region.DisplayName)
			station:SetAttribute("RequirementsText", region.Requirements)
			station:SetAttribute("IsUnlocked", region.IsOpen == true)
		end
	end
end

-- Главная ёлка наряжается по мере выполнения общего заказа сервера.
function LobbyDecorator.UpdateTree(eventState)
	local goal = eventState and tonumber(eventState.Goal) or 0
	local progress = eventState and tonumber(eventState.Progress) or 0
	ChristmasTree.SetProgress(goal > 0 and progress / goal or 0)
end

function LobbyDecorator.Refresh(regions, eventState)
	LobbyDecorator.UpdateTree(eventState)
	LobbyDecorator.UpdateBoard(regions)
	LobbyDecorator.UpdateClock(eventState)
	LobbyDecorator.UpdateStations(regions)
end

return LobbyDecorator
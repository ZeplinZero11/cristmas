--[[
	WorldRemotes — единый список remote-объектов мира и их создание.
	Сервер вызывает WorldRemotes.Ensure() при старте; клиент — WorldRemotes.Get(name).
	Здесь нет данных: только имена и контейнер, поэтому модуль безопасен для клиента.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldRemotes = {}

WorldRemotes.FolderName = "Remotes"

WorldRemotes.Names = {
	RequestRegionInfo = "RequestRegionInfo", -- RemoteFunction: список регионов для игрока
	RequestTeleport = "RequestTeleport", -- RemoteFunction: начать переход
	RequestCraft = "RequestCraft", -- RemoteFunction: производство, склад, поставки
	GlobalEventSignal = "GlobalEventSignal", -- RemoteEvent: сервер -> клиент, событие
	TeleportStatus = "TeleportStatus", -- RemoteEvent: сервер -> клиент, состояние перехода
	WorldNotice = "WorldNotice", -- RemoteEvent: сервер -> клиент, уведомление
	ProfileSync = "ProfileSync", -- RemoteEvent: сервер -> клиент, безопасный срез профиля
}

WorldRemotes.Kinds = {
	RequestRegionInfo = "RemoteFunction",
	RequestTeleport = "RemoteFunction",
	RequestCraft = "RemoteFunction",
	GlobalEventSignal = "RemoteEvent",
	TeleportStatus = "RemoteEvent",
	WorldNotice = "RemoteEvent",
	ProfileSync = "RemoteEvent",
}

local function folder()
	local existing = ReplicatedStorage:FindFirstChild(WorldRemotes.FolderName)
	if existing then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = WorldRemotes.FolderName
	created.Parent = ReplicatedStorage
	return created
end

-- Только сервер: создаёт отсутствующие remote-объекты и возвращает таблицу.
function WorldRemotes.Ensure()
	assert(game:GetService("RunService"):IsServer(), "WorldRemotes.Ensure доступен только на сервере")

	local parent = folder()
	local remotes = {}

	for name, kind in pairs(WorldRemotes.Kinds) do
		local existing = parent:FindFirstChild(name)
		if existing and existing.ClassName ~= kind then
			existing:Destroy()
			existing = nil
		end
		if not existing then
			existing = Instance.new(kind)
			existing.Name = name
			existing.Parent = parent
		end
		remotes[name] = existing
	end

	return remotes
end

-- Клиент: ждём появления (сервер может стартовать чуть позже).
function WorldRemotes.Get(name, timeout)
	local parent = ReplicatedStorage:WaitForChild(WorldRemotes.FolderName, timeout or 20)
	if not parent then
		return nil
	end
	return parent:WaitForChild(name, timeout or 20)
end

return WorldRemotes

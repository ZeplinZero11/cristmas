--[[
	WorldConfig — реестр Places одного Roblox Universe и общие настройки мира.
	Только данные: PlaceId, режимы серверов, ключи DataStore, топики MessagingService,
	параметры Streaming и переходов. Модуль безопасен для клиента.
]]

local WorldConfig = {}

WorldConfig.SchemaVersion = 2
WorldConfig.UniverseName = "Snowglobe Sweets: Christmas Empire"
WorldConfig.UniverseNameRu = "Рождественская Империя Сладостей"
WorldConfig.GameBrand = "ЗЛАТОЗИМЬЕ"

-- Идентификаторы регионов (порядок открытия) --------------------------
WorldConfig.LobbyRegionId = "Lobby"
WorldConfig.DefaultRegionId = "OldSnowfall"

WorldConfig.RegionOrder = {
	"OldSnowfall",
	"CaramelMarket",
	"GingerbreadBoulevard",
	"NorthernSugarDocks",
	"ThousandFirs",
	"IcyGlazePalace",
	"NewYearCapital",
}

-- DataStore ----------------------------------------------------------
WorldConfig.ProfileStoreName = "GoldenWinter_v1"
WorldConfig.SessionLockStoreName = "GoldenWinter_Locks_v1"
WorldConfig.EventStateStoreName = "GoldenWinter_Events_v1"
WorldConfig.ProfileKeyPrefix = "User_"
WorldConfig.SessionLockKeyPrefix = "Lock_User_"
WorldConfig.SessionLockTtl = 120

-- MessagingService ---------------------------------------------------
WorldConfig.Topics = {
	GlobalEvent = "ChristmasEmpire_GlobalEvent_v1",
	Announcements = "ChristmasEmpire_Announcements_v1",
	ServerStatus = "ChristmasEmpire_ServerStatus_v1",
	SeasonState = "ChristmasEmpire_SeasonState_v1",
}

-- Сервер -------------------------------------------------------------
WorldConfig.Server = {
	MaxPlayers = 24,
	HeartbeatInterval = 20,
	RegistryTtl = 90,
	RegistryStoreName = "GoldenWinter_Registry_v1",
	SaveRetries = 3,
	AutosaveInterval = 45,
	EventPollInterval = 30,
}

-- Streaming ----------------------------------------------------------
WorldConfig.Streaming = {
	Enabled = true,
	MinRadius = 128,
	TargetRadius = 512,
}

-- Переходы -----------------------------------------------------------
WorldConfig.Travel = {
	PendingTimeout = 100,
	Cooldown = 6,
	MaxAttemptsPerMinute = 4,
	ResultWait = 25,
	TokenLength = 12,
}

WorldConfig.VerboseLogs = game:GetService("RunService"):IsStudio()

return WorldConfig
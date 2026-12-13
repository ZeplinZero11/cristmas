--[[
	WorldTypes — типы мира: регионы, профиль, порталы, события, реестр серверов.
	Используется как документация и как контракт между сервером и клиентом.
	Luau-типы не влияют на рантайм, но фиксируют форму данных.
]]

export type RegionId = string
export type PlaceId = number
export type TravelId = string
export type EventId = string

export type Palette = {
	base: Color3,
	accent: Color3,
	secondary: Color3,
}

export type RegionZone = {
	name: string,
	label: string,
}

export type RegionDefinition = {
	Id: RegionId,
	DisplayName: string,
	Subtitle: string,
	RequiredRank: number,
	RequiredReputation: number,
	RequiredQuest: string?,
	PrevRegion: RegionId?,
	Theme: string,
	Palette: Palette,
	PortalType: string,
	SpawnName: string,
	ArrivalSpawnName: string?,
	Affinity: string,
	NPCBudget: number,
	MaxParticles: number,
	Buildings: number,
	Trees: number,
	Lamps: number,
	Roads: boolean,
	Zones: { RegionZone },
}

export type PlaceEntry = {
	PlaceId: PlaceId,
	PlaceIdStatus: string, -- "TODO" | "READY" | "DISABLED"
	Note: string?,
}

export type PendingTravelStatus = "Pending" | "Arrived" | "Failed" | "Expired" | "Aborted"

export type PendingTravel = {
	Id: TravelId,
	FromRegion: RegionId,
	ToRegion: RegionId,
	RequestedAt: number,
	ExpiresAt: number,
	Status: PendingTravelStatus,
}

export type Currencies = {
	Coins: number,
	PremiumCurrency: number,
	EventCurrency: number,
}

export type Progression = {
	Rank: number,
	XP: number,
	Reputation: number,
	HolidayFame: number,
}

export type WorldState = {
	CurrentRegionId: RegionId,
	UnlockedRegions: { [RegionId]: boolean },
	CompletedQuests: { [string]: boolean },
	ActiveQuests: { [string]: any },
	StoryChapter: number,
}

export type SessionState = {
	LastPlaceId: PlaceId,
	LastRegionId: RegionId,
	PendingTravel: PendingTravel?,
}

export type Settings = {
	MusicEnabled: boolean,
	EffectsEnabled: boolean,
	ReducedParticles: boolean,
}

export type Profile = {
	SchemaVersion: number,
	Currencies: Currencies,
	Progression: Progression,
	World: WorldState,
	Recipes: { Unlocked: { [string]: boolean }, Levels: { [string]: number } },
	Inventory: { Ingredients: { [string]: number }, Products: { [string]: number }, GiftBoxes: { [string]: number } },
	Businesses: { [string]: any },
	Staff: { [string]: any },
	Achievements: { [string]: boolean },
	Statistics: {
		ProductsSold: number,
		ProductsCreated: number,
		MoneyEarned: number,
		CustomersServed: number,
	},
	Session: SessionState,
	Settings: Settings,
	CorruptedBackup: string?,
}

export type PortalAttributes = {
	DestinationRegionId: RegionId,
	DestinationPlaceId: PlaceId,
	RequiredRank: number,
	RequiredReputation: number,
	RequiredQuest: string?,
	IsUnlocked: boolean,
	PortalType: string,
	SpawnName: string,
}

-- То, что сервер отдаёт клиенту о регионе: без внутренних данных профиля.
export type RegionView = {
	Id: RegionId,
	DisplayName: string,
	Subtitle: string,
	RequiredRank: number,
	RequiredReputation: number,
	RequiredQuest: string?,
	Requirements: string,
	IsUnlocked: boolean,
	IsPlayable: boolean,
	IsCurrent: boolean,
	LockReason: string?,
	PortalType: string,
	Theme: string,
}

export type TravelResult = {
	Ok: boolean,
	Code: string, -- "Started" | "Denied" | "Unavailable" | "Throttled" | "SaveFailed" | "UnknownRegion"
	Message: string,
	RegionId: RegionId?,
	TravelId: TravelId?,
}

export type ServerEntry = {
	RegionId: RegionId,
	PlaceId: PlaceId,
	JobId: string,
	PlayerCount: number,
	MaxPlayers: number,
	ServerMode: string,
	Available: boolean,
	LastHeartbeat: number,
}

export type GlobalEventState = {
	EventId: EventId,
	State: string, -- "Active" | "Completed" | "Scheduled"
	StartedAt: number,
	EndsAt: number,
	Payload: { [string]: any }?,
}

return {}

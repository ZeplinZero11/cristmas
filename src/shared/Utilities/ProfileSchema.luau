--[[
	ProfileSchema — форма профиля и миграция.
	Профиль общий для всех Places: эта функция вызывается и при загрузке,
	и при сохранении, поэтому форма всегда одна и та же.
	Старые плоские поля (money, fame, district, upgrades…) сохраняются как есть:
	на них держится геймплей этапа 3–4.
]]

local ProfileSchema = {}

ProfileSchema.Version = 1

local INGREDIENTS = { "syrup", "crystal", "cocoa", "berry", "aurora" }

local function num(value, default)
	if type(value) == "number" and value == value then
		return value
	end
	return default or 0
end

local function bool(value, default)
	if type(value) == "boolean" then
		return value
	end
	return default or false
end

local function map(value)
	if type(value) == "table" then
		return value
	end
	return {}
end

function ProfileSchema.Default()
	local ingredients = {}
	for _, id in ipairs(INGREDIENTS) do
		ingredients[id] = 0
	end

	return {
		SchemaVersion = ProfileSchema.Version,

		Currencies = { Coins = 60, PremiumCurrency = 0, EventCurrency = 0 },
		Progression = { Rank = 1, XP = 0, Reputation = 0, HolidayFame = 0 },
		World = {
			CurrentRegionId = "OldSnowfall",
			UnlockedRegions = { OldSnowfall = true },
			CompletedQuests = {},
			ActiveQuests = {},
			EventContributions = {},
			StoryChapter = 1,
		},
		Recipes = { Unlocked = {}, Levels = {} },
		Inventory = { Ingredients = ingredients, Products = {}, GiftBoxes = {} },
		Businesses = {},
		Staff = {},
		Achievements = {},
		Statistics = {
			ProductsSold = 0,
			ProductsCreated = 0,
			MoneyEarned = 0,
			CustomersServed = 0,
		},
		Session = { LastPlaceId = 0, LastRegionId = "OldSnowfall", PendingTravel = nil },
		Settings = { MusicEnabled = true, EffectsEnabled = true, ReducedParticles = false },
	}
end

-- Приводит любые данные к валидной форме профиля.
-- Возвращает profile, wasRepaired.
function ProfileSchema.Normalize(raw)
	local default = ProfileSchema.Default()

	if type(raw) ~= "table" then
		return default, true
	end

	local wasRepaired = false

	if type(raw.Currencies) ~= "table" then
		-- Миграция из старой плоской схемы этапа 3: money.
		if num(raw.money, -1) >= 0 then
			raw.Currencies = {
				Coins = num(raw.money, default.Currencies.Coins),
				PremiumCurrency = 0,
				EventCurrency = 0,
			}
		else
			raw.Currencies = default.Currencies
		end
		wasRepaired = true
	end

	if type(raw.Progression) ~= "table" then
		-- Миграция: fame -> репутация, rankIndex -> ранг.
		if num(raw.fame, -1) >= 0 then
			raw.Progression = {
				Rank = math.max(1, num(raw.rankIndex, 1)),
				XP = 0,
				Reputation = num(raw.fame, 0),
				HolidayFame = num(raw.fame, 0),
			}
		else
			raw.Progression = default.Progression
		end
		wasRepaired = true
	end

	if type(raw.World) ~= "table" then
		raw.World = default.World
		wasRepaired = true
	end

	raw.Currencies.Coins = num(raw.Currencies.Coins, 0)
	raw.Currencies.PremiumCurrency = num(raw.Currencies.PremiumCurrency, 0)
	raw.Currencies.EventCurrency = num(raw.Currencies.EventCurrency, 0)

	raw.Progression.Rank = math.max(1, num(raw.Progression.Rank, 1))
	raw.Progression.XP = num(raw.Progression.XP, 0)
	raw.Progression.Reputation = num(raw.Progression.Reputation, 0)
	raw.Progression.HolidayFame = num(raw.Progression.HolidayFame, 0)

	raw.World.UnlockedRegions = map(raw.World.UnlockedRegions)
	if raw.World.UnlockedRegions.OldSnowfall == nil then
		raw.World.UnlockedRegions.OldSnowfall = true
	end
	raw.World.CompletedQuests = map(raw.World.CompletedQuests)
	raw.World.ActiveQuests = map(raw.World.ActiveQuests)
	raw.World.EventContributions = map(raw.World.EventContributions)
	raw.World.StoryChapter = math.max(1, num(raw.World.StoryChapter, 1))
	if type(raw.World.CurrentRegionId) ~= "string" then
		raw.World.CurrentRegionId = default.World.CurrentRegionId
		wasRepaired = true
	end

	raw.Recipes = map(raw.Recipes)
	raw.Recipes.Unlocked = map(raw.Recipes.Unlocked)
	raw.Recipes.Levels = map(raw.Recipes.Levels)

	raw.Inventory = map(raw.Inventory)
	raw.Inventory.Ingredients = map(raw.Inventory.Ingredients)
	raw.Inventory.Products = map(raw.Inventory.Products)
	raw.Inventory.GiftBoxes = map(raw.Inventory.GiftBoxes)
	for _, id in ipairs(INGREDIENTS) do
		raw.Inventory.Ingredients[id] = num(raw.Inventory.Ingredients[id], 0)
	end

	raw.Businesses = map(raw.Businesses)
	raw.Staff = map(raw.Staff)
	raw.Achievements = map(raw.Achievements)

	if type(raw.Statistics) ~= "table" then
		raw.Statistics = default.Statistics
		wasRepaired = true
	end
	raw.Statistics.ProductsSold = num(raw.Statistics.ProductsSold, 0)
	raw.Statistics.ProductsCreated = num(raw.Statistics.ProductsCreated, 0)
	raw.Statistics.MoneyEarned = num(raw.Statistics.MoneyEarned, 0)
	raw.Statistics.CustomersServed = num(raw.Statistics.CustomersServed, 0)

	if type(raw.Session) ~= "table" then
		raw.Session = default.Session
		wasRepaired = true
	end
	raw.Session.LastPlaceId = num(raw.Session.LastPlaceId, 0)
	if type(raw.Session.LastRegionId) ~= "string" then
		raw.Session.LastRegionId = raw.World.CurrentRegionId
	end
	if raw.Session.PendingTravel ~= nil and type(raw.Session.PendingTravel) ~= "table" then
		raw.Session.PendingTravel = nil
		wasRepaired = true
	end

	if type(raw.Settings) ~= "table" then
		raw.Settings = default.Settings
		wasRepaired = true
	end
	raw.Settings.MusicEnabled = bool(raw.Settings.MusicEnabled, true)
	raw.Settings.EffectsEnabled = bool(raw.Settings.EffectsEnabled, true)
	raw.Settings.ReducedParticles = bool(raw.Settings.ReducedParticles, false)

	if raw.SchemaVersion ~= ProfileSchema.Version then
		raw.SchemaVersion = ProfileSchema.Version
		wasRepaired = true
	end

	return raw, wasRepaired
end

-- Срез для клиента: только то, что можно показывать, без служебных полей.
function ProfileSchema.ToClient(profile)
	if type(profile) ~= "table" then
		return nil
	end
	return {
		Currencies = {
			Coins = num(profile.Currencies and profile.Currencies.Coins, 0),
			PremiumCurrency = num(profile.Currencies and profile.Currencies.PremiumCurrency, 0),
			EventCurrency = num(profile.Currencies and profile.Currencies.EventCurrency, 0),
		},
		Progression = {
			Rank = math.max(1, num(profile.Progression and profile.Progression.Rank, 1)),
			Reputation = num(profile.Progression and profile.Progression.Reputation, 0),
			HolidayFame = num(profile.Progression and profile.Progression.HolidayFame, 0),
		},
		World = {
			CurrentRegionId = (profile.World and profile.World.CurrentRegionId) or "OldSnowfall",
			UnlockedRegions = map(profile.World and profile.World.UnlockedRegions),
			EventContributions = map(profile.World and profile.World.EventContributions),
			StoryChapter = math.max(1, num(profile.World and profile.World.StoryChapter, 1)),
		},
		Settings = {
			MusicEnabled = bool(profile.Settings and profile.Settings.MusicEnabled, true),
			EffectsEnabled = bool(profile.Settings and profile.Settings.EffectsEnabled, true),
			ReducedParticles = bool(profile.Settings and profile.Settings.ReducedParticles, false),
		},
	}
end

return ProfileSchema

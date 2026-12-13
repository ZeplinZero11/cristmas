--[[
	ResourceConfig — ресурсы и поставщики (этап 6).

	Ресурсы: 12 видов, у каждого базовая цена, вес, категория, редкость.
	Поставщики: 8 уровней качества. Поля поставщика:
		priceMultiplier  — множитель базовой цены;
		qualityBonus     — вклад в качество партии (0..1);
		stockMultiplier  — размер партии;
		deliveryTime     — базовая задержка доставки (сек);
		delayChance      — шанс случайной задержки;
		badQualityChance — шанс испорченной партии;
		bulkDiscount     — скидка за объём;
		bulkStep         — через сколько единиц начинается скидка;
		offers           — какие ресурсы доступны;
		contracts        — доступные контракты.
]]

local ResourceConfig = {}

ResourceConfig.SchemaVersion = 1

ResourceConfig.Resources = {
	sugar = { name = "Сахар", basePrice = 3, weight = 1, category = "base", rarity = "Common" },
	cocoa = { name = "Какао-бобы", basePrice = 9, weight = 2, category = "base", rarity = "Common" },
	milk = { name = "Молоко", basePrice = 5, weight = 2, category = "dairy", rarity = "Common" },
	cream = { name = "Сливки", basePrice = 8, weight = 2, category = "dairy", rarity = "Common" },
	flour = { name = "Мука", basePrice = 4, weight = 1, category = "base", rarity = "Common" },
	fruit = { name = "Фрукты", basePrice = 7, weight = 2, category = "produce", rarity = "Common" },
	berry = { name = "Ягоды", basePrice = 11, weight = 1, category = "produce", rarity = "Fine" },
	nut = { name = "Орехи", basePrice = 13, weight = 1, category = "produce", rarity = "Fine" },
	vanilla = { name = "Ваниль", basePrice = 24, weight = 1, category = "spice", rarity = "Rare" },
	mint = { name = "Мята", basePrice = 10, weight = 1, category = "spice", rarity = "Fine" },
	caramel_syrup = { name = "Карамельный сироп", basePrice = 16, weight = 2, category = "syrup", rarity = "Fine" },
	magic = { name = "Магический ингредиент", basePrice = 120, weight = 1, category = "magic", rarity = "Legendary" },
}

ResourceConfig.ResourceOrder = {
	"sugar", "cocoa", "milk", "cream", "flour",
	"fruit", "berry", "nut", "vanilla", "mint",
	"caramel_syrup", "magic",
}

-- Сезонность: в эти сезоны ресурс дешевле и доступнее.
ResourceConfig.Seasonal = {
	berry = "Summer",
	fruit = "Summer",
	mint = "Winter",
	vanilla = "Autumn",
	cocoa = "Autumn",
	magic = "Winter",
}

ResourceConfig.Suppliers = {
	{
		id = "street_vendor",
		name = "Дешёвый уличный поставщик",
		tier = 1,
		unlockRank = 1,
		priceMultiplier = 0.72,
		qualityBonus = 0.05,
		stockMultiplier = 0.6,
		deliveryTime = 20,
		delayChance = 0.30,
		badQualityChance = 0.28,
		bulkDiscount = 0.02,
		bulkStep = 50,
		offers = { "sugar", "flour", "milk", "fruit" },
		contracts = {},
		flavor = "Дёшево, но партия почти всегда с сюрпризом",
	},
	{
		id = "market_farmer",
		name = "Рыночный фермер",
		tier = 2,
		unlockRank = 2,
		priceMultiplier = 0.92,
		qualityBonus = 0.18,
		stockMultiplier = 1.0,
		deliveryTime = 25,
		delayChance = 0.18,
		badQualityChance = 0.14,
		bulkDiscount = 0.03,
		bulkStep = 60,
		offers = { "milk", "cream", "fruit", "berry", "flour" },
		contracts = { "farm_weekly" },
		flavor = "Свежие продукты прямо с рынка",
	},
	{
		id = "regional_distributor",
		name = "Региональный дистрибьютор",
		tier = 3,
		unlockRank = 4,
		priceMultiplier = 1.00,
		qualityBonus = 0.30,
		stockMultiplier = 1.8,
		deliveryTime = 30,
		delayChance = 0.12,
		badQualityChance = 0.09,
		bulkDiscount = 0.05,
		bulkStep = 100,
		offers = { "sugar", "cocoa", "flour", "milk", "cream", "nut" },
		contracts = { "regional_monthly" },
		flavor = "Стабильные поставки среднего качества",
	},
	{
		id = "chocolate_plantation",
		name = "Шоколадная плантация",
		tier = 4,
		unlockRank = 6,
		priceMultiplier = 1.15,
		qualityBonus = 0.48,
		stockMultiplier = 2.0,
		deliveryTime = 45,
		delayChance = 0.14,
		badQualityChance = 0.06,
		bulkDiscount = 0.06,
		bulkStep = 120,
		offers = { "cocoa", "cream", "vanilla", "nut" },
		contracts = { "plantation_harvest" },
		flavor = "Лучшее какао, но ждать дольше",
	},
	{
		id = "royal_confectionery",
		name = "Королевская кондитерская",
		tier = 5,
		unlockRank = 8,
		priceMultiplier = 1.45,
		qualityBonus = 0.62,
		stockMultiplier = 1.4,
		deliveryTime = 40,
		delayChance = 0.10,
		badQualityChance = 0.03,
		bulkDiscount = 0.04,
		bulkStep = 80,
		offers = { "vanilla", "cream", "caramel_syrup", "nut" },
		contracts = { "royal_supply" },
		flavor = "Дорого и безупречно",
	},
	{
		id = "sky_merchant",
		name = "Небесный торговец",
		tier = 6,
		unlockRank = 10,
		priceMultiplier = 1.60,
		qualityBonus = 0.70,
		stockMultiplier = 1.2,
		deliveryTime = 55,
		delayChance = 0.22,
		badQualityChance = 0.05,
		bulkDiscount = 0.03,
		bulkStep = 60,
		offers = { "mint", "berry", "fruit", "caramel_syrup" },
		contracts = { "sky_route" },
		flavor = "Редкие вкусы, но маршрут капризный",
	},
	{
		id = "alchemy_lab",
		name = "Алхимическая лаборатория",
		tier = 7,
		unlockRank = 12,
		priceMultiplier = 2.10,
		qualityBonus = 0.85,
		stockMultiplier = 0.8,
		deliveryTime = 70,
		delayChance = 0.16,
		badQualityChance = 0.02,
		bulkDiscount = 0.02,
		bulkStep = 40,
		offers = { "magic", "vanilla", "mint" },
		contracts = { "alchemy_batch" },
		flavor = "Магические ингредиенты малыми партиями",
	},
	{
		id = "global_logistics",
		name = "Международный логистический холдинг",
		tier = 8,
		unlockRank = 14,
		priceMultiplier = 1.30,
		qualityBonus = 0.66,
		stockMultiplier = 3.5,
		deliveryTime = 60,
		delayChance = 0.06,
		badQualityChance = 0.04,
		bulkDiscount = 0.12,
		bulkStep = 200,
		offers = {
			"sugar", "cocoa", "milk", "cream", "flour", "fruit",
			"berry", "nut", "vanilla", "mint", "caramel_syrup", "magic",
		},
		contracts = { "global_contract", "global_priority" },
		flavor = "Всё и сразу, оптом заметно дешевле",
	},
}

-- Контракты поставщиков: постоянные условия на срок.
ResourceConfig.Contracts = {
	farm_weekly = { name = "Недельный контракт фермы", duration = 7 * 24 * 3600, priceModifier = 0.94, qualityBonus = 0.05, minSpend = 500 },
	regional_monthly = { name = "Месячный контракт региона", duration = 30 * 24 * 3600, priceModifier = 0.92, qualityBonus = 0.06, minSpend = 2500 },
	plantation_harvest = { name = "Контракт на урожай какао", duration = 14 * 24 * 3600, priceModifier = 0.90, qualityBonus = 0.08, minSpend = 6000 },
	royal_supply = { name = "Королевские поставки", duration = 30 * 24 * 3600, priceModifier = 0.88, qualityBonus = 0.10, minSpend = 20000 },
	sky_route = { name = "Небесный маршрут", duration = 10 * 24 * 3600, priceModifier = 0.93, qualityBonus = 0.06, minSpend = 12000 },
	alchemy_batch = { name = "Партия алхимика", duration = 7 * 24 * 3600, priceModifier = 0.95, qualityBonus = 0.10, minSpend = 30000 },
	global_contract = { name = "Глобальный контракт", duration = 60 * 24 * 3600, priceModifier = 0.85, qualityBonus = 0.07, minSpend = 50000 },
	global_priority = { name = "Приоритетная доставка", duration = 30 * 24 * 3600, priceModifier = 0.97, qualityBonus = 0.04, minSpend = 75000 },
}

return ResourceConfig
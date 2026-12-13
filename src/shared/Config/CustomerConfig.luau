--[[
	CustomerConfig — клиенты и экономика (этап 8).

	10 типов клиентов. Поля:
		id, name, unlockRank
		favorite         — любимая категория (бонус к цене и чаевым)
		budget           — максимальная сумма покупки
		patience         — секунды ожидания в очереди
		priceSensitivity — 0..1: как сильно реагирует на цену
		qualityDemand    — 0..1: минимально приемлемое качество
		tipChance        — вероятность чаевых
		tipRate          — размер чаевых (доля от чека)
		reviewChance     — шанс оставить отзыв
		returnChance     — шанс вернуться
		repWeight        — вклад в репутацию при хорошем обслуживании
		specialOrder     — особое задание (может быть nil)

	Экономика: налоги, аренда, маркетинг, инфляция, сезонный спрос.
]]

local CustomerConfig = {}

CustomerConfig.SchemaVersion = 1

CustomerConfig.Customers = {
	{ id = "schoolkid", name = "Школьник", unlockRank = 1, favorite = "Lollipop",
		budget = 60, patience = 25, priceSensitivity = 0.85, qualityDemand = 0.10,
		tipChance = 0.10, tipRate = 0.05, reviewChance = 0.25, returnChance = 0.55,
		repWeight = 1, specialOrder = nil },

	{ id = "tourist", name = "Турист", unlockRank = 2, favorite = "Bakery",
		budget = 220, patience = 40, priceSensitivity = 0.45, qualityDemand = 0.35,
		tipChance = 0.40, tipRate = 0.12, reviewChance = 0.45, returnChance = 0.25,
		repWeight = 2, specialOrder = "souvenir_set" },

	{ id = "local", name = "Местный житель", unlockRank = 1, favorite = "Drink",
		budget = 140, patience = 50, priceSensitivity = 0.60, qualityDemand = 0.30,
		tipChance = 0.20, tipRate = 0.08, reviewChance = 0.30, returnChance = 0.70,
		repWeight = 2, specialOrder = nil },

	{ id = "family", name = "Семья", unlockRank = 3, favorite = "Bakery",
		budget = 380, patience = 60, priceSensitivity = 0.50, qualityDemand = 0.40,
		tipChance = 0.30, tipRate = 0.10, reviewChance = 0.35, returnChance = 0.60,
		repWeight = 3, specialOrder = "family_box" },

	{ id = "collector", name = "Коллекционер", unlockRank = 5, favorite = "Rare",
		budget = 1400, patience = 90, priceSensitivity = 0.10, qualityDemand = 0.75,
		tipChance = 0.55, tipRate = 0.20, reviewChance = 0.60, returnChance = 0.50,
		repWeight = 5, specialOrder = "legendary_find" },

	{ id = "blogger", name = "Блогер", unlockRank = 6, favorite = "Rare",
		budget = 900, patience = 45, priceSensitivity = 0.25, qualityDemand = 0.55,
		tipChance = 0.45, tipRate = 0.15, reviewChance = 0.90, returnChance = 0.35,
		repWeight = 7, specialOrder = "viral_photo" },

	{ id = "critic", name = "Критик", unlockRank = 8, favorite = "Chocolate",
		budget = 2000, patience = 75, priceSensitivity = 0.15, qualityDemand = 0.80,
		tipChance = 0.30, tipRate = 0.10, reviewChance = 1.00, returnChance = 0.40,
		repWeight = 10, specialOrder = "tasting_review" },

	{ id = "businessman", name = "Бизнесмен", unlockRank = 9, favorite = "Drink",
		budget = 3200, patience = 55, priceSensitivity = 0.20, qualityDemand = 0.65,
		tipChance = 0.50, tipRate = 0.18, reviewChance = 0.40, returnChance = 0.55,
		repWeight = 8, specialOrder = "corporate_gift" },

	{ id = "aristocrat", name = "Аристократ", unlockRank = 12, favorite = "Chocolate",
		budget = 8000, patience = 100, priceSensitivity = 0.05, qualityDemand = 0.90,
		tipChance = 0.65, tipRate = 0.25, reviewChance = 0.50, returnChance = 0.60,
		repWeight = 14, specialOrder = "royal_banquet" },

	{ id = "delegate", name = "Международный делегат", unlockRank = 14, favorite = "Caramel",
		budget = 12000, patience = 120, priceSensitivity = 0.10, qualityDemand = 0.85,
		tipChance = 0.60, tipRate = 0.22, reviewChance = 0.70, returnChance = 0.45,
		repWeight = 18, specialOrder = "international_order" },
}

-- Особые задания клиентов: что просят и чем награждают.
CustomerConfig.SpecialOrders = {
	souvenir_set = { name = "Сувенирный набор", needCategory = "Bakery", count = 3, reward = { Coins = 120, Reputation = 3 } },
	family_box = { name = "Семейная коробка", needCategory = "Bakery", count = 5, reward = { Coins = 260, Reputation = 5 } },
	legendary_find = { name = "Редкая находка", needCategory = "Rare", count = 1, reward = { Coins = 900, Reputation = 12 } },
	viral_photo = { name = "Фото для блога", needCategory = "Rare", count = 2, reward = { Coins = 600, Reputation = 18 } },
	tasting_review = { name = "Дегустация для обзора", needCategory = "Chocolate", count = 4, reward = { Coins = 1500, Reputation = 30 } },
	corporate_gift = { name = "Корпоративный подарок", needCategory = "Drink", count = 6, reward = { Coins = 2200, Reputation = 20 } },
	royal_banquet = { name = "Королевский банкет", needCategory = "Chocolate", count = 8, reward = { Coins = 6000, Reputation = 45 } },
	international_order = { name = "Международный заказ", needCategory = "Caramel", count = 10, reward = { Coins = 9000, Reputation = 60 } },
}

-- Экономика: постоянные расходы и модификаторы.
CustomerConfig.Economy = {
	-- Налог с каждой продажи (доля). Снижается финансовым директором.
	salesTax = 0.06,
	-- Аренда за игровой час, зависит от уровня бизнеса.
	rentByTier = { 0, 40, 160, 600, 2200, 9000 },
	-- Маркетинг: цена за «очко» потока клиентов.
	marketingCostPerPoint = 120,
	-- Инфляция: медленно растёт, влияет на закупки и цены.
	inflationBase = 0.02,
	inflationMax = 0.35,
	-- Сезонный спрос: множитель потока по сезонам.
	seasonDemand = { Winter = 1.25, Spring = 0.95, Summer = 1.05, Autumn = 1.10 },
	-- Чаевые и отзывы влияют на репутацию.
	reviewBonus = { positive = 4, negative = -6 },
}

function CustomerConfig.Get(customerId)
	for _, customer in ipairs(CustomerConfig.Customers) do
		if customer.id == customerId then
			return customer
		end
	end
	return nil
end

function CustomerConfig.GetOrder(orderId)
	return CustomerConfig.SpecialOrders[orderId]
end

-- Итоговая цена, которую клиент готов заплатить за товар.
-- Учитывает чувствительность к цене, качество и любимую категорию.
function CustomerConfig.WillingToPay(customer, basePrice, qualityId, category)
	local sensitivity = math.clamp(customer.priceSensitivity, 0, 1)
	local price = basePrice * (1 - sensitivity * 0.35)

	if category and category == customer.favorite then
		price *= 1.15
	end

	return math.min(customer.budget, math.floor(price + 0.5))
end

-- Доволен ли клиент качеством.
function CustomerConfig.Satisfied(customer, qualityId)
	local order = { Burnt = 0.0, Normal = 0.35, Good = 0.6, Perfect = 0.85, Signature = 1.0 }
	local score = order[qualityId] or 0.35
	return score >= customer.qualityDemand
end

return CustomerConfig
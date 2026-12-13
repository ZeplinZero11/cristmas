--[[
	StaffConfig — персонал и автоматизация (этап 7).

	12 типов сотрудников. У каждого:
		role         — ключ
		name         — русское название
		unlockRank   — ранг, с которого можно нанять
		baseSalary   — зарплата за игровой час
		speed        — базовая скорость (1.0 = норма)
		quality      — вклад в качество (0..1)
		stamina      — выносливость (часы до усталости)
		morale       — базовое настроение (0..1)
		specialty    — какая категория усиливается сильнее
		rarity       — Common | Fine | Rare | Legendary
		slotCost     — сколько слотов бизнеса занимает
		description  — чем занимается

	Таланты и обучение — отдельными таблицами.
]]

local StaffConfig = {}

StaffConfig.SchemaVersion = 1

StaffConfig.Roles = {
	{
		role = "seller", name = "Продавец", unlockRank = 1, baseSalary = 60,
		speed = 1.10, quality = 0.02, stamina = 8, morale = 0.6,
		specialty = nil, rarity = "Common", slotCost = 1,
		description = "Стоит за прилавком и продаёт сладости",
	},
	{
		role = "cashier", name = "Кассир", unlockRank = 2, baseSalary = 70,
		speed = 1.20, quality = 0.00, stamina = 10, morale = 0.65,
		specialty = nil, rarity = "Common", slotCost = 1,
		description = "Быстрее проводит продажи, меньше очередь",
	},
	{
		role = "confectioner", name = "Кондитер", unlockRank = 3, baseSalary = 140,
		speed = 1.25, quality = 0.12, stamina = 7, morale = 0.7,
		specialty = "Bakery", rarity = "Fine", slotCost = 2,
		description = "Готовит сладости и повышает качество",
	},
	{
		role = "packer", name = "Упаковщик", unlockRank = 4, baseSalary = 90,
		speed = 1.35, quality = 0.04, stamina = 9, morale = 0.6,
		specialty = nil, rarity = "Common", slotCost = 1,
		description = "Ускоряет упаковку и снижает порчу",
	},
	{
		role = "courier", name = "Курьер", unlockRank = 5, baseSalary = 110,
		speed = 1.50, quality = 0.00, stamina = 11, morale = 0.55,
		specialty = nil, rarity = "Fine", slotCost = 1,
		description = "Доставляет заказы клиентам",
	},
	{
		role = "cleaner", name = "Уборщик", unlockRank = 2, baseSalary = 45,
		speed = 1.00, quality = 0.05, stamina = 12, morale = 0.5,
		specialty = nil, rarity = "Common", slotCost = 1,
		description = "Поддерживает чистоту и настроение",
	},
	{
		role = "manager", name = "Менеджер", unlockRank = 6, baseSalary = 220,
		speed = 1.20, quality = 0.06, stamina = 10, morale = 0.75,
		specialty = nil, rarity = "Rare", slotCost = 2,
		description = "Повышает настроение команды и поток клиентов",
	},
	{
		role = "technologist", name = "Технолог", unlockRank = 7, baseSalary = 260,
		speed = 1.15, quality = 0.20, stamina = 8, morale = 0.7,
		specialty = "Chocolate", rarity = "Rare", slotCost = 2,
		description = "Улучшает рецепты и качество партий",
	},
	{
		role = "marketer", name = "Маркетолог", unlockRank = 8, baseSalary = 300,
		speed = 1.00, quality = 0.00, stamina = 10, morale = 0.8,
		specialty = nil, rarity = "Rare", slotCost = 2,
		description = "Растит репутацию бренда и средний чек",
	},
	{
		role = "automation_engineer", name = "Инженер автоматизации", unlockRank = 10, baseSalary = 420,
		speed = 1.45, quality = 0.10, stamina = 12, morale = 0.7,
		specialty = nil, rarity = "Legendary", slotCost = 3,
		description = "Снижает поломки и ускоряет линии",
	},
	{
		role = "finance_director", name = "Финансовый директор", unlockRank = 12, baseSalary = 550,
		speed = 1.00, quality = 0.00, stamina = 12, morale = 0.8,
		specialty = nil, rarity = "Legendary", slotCost = 3,
		description = "Снижает налоги и оптимизирует расходы",
	},
	{
		role = "production_director", name = "Директор производства", unlockRank = 14, baseSalary = 700,
		speed = 1.30, quality = 0.18, stamina = 14, morale = 0.85,
		specialty = nil, rarity = "Legendary", slotCost = 4,
		description = "Управляет всем цехом и держит темп",
	},
}

-- Таланты: пассивные бонусы сотрудника. Один талант на сотрудника.
StaffConfig.Talents = {
	{ id = "fast_hands", name = "Быстрые руки", effect = "craftSpeed", value = 0.12, text = "+12% скорость производства" },
	{ id = "thrifty", name = "Бережливый", effect = "ingredientSave", value = 0.10, text = "−10% расход ингредиентов" },
	{ id = "lucky_touch", name = "Лёгкая рука", effect = "rareChance", value = 0.05, text = "+5% шанс редкого товара" },
	{ id = "charming", name = "Обаяние", effect = "serveSpeed", value = 0.15, text = "+15% скорость обслуживания" },
	{ id = "upseller", name = "Умеет продать", effect = "avgCheck", value = 0.10, text = "+10% средний чек" },
	{ id = "careful", name = "Аккуратист", effect = "breakdown", value = 0.15, text = "−15% поломок" },
	{ id = "brand_face", name = "Лицо бренда", effect = "reputation", value = 0.08, text = "+8% репутация бренда" },
	{ id = "night_owl", name = "Полуночник", effect = "stamina", value = 0.20, text = "+20% выносливость" },
}

-- Обучение: повышение уровня сотрудника.
StaffConfig.Training = {
	maxLevel = 5,
	-- Стоимость повышения уровня = baseCost * level^growth
	baseCost = 400,
	growth = 1.9,
	-- Прирост характеристик за уровень
	perLevel = {
		speed = 0.06,
		quality = 0.03,
		stamina = 0.5,
		salaryGrowth = 0.22,
	},
}

-- Автоматизация: открывается на поздних рангах.
StaffConfig.Automation = {
	{
		id = "conveyor", name = "Конвейер", unlockRank = 9, cost = 90000,
		effect = "craftSpeed", value = 0.20, description = "Линия работает без участия игрока",
	},
	{
		id = "packing_robot", name = "Робот-упаковщик", unlockRank = 10, cost = 160000,
		effect = "packSpeed", value = 0.30, description = "Упаковка идёт сама",
	},
	{
		id = "auto_oven", name = "Автоматическая печь", unlockRank = 11, cost = 240000,
		effect = "quality", value = 0.10, description = "Ровный жар без брака",
	},
	{
		id = "delivery_drone", name = "Дрон-доставщик", unlockRank = 12, cost = 320000,
		effect = "deliverySpeed", value = 0.35, description = "Доставка быстрее и дешевле",
	},
	{
		id = "smart_warehouse", name = "Умный склад", unlockRank = 13, cost = 480000,
		effect = "storage", value = 0.50, description = "+50% ёмкость склада",
	},
	{
		id = "production_lines", name = "Производственные линии", unlockRank = 14, cost = 900000,
		effect = "slots", value = 2, description = "+2 слота на оборудовании",
	},
	{
		id = "analytics", name = "Аналитическая система", unlockRank = 15, cost = 1500000,
		effect = "profit", value = 0.12, description = "+12% прибыль за счёт оптимизации",
	},
}

function StaffConfig.GetRole(roleId)
	for _, role in ipairs(StaffConfig.Roles) do
		if role.role == roleId then
			return role
		end
	end
	return nil
end

function StaffConfig.GetTalent(talentId)
	for _, talent in ipairs(StaffConfig.Talents) do
		if talent.id == talentId then
			return talent
		end
	end
	return nil
end

-- Зарплата сотрудника указанного уровня.
function StaffConfig.Salary(role, level)
	local growth = StaffConfig.Training.perLevel.salaryGrowth
	return math.floor(role.baseSalary * (1 + growth * math.max(0, (level or 1) - 1)) + 0.5)
end

-- Итоговая скорость с учётом уровня и таланта.
function StaffConfig.EffectiveSpeed(role, level, talentId)
	local perLevel = StaffConfig.Training.perLevel.speed
	local speed = role.speed * (1 + perLevel * math.max(0, (level or 1) - 1))
	local talent = talentId and StaffConfig.GetTalent(talentId) or nil
	if talent and (talent.effect == "craftSpeed" or talent.effect == "serveSpeed") then
		speed *= (1 + talent.value)
	end
	return speed
end

-- Шанс получить талант при найме зависит от редкости сотрудника.
StaffConfig.TalentChance = {
	Common = 0.15,
	Fine = 0.35,
	Rare = 0.60,
	Legendary = 0.90,
}

return StaffConfig
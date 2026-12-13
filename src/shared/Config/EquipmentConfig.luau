--[[
	EquipmentConfig — оборудование производства (этап 5).

	Уровень оборудования открывает категории товаров и влияет на скорость
	и качество. Названия привязаны к зонам региона:
		CartStove     — печь на тележке (OldSnowfall, ProductionCorner)
		ShopStove     — печь киоска/лавки
		WorkshopLine  — линия мастерской
		FactoryLine   — фабричная линия

	Каждый станок: цена, требуемый ранг, скорость (множитель времени),
	бонус к качеству, слоты одновременной работы.
]]

local EquipmentConfig = {}

EquipmentConfig.SchemaVersion = 1

EquipmentConfig.Equipment = {
	CartStove = {
		id = "CartStove",
		name = "Печь на тележке",
		tier = 1,
		cost = 0,
		requiredRank = 1,
		speedMultiplier = 1.35,   -- дольше: самодельная печь
		qualityBonus = 0.00,
		slots = 1,
		allowedCategories = { "Lollipop", "Drink" },
		description = "Первая печь. Медленно, зато своя.",
	},
	ShopStove = {
		id = "ShopStove",
		name = "Печь киоска",
		tier = 2,
		cost = 2400,
		requiredRank = 3,
		speedMultiplier = 1.10,
		qualityBonus = 0.06,
		slots = 2,
		allowedCategories = { "Lollipop", "Caramel", "Chocolate", "Bakery", "Drink" },
		description = "Две конфорки и ровный жар.",
	},
	WorkshopLine = {
		id = "WorkshopLine",
		name = "Линия мастерской",
		tier = 3,
		cost = 28000,
		requiredRank = 6,
		speedMultiplier = 0.85,
		qualityBonus = 0.12,
		slots = 3,
		allowedCategories = { "Lollipop", "Caramel", "Chocolate", "Bakery", "Drink" },
		description = "Конвейер с контролем температуры.",
	},
	FactoryLine = {
		id = "FactoryLine",
		name = "Фабричная линия",
		tier = 4,
		cost = 450000,
		requiredRank = 10,
		speedMultiplier = 0.65,
		qualityBonus = 0.20,
		slots = 5,
		allowedCategories = { "Lollipop", "Caramel", "Chocolate", "Bakery", "Drink", "Rare" },
		description = "Промышленный цех: редкие товары и точность.",
	},
}

EquipmentConfig.Order = { "CartStove", "ShopStove", "WorkshopLine", "FactoryLine" }

function EquipmentConfig.Get(equipmentId)
	return EquipmentConfig.Equipment[equipmentId]
end

-- Можно ли на этом оборудовании делать эту категорию.
function EquipmentConfig.AllowsCategory(equipmentId, category)
	local equipment = EquipmentConfig.Equipment[equipmentId]
	if not equipment then
		return false
	end
	for _, allowed in ipairs(equipment.allowedCategories) do
		if allowed == category then
			return true
		end
	end
	return false
end

-- Итоговое время: базовое * скорость станка / бонус уровня рецепта.
function EquipmentConfig.CraftTime(equipmentId, baseTime, recipeLevel)
	local equipment = EquipmentConfig.Equipment[equipmentId]
	if not equipment then
		return math.huge
	end
	local levelBonus = 1 - math.min(0.30, (math.max(1, recipeLevel or 1) - 1) * 0.04)
	return math.max(0.5, baseTime * equipment.speedMultiplier * levelBonus)
end

return EquipmentConfig
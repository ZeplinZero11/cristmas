--[[
	ProductConfig — каталог продукции (этап 5).

	6 категорий, 28 товаров. Каждая запись описывает всё, что нужно
	производству и экономике:

		id            — строковый ключ (используется в профиле)
		category      — Lollipop | Caramel | Chocolate | Bakery | Drink | Rare
		name          — русское название
		rarity        — Common | Fine | Rare | Legendary
		level         — требуемый уровень рецепта
		equipment     — какой станок нужен (см. EquipmentConfig)
		time          — секунды производства (базовые)
		price         — базовая цена продажи
		rep           — бонус репутации за продажу
		specialChance — шанс особого качества (0..1)
		cost          — расход ресурсов (см. ResourceConfig)
		visual        — визуальный эффект при продаже
		upgradeable   — можно ли улучшать рецепт (уровни 2..5)

	Формула цены с качеством:
		finalPrice = price * qualityMultiplier * (1 + repBonus * 0.01)
	См. EconomyService.
]]

local ProductConfig = {}

ProductConfig.SchemaVersion = 1

ProductConfig.Categories = {
	Lollipop = { name = "Леденцы", order = 1, accent = Color3.fromRGB(206, 46, 54) },
	Caramel = { name = "Карамель", order = 2, accent = Color3.fromRGB(201, 139, 75) },
	Chocolate = { name = "Шоколад", order = 3, accent = Color3.fromRGB(74, 44, 29) },
	Bakery = { name = "Выпечка", order = 4, accent = Color3.fromRGB(226, 196, 148) },
	Drink = { name = "Напитки", order = 5, accent = Color3.fromRGB(96, 154, 178) },
	Rare = { name = "Редкие товары", order = 6, accent = Color3.fromRGB(212, 175, 55) },
}

ProductConfig.Rarities = {
	Common = { name = "Обычный", multiplier = 1.00, color = Color3.fromRGB(201, 206, 214), order = 1 },
	Fine = { name = "Хороший", multiplier = 1.25, color = Color3.fromRGB(120, 200, 140), order = 2 },
	Rare = { name = "Редкий", multiplier = 1.80, color = Color3.fromRGB(120, 170, 240), order = 3 },
	Legendary = { name = "Легендарный", multiplier = 3.20, color = Color3.fromRGB(240, 200, 90), order = 4 },
}

-- Качество изготовления: влияет на цену, репутацию и внешний вид.
ProductConfig.Quality = {
	Burnt = { name = "Подгоревший", multiplier = 0.55, rep = -2, order = 1 },
	Normal = { name = "Обычный", multiplier = 1.00, rep = 0, order = 2 },
	Good = { name = "Аккуратный", multiplier = 1.20, rep = 1, order = 3 },
	Perfect = { name = "Безупречный", multiplier = 1.55, rep = 3, order = 4 },
	Signature = { name = "Фирменный", multiplier = 2.10, rep = 6, order = 5 },
}

-- Компактный конструктор записи, чтобы каталог читался как таблица.
local function product(id, category, name, rarity, level, equipment, time, price, rep, specialChance, cost, visual, upgradeable)
	return {
		id = id,
		category = category,
		name = name,
		rarity = rarity,
		level = level,
		equipment = equipment,
		time = time,
		price = price,
		rep = rep,
		specialChance = specialChance,
		cost = cost,
		visual = visual,
		upgradeable = upgradeable ~= false,
	}
end

ProductConfig.Products = {
	-- 1. ЛЕДЕНЦЫ -------------------------------------------------------
	product("fruit_lollipop", "Lollipop", "Фруктовый леденец", "Common", 1, "CartStove",
		3, 14, 1, 0.05, { sugar = 2, fruit = 1 }, "Sparkle", true),
	product("rainbow_spiral", "Lollipop", "Радужная спираль", "Fine", 3, "ShopStove",
		6, 42, 2, 0.12, { sugar = 4, fruit = 2, vanilla = 1 }, "ColorWave", true),
	product("sour_crystal", "Lollipop", "Кислый кристалл", "Fine", 5, "ShopStove",
		8, 68, 3, 0.18, { sugar = 5, berry = 3, mint = 1 }, "AcidFizz", true),
	product("glowing_lollipop", "Lollipop", "Светящийся леденец", "Rare", 8, "WorkshopLine",
		12, 150, 5, 0.25, { sugar = 6, fruit = 3, magic = 1 }, "Glow", true),

	-- 2. КАРАМЕЛЬ ------------------------------------------------------
	product("soft_caramel", "Caramel", "Мягкая карамель", "Common", 2, "CartStove",
		5, 26, 1, 0.06, { sugar = 3, cream = 1, caramel_syrup = 1 }, "SoftGlow", true),
	product("salted_caramel", "Caramel", "Солёная карамель", "Fine", 4, "ShopStove",
		9, 74, 3, 0.14, { sugar = 4, cream = 2, caramel_syrup = 2 }, "SaltSpark", true),
	product("filled_caramel", "Caramel", "Карамель с начинкой", "Fine", 6, "WorkshopLine",
		14, 128, 4, 0.16, { sugar = 5, cream = 3, nut = 2, vanilla = 1 }, "Filling", true),
	product("caramel_sculpture", "Caramel", "Карамельная скульптура", "Rare", 10, "FactoryLine",
		28, 420, 8, 0.28, { sugar = 10, caramel_syrup = 6, magic = 2 }, "GlassShine", true),

	-- 3. ШОКОЛАД -------------------------------------------------------
	product("milk_bar", "Chocolate", "Молочная плитка", "Common", 2, "ShopStove",
		6, 38, 2, 0.07, { cocoa = 3, sugar = 2, milk = 2 }, "MeltShine", true),
	product("dark_chocolate", "Chocolate", "Тёмный шоколад", "Fine", 4, "ShopStove",
		9, 84, 3, 0.13, { cocoa = 5, sugar = 1, vanilla = 1 }, "DeepGloss", true),
	product("white_chocolate", "Chocolate", "Белый шоколад", "Fine", 5, "WorkshopLine",
		10, 112, 4, 0.15, { cocoa = 2, milk = 4, sugar = 3, vanilla = 2 }, "CreamGlow", true),
	product("rare_filled_chocolate", "Chocolate", "Шоколад с редкой начинкой", "Rare", 9, "FactoryLine",
		22, 380, 7, 0.24, { cocoa = 8, cream = 4, berry = 3, magic = 1 }, "RareFilling", true),
	product("collectors_bar", "Chocolate", "Коллекционная плитка", "Legendary", 14, "FactoryLine",
		45, 1650, 15, 0.35, { cocoa = 12, cream = 6, nut = 4, magic = 3 }, "GoldLeaf", true),

	-- 4. ВЫПЕЧКА -------------------------------------------------------
	product("donut", "Bakery", "Пончик", "Common", 2, "ShopStove",
		7, 44, 2, 0.08, { flour = 3, sugar = 2, milk = 1 }, "SugarDust", true),
	product("cupcake", "Bakery", "Кекс", "Common", 3, "ShopStove",
		8, 56, 2, 0.09, { flour = 3, sugar = 3, cream = 1 }, "CreamSwirl", true),
	product("pie", "Bakery", "Пирог", "Fine", 6, "WorkshopLine",
		18, 168, 4, 0.14, { flour = 5, fruit = 4, sugar = 3, nut = 2 }, "SteamPuff", true),
	product("eclair", "Bakery", "Эклер", "Fine", 8, "WorkshopLine",
		20, 240, 5, 0.16, { flour = 4, cream = 4, cocoa = 2, vanilla = 2 }, "ChocoDrizzle", true),
	product("tiered_cake", "Bakery", "Многоярусный торт", "Rare", 12, "FactoryLine",
		40, 980, 11, 0.26, { flour = 10, cream = 8, sugar = 6, vanilla = 4, magic = 2 }, "CandleGlow", true),

	-- 5. НАПИТКИ -------------------------------------------------------
	product("cocoa", "Drink", "Какао", "Common", 1, "CartStove",
		4, 18, 1, 0.05, { cocoa = 2, milk = 2, sugar = 1 }, "Steam", true),
	product("milkshake", "Drink", "Молочный коктейль", "Common", 3, "ShopStove",
		6, 52, 2, 0.08, { milk = 4, cream = 2, sugar = 2, vanilla = 1 }, "CreamPeak", true),
	product("fizzy_syrup", "Drink", "Газированный сироп", "Fine", 5, "ShopStove",
		8, 96, 3, 0.12, { caramel_syrup = 4, sugar = 3, fruit = 2 }, "Bubbles", true),
	product("chocolate_elixir", "Drink", "Шоколадный эликсир", "Rare", 9, "WorkshopLine",
		16, 320, 6, 0.20, { cocoa = 6, cream = 4, vanilla = 3, magic = 1 }, "DarkMist", true),
	product("cloud_lemonade", "Drink", "Облачный лимонад", "Rare", 11, "FactoryLine",
		20, 460, 8, 0.22, { fruit = 5, sugar = 4, mint = 3, magic = 2 }, "CloudFizz", true),

	-- 6. РЕДКИЕ ТОВАРЫ -------------------------------------------------
	product("color_changing_dessert", "Rare", "Десерт, меняющий цвет", "Rare", 10, "FactoryLine",
		26, 520, 9, 0.30, { sugar = 6, berry = 4, magic = 2, vanilla = 2 }, "ColorShift", true),
	product("smoke_candy", "Rare", "Конфета с эффектом дыма", "Rare", 11, "FactoryLine",
		24, 480, 8, 0.28, { sugar = 5, mint = 3, magic = 2 }, "Smoke", true),
	product("frozen_caramel", "Rare", "Замороженная карамель", "Rare", 12, "FactoryLine",
		30, 620, 10, 0.30, { sugar = 7, caramel_syrup = 4, cream = 3, magic = 2 }, "FrostMist", true),
	product("edible_crystal", "Rare", "Съедобный кристалл", "Legendary", 13, "FactoryLine",
		36, 1180, 14, 0.34, { sugar = 9, magic = 4, mint = 2 }, "PrismGlow", true),
	product("royal_cake", "Rare", "Легендарный королевский торт", "Legendary", 15, "FactoryLine",
		60, 2800, 22, 0.40, { flour = 12, cream = 10, cocoa = 8, magic = 6, vanilla = 5 }, "RoyalAura", true),
}

-- Индексы и хелперы --------------------------------------------------

ProductConfig.ById = {}
for _, entry in ipairs(ProductConfig.Products) do
	ProductConfig.ById[entry.id] = entry
end

function ProductConfig.Get(productId)
	if type(productId) ~= "string" then
		return nil
	end
	return ProductConfig.ById[productId]
end

function ProductConfig.ByCategory(category)
	local list = {}
	for _, entry in ipairs(ProductConfig.Products) do
		if entry.category == category then
			table.insert(list, entry)
		end
	end
	table.sort(list, function(a, b)
		return a.level < b.level
	end)
	return list
end

-- Себестоимость по базовым ценам ресурсов.
function ProductConfig.Cost(product, priceOf)
	local total = 0
	for resourceId, amount in pairs(product.cost or {}) do
		local unit = priceOf and priceOf(resourceId) or 0
		total += unit * amount
	end
	return total
end

-- Итоговая цена продажи с учётом качества и уровня рецепта.
-- qualityId — ключ ProductConfig.Quality; recipeLevel — уровень рецепта в профиле.
function ProductConfig.FinalPrice(product, qualityId, recipeLevel)
	local rarity = ProductConfig.Rarities[product.rarity] or ProductConfig.Rarities.Common
	local quality = ProductConfig.Quality[qualityId] or ProductConfig.Quality.Normal
	local levelBonus = 1 + math.max(0, (recipeLevel or 1) - 1) * 0.05
	return math.floor(product.price * rarity.multiplier * quality.multiplier * levelBonus + 0.5)
end

-- Прибыль: цена минус себестоимость.
function ProductConfig.Profit(product, qualityId, recipeLevel, priceOf)
	return ProductConfig.FinalPrice(product, qualityId, recipeLevel) - ProductConfig.Cost(product, priceOf)
end

return ProductConfig

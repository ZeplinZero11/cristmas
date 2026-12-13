--[[
	ЗЛАТОЗИМЬЕ / GOLDEN WINTER
	Единый конфиг рождественской империи сладостей:
	названия, баланс, районы, рецепты, палитра, тексты.
	Сервер и клиент читают только отсюда.
]]

local Config = {}

Config.Title = "ЗЛАТОЗИМЬЕ"
Config.Subtitle = "Сказка о сладкой империи"
Config.Tagline = "От заснеженной тележки до новогодней короны мира"
Config.CurrencyName = "златник"
Config.CurrencyNamePlural = "златников"
Config.FameName = "Дух Рождества"
Config.DataVersion = 1
Config.SeasonName = "Праздничный сезон"

-- Палитра: ёлка, бордо, рубин, золото, крем, снег, карамель, шоколад, лёд, серебро
Config.Palette = {
	fir = Color3.fromRGB(24, 62, 50),
	firDeep = Color3.fromRGB(14, 38, 31),
	firLight = Color3.fromRGB(45, 92, 73),
	burgundy = Color3.fromRGB(92, 26, 36),
	ruby = Color3.fromRGB(163, 22, 33),
	rubyBright = Color3.fromRGB(206, 46, 54),
	gold = Color3.fromRGB(212, 175, 55),
	goldDeep = Color3.fromRGB(150, 116, 32),
	goldLight = Color3.fromRGB(240, 214, 132),
	cream = Color3.fromRGB(245, 233, 211),
	snow = Color3.fromRGB(255, 255, 255),
	caramel = Color3.fromRGB(201, 139, 75),
	chocolate = Color3.fromRGB(74, 44, 29),
	ice = Color3.fromRGB(168, 220, 232),
	iceDeep = Color3.fromRGB(96, 154, 178),
	silver = Color3.fromRGB(201, 206, 214),
	aurora = Color3.fromRGB(120, 226, 214),
	night = Color3.fromRGB(18, 26, 44),
}

Config.IngredientOrder = { "syrup", "crystal", "cocoa", "berry", "aurora" }

Config.Ingredients = {
	syrup = { name = "Патока", short = "Птк", color = Color3.fromRGB(201, 139, 75), weight = 34 },
	crystal = { name = "Сахарный кристалл", short = "Крс", color = Color3.fromRGB(226, 240, 240), weight = 26 },
	cocoa = { name = "Какао-боб", short = "Ккб", color = Color3.fromRGB(96, 58, 40), weight = 20 },
	berry = { name = "Морозная ягода", short = "Мрз", color = Color3.fromRGB(206, 46, 54), weight = 14 },
	aurora = { name = "Пыльца Сияния", short = "СиЯ", color = Color3.fromRGB(120, 226, 214), weight = 6 },
}

-- Рецепты -----------------------------------------------------------
-- cost — сырьё, price — цена, fame — Дух Рождества за продажу,
-- time — секунды варки, unlockFame — порог открытия, artisan — кто учит рецепту

Config.Recipes = {
	{
		id = "candy_cane",
		name = "Леденец-Трость",
		subtitle = "полосатая трость с мятной ноткой",
		desc = "Красная и белая спираль. Первый рецепт старого мастера Гвоздя, снятый с двери его лавки.",
		artisan = "Мастер Гвоздь",
		cost = { syrup = 1, crystal = 1 },
		price = 16,
		fame = 1,
		time = 2.4,
		unlockFame = 0,
		color = Color3.fromRGB(206, 46, 54),
		rarity = "праздничный",
	},
	{
		id = "ginger_friend",
		name = "Пряничный Дружок",
		subtitle = "человечек в глазури",
		desc = "Глазурная улыбка держится, пока его не съедят. Плата за смелость — пригоршня патоки.",
		artisan = "Мастер Гвоздь",
		cost = { syrup = 2, crystal = 1, berry = 1 },
		price = 30,
		fame = 1,
		time = 3.4,
		unlockFame = 0,
		color = Color3.fromRGB(201, 139, 75),
		rarity = "праздничный",
	},
	{
		id = "snowflake_choc",
		name = "Шоколадная Снежка",
		subtitle = "снежинка из горького шоколада",
		desc = "Каждая грань тоньше морозного узора. Заказчики утверждают, что она звенит на холоде.",
		artisan = "Мастер Гвоздь",
		cost = { cocoa = 2, crystal = 1, berry = 1 },
		price = 46,
		fame = 2,
		time = 4.2,
		unlockFame = 4,
		color = Color3.fromRGB(74, 44, 29),
		rarity = "праздничный",
	},
	{
		id = "hot_cocoa",
		name = "Горячий Какао",
		subtitle = "в дымящейся кружке с маршмеллоу",
		desc = "Первая чашка с улицы. Пахнет шоколадом и зимней ярмаркой, согревает даже сугроб.",
		artisan = "Тётушка Метелица",
		cost = { cocoa = 2, syrup = 2 },
		price = 64,
		fame = 2,
		time = 5.0,
		unlockFame = 8,
		color = Color3.fromRGB(96, 58, 40),
		rarity = "праздничный",
	},
	{
		id = "caramel_bell",
		name = "Карамельный Колокольчик",
		subtitle = "звенит до первого хруста",
		desc = "Отлит в форме городского колокола. Если колокольчик не звенит — год будет тихим.",
		artisan = "Тётушка Метелица",
		cost = { syrup = 3, crystal = 2, aurora = 1 },
		price = 104,
		fame = 3,
		time = 6.4,
		unlockFame = 12,
		color = Color3.fromRGB(240, 214, 132),
		rarity = "праздничный",
	},
	{
		id = "marmalade_snowman",
		name = "Мармеладный Снеговик",
		subtitle = "три шарика, морковка не в комплекте",
		desc = "Гнётся, но не тает. Любимая сладость северных фермеров и снежинных вратарей.",
		artisan = "Тётушка Метелица",
		cost = { berry = 3, crystal = 2 },
		price = 148,
		fame = 4,
		time = 7.6,
		unlockFame = 16,
		color = Color3.fromRGB(168, 220, 232),
		rarity = "ярмарочный",
	},
	{
		id = "choc_tree",
		name = "Шоколадная Ёлочка",
		subtitle = "ёлка с золотыми точками",
		desc = "Восемь ярусов горького шоколада и золотые искры. Подарок, который не хочется разворачивать.",
		artisan = "Инженер Сольвейг",
		cost = { cocoa = 4, syrup = 2, aurora = 1 },
		price = 210,
		fame = 5,
		time = 9.0,
		unlockFame = 20,
		color = Color3.fromRGB(35, 78, 60),
		rarity = "ярмарочный",
	},
	{
		id = "mint_drop",
		name = "Мятный Леденец",
		subtitle = "ледяной хруст во рту",
		desc = "Сахар, выращенный у ледяной глазури. Холодит так, что слышно северное сияние.",
		artisan = "Хранитель Ледяной Глазури",
		cost = { aurora = 2, crystal = 3 },
		price = 300,
		fame = 7,
		time = 11.0,
		unlockFame = 26,
		color = Color3.fromRGB(168, 220, 232),
		rarity = "ледяной",
	},
	{
		id = "cinnamon_latte",
		name = "Коричный Латте",
		subtitle = "напиток пряничных фонарей",
		desc = "Рецепт с Бульвара Пряничных Фонарей: корица, какао и пар, поднимающийся золотой струйкой.",
		artisan = "Тётушка Метелица",
		cost = { cocoa = 3, syrup = 3, berry = 2 },
		price = 420,
		fame = 9,
		time = 13.0,
		unlockFame = 32,
		color = Color3.fromRGB(201, 139, 75),
		rarity = "ледяной",
	},
	{
		id = "gift_box",
		name = "Коробка-Подарок",
		subtitle = "ассорти из девяти сладостей",
		desc = "Красный бархат, золотая лента, девять вкусов. Первый товар, который носят не в руках, а в санях.",
		artisan = "Дизайнер Виолетта",
		cost = { cocoa = 3, berry = 3, crystal = 3, aurora = 2 },
		price = 640,
		fame = 12,
		time = 16.0,
		unlockFame = 38,
		color = Color3.fromRGB(122, 26, 36),
		rarity = "ледяной",
	},
	{
		id = "edible_ornament",
		name = "Съедобная Игрушка",
		subtitle = "шар на ёлку, который тает во рту",
		desc = "Висит на ёлке Площади Тысячи Ёлок до полуночи, потом его уносят домой и съедают.",
		artisan = "Дизайнер Виолетта",
		cost = { crystal = 4, aurora = 3, berry = 2 },
		price = 980,
		fame = 16,
		time = 19.0,
		unlockFame = 46,
		color = Color3.fromRGB(212, 175, 55),
		rarity = "северный",
	},
	{
		id = "aurora_cake",
		name = "Северный Торт",
		subtitle = "восемь ярусов сияния",
		desc = "Украшен глазурью, которую нельзя сфотографировать: она светится только в темноте.",
		artisan = "Хранитель Ледяной Глазури",
		cost = { aurora = 5, cocoa = 4, syrup = 4 },
		price = 1600,
		fame = 22,
		time = 24.0,
		unlockFame = 55,
		color = Color3.fromRGB(120, 226, 214),
		rarity = "северный",
	},
	{
		id = "legacy_set",
		name = "Набор «Наследие Зимы»",
		subtitle = "легендарный подарочный сундук",
		desc = "Внутри по одной сладости каждой эпохи города. О таком наборе пишут в новогодних газетах.",
		artisan = "Хранитель Ледяной Глазури",
		cost = { aurora = 8, cocoa = 6, berry = 6, crystal = 5 },
		price = 4200,
		fame = 40,
		time = 34.0,
		unlockFame = 70,
		color = Color3.fromRGB(212, 175, 55),
		rarity = "легендарный",
	},
}
-- Районы ------------------------------------------------------------

Config.DistrictOrder = {
	"old_snowfall",
	"candy_fair",
	"lantern_boulevard",
	"sugar_docks",
	"thousand_trees",
	"glaze_palace",
	"winter_capital",
}

Config.Districts = {
	old_snowfall = {
		name = "Старый Снегопад",
		blurb = "Бедный заснеженный край: сугробы, дым из труб и одна тележка на весь переулок.",
		multiplier = 1.0,
		unlockFame = 0,
		tint = Color3.fromRGB(201, 206, 214),
		style = "деревянная улица",
	},
	candy_fair = {
		name = "Карамельная Ярмарка",
		blurb = "Первый торговый район: палатки, гирлянды, пряничные колокольчики и базарный гул.",
		multiplier = 1.35,
		unlockFame = 5,
		tint = Color3.fromRGB(206, 46, 54),
		style = "праздничные палатки",
	},
	lantern_boulevard = {
		name = "Бульвар Пряничных Фонарей",
		blurb = "Богатая улица с витринами, коваными фонарями и очень дорогими кондитерскими.",
		multiplier = 1.8,
		unlockFame = 12,
		tint = Color3.fromRGB(240, 214, 132),
		style = "витрины и золото",
	},
	sugar_docks = {
		name = "Северные Сахарные Доки",
		blurb = "Производственная зона: фабрики, склады, сани с подарками и пар из труб.",
		multiplier = 2.3,
		unlockFame = 20,
		tint = Color3.fromRGB(96, 154, 178),
		style = "фабрики и склады",
	},
	thousand_trees = {
		name = "Площадь Тысячи Ёлок",
		blurb = "Гигантская праздничная площадь: сцены, фестивали и часы до полуночи.",
		multiplier = 2.9,
		unlockFame = 30,
		tint = Color3.fromRGB(24, 62, 50),
		style = "фестиваль",
	},
	glaze_palace = {
		name = "Дворец Ледяной Глазури",
		blurb = "Ледяные залы, редкие ингредиенты и клиенты, которые платят серебром и легендами.",
		multiplier = 3.7,
		unlockFame = 45,
		tint = Color3.fromRGB(168, 220, 232),
		style = "ледяной дворец",
	},
	winter_capital = {
		name = "Новогодняя Столица",
		blurb = "Небоскрёбы из стекла и золота, штаб-квартиры и главная фабрика подарков.",
		multiplier = 4.6,
		unlockFame = 60,
		tint = Color3.fromRGB(212, 175, 55),
		style = "корпоративный неон",
	},
}
-- Апгрейды ----------------------------------------------------------

Config.Upgrades = {
	shelf = {
		name = "Витрина",
		desc = "+1 слот на прилавке",
		baseCost = 140,
		growth = 1.6,
		maxLevel = 5,
		accent = "gold",
	},
	craft = {
		name = "Печь",
		desc = "-8% времени готовки",
		baseCost = 180,
		growth = 1.55,
		maxLevel = 8,
		accent = "ruby",
	},
	gatherer = {
		name = "Гном-Сборщик",
		desc = "Автосбор сырья",
		baseCost = 260,
		growth = 1.65,
		maxLevel = 4,
		accent = "ice",
	},
	seller = {
		name = "Эльф-Продавец",
		desc = "-10% времени продажи",
		baseCost = 340,
		growth = 1.7,
		maxLevel = 5,
		accent = "aurora",
	},
}

Config.UpgradeOrder = { "shelf", "craft", "gatherer", "seller" }

-- Баланс ------------------------------------------------------------

Config.StartMoney = 60
Config.SlotCountBase = 3
Config.SlotCountMax = 8
Config.SellTimeBase = 5.0
Config.SellTimeVariance = 2.5
Config.GatherCooldown = 1.1
Config.GatherYield = 3
Config.AutoGatherBase = 7.0
Config.SaveInterval = 45
Config.PlotSpacing = 58
Config.BuyerSpeed = 11
Config.DistrictSwitchFameBonus = 3

Config.Ranks = {
	{ fame = 0, title = "Продавец какао", note = "заснеженная улица и одна кружка" },
	{ fame = 4, title = "Хозяин тележки", note = "леденцы и первая выручка" },
	{ fame = 9, title = "Пряничный мастер", note = "своя лавка на ярмарке" },
	{ fame = 16, title = "Владелец киоска", note = "гирлянды и постоянные клиенты" },
	{ fame = 26, title = "Кондитер ярмарки", note = "кафе и праздничные заказы" },
	{ fame = 38, title = "Фабрикант подарков", note = "склады, сани, конвейер" },
	{ fame = 52, title = "Глава бренда", note = "имя на всех коробках" },
	{ fame = 68, title = "Директор Севера", note = "производственная империя" },
	{ fame = 88, title = "Владыка Златозимья", note = "корпорация и ледяной трон" },
}

-- Хелперы -----------------------------------------------------------

function Config.GetRecipe(id)
	for _, recipe in ipairs(Config.Recipes) do
		if recipe.id == id then
			return recipe
		end
	end
	return nil
end

function Config.UpgradeCost(key, level)
	local upgrade = Config.Upgrades[key]
	if not upgrade then
		return math.huge
	end
	return math.floor(upgrade.baseCost * (upgrade.growth ^ level) + 0.5)
end

function Config.RankFor(fame)
	local current = Config.Ranks[1]
	local nextRank = nil
	for index, rank in ipairs(Config.Ranks) do
		if fame >= rank.fame then
			current = rank
			nextRank = Config.Ranks[index + 1]
		end
	end
	return current, nextRank
end

function Config.SlotCount(upgrades)
	local level = upgrades and upgrades.shelf or 0
	return math.min(Config.SlotCountBase + level, Config.SlotCountMax)
end

function Config.CraftTime(recipe, upgrades)
	local level = upgrades and upgrades.craft or 0
	return recipe.time * (1 - 0.08 * level)
end

function Config.SellTime(upgrades)
	local level = upgrades and upgrades.seller or 0
	local base = Config.SellTimeBase * (1 - 0.10 * level)
	local variance = Config.SellTimeVariance * (1 - 0.10 * level)
	return base, variance
end

function Config.AutoGatherTime(upgrades)
	local level = upgrades and upgrades.gatherer or 0
	if level <= 0 then
		return nil
	end
	return Config.AutoGatherBase / level
end

function Config.DistrictFor(index)
	local id = Config.DistrictOrder[index]
	return Config.Districts[id], id
end

function Config.FormatNumber(value)
	local text = tostring(math.floor(value))
	local sign, digits = text:match("^(-?)(%d+)$")
	if not digits then
		return text
	end
	local formatted = digits:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^%s+", "")
	return (sign or "") .. formatted
end




return Config

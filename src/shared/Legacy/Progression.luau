--[[
	САХАРИЯ — система прогрессии: 15 рангов и 12 промежуточных достижений.
	Ранг требует трёх условий одновременно: капитал, слава, сюжетные задания.
	Модуль используется сервером (выдача наград) и клиентом (витрина прогресса).
]]

local Progression = {}

Progression.AxisNames = { money = "Капитал", fame = "Репутация", quests = "Задания" }

Progression.Ranks = {
	{
		index = 1, name = "Уличный продавец", achievement = "Первый шаг по сиропу",
		money = 0, fame = 0, quests = 0,
		buildings = "Тележка на колёсах, 1 точка продажи",
		sweets = "Леденец-Трость, Липкая Монетка, Грязная Карамелька",
		automation = "Нет. Всё руками: собрать, сварить, продать",
		staff = 0, regions = "Переулок Липких Пяток",
		visual = "Покосившаяся деревянная тележка, заплатанный тент, одна лампочка над прилавком",
		reward = "Ржавый колокольчик — зовёт покупателя раз в 90 секунд",
		greeting = "У тебя есть тележка, долг и упрямство. Этого хватит. Пока.",
	},
	{
		index = 2, name = "Владелец тележки", achievement = "Хозяин своего колеса",
		money = 500, fame = 5, quests = 2,
		buildings = "Своя тележка (2 точки продажи), склад на 50 единиц",
		sweets = "Пряничный Дружок, Мятный Пряник",
		automation = "Тележка-подмастерье сама выкладывает товар",
		staff = 1, regions = "Липкие Пятки, Карамельный перекрёсток (гостевая торговля)",
		visual = "Тент починен, вывеска с именем, две гирлянды, тележка вымыта",
		reward = "Медный жетон лоточника — +2% к цене всех товаров",
		greeting = "Тележка твоя. Теперь никто не скажет, что ты просто прохожий.",
	},
	{
		index = 3, name = "Хозяин сладкого киоска", achievement = "Место под солнцем",
		money = 2500, fame = 12, quests = 5,
		buildings = "Киоск с витриной на 4 слота, подсобка",
		sweets = "Шоколадная Снежка, Горячий Какао",
		automation = "Гном-сборщик (автосырьё), печь на два котла",
		staff = 2, regions = "Перекрёсток, ночная торговля",
		visual = "Деревянный киоск с полосатым навесом, тёплый свет из окна, гирлянда по карнизу",
		reward = "Вывеска киоска — поток покупателей +10%",
		greeting = "У тебя больше не тележка — у тебя адрес. С этого начинают все.",
	},
	{
		index = 4, name = "Рыночный торговец", achievement = "Свой ряд на рынке",
		money = 8000, fame = 22, quests = 9,
		buildings = "Два прилавка, склад 200 единиц, подсобная кухня",
		sweets = "Карамельный Колокольчик, Медовый Бык",
		automation = "Эльф-продавец, автопополнение витрины со склада",
		staff = 3, regions = "Весь Карамельный перекрёсток",
		visual = "Два прилавка с разными вывесками, флажки между ними, латунные ценники",
		reward = "Право на два прилавка — второй продаёт параллельно",
		greeting = "Тебя уже узнают в лицо. И, что важнее, узнают твой вкус.",
	},
	{
		index = 5, name = "Владелец лавки", achievement = "От прилавка до лавки",
		money = 20000, fame = 35, quests = 13,
		buildings = "Лавка с дверью, витрина на 6 слотов, подвал-хранилище",
		sweets = "Мармеладный Снеговик, Шоколадная Ёлочка",
		automation = "Лента от печи к витрине, касса с автопродажей",
		staff = 4, regions = "Перекрёсток, Шоколадный бульвар (гостевая витрина)",
		visual = "Дверь с колокольчиком, стеклянная витрина, тёплые лампы, коврик у входа",
		reward = "Ключ от лавки — товары не портятся и не пропадают",
		greeting = "Лавка — это уже не торговля. Это имя, которое держит слово.",
	},
	{
		index = 6, name = "Уважаемый кондитер", achievement = "Имя, которое советуют",
		money = 50000, fame = 55, quests = 18,
		buildings = "Кондитерская с дегустационным залом, мастерская на 2 печи",
		sweets = "Трюфель «Ноктюрн», Плитка «Бульвар», Пралине с солью",
		automation = "Три станции в цепочке, автозакупка сырья по контракту",
		staff = 5, regions = "Шоколадный бульвар",
		visual = "Витрины с подсветкой, шоколадный фонтан, бархатные шторы, вывеска с золотом",
		reward = "Знак уважения — критики больше не пишут разгромных отзывов",
		greeting = "Тебя зовут не «тот парень с конфетами», а по имени. Это дороже денег.",
	},
	{
		index = 7, name = "Управляющий мастерской", achievement = "Порядок в цеху",
		money = 120000, fame = 80, quests = 24,
		buildings = "Мастерская-цех с 4 рабочими местами, склад-холодильник",
		sweets = "Мятный Леденец, Коричный Латте",
		automation = "Расстановка станций по сетке, ночная смена-автомат",
		staff = 6, regions = "Бульвар, Сахарные доки (склад)",
		visual = "Трубы с паром, медные шестерни, чертёжные доски, бригада за работой",
		reward = "Журнал смен — ночная автоматизация работает без игрока",
		greeting = "Ты больше не варишь — ты управляешь. Это совсем другая профессия.",
	},
	{
		index = 8, name = "Владелец кафе", achievement = "Столик у окна",
		money = 250000, fame = 115, quests = 30,
		buildings = "Кафе с залом на 12 мест, кухня, летняя терраса",
		sweets = "Мороженое «Карусель», Дегустационная тарелка, Сахарная вата «Облако»",
		automation = "Официанты-сластёны, очередь с самоподачей, автодесерты",
		staff = 8, regions = "Сахарные доки",
		visual = "Тёплый зал с лампами, клетчатые скатерти, кофейный аппарат, дымок над чашками",
		reward = "Ключ от террасы — кафе приносит доход и в закрытые часы",
		greeting = "Люди приходят не поесть, а посидеть у тебя. Это высшая похвала.",
	},
	{
		index = 9, name = "Производственный предприниматель", achievement = "Конвейер пошёл",
		money = 500000, fame = 160, quests = 36,
		buildings = "Цех на 3 линии, склад-терминал, первая контора",
		sweets = "Фестивальный набор, Напиток «Фейерверк»",
		automation = "Конвейер с узкими местами, автоопт, бухгалтерия себестоимости",
		staff = 10, regions = "Доки, Фестиваль вкуса (стенд)",
		visual = "Три конвейера в ряд, краны, цистерны, табло выработки на стене",
		reward = "Печать оптовика — оптовые продажи без посредников",
		greeting = "Теперь твои сладости делают машины и люди. А ты считаешь.",
	},
	{
		index = 10, name = "Директор фабрики", achievement = "Собственная фабрика",
		money = 1000000, fame = 220, quests = 43,
		buildings = "Фабрика на 6 линий, свой причал, лаборатория R&D",
		sweets = "Северный Торт, Воздушный Нугат",
		automation = "Полный цикл без игрока, авторемонт линий, планировщик заказов",
		staff = 14, regions = "Фестиваль вкуса",
		visual = "Кирпичные цеха с огромными шестернями, пар из труб, золотая вывеска, гудок по расписанию",
		reward = "Директорский гудок — раз в час фабрика выдаёт бонусную партию",
		greeting = "Фабрика — это уже не бизнес, это организм. И ты его сердце.",
	},
	{
		index = 11, name = "Региональный бренд", achievement = "Бренд, который узнают",
		money = 2500000, fame = 300, quests = 50,
		buildings = "Штаб-квартира региона, 3 филиала кафе, бренд-студия",
		sweets = "Съедобная Игрушка, Лунное Пирожное",
		automation = "Автооткрытие филиалов, единое меню, логистика между точками",
		staff = 18, regions = "Облачная глазурь",
		visual = "Одинаковые вывески с логотипом, фирменные цвета на всех точках, баннеры на улицах",
		reward = "Логотип — узнаваемость: +15% к потоку во всех точках",
		greeting = "Твой логотип теперь рисуют мелом на асфальте. Это и есть бренд.",
	},
	{
		index = 12, name = "Национальная компания", achievement = "Компания с именем",
		money = 6000000, fame = 400, quests = 58,
		buildings = "Национальный офис, фабрика-гигант, 8 точек по стране, пресс-центр",
		sweets = "Эссенция «Сияние», авторские десерты в производство",
		automation = "Авто-экспорт, программа лояльности, управление репутацией",
		staff = 24, regions = "Гранд-Какао (офис)",
		visual = "Стеклянный офис, флаги с логотипом, рекламные экраны, очередь на экскурсию",
		reward = "Национальная лицензия — продажи во всех регионах без пошлин",
		greeting = "О тебе пишут газеты. Не в разделе происшествий — в деловом.",
	},
	{
		index = 13, name = "Международный производитель", achievement = "За пределы Сахарии",
		money = 15000000, fame = 520, quests = 66,
		buildings = "Международный терминал, 3 зарубежных филиала, логистический хаб",
		sweets = "Люксовые коллекции, экспортные линейки",
		automation = "Межрегиональная логистика, автопереговоры с поставщиками",
		staff = 30, regions = "Весь мир, включая закрытые рынки",
		visual = "Воздушные корабли с логотипом, табло валют, мультиязычные вывески, стеклянные мосты",
		reward = "Международный паспорт — мировой рынок и валютные сделки",
		greeting = "Твои конфеты едят там, где никогда не слышали о Сахарии. Пока.",
	},
	{
		index = 14, name = "Сахарный магнат", achievement = "Магнат сиропа",
		money = 35000000, fame = 680, quests = 74,
		buildings = "Корпоративная башня, собственный банк, 5 фабрик в разных регионах",
		sweets = "Корона Сахарии (в разработке), эксклюзивные магические десерты",
		automation = "Полная автономность, ИИ-управляющий, автопоглощения",
		staff = 40, regions = "Все, включая Облачную глазурь",
		visual = "Золото и стекло, личный лифт, статуя основателя в холле, ночной город в панорамных окнах",
		reward = "Печать магната — можно скупать конкурентов и закрывать их точки",
		greeting = "Ты больше не игрок на рынке. Ты и есть рынок.",
	},
	{
		index = 15, name = "Глава многомиллионной корпорации", achievement = "Империя, которую придумал один лоточник",
		money = 75000000, fame = 900, quests = 82,
		buildings = "Всемирная штаб-квартира, главная фабрика подарков, ледяной дворец, музей бренда",
		sweets = "Все, включая легендарные и собственные авторские линейки",
		automation = "Экономика работает без тебя, ты решаешь только стратегию",
		staff = 60, regions = "Весь мир и новые территории «Сладкой империи»",
		visual = "Небоскрёбы в форме слоёных тортов, вертолётные площадки, экраны на весь фасад, имя в огнях",
		reward = "Корона Сахарии — титул «Владыка вкуса», статуя в столице, бесконечный режим",
		greeting = "Ты начал с тележки и долга. Теперь твоё имя пишут рядом со словом «вкус». Сахария твоя.",
	},
}

-- Промежуточные достижения ------------------------------------------

Progression.Achievements = {
	{ id = "sell_100", name = "Сотня на прилавке", text = "Продать 100 товаров", stat = "sales", target = 100, reward = { money = 100 },
		banner = "Сотня покупателей ушла довольной. Сарафанное радио работает." },
	{ id = "craft_1000", name = "Тысяча сладостей", text = "Изготовить 1000 сладостей", stat = "crafted", target = 1000, reward = { craftSpeed = 0.05 },
		banner = "Тысяча десертов. У тебя уже не кухня, а маленькое производство." },
	{ id = "recipes_10", name = "Коллекционер рецептов", text = "Открыть 10 рецептов", stat = "recipes", target = 10, reward = { priceBonus = 0.03 },
		banner = "Десять рецептов в книге. Город начинает тебя цитировать." },
	{ id = "first_hire", name = "Первый нанятый", text = "Нанять первого сотрудника", stat = "hired", target = 1, reward = { money = 50 },
		banner = "Первый наёмный работник. Теперь ты не один — ты начальник." },
	{ id = "money_1000", name = "Первая тысяча", text = "Заработать 1000 монет", stat = "earned", target = 1000, reward = { priceBonus = 0.02 },
		banner = "Первая тысяча на счету. Мелочь, но она уже не карманная." },
	{ id = "build_factory", name = "Фабрика мечты", text = "Построить фабрику", stat = "factory", target = 1, reward = { money = 500, shelf = 1 },
		banner = "Собственная фабрика. Дым из труб пахнет карамелью." },
	{ id = "all_chocolate", name = "Шоколадный эксперт", text = "Открыть все виды шоколада", stat = "chocolate", target = 5, reward = { chocolateBonus = 0.10 },
		banner = "Все виды шоколада освоены. Теперь ты понимаешь какао с полуслова." },
	{ id = "festival", name = "Праздник устроил", text = "Провести фестиваль", stat = "festivals", target = 1, reward = { fame = 200 },
		banner = "Первый собственный фестиваль. Площадь была твоя до полуночи." },
	{ id = "legendary", name = "Легендарный десерт", text = "Создать легендарный десерт", stat = "legendary", target = 1, reward = { money = 1000 },
		banner = "Легендарный десерт создан. О таком пишут в учебниках вкуса." },
	{ id = "world_market", name = "Мировой рынок", text = "Выйти на международный рынок", stat = "worldMarket", target = 1, reward = { fame = 500 },
		banner = "Твой сироп пошёл за границу. Сахария стала мала." },
	{ id = "million", name = "Первый миллион", text = "Заработать первый миллион", stat = "earned", target = 1000000, reward = { money = 10000 },
		banner = "Миллион. Ты помнишь, как считал первые пять сиропов?" },
	{ id = "acquire", name = "Поглощение", text = "Купить конкурирующую компанию", stat = "acquired", target = 1, reward = { fame = 2000 },
		banner = "Ты купил конкурента. Его вывеску ты оставил — как трофей." },
}

-- Логика рангов -----------------------------------------------------

local function ratio(current, target)
	if target <= 0 then
		return 1
	end
	return math.clamp(current / target, 0, 1)
end

function Progression.Rank(index)
	return Progression.Ranks[math.clamp(index or 1, 1, #Progression.Ranks)]
end

-- Текущий ранг: последний, все три условия которого выполнены.
function Progression.Evaluate(stats)
	local money = stats.earned or stats.money or 0
	local fame = stats.fame or 0
	local quests = stats.quests or 0

	local current = Progression.Ranks[1]
	local currentIndex = 1
	for index, rank in ipairs(Progression.Ranks) do
		if money >= rank.money and fame >= rank.fame and quests >= rank.quests then
			current = rank
			currentIndex = index
		else
			break
		end
	end

	local upcoming = Progression.Ranks[currentIndex + 1]
	if not upcoming then
		return {
			rank = current, index = currentIndex, next = nil,
			progress = 1, moneyProgress = 1, fameProgress = 1, questProgress = 1, bottleneck = nil,
		}
	end

	local moneyProgress = ratio(money, upcoming.money)
	local fameProgress = ratio(fame, upcoming.fame)
	local questProgress = ratio(quests, upcoming.quests)

	local bottleneck = "money"
	local lowest = moneyProgress
	if fameProgress < lowest then
		bottleneck = "fame"
		lowest = fameProgress
	end
	if questProgress < lowest then
		bottleneck = "quests"
		lowest = questProgress
	end

	return {
		rank = current, index = currentIndex, next = upcoming,
		progress = lowest, moneyProgress = moneyProgress, fameProgress = fameProgress,
		questProgress = questProgress, bottleneck = bottleneck,
	}
end

function Progression.NextRequirement(stats)
	local evaluated = Progression.Evaluate(stats)
	if not evaluated.next then
		return "Максимальный ранг достигнут"
	end
	local axis = evaluated.bottleneck
	if axis == "money" then
		return string.format("Нужно ещё %s сиропов капитала", tostring(math.max(0, evaluated.next.money - (stats.earned or 0))))
	elseif axis == "fame" then
		return string.format("Нужно ещё %d репутации", math.max(0, evaluated.next.fame - (stats.fame or 0)))
	end
	return string.format("Нужно ещё %d заданий", math.max(0, evaluated.next.quests - (stats.quests or 0)))
end

-- Достижения --------------------------------------------------------

function Progression.Achievement(id)
	for _, achievement in ipairs(Progression.Achievements) do
		if achievement.id == id then
			return achievement
		end
	end
	return nil
end

function Progression.CheckAchievements(stats, unlocked)
	local fresh = {}
	for _, achievement in ipairs(Progression.Achievements) do
		if not (unlocked and unlocked[achievement.id]) then
			local value = stats[achievement.stat] or 0
			if value >= achievement.target then
				table.insert(fresh, achievement)
			end
		end
	end
	return fresh
end

function Progression.ProgressText(stats, achievement)
	local value = math.min(stats[achievement.stat] or 0, achievement.target)
	return string.format("%d / %d", value, achievement.target)
end

return Progression

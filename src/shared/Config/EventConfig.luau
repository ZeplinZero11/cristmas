--[[
	EventConfig — каталог глобальных событий и сезонных активностей.
	Здесь только описания: как событие выглядит и что награждает.
	Состояние события (активно/завершено) живёт в DataStore на сервере.
]]

local EventConfig = {}

EventConfig.Topics = {
	GlobalEvent = "ChristmasEmpire_GlobalEvent_v1",
	Announcements = "ChristmasEmpire_Announcements_v1",
	SeasonState = "ChristmasEmpire_SeasonState_v1",
}

EventConfig.EventStateStoreName = "GoldenWinter_Events_v1"
EventConfig.PollInterval = 30

EventConfig.Events = {
	{
		-- Основное сезонное событие этапа 4. Id должен совпадать с
		-- GlobalEventService.SeasonEvent.Id: по нему пишется состояние и награды.
		Id = "great_christmas_order",
		Name = "Большой рождественский заказ",
		Region = "all",
		Duration = 3 * 24 * 60 * 60,
		Relay = true,
		Goal = 100000,
		Visual = "Табло заказа на площадях, снегопад и салют при завершении",
		Reward = { Coins = 10000, EventCurrency = 100 },
	},
	{
		Id = "festival_opening",
		Name = "Открытие праздничного фестиваля",
		Region = "ThousandFirs",
		Duration = 1800,
		Relay = true,
		Visual = "Гирлянды на площади вспыхивают волной",
		Reward = { EventCurrency = 25 },
	},
	{
		Id = "global_snowfall",
		Name = "Глобальный снегопад",
		Region = "all",
		Duration = 900,
		Relay = true,
		Visual = "Плотный снег и мягкий свет во всех регионах",
		Reward = { Coins = 400 },
	},
	{
		Id = "rare_ingredient",
		Name = "Появление редкого ингредиента",
		Region = "IcyGlazePalace",
		Duration = 1200,
		Relay = true,
		Visual = "Мерцающая пыльца сияния в ледяных залах",
		Reward = { Coins = 750 },
	},
	{
		Id = "confectioner_contest",
		Name = "Конкурс кондитеров",
		Region = "ThousandFirs",
		Duration = 2400,
		Relay = true,
		Visual = "Сцена, прожекторы и табло участников",
		Reward = { Reputation = 40, EventCurrency = 60 },
	},
	{
		Id = "million_gifts",
		Name = "Общий заказ на миллион подарков",
		Region = "all",
		Duration = 3600,
		Relay = true,
		Visual = "Счётчик подарков на площадях города",
		Reward = { Coins = 5000, Reputation = 25 },
	},
	{
		Id = "final_countdown",
		Name = "Финальный обратный отсчёт",
		Region = "NewYearCapital",
		Duration = 600,
		Relay = true,
		Visual = "Часы на башне и фейерверки над столицей",
		Reward = { EventCurrency = 150 },
	},
	{
		Id = "aurora_night",
		Name = "Северное сияние",
		Region = "all",
		Duration = 1200,
		Relay = true,
		Visual = "Ленты сияния в небе, отражения на льду",
		Reward = { Reputation = 15 },
	},
	{
		Id = "legendary_visitor",
		Name = "Визит легендарного заказчика",
		Region = "GingerbreadBoulevard",
		Duration = 900,
		Relay = true,
		Visual = "Карета из тёмного шоколада у витрины",
		Reward = { Coins = 2500, Reputation = 30 },
	},
}

function EventConfig.Get(eventId)
	for _, event in ipairs(EventConfig.Events) do
		if event.Id == eventId then
			return event
		end
	end
	return nil
end

-- Событие видно во всех регионах, если Region == "all".
function EventConfig.AppliesToRegion(event, regionId)
	if not event then
		return false
	end
	return event.Region == "all" or event.Region == regionId
end

return EventConfig

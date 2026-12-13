--[[
	ProgressionConfig — ранги и требования мирового уровня.
	Ранг вычисляется по трём осям одновременно (капитал + репутация + задания),
	как в Shared.Progression. Здесь — только те числа, которыми закрываются
	порталы в регионы, чтобы конфиг мира был самодостаточным.
]]

local ProgressionConfig = {}

ProgressionConfig.Axes = { "coins", "reputation", "quests" }

-- rank — порог для этого ранга. Требования не «покупаются» деньгами:
-- ранг открывается только когда все три условия выполнены.
ProgressionConfig.Ranks = {
	{ rank = 1, title = "Уличный продавец", coins = 0, reputation = 0, quests = 0 },
	{ rank = 2, title = "Владелец тележки", coins = 500, reputation = 5, quests = 2 },
	{ rank = 3, title = "Хозяин киоска", coins = 2500, reputation = 12, quests = 5 },
	{ rank = 4, title = "Рыночный торговец", coins = 8000, reputation = 22, quests = 9 },
	{ rank = 5, title = "Владелец лавки", coins = 20000, reputation = 35, quests = 13 },
	{ rank = 6, title = "Уважаемый кондитер", coins = 50000, reputation = 55, quests = 18 },
	{ rank = 7, title = "Управляющий мастерской", coins = 120000, reputation = 80, quests = 24 },
	{ rank = 8, title = "Владелец кафе", coins = 250000, reputation = 115, quests = 30 },
	{ rank = 9, title = "Производственник", coins = 500000, reputation = 160, quests = 36 },
	{ rank = 10, title = "Директор фабрики", coins = 1000000, reputation = 220, quests = 43 },
	{ rank = 11, title = "Региональный бренд", coins = 2500000, reputation = 300, quests = 50 },
	{ rank = 12, title = "Национальная компания", coins = 6000000, reputation = 400, quests = 58 },
	{ rank = 13, title = "Международный производитель", coins = 15000000, reputation = 520, quests = 66 },
	{ rank = 14, title = "Сахарный магнат", coins = 35000000, reputation = 680, quests = 74 },
	{ rank = 15, title = "Глава корпорации", coins = 75000000, reputation = 900, quests = 82 },
}

function ProgressionConfig.GetRank(rankIndex)
	local index = math.clamp(tonumber(rankIndex) or 1, 1, #ProgressionConfig.Ranks)
	return ProgressionConfig.Ranks[index]
end

-- Ранг по трём осям: последний, все условия которого выполнены подряд.
function ProgressionConfig.Evaluate(stats)
	stats = stats or {}
	local coins = tonumber(stats.coins) or 0
	local reputation = tonumber(stats.reputation) or 0
	local quests = tonumber(stats.quests) or 0

	local current = ProgressionConfig.Ranks[1]
	for _, entry in ipairs(ProgressionConfig.Ranks) do
		if coins >= entry.coins and reputation >= entry.reputation and quests >= entry.quests then
			current = entry
		else
			break
		end
	end
	return current
end

-- Чего не хватает до следующего ранга: удобно для подсказки в UI.
function ProgressionConfig.NextRequirements(stats)
	local current = ProgressionConfig.Evaluate(stats)
	local nextEntry = ProgressionConfig.Ranks[current.rank + 1]
	if not nextEntry then
		return nil
	end
	return {
		rank = nextEntry.rank,
		title = nextEntry.title,
		coins = math.max(0, nextEntry.coins - (tonumber(stats and stats.coins) or 0)),
		reputation = math.max(0, nextEntry.reputation - (tonumber(stats and stats.reputation) or 0)),
		quests = math.max(0, nextEntry.quests - (tonumber(stats and stats.quests) or 0)),
	}
end

return ProgressionConfig

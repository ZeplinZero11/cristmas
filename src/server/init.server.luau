--[[
	Точка входа сервера — этап 4: Universe из нескольких Places.
	Один Place = один регион. Bootstrap собирает сервисы и карту.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local WorldRoot = ServerScriptService:WaitForChild("ServerWorld")
local Bootstrap = require(WorldRoot:WaitForChild("Bootstrap"))

-- Явная диагностика: если Start падает, видно где именно, а не «тихий» отказ.
local ok, err = pcall(Bootstrap.Start)
if not ok then
	warn("[ServerWorld] Bootstrap.Start упал: " .. tostring(err))
end


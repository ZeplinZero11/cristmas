--[[
	Logger — технические логи мира с уровнями и тегами.
	В Studio печатает подробно, в рабочем режиме — только важное.
	Персональные данные не пишем: только UserId и технические поля.
]]

local RunService = game:GetService("RunService")

local Logger = {}

Logger.Levels = { Debug = 10, Info = 20, Warn = 30, Error = 40 }

Logger.minLevel = RunService:IsStudio() and Logger.Levels.Debug or Logger.Levels.Info

-- Префиксы, которые всегда пишутся, даже если уровень выше текущего.
local ALWAYS = {
	travel_error = true,
	security = true,
	profile_error = true,
	teleport_failed = true,
}

local counter = 0

local function now()
	return os.clock()
end

local function format(tag, message, fields)
	local parts = { string.format("[%s] %s", tag, tostring(message)) }
	if type(fields) == "table" then
		local keys = {}
		for key in pairs(fields) do
			table.insert(keys, tostring(key))
		end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local value = fields[key]
			if type(value) == "table" then
				table.insert(parts, string.format("%s=%s", key, "table"))
			else
				table.insert(parts, string.format("%s=%s", key, tostring(value)))
			end
		end
	end
	return table.concat(parts, " ")
end

function Logger.Write(level, tag, message, fields)
	counter += 1
	local shouldPrint = level >= Logger.minLevel or ALWAYS[tag] == true
	if not shouldPrint then
		return
	end
	local line = format(tag, message, fields)
	if level >= Logger.Levels.Error then
		warn(line)
	elseif level >= Logger.Levels.Warn then
		warn(line)
	else
		print(line)
	end
end

function Logger.Debug(tag, message, fields)
	Logger.Write(Logger.Levels.Debug, tag, message, fields)
end

function Logger.Info(tag, message, fields)
	Logger.Write(Logger.Levels.Info, tag, message, fields)
end

function Logger.Warn(tag, message, fields)
	Logger.Write(Logger.Levels.Warn, tag, message, fields)
end

function Logger.Error(tag, message, fields)
	Logger.Write(Logger.Levels.Error, tag, message, fields)
end

function Logger.Count()
	return counter
end

return Logger

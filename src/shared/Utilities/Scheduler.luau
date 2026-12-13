--[[
	Scheduler — небольшая обёртка над task для периодических задач.
	Минимум постоянных циклов: один while на задачу, с ожиданием в начале.
]]

local Scheduler = {}

Scheduler.__index = Scheduler

function Scheduler.new(name)
	local self = setmetatable({}, Scheduler)
	self.name = name or "scheduler"
	self.loops = {}
	self.enabled = true
	self.started = false
	return self
end

-- Регистрирует задачу. fn может работать дольше интервала — тогда
-- следующие тики пропускаются (нет накопления очереди).
function Scheduler:Every(interval, fn)
	local entry = { interval = interval, fn = fn, running = false, nextAt = os.clock() }
	table.insert(self.loops, entry)
	return entry
end

function Scheduler:Cancel(entry)
	for index, item in ipairs(self.loops) do
		if item == entry then
			table.remove(self.loops, index)
			return true
		end
	end
	return false
end

function Scheduler:Start()
	if self.started then
		return
	end
	self.started = true
	task.spawn(function()
		while self.enabled do
			local now = os.clock()
			for _, entry in ipairs(self.loops) do
				if not entry.running and now >= entry.nextAt then
					entry.running = true
					entry.nextAt = now + entry.interval
					task.spawn(function()
						local ok, err = pcall(entry.fn)
						if not ok then
							warn(string.format("[%s] задача упала: %s", self.name, tostring(err)))
						end
						entry.running = false
					end)
				end
			end
			task.wait(0.25)
		end
	end)
end

function Scheduler:Stop()
	self.enabled = false
	self.started = false
end

-- Один отложенный вызов с защитой от ошибок.
function Scheduler.Delay(seconds, fn)
	task.delay(seconds, function()
		local ok, err = pcall(fn)
		if not ok then
			warn("[Scheduler] отложенный вызов упал: " .. tostring(err))
		end
	end)
end

return Scheduler

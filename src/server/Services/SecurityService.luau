--[[
	SecurityService — единая точка проверок: rate limit, аудит денежных
	операций, отказ в подозрительных запросах.
	Сервис не меняет профиль: он только решает «можно/нельзя» и пишет лог.
]]

local SecurityService = {}

local BUCKETS = {
	teleport = { limit = 3, window = 10 },
	regionInfo = { limit = 12, window = 5 },
	eventClaim = { limit = 5, window = 10 },
	craft = { limit = 20, window = 5 },
	supply = { limit = 10, window = 5 },
}

SecurityService.__index = SecurityService

function SecurityService.new()
	local self = setmetatable({}, SecurityService)
	self.buckets = {}
	self.auditLog = {}
	self.maxAuditEntries = 200
	return self
end

local function key(bucketName, userId)
	return string.format("%s:%d", bucketName, userId)
end

-- true, если запрос можно обработать. Лимиты на игрока и на действие.
function SecurityService:Allow(bucketName, userId)
	local rules = BUCKETS[bucketName]
	if not rules then
		return false
	end
	local bucket = self.buckets[bucketName]
	if not bucket then
		bucket = {}
		self.buckets[bucketName] = bucket
	end

	local now = os.clock()
	local k = key(bucketName, userId or 0)
	local entry = bucket[k]

	if not entry or now >= entry.resetAt then
		bucket[k] = { count = 1, resetAt = now + rules.window }
		return true
	end
	if entry.count >= rules.limit then
		return false
	end
	entry.count += 1
	return true
end

function SecurityService:Limits(bucketName)
	return BUCKETS[bucketName]
end

-- Аудит: деньги, награды, переходы, права. Только серверный лог.
function SecurityService:Audit(kind, userId, detail)
	local entry = {
		at = os.time(),
		kind = tostring(kind),
		userId = tonumber(userId) or 0,
		detail = detail,
	}
	table.insert(self.auditLog, entry)
	if #self.auditLog > self.maxAuditEntries then
		table.remove(self.auditLog, 1)
	end
	print(string.format("[Аудит] %s user=%d %s", entry.kind, entry.userId, typeof(detail) == "table" and "" or tostring(detail or "")))
	return entry
end

function SecurityService:RecentAudit(count)
	local result = {}
	local total = #self.auditLog
	local from = math.max(1, total - (count or 20) + 1)
	for index = from, total do
		table.insert(result, self.auditLog[index])
	end
	return result
end

-- Быстрая проверка аргумента RemoteEvent: только известный регион из списка.
function SecurityService:SanitizeRegionId(value, allowedRegions)
	if type(value) ~= "string" or #value == 0 or #value > 48 then
		return nil
	end
	for _, regionId in ipairs(allowedRegions or {}) do
		if regionId == value then
			return value
		end
	end
	return nil
end

return SecurityService

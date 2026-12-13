--[[
	Validate — простая валидация входных данных и безопасные конверсии.
	Нужна обработчикам RemoteEvent: клиентские аргументы никогда не доверяем.
]]

local Validate = {}

local MAX_STRING_LENGTH = 64
local MAX_TABLE_DEPTH = 4

function Validate.IsString(value, maxLength)
	if type(value) ~= "string" then
		return false
	end
	if #value == 0 then
		return false
	end
	return #value <= (maxLength or MAX_STRING_LENGTH)
end

-- Регион — только известный идентификатор из разрешённого списка.
function Validate.IsRegionId(value, allowed)
	if not Validate.IsString(value, 48) then
		return false
	end
	if not allowed then
		return true
	end
	for _, regionId in ipairs(allowed) do
		if regionId == value then
			return true
		end
	end
	return false
end

function Validate.IsNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Validate.IsFiniteNumber(value)
	return Validate.IsNumber(value)
end

function Validate.IsBoolean(value)
	return type(value) == "boolean"
end

-- Число в допустимом диапазоне; иначе nil.
function Validate.ClampNumber(value, minValue, maxValue)
	if not Validate.IsNumber(value) then
		return nil
	end
	return math.clamp(value, minValue or -math.huge, maxValue or math.huge)
end

-- Не больше N запросов за window секунд на ключ. Возвращает true, если можно.
function Validate.RateLimit(bucket, key, limit, window)
	if type(bucket) ~= "table" or key == nil then
		return false
	end
	local now = os.clock()
	local entry = bucket[key]
	if not entry then
		bucket[key] = { count = 1, resetAt = now + (window or 1) }
		return true
	end
	if now >= entry.resetAt then
		entry.count = 1
		entry.resetAt = now + (window or 1)
		return true
	end
	if entry.count >= (limit or 1) then
		return false
	end
	entry.count += 1
	return true
end

function Validate.DeepCopy(value, depth)
	local currentDepth = depth or 0
	if currentDepth > MAX_TABLE_DEPTH then
		return nil
	end
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in pairs(value) do
		if type(key) == "string" or type(key) == "number" then
			copy[key] = Validate.DeepCopy(item, currentDepth + 1)
		end
	end
	return copy
end

-- Ключ DataStore для профиля: User_{UserId}. Шаблон нужен для RTBF.
function Validate.ProfileKey(userId)
	local id = tonumber(userId)
	if not id or id <= 0 or id % 1 ~= 0 then
		return nil
	end
	return "User_" .. tostring(math.floor(id))
end

function Validate.LockKey(userId)
	local id = tonumber(userId)
	if not id or id <= 0 or id % 1 ~= 0 then
		return nil
	end
	return "Lock_User_" .. tostring(math.floor(id))
end

return Validate

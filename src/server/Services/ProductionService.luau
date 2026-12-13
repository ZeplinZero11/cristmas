--[[
	ProductionService — серверное производство сладостей (этап 5).

	Правила:
	  - рецепт доступен, если уровень рецепта >= ProductConfig.level
	    И ранг игрока >= ProductConfig.level (ранг 1..15 совпадает с уровнем);
	  - оборудование должно поддерживать категорию товара;
	  - ресурсы списываются в момент старта, а не в момент выдачи;
	  - готовность считается по времени, клиент не может её «ускорить»;
	  - качество определяется сервером (навык + оборудование + шанс);
	  - результат кладётся в Inventory.Products.

	Клиенту уходят только безопасные срезы заданий.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProductConfig = require(ReplicatedStorage.Shared.Config.ProductConfig)
local EquipmentConfig = require(ReplicatedStorage.Shared.Config.EquipmentConfig)
local ResourceConfig = require(ReplicatedStorage.Shared.Config.ResourceConfig)
local Logger = require(ReplicatedStorage.Shared.Utilities.Logger)

local ProductionService = {}

ProductionService.__index = ProductionService

function ProductionService.new(profileService, securityService)
	local self = setmetatable({}, ProductionService)
	self.profileService = profileService
	self.security = securityService
	self.jobs = {}        -- [player] = { [slot] = job }
	self.nextJobId = 0
	return self
end

local function newJobId(self)
	self.nextJobId += 1
	return string.format("job_%d_%d", os.time(), self.nextJobId)
end

-- Проверка, что игрок вообще может начать производство.
function ProductionService:CheckRequirements(player, productId, equipmentId)
	local product = ProductConfig.Get(productId)
	if not product then
		return { Allowed = false, Reason = "UnknownProduct", Message = "Такого рецепта нет" }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Allowed = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	local rank = (profile.Progression and profile.Progression.Rank) or 1
	if rank < product.level then
		return {
			Allowed = false,
			Reason = "RequiredRank",
			RequiredRank = product.level,
			CurrentRank = rank,
			Message = string.format("Нужен ранг %d для рецепта «%s»", product.level, product.name),
		}
	end

	local equipment = EquipmentConfig.Get(equipmentId)
	if not equipment then
		return { Allowed = false, Reason = "UnknownEquipment", Message = "Оборудование не найдено" }
	end

	if rank < equipment.requiredRank then
		return {
			Allowed = false,
			Reason = "RequiredRank",
			RequiredRank = equipment.requiredRank,
			CurrentRank = rank,
			Message = string.format("Оборудование «%s» требует ранг %d", equipment.name, equipment.requiredRank),
		}
	end

	if not EquipmentConfig.AllowsCategory(equipmentId, product.category) then
		return {
			Allowed = false,
			Reason = "WrongEquipment",
			Message = string.format("«%s» не умеет делать категорию «%s»", equipment.name, product.category),
		}
	end

	return { Allowed = true, Reason = "Ok", Product = product, Equipment = equipment }
end

-- Есть ли ресурсы на складе.
function ProductionService:_HasResources(profile, cost)
	local ingredients = (profile.Inventory and profile.Inventory.Ingredients) or {}
	for resourceId, amount in pairs(cost or {}) do
		if (tonumber(ingredients[resourceId]) or 0) < amount then
			return false, resourceId, amount
		end
	end
	return true
end

function ProductionService:_SpendResources(profile, cost)
	profile.Inventory = profile.Inventory or {}
	profile.Inventory.Ingredients = profile.Inventory.Ingredients or {}
	for resourceId, amount in pairs(cost or {}) do
		local have = tonumber(profile.Inventory.Ingredients[resourceId]) or 0
		profile.Inventory.Ingredients[resourceId] = math.max(0, have - amount)
	end
end

-- Качество определяет сервер. Влияют: оборудование, уровень рецепта, удача.
function ProductionService:_RollQuality(equipment, recipeLevel, luckBonus)
	local score = (equipment.qualityBonus or 0)
		+ math.min(0.20, math.max(0, (recipeLevel or 1) - 1) * 0.02)
		+ (luckBonus or 0)

	local roll = math.random()
	if roll < 0.04 then
		return "Burnt"
	elseif roll < 0.04 + math.max(0.02, 0.30 - score) then
		return "Normal"
	elseif roll < 0.04 + math.max(0.02, 0.30 - score) + (0.35 + score * 0.5) then
		return "Good"
	elseif roll < 0.96 + score * 0.02 then
		return "Perfect"
	end
	return "Signature"
end

-- Старт производства. Возвращает результат для клиента.
function ProductionService:Start(player, productId, equipmentId)
	local check = self:CheckRequirements(player, productId, equipmentId)
	if not check.Allowed then
		return check
	end

	local product = check.Product
	local equipment = check.Equipment
	local profile = self.profileService:Get(player)

	-- Свободный слот оборудования.
	self.jobs[player] = self.jobs[player] or {}
	local slots = self.jobs[player]
	local usedSlots = 0
	for _ in pairs(slots) do
		usedSlots += 1
	end
	if usedSlots >= (equipment.slots or 1) then
		return { Allowed = false, Reason = "NoFreeSlot", Message = "Все места на оборудовании заняты" }
	end

	local hasResources, missingId, missingAmount = self:_HasResources(profile, product.cost)
	if not hasResources then
		local resourceName = (ResourceConfig.Resources[missingId] or {}).name or missingId
		return {
			Allowed = false,
			Reason = "NotEnoughResources",
			ResourceId = missingId,
			Required = missingAmount,
			Message = string.format("Не хватает ресурса: %s", resourceName),
		}
	end

	local recipeLevel = (profile.Recipes and profile.Recipes.Levels and profile.Recipes.Levels[productId]) or 1
	local jobId = newJobId(self)
	local duration = EquipmentConfig.CraftTime(equipmentId, product.time, recipeLevel)
	local now = os.clock()

	-- Ресурсы списываем сразу: иначе можно запустить два задания на одну партию.
	self:_SpendResources(profile, product.cost)

	slots[jobId] = {
		id = jobId,
		productId = productId,
		equipmentId = equipmentId,
		startedAt = now,
		finishesAt = now + duration,
		duration = duration,
		recipeLevel = recipeLevel,
		quality = nil,
	}

	self.profileService:SaveAsync(player)

	Logger.Debug("production", "задание начато", {
		userId = player.UserId,
		product = productId,
		equipment = equipmentId,
		duration = math.floor(duration),
	})

	return {
		Allowed = true,
		Reason = "Started",
		JobId = jobId,
		ProductId = productId,
		Duration = duration,
		Message = string.format("Готовим «%s»", product.name),
	}
end

-- Завершённые задания: выдаём продукцию. Вызывается по таймеру сервера.
function ProductionService:Collect(player)
	local slots = self.jobs[player]
	if not slots then
		return { Collected = {}, Count = 0 }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Collected = {}, Count = 0 }
	end

	local now = os.clock()
	local collected = {}

	for jobId, job in pairs(slots) do
		if now >= job.finishesAt then
			local product = ProductConfig.Get(job.productId)
			if product then
				local equipment = EquipmentConfig.Get(job.equipmentId)
				local quality = job.quality or self:_RollQuality(equipment, job.recipeLevel)
				job.quality = quality

				-- Особая награда: товар повышенного качества.
				-- specialChance влияет только на подсказку клиенту, а не на выдачу.
				profile.Inventory = profile.Inventory or {}
				profile.Inventory.Products = profile.Inventory.Products or {}
				local key = job.productId .. "|" .. quality
				profile.Inventory.Products[key] = (tonumber(profile.Inventory.Products[key]) or 0) + 1

				profile.Statistics = profile.Statistics or {}
				profile.Statistics.ProductsCreated = (tonumber(profile.Statistics.ProductsCreated) or 0) + 1

				table.insert(collected, {
					JobId = jobId,
					ProductId = job.productId,
					ProductName = product.name,
					Quality = quality,
					QualityName = (ProductConfig.Quality[quality] or {}).name or quality,
					Visual = product.visual,
					Price = ProductConfig.FinalPrice(product, quality, job.recipeLevel),
				})

				slots[jobId] = nil
			else
				slots[jobId] = nil
			end
		end
	end

	if #collected > 0 then
		self.profileService:SaveAsync(player)
	end

	return { Collected = collected, Count = #collected }
end

-- Прогресс активных заданий для клиента.
function ProductionService:GetJobs(player)
	local slots = self.jobs[player] or {}
	local now = os.clock()
	local list = {}
	for jobId, job in pairs(slots) do
		local product = ProductConfig.Get(job.productId)
		table.insert(list, {
			JobId = jobId,
			ProductId = job.productId,
			ProductName = product and product.name or job.productId,
			EquipmentId = job.equipmentId,
			Remaining = math.max(0, job.finishesAt - now),
			Duration = job.duration,
			Progress = math.clamp(1 - (job.finishesAt - now) / math.max(0.01, job.duration), 0, 1),
			Ready = now >= job.finishesAt,
		})
	end
	table.sort(list, function(a, b)
		return a.Remaining < b.Remaining
	end)
	return list
end

-- Улучшение рецепта: уровень 1..5, повышает цену и скорость.
function ProductionService:UpgradeRecipe(player, productId)
	local product = ProductConfig.Get(productId)
	if not product or not product.upgradeable then
		return { Ok = false, Reason = "NotUpgradeable", Message = "Этот рецепт нельзя улучшить" }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	profile.Recipes = profile.Recipes or {}
	profile.Recipes.Levels = profile.Recipes.Levels or {}
	local current = tonumber(profile.Recipes.Levels[productId]) or 1
	if current >= 5 then
		return { Ok = false, Reason = "MaxLevel", Message = "Рецепт уже максимального уровня" }
	end

	local cost = math.floor(product.price * 0.6 * current)
	local coins = tonumber(profile.Currencies and profile.Currencies.Coins) or 0
	if coins < cost then
		return { Ok = false, Reason = "NotEnoughCoins", Message = string.format("Нужно %d златников", cost) }
	end

	profile.Currencies.Coins = coins - cost
	profile.Recipes.Levels[productId] = current + 1
	self.profileService:SaveAsync(player)

	return {
		Ok = true,
		Level = current + 1,
		Cost = cost,
		Message = string.format("«%s» улучшен до уровня %d", product.name, current + 1),
	}
end

function ProductionService:Release(player)
	self.jobs[player] = nil
end

return ProductionService
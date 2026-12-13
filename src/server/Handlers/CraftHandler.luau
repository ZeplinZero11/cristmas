--[[
	CraftHandler — обработчики производства и поставок (этапы 5–6).

	Клиент присылает только идентификаторы и количества. Цены, качество,
	время и ресурсы считает сервер.

	Действия:
		catalog        — каталог товаров и категорий (для UI)
		start          — начать производство
		jobs           — активные задания
		collect        — забрать готовое
		upgrade_recipe — улучшить рецепт
		suppliers      — список поставщиков и цен
		quote          — расчёт партии без покупки
		buy            — закупить партию
		deliveries     — активные доставки
		collect_deliveries — принять доставки
		sign_contract  — контракт с поставщиком
		stock          — склад игрока
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProductConfig = require(ReplicatedStorage.Shared.Config.ProductConfig)
local ResourceConfig = require(ReplicatedStorage.Shared.Config.ResourceConfig)
local EquipmentConfig = require(ReplicatedStorage.Shared.Config.EquipmentConfig)
local StaffConfig = require(ReplicatedStorage.Shared.Config.StaffConfig)
local CustomerConfig = require(ReplicatedStorage.Shared.Config.CustomerConfig)
local Logger = require(ReplicatedStorage.Shared.Utilities.Logger)

local CraftHandler = {}

CraftHandler.__index = CraftHandler

function CraftHandler.new(ctx)
	local self = setmetatable({}, CraftHandler)
	self.profileService = ctx.profileService
	self.productionService = ctx.productionService
	self.supplyService = ctx.supplyService
	self.security = ctx.security
	return self
end

-- Каталог: категории, товары, оборудование. Без себестоимости по складу.
function CraftHandler:HandleCatalog()
	local categories = {}
	for categoryId, category in pairs(ProductConfig.Categories) do
		table.insert(categories, {
			Id = categoryId,
			Name = category.name,
			Order = category.order,
			Products = (function()
				local list = {}
				for _, product in ipairs(ProductConfig.ByCategory(categoryId)) do
					table.insert(list, {
						Id = product.id,
						Name = product.name,
						Rarity = product.rarity,
						RarityName = (ProductConfig.Rarities[product.rarity] or {}).name or product.rarity,
						Level = product.level,
						Equipment = product.equipment,
						Time = product.time,
						Price = product.price,
						Reputation = product.rep,
						SpecialChance = product.specialChance,
						Visual = product.visual,
						Cost = product.cost,
						Upgradeable = product.upgradeable,
					})
				end
				return list
			end)(),
		})
	end
	table.sort(categories, function(a, b)
		return a.Order < b.Order
	end)

	local equipment = {}
	for _, equipmentId in ipairs(EquipmentConfig.Order) do
		local item = EquipmentConfig.Equipment[equipmentId]
		table.insert(equipment, {
			Id = item.id,
			Name = item.name,
			Tier = item.tier,
			Cost = item.cost,
			RequiredRank = item.requiredRank,
			SpeedMultiplier = item.speedMultiplier,
			QualityBonus = item.qualityBonus,
			Slots = item.slots,
			Categories = item.allowedCategories,
			Description = item.description,
		})
	end

	return { Ok = true, Categories = categories, Equipment = equipment }
end

function CraftHandler:Bind(remotes)
	self.remotes = remotes

	remotes.RequestCraft.OnServerInvoke = function(player, action, payload)
		if type(action) ~= "string" then
			return { Ok = false, Reason = "UnknownAction" }
		end

		-- Лимит частоты на все действия производства.
		if not self.security:Allow("craft", player.UserId) then
			return { Ok = false, Reason = "RateLimited", Message = "Слишком часто" }
		end

		if action == "catalog" then
			return self:HandleCatalog()
		elseif action == "start" then
			return self:_Start(player, payload)
		elseif action == "jobs" then
			return { Ok = true, Jobs = self.productionService:GetJobs(player) }
		elseif action == "collect" then
			local result = self.productionService:Collect(player)
			return { Ok = true, Collected = result.Collected, Count = result.Count }
		elseif action == "upgrade_recipe" then
			if type(payload) ~= "string" then
				return { Ok = false, Reason = "InvalidPayload" }
			end
			return self.productionService:UpgradeRecipe(player, payload)
		elseif action == "suppliers" then
			return self:_Suppliers(player)
		elseif action == "quote" then
			return self:_Quote(player, payload)
		elseif action == "buy" then
			return self:_Buy(player, payload)
		elseif action == "deliveries" then
			return { Ok = true, Deliveries = self.supplyService:GetDeliveries(player) }
		elseif action == "collect_deliveries" then
			local result = self.supplyService:CollectDeliveries(player)
			return { Ok = true, Arrived = result.Arrived, Count = result.Count }
		elseif action == "sign_contract" then
			return self:_SignContract(player, payload)
		elseif action == "stock" then
			return self:_Stock(player)
		elseif action == "staff" then
			return self:_Staff(player)
		end

		Logger.Warn("security", "неизвестное действие craft", { userId = player.UserId, action = tostring(action) })
		return { Ok = false, Reason = "UnknownAction", Message = "Неизвестное действие" }
	end
end

-- { productId = string, equipmentId = string }
function CraftHandler:_Start(player, payload)
	if type(payload) ~= "table" then
		return { Ok = false, Reason = "InvalidPayload" }
	end
	local productId = payload.productId
	local equipmentId = payload.equipmentId or "CartStove"
	if type(productId) ~= "string" or type(equipmentId) ~= "string" then
		return { Ok = false, Reason = "InvalidPayload" }
	end
	return self.productionService:Start(player, productId, equipmentId)
end

-- Список поставщиков с доступностью по рангу.
function CraftHandler:_Suppliers(player)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded" }
	end

	local rank = (profile.Progression and profile.Progression.Rank) or 1
	local list = {}

	for _, supplier in ipairs(ResourceConfig.Suppliers) do
		local offers = {}
		for _, resourceId in ipairs(supplier.offers) do
			local resource = ResourceConfig.Resources[resourceId]
			if resource then
				table.insert(offers, {
					Id = resourceId,
					Name = resource.name,
					BasePrice = resource.basePrice,
					UnitPrice = math.floor(resource.basePrice * supplier.priceMultiplier * 100) / 100,
					Rarity = resource.rarity,
				})
			end
		end

		table.insert(list, {
			Id = supplier.id,
			Name = supplier.name,
			Tier = supplier.tier,
			UnlockRank = supplier.unlockRank,
			IsUnlocked = rank >= supplier.unlockRank,
			PriceMultiplier = supplier.priceMultiplier,
			QualityBonus = supplier.qualityBonus,
			StockMultiplier = supplier.stockMultiplier,
			DeliveryTime = supplier.deliveryTime,
			DelayChance = supplier.delayChance,
			BadQualityChance = supplier.badQualityChance,
			BulkDiscount = supplier.bulkDiscount,
			BulkStep = supplier.bulkStep,
			Offers = offers,
			Contracts = supplier.contracts,
			Flavor = supplier.flavor,
		})
	end

	return { Ok = true, Suppliers = list }
end

function CraftHandler:_Quote(player, payload)
	if type(payload) ~= "table" then
		return { Ok = false, Reason = "InvalidPayload" }
	end
	return self.supplyService:Quote(player, payload.supplierId, payload.resourceId, payload.amount)
end

function CraftHandler:_Buy(player, payload)
	if type(payload) ~= "table" then
		return { Ok = false, Reason = "InvalidPayload" }
	end
	return self.supplyService:Purchase(player, payload.supplierId, payload.resourceId, payload.amount)
end

function CraftHandler:_SignContract(player, payload)
	if type(payload) ~= "table" then
		return { Ok = false, Reason = "InvalidPayload" }
	end
	return self.supplyService:SignContract(player, payload.supplierId, payload.contractId)
end

-- Склад: ресурсы, готовая продукция, доставки.
function CraftHandler:_Stock(player)
	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded" }
	end

	local ingredients = {}
	for _, resourceId in ipairs(ResourceConfig.ResourceOrder) do
		local resource = ResourceConfig.Resources[resourceId]
		local amount = (profile.Inventory and profile.Inventory.Ingredients and profile.Inventory.Ingredients[resourceId]) or 0
		table.insert(ingredients, {
			Id = resourceId,
			Name = resource.name,
			Amount = amount,
			Weight = resource.weight,
			BasePrice = resource.basePrice,
		})
	end

	local products = {}
	for key, amount in pairs((profile.Inventory and profile.Inventory.Products) or {}) do
		local productId, quality = string.match(key, "^(.-)|(.+)$")
		local product = ProductConfig.Get(productId)
		if product then
			table.insert(products, {
				ProductId = productId,
				Name = product.name,
				Quality = quality,
				QualityName = (ProductConfig.Quality[quality] or {}).name or quality,
				Amount = amount,
				Price = ProductConfig.FinalPrice(product, quality, 1),
			})
		end
	end

	return {
		Ok = true,
		Ingredients = ingredients,
		Products = products,
		Used = self.supplyService:GetStorageUsed(profile),
		Capacity = self.supplyService.MaxWarehouseUnits,
	}
end

-- Персонал: список ролей и талантов для UI.
function CraftHandler:_Staff(player)
	local profile = self.profileService:Get(player)
	local rank = profile and ((profile.Progression and profile.Progression.Rank) or 1) or 1

	local roles = {}
	for _, role in ipairs(StaffConfig.Roles) do
		table.insert(roles, {
			Role = role.role,
			Name = role.name,
			UnlockRank = role.unlockRank,
			IsUnlocked = rank >= role.unlockRank,
			Salary = StaffConfig.Salary(role, 1),
			Speed = role.speed,
			Quality = role.quality,
			Stamina = role.stamina,
			Rarity = role.rarity,
			SlotCost = role.slotCost,
			Description = role.description,
		})
	end

	local talents = {}
	for _, talent in ipairs(StaffConfig.Talents) do
		table.insert(talents, {
			Id = talent.id,
			Name = talent.name,
			Text = talent.text,
			Effect = talent.effect,
			Value = talent.value,
		})
	end

	return { Ok = true, Roles = roles, Talents = talents, Automation = StaffConfig.Automation }
end

return CraftHandler
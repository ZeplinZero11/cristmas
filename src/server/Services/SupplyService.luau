--[[
	SupplyService — закупки у поставщиков (этап 6).

	Что делает сервис:
	  - считает цену партии (базовая цена * множитель поставщика * рынок
	    * сезонность * контракт * оптовая скидка);
	  - ограничивает объём партии (stockMultiplier) и общий склад;
	  - оформляет доставку с задержкой и возможной задержкой-сюрпризом;
	  - по прибытии проверяет качество партии и возвращает его в склад;
	  - ведёт контракты поставщиков.

	Цены и качество считаются только здесь: клиент присылает supplierId,
	resourceId и количество, но не цену.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ResourceConfig = require(ReplicatedStorage.Shared.Config.ResourceConfig)
local Logger = require(ReplicatedStorage.Shared.Utilities.Logger)

local SupplyService = {}

SupplyService.__index = SupplyService

SupplyService.MaxWarehouseUnits = 2000

function SupplyService.new(profileService, securityService)
	local self = setmetatable({}, SupplyService)
	self.profileService = profileService
	self.security = securityService
	self.deliveries = {}       -- [player] = { delivery, ... }
	self.marketFactor = 1.0    -- общий множитель рынка (может меняться событиями)
	self.season = "Winter"
	self.nextDeliveryId = 0
	return self
end

function SupplyService:GetSupplier(supplierId)
	for _, supplier in ipairs(ResourceConfig.Suppliers) do
		if supplier.id == supplierId then
			return supplier
		end
	end
	return nil
end

function SupplyService:SetMarketFactor(factor)
	self.marketFactor = math.clamp(tonumber(factor) or 1, 0.5, 2.5)
end

function SupplyService:SetSeason(season)
	self.season = season
end

-- Сезонная скидка: в свой сезон ресурс дешевле на 15%.
function SupplyService:_seasonMultiplier(resourceId)
	if ResourceConfig.Seasonal[resourceId] == self.season then
		return 0.85
	end
	return 1.0
end

-- Контракт игрока с этим поставщиком (если активен).
function SupplyService:_activeContract(profile, supplierId)
	local contracts = (profile.Businesses and profile.Businesses.SupplyContracts) or {}
	local record = contracts[supplierId]
	if type(record) ~= "table" then
		return nil
	end
	if (tonumber(record.ExpiresAt) or 0) < os.time() then
		return nil
	end
	local definition = ResourceConfig.Contracts[record.ContractId]
	return definition
end

-- Стоимость партии без списания. Возвращает итог и разбивку.
function SupplyService:Quote(player, supplierId, resourceId, amount)
	local supplier = self:GetSupplier(supplierId)
	if not supplier then
		return { Ok = false, Reason = "UnknownSupplier", Message = "Поставщик не найден" }
	end

	local resource = ResourceConfig.Resources[resourceId]
	if not resource then
		return { Ok = false, Reason = "UnknownResource", Message = "Ресурс не найден" }
	end

	local offered = false
	for _, id in ipairs(supplier.offers) do
		if id == resourceId then
			offered = true
			break
		end
	end
	if not offered then
		return {
			Ok = false,
			Reason = "NotOffered",
			Message = string.format("«%s» не поставляет %s", supplier.name, resource.name),
		}
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	local rank = (profile.Progression and profile.Progression.Rank) or 1
	if rank < supplier.unlockRank then
		return {
			Ok = false,
			Reason = "RequiredRank",
			RequiredRank = supplier.unlockRank,
			CurrentRank = rank,
			Message = string.format("Поставщик откроется на ранге %d", supplier.unlockRank),
		}
	end

	local count = math.floor(tonumber(amount) or 0)
	if count < 1 then
		return { Ok = false, Reason = "InvalidAmount", Message = "Укажите количество" }
	end

	-- Ограничение запаса у поставщика.
	local maxStock = math.floor(100 * supplier.stockMultiplier)
	if count > maxStock then
		return {
			Ok = false,
			Reason = "StockLimit",
			MaxAmount = maxStock,
			Message = string.format("У поставщика только %d единиц", maxStock),
		}
	end

	-- Склад.
	local storage = self:GetStorageUsed(profile)
	if storage + count > SupplyService.MaxWarehouseUnits then
		return {
			Ok = false,
			Reason = "WarehouseFull",
			Free = math.max(0, SupplyService.MaxWarehouseUnits - storage),
			Message = "Склад переполнен",
		}
	end

	local contract = self:_activeContract(profile, supplierId)
	local unitPrice = resource.basePrice * supplier.priceMultiplier * self.marketFactor * self:_seasonMultiplier(resourceId)
	if contract then
		unitPrice *= contract.priceModifier
	end

	-- Оптовая скидка: за каждые bulkStep единиц — bulkDiscount.
	local bulkSteps = math.floor(count / math.max(1, supplier.bulkStep))
	local discount = math.clamp(bulkSteps * supplier.bulkDiscount, 0, 0.35)
	unitPrice *= (1 - discount)

	local total = math.floor(unitPrice * count + 0.5)

	return {
		Ok = true,
		SupplierId = supplierId,
		ResourceId = resourceId,
		Amount = count,
		UnitPrice = unitPrice,
		Total = total,
		Discount = discount,
		DeliveryTime = supplier.deliveryTime,
		HasContract = contract ~= nil,
		QualityBonus = supplier.qualityBonus + (contract and contract.qualityBonus or 0),
	}
end

function SupplyService:GetStorageUsed(profile)
	local ingredients = (profile.Inventory and profile.Inventory.Ingredients) or {}
	local total = 0
	for _, amount in pairs(ingredients) do
		total += tonumber(amount) or 0
	end
	return total
end

-- Оформление закупки: списывает деньги, создаёт доставку.
function SupplyService:Purchase(player, supplierId, resourceId, amount)
	local quote = self:Quote(player, supplierId, resourceId, amount)
	if not quote.Ok then
		return quote
	end

	local profile = self.profileService:Get(player)
	local coins = tonumber(profile.Currencies and profile.Currencies.Coins) or 0
	if coins < quote.Total then
		return {
			Ok = false,
			Reason = "NotEnoughCoins",
			Required = quote.Total,
			Current = coins,
			Message = string.format("Нужно %d златников", quote.Total),
		}
	end

	local supplier = self:GetSupplier(supplierId)

	profile.Currencies.Coins = coins - quote.Total

	self.nextDeliveryId += 1
	local deliveryId = string.format("delivery_%d_%d", os.time(), self.nextDeliveryId)

	-- Случайная задержка: поставщик может опоздать.
	local delay = quote.DeliveryTime
	if math.random() < (supplier.delayChance or 0) then
		delay += math.random(10, 40)
	end

	self.deliveries[player] = self.deliveries[player] or {}
	table.insert(self.deliveries[player], {
		Id = deliveryId,
		SupplierId = supplierId,
		ResourceId = resourceId,
		Amount = quote.Amount,
		QualityBonus = quote.QualityBonus,
		BadQualityChance = supplier.badQualityChance,
		Price = quote.Total,
		ArrivesAt = os.clock() + delay,
		Delay = delay,
	})

	self.profileService:SaveAsync(player)

	Logger.Info("supply", "закупка оформлена", {
		userId = player.UserId,
		supplier = supplierId,
		resource = resourceId,
		amount = quote.Amount,
		price = quote.Total,
		delay = math.floor(delay),
	})

	return {
		Ok = true,
		DeliveryId = deliveryId,
		Amount = quote.Amount,
		Price = quote.Total,
		Delay = delay,
		Message = string.format("Партия %s в пути", (ResourceConfig.Resources[resourceId] or {}).name or resourceId),
	}
end

-- Проверка качества прибывшей партии: сервер решает, сколько дошло.
function SupplyService:_evaluateDelivery(delivery)
	local lost = 0
	local quality = math.clamp(delivery.QualityBonus, 0, 1)

	if math.random() < delivery.BadQualityChance then
		-- Часть партии испорчена: теряется 10–35%.
		lost = math.floor(delivery.Amount * (0.10 + math.random() * 0.25))
	end

	-- Слабое качество — дополнительная порча.
	if quality < 0.25 and math.random() < 0.4 then
		lost += math.floor(delivery.Amount * 0.10)
	end

	local delivered = math.max(0, delivery.Amount - lost)
	return delivered, lost, quality
end

-- Приём доставок. Вызывается по таймеру; возвращает список пришедшего.
function SupplyService:CollectDeliveries(player)
	local list = self.deliveries[player]
	if not list then
		return { Arrived = {}, Count = 0 }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Arrived = {}, Count = 0 }
	end

	profile.Inventory = profile.Inventory or {}
	profile.Inventory.Ingredients = profile.Inventory.Ingredients or {}

	local now = os.clock()
	local arrived = {}
	local remaining = {}

	for _, delivery in ipairs(list) do
		if now >= delivery.ArrivesAt then
			local delivered, lost, quality = self:_evaluateDelivery(delivery)
			local resourceId = delivery.ResourceId
			profile.Inventory.Ingredients[resourceId] =
				(tonumber(profile.Inventory.Ingredients[resourceId]) or 0) + delivered

			table.insert(arrived, {
				DeliveryId = delivery.Id,
				ResourceId = resourceId,
				ResourceName = (ResourceConfig.Resources[resourceId] or {}).name or resourceId,
				Delivered = delivered,
				Lost = lost,
				Quality = quality,
				QualityLabel = quality >= 0.7 and "Отличное" or (quality >= 0.4 and "Хорошее" or "Слабое"),
			})

			Logger.Debug("supply", "партия прибыла", {
				userId = player.UserId,
				resource = resourceId,
				delivered = delivered,
				lost = lost,
			})
		else
			table.insert(remaining, delivery)
		end
	end

	self.deliveries[player] = remaining

	if #arrived > 0 then
		self.profileService:SaveAsync(player)
	end

	return { Arrived = arrived, Count = #arrived }
end

-- Активные доставки для клиента.
function SupplyService:GetDeliveries(player)
	local list = self.deliveries[player] or {}
	local now = os.clock()
	local result = {}
	for _, delivery in ipairs(list) do
		table.insert(result, {
			DeliveryId = delivery.Id,
			ResourceId = delivery.ResourceId,
			Amount = delivery.Amount,
			Remaining = math.max(0, delivery.ArrivesAt - now),
			Ready = now >= delivery.ArrivesAt,
		})
	end
	return result
end

function SupplyService:Release(player)
	self.deliveries[player] = nil
end

-- Заключение контракта с поставщиком.
function SupplyService:SignContract(player, supplierId, contractId)
	local supplier = self:GetSupplier(supplierId)
	if not supplier then
		return { Ok = false, Reason = "UnknownSupplier", Message = "Поставщик не найден" }
	end

	local allowed = false
	for _, id in ipairs(supplier.contracts) do
		if id == contractId then
			allowed = true
			break
		end
	end
	if not allowed then
		return { Ok = false, Reason = "ContractUnavailable", Message = "Такого контракта у поставщика нет" }
	end

	local definition = ResourceConfig.Contracts[contractId]
	if not definition then
		return { Ok = false, Reason = "UnknownContract", Message = "Контракт не найден" }
	end

	local profile = self.profileService:Get(player)
	if not profile then
		return { Ok = false, Reason = "ProfileNotLoaded", Message = "Профиль ещё загружается" }
	end

	profile.Businesses = profile.Businesses or {}
	profile.Businesses.SupplyContracts = profile.Businesses.SupplyContracts or {}
	profile.Businesses.SupplyContracts[supplierId] = {
		ContractId = contractId,
		SignedAt = os.time(),
		ExpiresAt = os.time() + definition.duration,
	}

	self.profileService:SaveAsync(player)

	return {
		Ok = true,
		ContractId = contractId,
		ExpiresIn = definition.duration,
		Message = string.format("Контракт «%s» подписан", definition.name),
	}
end

return SupplyService
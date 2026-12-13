--[[
	GarlandAnimator — бегущие огни гирлянды на главной ёлке.

	Сервер ставит лампочки с тегом GarlandBulb и атрибутом BulbIndex,
	цвет меняется только у этого игрока: анимация не нагружает сеть.
	Лампочки могут подгружаться и выгружаться (StreamingEnabled),
	поэтому список ведётся по сигналам CollectionService.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GarlandAnimator = {}

local TAG = "GarlandBulb"
local STEP = 0.14

-- Тёплые огни и цветные акценты; «волна» бежит снизу вверх по спирали.
local COLORS = {
	Color3.fromRGB(255, 214, 128),
	Color3.fromRGB(255, 120, 90),
	Color3.fromRGB(255, 214, 128),
	Color3.fromRGB(120, 220, 150),
	Color3.fromRGB(255, 214, 128),
	Color3.fromRGB(150, 180, 255),
}
local DIM = Color3.fromRGB(110, 80, 40)

function GarlandAnimator.Start()
	local bulbs = {}
	local function add(bulb)
		if bulb:IsA("BasePart") then
			bulbs[bulb] = bulb:GetAttribute("BulbIndex") or 0
		end
	end
	for _, bulb in ipairs(CollectionService:GetTagged(TAG)) do
		add(bulb)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(bulb)
		bulbs[bulb] = nil
	end)

	local elapsed = 0
	local frame = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < STEP then
			return
		end
		elapsed = 0
		frame += 1
		for bulb, index in pairs(bulbs) do
			-- Каждая 9-я лампочка в «волне» гаснет: огни бегут вверх.
			local phase = (index - frame) % 9
			if phase == 0 then
				bulb.Color = DIM
			else
				bulb.Color = COLORS[(index + math.floor(frame / 24)) % #COLORS + 1]
			end
		end
	end)
end

return GarlandAnimator

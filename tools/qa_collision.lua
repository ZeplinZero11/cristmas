-- QA: анализ коллизий карты. Запускать в Command Bar в контексте Server во время Play.
local WS = workspace
local map = WS:FindFirstChild("Map")
local out = {}
local function log(...) table.insert(out, table.concat({...}, " ")) end
local function path(i) return (i:GetFullName():gsub("^Workspace%.Map%.", "")) end

local parts = {}
for _, d in ipairs(map:GetDescendants()) do
	if d:IsA("BasePart") then table.insert(parts, d) end
end
log("parts:", #parts)

-- 1. Незаякоренные части (упадут / будут толкаться)
local n = 0
for _, p in ipairs(parts) do
	if not p.Anchored then
		n += 1; if n <= 10 then log("UNANCHORED", path(p)) end
	end
end
log("unanchored total", n)

-- 2. Невидимые стены: CanCollide и почти прозрачные
n = 0
for _, p in ipairs(parts) do
	if p.CanCollide and p.Transparency >= 0.8 and p.Size.Magnitude > 3 then
		n += 1; if n <= 25 then log("INVISIBLE_COLLIDER", path(p), "T=" .. p.Transparency, tostring(p.Size)) end
	end
end
log("invisible colliders", n)

-- 3. Мелкий коллайдящий декор (спотыкание): высота 0.3..2.5 и не пол
n = 0
for _, p in ipairs(parts) do
	if p.CanCollide and p.Size.Y > 0.3 and p.Size.Y < 2.5 and p.Size.X < 6 and p.Size.Z < 6 then
		n += 1; if n <= 25 then log("SMALL_COLLIDER", path(p), tostring(p.Size), p.Material.Name) end
	end
end
log("small colliders", n)

-- 4. Сетка лучей: высота пола, дыры, ступени
local minX, maxX, minZ, maxZ, maxY = math.huge, -math.huge, math.huge, -math.huge, -math.huge
for _, p in ipairs(parts) do
	if p.Size.Magnitude < 2000 then
		minX = math.min(minX, p.Position.X - p.Size.X / 2); maxX = math.max(maxX, p.Position.X + p.Size.X / 2)
		minZ = math.min(minZ, p.Position.Z - p.Size.Z / 2); maxZ = math.max(maxZ, p.Position.Z + p.Size.Z / 2)
		maxY = math.max(maxY, p.Position.Y + p.Size.Y / 2)
	end
end
log("bounds X", math.floor(minX), math.floor(maxX), "Z", math.floor(minZ), math.floor(maxZ), "Ytop", math.floor(maxY))
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local chars = {}
for _, pl in ipairs(game.Players:GetPlayers()) do if pl.Character then table.insert(chars, pl.Character) end end
params.FilterDescendantsInstances = chars
params.RespectCanCollide = true

local STEP = 4
local grid = {}
local holes, top = 0, maxY + 50
local function key(ix, iz) return ix .. "," .. iz end
for x = minX, maxX, STEP do
	for z = minZ, maxZ, STEP do
		local r = WS:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 200), 0), params)
		local ix, iz = math.floor((x - minX) / STEP), math.floor((z - minZ) / STEP)
		if r then
			grid[key(ix, iz)] = { y = r.Position.Y, inst = r.Instance, x = x, z = z }
		else
			holes += 1
		end
	end
end
log("grid holes (no floor):", holes)

-- 5. BFS проходимости от спавна (шаг <= 7 вверх, свободно 5 над полом)
local spawn
for _, d in ipairs(map:GetDescendants()) do
	if d:IsA("SpawnLocation") and d.Enabled then spawn = d break end
end
log("spawn", spawn and path(spawn) or "NONE", spawn and tostring(spawn.Position) or "")
local function clear(cell)
	local o = Vector3.new(cell.x, cell.y + 0.2, cell.z)
	local hit = WS:Raycast(o, Vector3.new(0, 5, 0), params)
	return hit == nil
end
local reach = {}
if spawn then
	local sx = math.floor((spawn.Position.X - minX) / STEP)
	local sz = math.floor((spawn.Position.Z - minZ) / STEP)
	local q = { { sx, sz } }
	reach[key(sx, sz)] = true
	local head = 1
	while head <= #q do
		local c = q[head]; head += 1
		local cell = grid[key(c[1], c[2])]
		for _, dlt in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local nx, nz = c[1] + dlt[1], c[2] + dlt[2]
			local k = key(nx, nz)
			local nc = grid[k]
			if not reach[k] and nc and cell and nc.y - cell.y <= 7 and nc.y > -50 and clear(nc) then
				reach[k] = true
				table.insert(q, { nx, nz })
			end
		end
	end
	log("reachable cells", #q)
end

-- 6. Интерактивные точки: достижимы ли
local CS = game:GetService("CollectionService")
local function checkTag(tag)
	for _, inst in ipairs(CS:GetTagged(tag)) do
		if inst:IsDescendantOf(map) then
			local pos = inst:IsA("Model") and inst:GetPivot().Position or (inst:IsA("BasePart") and inst.Position)
			if pos then
				local ix, iz = math.floor((pos.X - minX) / STEP), math.floor((pos.Z - minZ) / STEP)
				local ok = false
				for dx = -3, 3 do for dz = -3, 3 do if reach[key(ix + dx, iz + dz)] then ok = true end end end
				log(ok and "  ok" or "  UNREACHABLE", tag, path(inst))
			end
		end
	end
end
for _, t in ipairs({ "TravelStation", "QuestBoard", "ProductionArea", "StorageArea", "MarketArea", "CustomerArea", "TutorialArea", "GlobalEventArea", "StoryNPC" }) do
	checkTag(t)
end

-- 7. Застревание: персонаж внутри коллайдера на спавне
if spawn then
	local box = WS:GetPartBoundsInBox(spawn.CFrame + Vector3.new(0, 4, 0), Vector3.new(4, 5, 2))
	for _, p in ipairs(box) do if p.CanCollide and p ~= spawn and not p:IsDescendantOf(chars[1] or WS.Terrain) then log("SPAWN_BLOCKED_BY", path(p)) end end
end

-- 8. Край карты: есть ли барьеры (пол до края + проверка падения)
local edgeOpen = 0
for x = minX, maxX, 16 do
	for _, z in ipairs({ minZ - 6, maxZ + 6 }) do
		if not WS:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 200), 0), params) then edgeOpen += 1 end
	end
end
log("edge samples with void outside:", edgeOpen, "FallenPartsDestroyHeight", WS.FallenPartsDestroyHeight)

-- 9. Перекрытия крупных коллайдеров (z-fighting / застревания)
local overl = 0
for i, p in ipairs(parts) do
	if p.CanCollide and p.Transparency < 0.5 and p.Size.Magnitude > 4 then
		local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = { map }
		for _, o in ipairs(WS:GetPartsInPart(p, op)) do
			if o ~= p and o.CanCollide and o.Size.Magnitude > 4 and math.abs(o.Position.Y - p.Position.Y) < 0.05 and o.Size.Y == p.Size.Y and o.Material ~= p.Material then
				overl += 1; if overl <= 10 then log("ZFIGHT", path(p), "<>", path(o)) end
			end
		end
	end
end
log("zfight pairs", overl)

print("===QA===\n" .. table.concat(out, "\n"))

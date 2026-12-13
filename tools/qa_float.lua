-- QA: висящие в воздухе части и пересечения коллайдеров. Server, во время Play.
local WS = workspace
local map = WS:FindFirstChild("Map")
local chars = {}
for _, pl in ipairs(game.Players:GetPlayers()) do if pl.Character then table.insert(chars, pl.Character) end end
local function path(i) return (i:GetFullName():gsub("^Workspace%.Map%.", "")) end
local function extY(p)
	local cf = p.CFrame
	return math.abs(cf.UpVector.Y) * p.Size.Y / 2 + math.abs(cf.RightVector.Y) * p.Size.X / 2 + math.abs(cf.LookVector.Y) * p.Size.Z / 2
end
local floating, inter = {}, {}
for _, p in ipairs(map:GetDescendants()) do
	if p:IsA("BasePart") and p.Transparency < 0.95 and p.Name ~= "Ground" and p.Name ~= "Floor" then
		local touching = WS:GetPartBoundsInBox(p.CFrame, p.Size + Vector3.new(0.3, 0.3, 0.3))
		local others = 0
		for _, o in ipairs(touching) do if o ~= p and not o:IsDescendantOf(chars[1] or WS.Terrain) then others += 1 end end
		local bottom = p.Position.Y - extY(p)
		if others == 0 and bottom > 0.2 then
			local k = p.Name
			floating[k] = floating[k] or { n = 0, ex = path(p), gap = bottom }
			floating[k].n += 1
		end
		if p.CanCollide and p.Transparency < 0.5 then
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Include
			op.FilterDescendantsInstances = { map }
			for _, o in ipairs(WS:GetPartsInPart(p, op)) do
				if o ~= p and o.CanCollide and o.Name ~= "Ground" and o.Name ~= "Floor" and o.Name ~= "Bounds" then
					local a, b = p.Name, o.Name
					if a > b then a, b = b, a end
					local k = a .. " <> " .. b
					inter[k] = inter[k] or { n = 0, ex = path(p) .. " | " .. path(o) }
					inter[k].n += 1
				end
			end
		end
	end
end
for k, v in pairs(floating) do print("QF|", "FLOAT", k, "x" .. v.n, "bottomY=" .. string.format("%.2f", v.gap), v.ex) end
for k, v in pairs(inter) do print("QF|", "INTERSECT", k, "x" .. v.n, v.ex) end
print("QF|", "done")

--!nocheck
-- What a player picks up coming up in their hand (client/Held): checks, and with an output file a film
-- (tools/emulate/film.mjs): a seashell, a gold nugget, a snow globe and a Golden Key.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/held.luau build/place.rbxl [out.json]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local out = process.args[2]
local game = emu.game
local Shared = game:GetService("ReplicatedStorage").Shared
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)
emu.require(Shared.Models.Builder).loadMeshes(1)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
local Arm, Reach, Held = emu.require(Shared.ArmReach), emu.require(Client.Reach), emu.require(Client.Held)
local DT = 1 / 60
local folder = Instance.new("Folder")
folder.Parent = game.Workspace

local function lay(p)
	return function(pose)
		local r, l = Reach.bones(p.m, 1), Reach.bones(p.m, -1)
		local w, at, side = Reach.step(DT, r.chest.CFrame, function(e)
			return if e < 0 then l.sAt else r.sAt
		end, r.arm, false)
		p.w = w
		if w then
			local up, fore = Arm.solve((if side < 0 then l else r).arm, at)
			local n = if side < 0 then "Left" else "Right"
			pose[n .. "Shoulder"] = (pose[n .. "Shoulder"] or CFrame.new()):Lerp(up, w)
			pose[n .. "Elbow"] = (pose[n .. "Elbow"] or CFrame.new()):Lerp(fore, w)
		end
	end
end

-- The real things, as their own modules make them.
local function first(set)
	return emu.require(set).LIST[1]
end
local THINGS = {
	{ "shell", function() return emu.require(Client.IslandShells)._build(first(Shared.IslandShells)) end },
	{ "nugget", function() return emu.require(Client.DesertNuggets)._build(first(Shared.DesertNuggets)) end },
	{ "globe", function() return emu.require(Client.SnowGlobes)._build(first(Shared.SnowGlobes)) end },
	{ "key", function() return emu.require(Client.GoldenKeys)._build(first(Shared.GoldenKeys)) end },
}
for _, size in { 0.7, 1, 1.35 } do
	for _, t in THINGS do
		local p = Body.new(size, folder)
		local root = CFrame.new(0, p.stand, 0)
		Body.step(p, root, 0, false, DT)
		local m = t[2]()
		m:PivotTo(CFrame.new(0.5, 3, -5))
		m.Parent = folder
		assert(Held.take(m, p.m), `{t[1]}: taken`)
		local list = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(list, d)
			end
		end
		local was, most = list[1].CFrame.Position, 0
		for f = 1, 60 do
			Body.step(p, root, 0, false, DT, lay(p))
			Held.step(DT)
			local now = list[1].CFrame.Position
			most = math.max(most, (now - was).Magnitude / DT)
			was = now
		end
		local b = Reach.bones(p.m, 1)
		local palm = b.lower.CFrame * (b.eL + b.arm.fore)
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, d in list do
			low, high = low:Min(d.CFrame.Position), high:Max(d.CFrame.Position)
		end
		local off = ((low + high) / 2 - palm).Magnitude
		assert(p.w == 1 and off < 1.5 * size, `{t[1]} at size {size}: {off} from the hand`)
		assert((high - low).Magnitude < 2.9 * size and most < 60, `{t[1]}: {(high - low).Magnitude} across, {most} studs a second`)
		for _ = 1, 60 do
			Body.step(p, root, 0, false, DT, lay(p))
			Held.step(DT)
		end
		assert(m.Parent == nil and Reach.mine == nil, `{t[1]}: put away`)
		print(`{t[1]} at size {size}: {math.round(off * 100) / 100} studs from the palm`)
		p.m:Destroy()
	end
end
print("checks ok")
if not out then
	return
end

local LONG = 130
local p = Body.new(1, folder)
local order, parts, rows, cams = {}, {}, {}, {}
for _, d in p.m:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
local body = #order
local things, sizes = {}, {}
for i, t in THINGS do
	local m = t[2]()
	m.Parent = folder
	things[i] = { m = m, parts = {} }
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(things[i].parts, { d = d, k = #parts + 1, size = d.Size })
			table.insert(parts, Gui.partOf(d))
		end
	end
end
for i, t in things do
	local home = CFrame.new(0.5, if i == 4 then 6 else 2.6, -6)
	for f = 1, LONG do
		if f < 36 then
			t.m:PivotTo(home * CFrame.Angles(0, f * DT * 0.9, 0))
		elseif f == 36 then
			assert(Held.take(t.m, p.m))
		end
		Body.step(p, CFrame.new(0, p.stand, 0), 0, false, DT, lay(p))
		if f >= 36 then
			Held.step(DT)
		end
		local row = {}
		for n = 1, #parts do
			for c, v in { 0, -900, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } do
				row[(n - 1) * 12 + c] = v
			end
		end
		local function put(n, d, k)
			for c, v in { d.CFrame:GetComponents() } do
				row[(n - 1) * 12 + c] = math.round((if c > 3 then v * k else v) * 10000) / 10000
			end
		end
		for n = 1, body do
			put(n, order[n], 1)
		end
		if t.m.Parent then
			for _, x in t.parts do
				-- (Its size goes into its turn: the film's pieces keep theirs.)
				put(x.k, x.d, x.d.Size.X / x.size.X)
			end
		end
		table.insert(rows, row)
		table.insert(cams, { from = { 4.5, 7, 11 }, at = { 0.5, 3.4, -1 } })
	end
end
fs.writeFile(out, serde.encode("json", { fps = 60, parts = parts, frames = rows, cams = cams, width = 24 }))
print(`filmed {#rows} frames, {#parts} parts`)

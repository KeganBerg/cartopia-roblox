--!nocheck
-- The crater jump and the melt played through without Roblox (client/CraterJump, client/CarMelt): over at
-- speed, short of it, and in by the side, with the parts of EditableMesh they use stood in for.
--   lune run tools/emulate/craterjump.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local emu = Emu.load(process.args[1])
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
player.UserId = 1
game:GetService("Players").LocalPlayer = player
Emu.fakeMeshPacks(emu)
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local Jump = emu.require(RS.Shared.CraterJump)
local Island = emu.require(RS.Shared.Island)
local Melt = emu.require(RS.Shared.CarMelt)
local CarDrive = emu.require(Client.CarDrive)
local SandKit = emu.require(Client.SandKit)
local Show = emu.require(Client.EruptionShow)
local CarMelt = emu.require(Client.CarMelt)
local CraterJump = emu.require(Client.CraterJump)
local V = Island.VOLCANO
Show.lakeY, Show.lakeR = Jump.flight(10).lake, 42

-- The car: a few pieces, and who's in it.
local UP = 3
local root = Instance.new("Part")
root.Name, root.Size = "HumanoidRootPart", Vector3.new(2, 2, 1)
local function car(at)
	local m = Instance.new("Model")
	for _, p in { { "Body", 10, 3, 16, 0, 2.6, 0, 0 }, { "Roof", 7, 2, 7, 0, 4.4, 1, 0 }, { "Glass", 7, 1.6, 7, 0, 4.2, 1, 0.5 }, { "WheelL", 1.4, 3, 3, -4, 1.5, -5, 0 }, { "WheelR", 1.4, 3, 3, 4, 1.5, -5, 0 } } do
		local b = Instance.new(if p[1] == "Body" then "MeshPart" else "Part")
		b.Name, b.Size, b.Transparency = p[1], Vector3.new(p[2], p[3], p[4]), p[8]
		b.Color = Color3.fromRGB(40, 90, 220)
		if p[1] == "Body" then
			(b :: any).TextureID = ""
		end
		b.CFrame = at * CFrame.new(p[5], p[6], p[7])
		b.Parent = m
	end
	m.Parent = game.Workspace
	return m
end
local speed, drawn, toasts = 0, nil, {}
SandKit.body = function()
	return nil, root, { HipHeight = UP - 1, Health = 100 }
end
SandKit.toast = function(t)
	table.insert(toasts, t)
end
SandKit.flash, SandKit.unflash, SandKit.sfx, SandKit.play = function() end, function() end, function() end, function() end
CarDrive.isActive = function()
	return true
end
CarDrive.speed = function()
	return speed
end
CarDrive.setSpeed = function(v)
	speed = v
end
CarDrive.place = function(cf)
	root.CFrame = cf
end
CarDrive.drawn = function()
	return drawn
end
CarDrive.shake = function() end

-- A box of 9 x 4 x 15 points at half size for the body's mesh, and what's done to it.
local last
local function fakeMesh()
	local m = { pos = {}, colours = {}, faces = {}, sets = 0 }
	for i = 0, 8 do
		for j = 0, 3 do
			for k = 0, 14 do
				table.insert(m.pos, Vector3.new((i / 8 - 0.5) * 5, (j / 3 - 0.5) * 1.5, (k / 14 - 0.5) * 8))
			end
		end
	end
	for i = 1, #m.pos - 2 do
		m.faces[i] = { i, i + 1, i + 2 }
	end
	local function list(t, from)
		local out = {}
		for i in t do
			out[i] = i + from
		end
		return out
	end
	function m:GetVertices()
		return list(m.pos, 0)
	end
	function m:GetPosition(i)
		return m.pos[i]
	end
	function m:AddColor(c)
		table.insert(m.colours, c)
		return #m.colours + 100000
	end
	function m:GetFaces()
		return list(m.faces, 0)
	end
	function m:GetFaceVertices(i)
		return m.faces[i]
	end
	function m:SetFaceColors(_, c)
		assert(#c == 3 and c[1] and c[2] and c[3])
	end
	function m:GetNormals()
		return { 1 }
	end
	function m:ResetNormal() end
	function m:BatchSetValues(ids, values)
		assert(#ids == #values)
		m.sets += 1
		for i, id in ids do
			if id > 100000 then
				m.colours[id - 100000] = values[i]
			else
				m.pos[id] = values[i]
			end
		end
	end
	function m:Destroy()
		m.gone = true
	end
	last = m
	return m
end
CarMelt._edit = fakeMesh
CarMelt._part = function()
	return Instance.new("MeshPart")
end
CarMelt._size = function()
	return Vector3.new(5, 1.5, 8)
end

local function stands(x, y, z, tx, tz)
	return Emu.lookAt(Vector3.new(x, y, z), Vector3.new(x + tx, y, z + tz))
end
local function meltings(): number
	local n = 0
	for _, c in game.Workspace:GetChildren() do
		n += if c.Name == "MeltingCar" then 1 else 0
	end
	return n
end
local function play(name, v, from)
	speed = v
	table.clear(toasts)
	local at = from or stands(Jump.LIP.x - Jump.LIP.tx * 30, Jump.LIP.y, Jump.LIP.z - Jump.LIP.tz * 30, Jump.LIP.tx, Jump.LIP.tz)
	root.CFrame = at * CFrame.new(0, UP, 0)
	if drawn then
		drawn:Destroy()
	end
	drawn = car(at)
	local most, t, seen = -math.huge, 0, 0
	for _ = 1, 60 * 16 do
		t += 1 / 60
		if CarDrive.carry then
			if not CarDrive.carry(1 / 60, root) then
				CarDrive.carry = nil
			end
		elseif #toasts == 0 then
			root.CFrame *= CFrame.new(0, 0, -speed / 60)
		else
			break
		end
		Emu.resumeWaits()
		CraterJump._step()
		most = math.max(most, root.CFrame.Position.Y)
		seen = math.max(seen, meltings())
		local p = root.CFrame.Position
		assert(p.X == p.X and p.Y == p.Y and p.Z == p.Z, name .. ": lost")
	end
	print(string.format("%s: %.1f s, highest %.0f, ends (%.0f, %.0f, %.0f), melted %d, %s", name, t, most, root.CFrame.Position.X - V.x, root.CFrame.Position.Y, root.CFrame.Position.Z - V.z, seen, table.concat(toasts, " | ")))
	return seen, #toasts
end
local m, n = play("fast", 90)
assert(m == 0 and n == 1, "fast: it should clear it")
m, n = play("slow", 30)
assert(m == 1 and n == 1, "slow: it should melt")
assert(math.abs(root.CFrame.Position.Y - Island.EMBER_PARK.y - UP) < 0.1, "slow: back in the car park")
-- Its body bent: lower and longer spread than it was, every number real, soot and glow where there was blue.
local top, hot = -math.huge, 0
for _, p in last.pos do
	assert(p.X == p.X and p.Y == p.Y and p.Z == p.Z)
	top = math.max(top, p.Y)
end
for _, c in last.colours do
	hot = math.max(hot, c.R)
	assert(c.B < 0.5, "paint left")
end
print(string.format("  its body: %d points set %d times, top %.2f of 0.75, red %.2f", #last.pos, last.sets, top, hot))
assert(last.sets > 60 and top < 0.4 and hot > 0.8 and last.gone)
m, n = play("in by the side", 14, stands(V.x + 20, Show.lakeY + 0.5, V.z - 20, -0.7, 0.7))
assert(m == 1 and n == 1, "side: it should melt")
assert(meltings() == 0, "nothing of it left behind")
local _ = Melt
print("crater jump: ok")
process.exit(0)

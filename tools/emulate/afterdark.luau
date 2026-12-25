--!nocheck
-- After Dark's meet at night (shared/AfterDark, client/AfterDark, client/AfterDarkBattle) with the
-- city (or the highway's roadside stop) round it, for render.mjs:
--
--   SPOT=roof|docks|diner lune run tools/emulate/afterdark.luau build/place.rbxl
--
-- writes build/afterdark-<spot>.json (the parts, the meet's lights, a night room) and cameras
-- build/afterdark-<spot>-<view>-cam.json. PHONE=1 builds what a phone builds.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

roblox.implementProperty("ProximityPromptService", "PromptTriggered", function()
	return { Connect = function() return { Disconnect = function() end } end }
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true

local AD = emu.require(RS.Shared.AfterDark)
local Metro = emu.require(RS.Shared.Metro)
local MetroEdge = emu.require(RS.Shared.MetroEdge)
local Farmland = emu.require(Client.Farmland)
local Meet = emu.require(Client.AfterDark)
local Battle = emu.require(Client.AfterDarkBattle)

local which = process.env.SPOT or "roof"
local spot = AD.byId[which]
assert(spot, "no spot " .. which)
local MID = Vector3.new(spot.x, spot.y, spot.z)
local R = tonumber(process.env.R or "420")
local function near(x, z, r)
	return (x - MID.X) ^ 2 + (z - MID.Z) ^ 2 < (r or R) ^ 2
end

local ground = Instance.new("Folder")
ground.Name = "Ground"
ground.Parent = game.Workspace
local function part(cf, size, hex, mat, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = Enum.Material[mat or "SmoothPlastic"] or Enum.Material.SmoothPlastic
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Parent = ground
	return p
end

-- The surroundings: the city's streets and blocks (each block's own pieces, the car park and the
-- harbour among them), its towers as boxes; by the diner, the roadside stop's ground and buildings.
local season = "winter"
for _, q in Metro.fixed(season) do
	if not q.hidden and near(q.x, q.z, R + 200) then
		part(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.ry or 0, 0) * CFrame.Angles(q.rx or 0, 0, 0) * CFrame.Angles(0, 0, q.rz or 0), Vector3.new(q.w, q.h, q.d), q.c, q.m)
	end
end
for _, sp in Metro.spots(season) do
	if near(sp.x, sp.z, R + 120) then
		local f = CFrame.new(sp.x, sp.y - 0.6, sp.z) * CFrame.Angles(0, sp.yaw or 0, 0)
		for _, q in sp.pieces do
			local ok, p = pcall(Farmland.make, q, f)
			if ok and p then
				p.Parent = ground
			end
		end
	end
end
for _, t in Metro.towers(false) do
	if near(t[1], t[3], R + 400) then
		part(CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
	end
end
if which == "diner" then
	for _, q in MetroEdge.fixed(season) do
		if not q.hidden and near(q.x, q.z, R) then
			part(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.ry or 0, 0) * CFrame.Angles(q.rx or 0, 0, 0) * CFrame.Angles(0, 0, q.rz or 0), Vector3.new(q.w, q.h, q.d), q.c, q.m)
		end
	end
	for _, q in MetroEdge.ground(season, "meadow") do
		if not q.hidden and near(q.x, q.z, R) then
			part(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.ry or 0, 0) * CFrame.Angles(q.rx or 0, 0, 0) * CFrame.Angles(0, 0, q.rz or 0), Vector3.new(q.w, q.h, q.d), q.c, q.m)
		end
	end
	for _, q in MetroEdge.props() do
		if near(q.x, q.z, 260) then
			local ok, m = pcall(Builder.build, q.name)
			if ok and m then
				if q.scale and q.scale ~= 1 then
					pcall(function()
						m:ScaleTo(q.scale)
					end)
				end
				m:PivotTo(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw or 0, 0))
				m.Parent = ground
			end
		end
	end
end

-- The meet, as a client builds it, and the drift box with tonight's first Night Owl.
local phone = process.env.PHONE ~= nil
local meet = Meet.build(spot, game.Workspace, { phone = phone, prompt = false })
for i = 1, 3 do
	Meet.step(meet, i * 0.3, nil, phone)
end
game.Workspace:SetAttribute("AfterDarkBoard", '{"night":1,"rows":[["NightRider",1460],["kbergy",1120],["DriftQueen",890]]}')
pcall(Battle._scene, spot, tonumber(process.env.OWL or "1"))
-- Car of the Night (SHOWCAR=1): a car on show on the turntable, the crowd round it cheering and a
-- couple of camera flashes.
if process.env.SHOWCAR then
	local COTN = emu.require(RS.Shared.CarOfTheNight)
	local sx, sz, sy = COTN.standAt(spot, AD.layout(spot))
	local st = AD.layout(spot).stand
	local car = Builder.build(process.env.CAR or "kaze", Color3.fromHex(process.env.PAINT or "#e53935"))
	if car then
		car:PivotTo(CFrame.new(sx, sy, sz) * CFrame.Angles(0, spot.yaw + st.turn + 0.9, 0))
		car.Parent = game.Workspace
	end
	local at = Vector3.new(sx, sy + 2.5, sz)
	for _, f in meet.folk do
		local d = f.base.Position - Vector3.new(sx, sy, sz)
		if math.sqrt(d.X * d.X + d.Z * d.Z) < AD.STAND_R + 14 then
			f.cheer = at
		end
	end
	Meet.step(meet, 1.37, nil, phone)
	local Show = emu.require(Client.CarOfTheNight)
	pcall(function()
		local s = Show._stand(meet)
		s.tag.Enabled = true
		s.tagName.Text = "kbergy"
	end)
	-- (A flash only lasts a blink in the game: FLASH=1 freezes two mid-blink.)
	for k = 1, if process.env.FLASH then 2 else 0 do
		local a = k * 2.4
		local p = Instance.new("Part")
		p.Anchored = true
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromHex("#fff8ec")
		p.Size = Vector3.new(0.35, 0.35, 0.35)
		p.CFrame = CFrame.new(sx, sy, sz) * CFrame.Angles(0, spot.yaw + st.turn, 0) * CFrame.new(math.sin(a) * 12.4, 5.6, math.cos(a) * 12.4)
		local l = Instance.new("PointLight")
		l.Color = p.Color
		l.Range = 16
		l.Brightness = 2
		l.Parent = p
		p.Parent = game.Workspace
	end
end
-- The rival who's up waiting beside the box (client/AfterDarkRace; RIVAL=1..6), and the flyer
-- walls (client/AfterDarkFlyers).
local ADR = emu.require(RS.Shared.AfterDarkRace)
local Race = emu.require(Client.AfterDarkRace)
local Flyers = emu.require(Client.AfterDarkFlyers)
local rivalIx = tonumber(process.env.RIVAL or "1")
local okCar, carErr = pcall(Race._car, ADR.id(spot, rivalIx))
if not okCar then
	print("rival car:", carErr)
end
local flyerFolder = Instance.new("Folder")
flyerFolder.Name = "Flyers"
flyerFolder.Parent = game.Workspace
for k, w in AD.flyers(spot) do
	local m = Flyers.wall(flyerFolder, w, k)
	if process.env.TONIGHT then
		for _, d in m:GetDescendants() do
			if d:IsA("Frame") and d.Name == "Tonight" then
				d.Visible = true
			end
		end
	end
end

-- What the meet's things run into in the surroundings (boxes round each part in the spot's frame,
-- which the city's pieces line up with; the ground and anything flat on it left out).
local spotFrame = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, spot.yaw, 0)
local function box(p)
	local cf, sz = p.CFrame, p.Size
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz2 in { -1, 1 } do
				local c = spotFrame:PointToObjectSpace(cf * Vector3.new(sx * sz.X / 2, sy * sz.Y / 2, sz2 * sz.Z / 2))
				lo = Vector3.new(math.min(lo.X, c.X), math.min(lo.Y, c.Y), math.min(lo.Z, c.Z))
				hi = Vector3.new(math.max(hi.X, c.X), math.max(hi.Y, c.Y), math.max(hi.Z, c.Z))
			end
		end
	end
	return lo, hi
end
if process.env.CLASH then
	local floor = 0.8
	local env = {}
	for _, d in ground:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local lo, hi = box(d)
			if hi.Y > floor and (hi - lo).Magnitude < 400 and math.abs((lo.X + hi.X) / 2) < 380 and math.abs((lo.Z + hi.Z) / 2) < 380 then
				table.insert(env, { d, lo, hi })
			end
		end
	end
	local seen = {}
	local mine = meet.model:GetDescendants()
	for _, d in flyerFolder:GetDescendants() do
		table.insert(mine, d)
	end
	for _, d in game.Workspace:FindFirstChild("AfterDarkRace") and game.Workspace.AfterDarkRace:GetDescendants() or {} do
		table.insert(mine, d)
	end
	-- (The drift box, its sign and their props.)
	for _, d in game.Workspace:FindFirstChild("AfterDarkBattle") and game.Workspace.AfterDarkBattle:GetDescendants() or {} do
		if d.Name ~= "OwlSkid" and d.Name ~= "OwlBoxLine" then
			table.insert(mine, d)
		end
	end
	for _, d in mine do
		-- A car's own parts (its emulator Hit is a world-axis box, too big when turned).
		local car = d:FindFirstAncestorOfClass("Model")
		local isCar = car and car ~= meet.model and car.Parent ~= nil and d.Name ~= "Hit" and d.Name ~= "Underglow"
		if d:IsA("BasePart") and d.Transparency < 1 and (isCar or d.Name:sub(1, 3) == "Owl" or d.Name:sub(1, 5) == "Flyer") then
			local lo, hi = box(d)
			lo = lo + Vector3.new(0.3, 0.3, 0.3)
			hi = hi - Vector3.new(0.3, 0.3, 0.3)
			for _, e in env do
				if lo.X < e[3].X and hi.X > e[2].X and lo.Y < e[3].Y and hi.Y > e[2].Y and lo.Z < e[3].Z and hi.Z > e[2].Z then
					local who = if isCar then "car " .. car.Name else d.Name
					local k = who .. " x " .. e[1].Name
					if not seen[k] then
						seen[k] = true
						print(string.format("CLASH %s at (%.0f, %.0f)", k, (lo.X + hi.X) / 2, (lo.Z + hi.Z) / 2))
					end
				end
			end
		end
	end
end

-- Parts and lights.
local parts, lights, beams = {}, {}, {}
local carCount = 0
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
	if d:IsA("SpotLight") and d.Parent:IsA("BasePart") then
		local cf = d.Parent.CFrame
		local face = if d.Face == Enum.NormalId.Right then cf.RightVector elseif d.Face == Enum.NormalId.Front then cf.LookVector else -cf.UpVector
		table.insert(lights, { kind = "SpotLight", color = d.Color:ToHex(), brightness = d.Brightness, range = d.Range, angle = d.Angle, at = { cf.Position.X, cf.Position.Y, cf.Position.Z }, dir = { face.X, face.Y, face.Z } })
	elseif d:IsA("PointLight") and d.Parent:IsA("BasePart") then
		local p = d.Parent.CFrame.Position
		table.insert(lights, { kind = "PointLight", color = d.Color:ToHex(), brightness = d.Brightness, range = d.Range, at = { p.X, p.Y, p.Z } })
	elseif d:IsA("Beam") and d.Attachment0 and d.Attachment1 then
		local function wp(at)
			local par = at.Parent
			local ok, pos = pcall(function()
				return at.Position
			end)
			pos = if ok then pos else Vector3.new(0, 0, 0)
			return if par and par:IsA("BasePart") then par.CFrame * pos else pos
		end
		local a, b = wp(d.Attachment0), wp(d.Attachment1)
		table.insert(beams, { from = { a.X, a.Y, a.Z }, to = { b.X, b.Y, b.Z }, width = { d.Width0, d.Width1 }, color = d.Color.Keypoints[1].Value:ToHex(), fade = { 0.6, 1 }, glow = 1 })
	end
	if d:IsA("Model") and d.Parent and d.Parent.Name == "Cars" then
		carCount += 1
	end
end
print(`afterdark {which}: {#parts} parts, {#lights} lights, {carCount} show cars, {#meet.pending} cars waiting for meshes`)
-- (A street lamp's worth of light here and there so the city round reads at night.)
local scene = { parts = parts, lights = lights, beams = beams, room = { ambient = process.env.AMBIENT or "5a6488" }, fog = { color = "0b1020", start = 300, ["end"] = 1400 } }
fs.writeFile(`build/afterdark-{which}.json`, serde.encode("json", scene))

-- Cameras in the spot's frame (u across, v along, y up from the meet's ground).
local frame = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, spot.yaw, 0)
local function W(u, y, v)
	return (frame * CFrame.new(u, y, v)).Position
end
local function cam(name, from, at, fov)
	fs.writeFile(`build/afterdark-{which}-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 6000, near = 1 }))
end
local lay = AD.layout(spot)
-- Car of the Night's stand, from the crowd's side (its sign behind it), and close up.
do
	local st = lay.stand
	local function S(lu, y, lv)
		local c, n = math.cos(st.turn), math.sin(st.turn)
		return W(st.u + lu * c + lv * n, y, st.v - lu * n + lv * c)
	end
	cam("stand", S(-6, 8, -24), S(0, 3, 2), 60)
	cam("standclose", S(6, 5, -13), S(0, 1, 0), 60)
end
-- (The way in: from -v at the rooftop and the docks, from +v (the frontage road) at the diner.)
local IN = if which == "diner" then -1 else 1
cam("over", W(0, 70, -110 * IN), W(0, 0, 10 * IN), 55)
cam("eye", W(-14, 6, -40 * IN), W(6, 4, 20 * IN), 70)
cam("dj", W(lay.music[1] + 4, 6, lay.music[3] - 30), W(lay.music[1], 5, lay.music[3]), 65)
cam("nova", W(lay.nova.u + 2, 6, lay.nova.v - 14), W(lay.nova.u, 4, lay.nova.v), 55)
cam("top", W(0, 260, 0.5), W(0, 0, 0), 55)
-- The drift box and its sign, from the street behind the box.
local b = spot.box
local back = Vector3.new(b.x - b.dx * 40, b.y + 9, b.z - b.dz * 40)
cam("box", back, Vector3.new(b.x + b.dx * 10, b.y + 2, b.z + b.dz * 10), 65)
cam("sign", Vector3.new(b.x, b.y + 7, b.z), Vector3.new(b.sx, b.y + 7, b.sz), 60)
-- Each flyer wall, from the street in front of it; the rival beside the box.
for k, w in AD.flyers(spot) do
	local at = Vector3.new(w[1], w[2] + 3.6, w[3])
	cam(`flyer{k}`, at + Vector3.new(w[4] * 16 - w[5] * 6, 2, w[5] * 16 + w[4] * 6), at, 55)
end
local rr = ADR.byId[ADR.id(spot, rivalIx)]
local cpos = Vector3.new(rr.carAt.x, rr.carAt.y, rr.carAt.z)
cam("rival", Vector3.new(b.x - b.dx * 26 + (b.x - cpos.X) * 0.6, b.y + 6, b.z - b.dz * 26 + (b.z - cpos.Z) * 0.6), cpos + Vector3.new(b.dx * 6, 2, b.dz * 6), 60)
-- From the box toward the meet: how it looks arriving.
cam("arrive", Vector3.new(spot.warp.x, spot.warp.y + 8, spot.warp.z), MID + Vector3.new(0, 10, 0), 65)
print("cameras written")

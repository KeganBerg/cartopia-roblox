--!nocheck
-- Films a player's hand going out to what they open (client/Reach, shared/ArmReach), for film.mjs to draw, and
-- checks the arm on small, normal and tall bodies.
--
--   lune run tools/emulate/reach.luau build/place.rbxl build/reach.json [car civic] [size 1]
--
-- A chest's lid, a door to push, then a car's own door (client/CarDoor). The body, chest and shed door are
-- stand-ins; the arm is the real module's. FRIEND=1: another player (in blue) at the chest and the door, and you by.
--  Without an output name it only checks.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out, id, size = process.args[1], process.args[2], process.args[3] or "civic", tonumber(process.args[4] or "") or 1
local emu = Emu.load(place)
local game = emu.game
local Shared = game:GetService("ReplicatedStorage").Shared
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)
for _, m in emu.require(Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
local Arm, Reach = emu.require(Shared.ArmReach), emu.require(Client.Reach)
local DT = 1 / 60

local folder = Instance.new("Folder")
folder.Parent = game.Workspace

-- The pose of the arm, over the stand-in's own.
local function lay(p, dt)
	return function(pose)
		local r, l = Reach.bones(p.m, 1), Reach.bones(p.m, -1)
		local w, at, side = Reach.step(dt, r.chest.CFrame, function(e)
			return if e < 0 then l.sAt else r.sAt
		end, r.arm, false, p.who)
		p.w, p.side = w, side
		p.bow = if w then p.bow or 0 else 0
		if w then
			p.bow = Arm.bow(p.bow, r.arm, at, dt)
			local waist, neck = Arm.bent(p.bow * w, side)
			pose.Waist, pose.Neck = (pose.Waist or CFrame.new()) * waist, (pose.Neck or CFrame.new()) * neck
			local up, fore = Arm.solve((if side < 0 then l else r).arm, at)
			local n = if side < 0 then "Left" else "Right"
			pose[n .. "Shoulder"] = (pose[n .. "Shoulder"] or CFrame.new()):Lerp(up, w)
			pose[n .. "Elbow"] = (pose[n .. "Elbow"] or CFrame.new()):Lerp(fore, w)
		end
	end
end
local function palm(p, side)
	local b = Reach.bones(p.m, side)
	return b.lower.CFrame * (b.eL + b.arm.fore), b
end

for _, s in { 0.7, 1, 1.35 } do
	local p = Body.new(s, folder)
	local root = CFrame.new(0, p.stand, 0)
	Body.step(p, root, 0, false, DT)
	local n, worst = 0, 0
	for _, x in { -1.6, -0.6, 0, 0.6, 1.6 } do
		for _, y in { -1.2, 0, 1.4 } do
			for _, z in { -0.7, -1.3, -3 } do
				local _, b = palm(p, 1)
				local to = b.chest.CFrame * (Vector3.new(x, y, z) * s)
				Reach.mine = nil
				Reach.begin(function()
					return to
				end)
				local before = palm(p, 1)
				for _ = 1, 20 do
					Body.step(p, root, 0, false, DT, lay(p, DT))
					-- (No joint jumps: the hand never goes faster than a quick reach.)
				end
				assert(p.w == 1, "all the way out")
				local hand, c = palm(p, p.side)
				local socket = c.chest.CFrame * c.sAt
				local long = Arm.long(c.arm)
				local far = (to - socket).Magnitude
				local miss = (hand - to).Magnitude
				if far < 0.96 * long and far > 0.35 * long then
					worst = math.max(worst, miss)
					assert(miss < 0.04, `size {s}: the hand is {miss} off at {x},{y},{z}`)
				else
					assert((hand - socket).Unit:Dot((to - socket).Unit) > 0.999, `size {s}: doesn't point at {x},{y},{z}: {(hand - socket)} for {(to - socket)}, arm {c.arm.upper} {c.arm.fore}`)
				end
				local elbow = c.upper.CFrame * c.eU
				-- (The elbow hangs under the line from shoulder to hand, or behind it: never up over it.)
				local mid = socket + (hand - socket).Unit * (elbow - socket):Dot((hand - socket).Unit)
				assert(elbow.Y - mid.Y < 0.35 * long, `size {s}: the elbow's up at {x},{y},{z}`)
				n += 1
			end
		end
	end
	-- What's a little further than their arm they bend to (a chest's lid: 0.8 studs short in Studio, 2027-01-02).
	for _, x in { -0.4, 0.2, 0.8 } do
		for _, y in { -1.1, -0.7, -0.3 } do
			for _ = 1, 30 do
				Body.step(p, root, 0, false, DT)
			end
			Reach.mine = nil
			local _, b = palm(p, 1)
			local sock = b.sAt * (if x < -0.35 * Arm.long(b.arm) / s then Vector3.new(-1, 1, 1) else Vector3.new(1, 1, 1))
			local far = Arm.long(b.arm) + 0.7 * s
			local flat = Vector3.new(x * s - sock.X, y * s, 0)
			local to = b.chest.CFrame * (sock + flat - Vector3.new(0, 0, math.sqrt(far * far - flat:Dot(flat))))
			Reach.begin(function()
				return to
			end)
			for _ = 1, 45 do
				Body.step(p, root, 0, false, DT, lay(p, DT))
			end
			local miss = (palm(p, p.side) - to).Magnitude
			print(string.format("  %.1f, %.1f further than the arm: %.2f off, bent %.2f", x, y, miss, p.bow))
			assert(miss < 0.12 * s, "bends to reach it")
		end
	end
	-- (Nothing behind them, nor far off.)
	assert(not Arm.hand(Vector3.new(0, 0, 2), { upper = Vector3.new(0, -0.8, 0), fore = Vector3.new(0, -0.9, 0) }) and not Arm.hand(Vector3.new(0, 0, -9), { upper = Vector3.new(0, -0.8, 0), fore = Vector3.new(0, -0.9, 0) }), "leaves those alone")
	print(`size {s}: {n} places reached, at most {math.round(worst * 1000) / 1000} studs off`)
	-- From one thing to the next, and let go: no jump in the hand.
	Reach.mine = nil
	local b = Reach.bones(p.m, 1)
	local one, two = b.chest.CFrame * (Vector3.new(0.6, 0.3, -1.2) * s), b.chest.CFrame * (Vector3.new(0.2, -0.8, -1.1) * s)
	local till, aim = 0.3, one
	local t = 0
	local function begin(to, secs)
		aim, till = to, t + secs
		Reach.begin(function()
			return if t < till then aim else nil
		end)
	end
	begin(one, 0.3)
	local last, most = nil, 0
	for f = 1, 90 do
		t += DT
		if f == 24 then
			begin(two, 0.3)
		end
		Body.step(p, root, 0, false, DT, lay(p, DT))
		local hand = palm(p, 1)
		if last then
			most = math.max(most, (hand - last).Magnitude / DT)
		end
		last = hand
	end
	assert(Reach.mine == nil and most < 24 * s, `size {s}: the hand went at {most} studs a second`)
	-- The still copy that stands by a car: its hand gets there, its hand and arm stay joined, and it lets go.
	local aim2 = b.chest.CFrame * (Vector3.new(-0.9, 0, -0.9) * s)
	local on = true
	local move = Reach.figure(p.m, function()
		return if on then aim2 else nil
	end, os.clock() - 1)
	move()
	local hand, c = palm(p, -1)
	assert((hand - aim2).Magnitude < 0.02, `size {s}: the copy's hand is {(hand - aim2).Magnitude} off`)
	local wrist = c.lower.CFrame * c.lower.LeftWristRigAttachment.Position
	assert((wrist - c.hand.CFrame * c.hand.LeftWristRigAttachment.Position).Magnitude < 0.02 and (c.upper.CFrame * c.eU - c.lower.CFrame * c.eL).Magnitude < 0.01, "its arm stays in one piece")
	on = false
	move()
	p.m:Destroy()
end
do
	-- A friend's: theirs alone, gone by itself, and nothing if it's old news.
	local who = Instance.new("Player")
	local p = Body.new(1, folder)
	p.who = who
	local root = CFrame.new(0, p.stand, 0)
	Body.step(p, root, 0, false, DT)
	local to = Reach.bones(p.m, 1).chest.CFrame * Vector3.new(0.6, 0.2, -1.2)
	Reach.mine = nil
	Reach.theirsTo(who, to, 0.05)
	Body.step(p, root, 0, false, DT, lay(p, DT))
	assert(Reach.mine == nil and p.w, "a friend's hand goes out, and not yours")
	local t0 = os.clock()
	while os.clock() - t0 < 0.06 do
	end
	for _ = 1, 30 do
		Body.step(p, root, 0, false, DT, lay(p, DT))
	end
	assert(next(Reach.theirs) == nil, "and comes back")
	Reach.theirsTo(who, to, 0)
	Body.step(p, root, 0, false, DT, lay(p, DT))
	assert(p.w == nil or p.w < 0.05)
	p.m:Destroy()
end
assert(Reach.byHand("Open") and Reach.byHand("Enter the code") and Reach.byHand("Pull the lever") and not Reach.byHand("Enter") and not Reach.byHand("Talk") and not Reach.byHand("Take off") and not Reach.byHand("Turnstone"), "what's done by hand")
print("checks ok")
if not out then
	return
end

-- THE FILM. Three things in a row, 16 studs apart.
local GAP = 16
local function part(s, cf, hex)
	local d = Instance.new("Part")
	d.Size, d.CFrame, d.Color = s, cf, roblox.Color3.fromHex(hex)
	d.Anchored = true
	d.Parent = folder
	return d
end
-- A chest on the ground, its lid on a hinge at the back.
part(Vector3.new(3.4, 1.7, 2.2), CFrame.new(0, 0.85, 0), "#8a4b22")
for _, x in { -1.3, 1.3 } do
	part(Vector3.new(0.3, 1.74, 2.26), CFrame.new(x, 0.86, 0), "#d9a441")
end
local lid = {}
for _, l in { { Vector3.new(3.5, 0.6, 2.3), 0, "#9c5a2b" }, { Vector3.new(0.3, 0.66, 2.36), -1.3, "#d9a441" }, { Vector3.new(0.3, 0.66, 2.36), 1.3, "#d9a441" } } do
	table.insert(lid, { d = part(l[1], CFrame.new(), l[3]), x = l[2] })
end
local knob = part(Vector3.new(0.5, 0.5, 0.2), CFrame.new(), "#f2c14e")
-- A door in a wall.
for _, w in { { -3.25, 2.9, 4, 8 }, { 3.25, 2.9, 4, 8 }, { 0, 7.3, 2.6, 1.4 } } do
	part(Vector3.new(w[3], w[4], 0.5), CFrame.new(GAP + w[1], if w[4] > 2 then 4 else w[2], 0), "#b9654a")
end
local leaf = part(Vector3.new(2.5, 6.6, 0.24), CFrame.new(), "#2f5d50")
local pull = part(Vector3.new(0.16, 0.8, 0.3), CFrame.new(), "#e8e8e8")
-- The car, side on to them: they come up to its door's handle.
local Builder = emu.require(Shared.Models.Builder)
local CarDoor = emu.require(Client.CarDoor)
CarDoor.ON = true
Builder.loadMeshes(1)
Builder.previewMeshes = true
local car = Builder.build(id, roblox.Color3.fromHex("#1e88e5"))
car:ScaleTo(0.8)
Builder.loadDoor(id)
local entry = emu.require(Shared.Models.Catalog).DOORS[id]
car:PivotTo(CFrame.new(GAP * 2, 0, 0) * CFrame.Angles(0, -math.pi / 2 * entry.side, 0))
car.Parent = folder
CarDoor.near(car, id)
CarDoor._step(0)

local p = Body.new(size, folder)
local you = nil
if process.env.FRIEND then
	p.who = Instance.new("Player")
	for _, n in { "UpperTorso", "LeftUpperArm", "RightUpperArm" } do
		p.m[n].Color = roblox.Color3.fromHex("#2f6fd0")
	end
	you = Body.new(size, folder)
end
local function smooth(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local clock = 0
local function press(at, secs)
	local till = clock + secs
	if p.who then
		-- (As server/Reaches passes it on: where it was, and for how long. By the film's clock, not this machine's.)
		local there = at()
		Reach.theirsTo(p.who, there, 1e6)
		Reach.theirs[p.who].aim = function()
			return if clock < till then there else nil
		end
		return
	end
	Reach.begin(function()
		return if clock < till then at() else nil
	end)
end
local function knobAt()
	return knob.CFrame.Position
end
local function plate()
	return pull.CFrame.Position
end
local function handle()
	local at, swung = CarDoor.handle()
	return if at and swung < 0.5 then at else nil
end
-- Where they stand for each (in front, facing -Z).
CarDoor.open(car, id)
CarDoor._step(0.75)
local grip = CarDoor.handle()
assert(grip, "the car's door has a handle")
print("handle at", grip, "the car at", car:GetPivot().Position)
CarDoor.shut(0)
local LONG = 3.2
local stops = { Vector3.new(-0.3, 0, 1.35 + 1.5 * size), Vector3.new(GAP + 0.6, 0, 0.35 + 1.55 * size), Vector3.new(grip.X + 1.2 * size, 0, grip.Z + 1.3 * size) }
local order, parts, rows, cams, doorUp = {}, {}, {}, {}, nil
local speed, opened, pressed = 0, { 0, 0 }, 0
for f = 0, math.floor(LONG * (if you then 2 else 3) / DT) - 1 do
	clock = f * DT
	local leg = math.min(3, math.floor(clock / LONG) + 1)
	local t = clock - (leg - 1) * LONG
	local far = 7 * (1 - math.clamp(t / 0.9, 0, 1)) -- walking up
	speed = if t < 0.85 then 9 else math.max(0, speed - 40 * DT)
	if t >= 1.1 and pressed < leg then
		pressed = leg
		if leg == 1 then
			press(knobAt, if you then 0.42 else 0.75)
		elseif leg == 2 then
			press(plate, if you then 0.42 else 0.6)
		else
			CarDoor.open(car, id)
			Reach.begin(handle)
		end
	end
	opened[leg] = if leg < 3 then smooth((t - 1.3) / 0.6) else 0
	for i = 1, 2 do
		opened[i] = if leg > i then 1 else opened[i] or 0
	end
	local back = CFrame.new(0, 1.7, -1.1) * CFrame.Angles(-opened[1] * 1.35, 0, 0)
	for _, l in lid do
		l.d.CFrame = back * CFrame.new(l.x, 0.3, 1.1)
	end
	knob.CFrame = back * CFrame.new(0, 0.05, 2.3)
	local hinge = CFrame.new(GAP - 1.25, 3.3, 0) * CFrame.Angles(0, opened[2] * 1.5, 0)
	leaf.CFrame = hinge * CFrame.new(1.25, 0, 0)
	pull.CFrame = hinge * CFrame.new(2.2, -0.1, 0.2)
	CarDoor._step(DT)
	local at = stops[leg] + Vector3.new(0, p.stand, far)
	Body.step(p, CFrame.new(at), speed, false, DT, lay(p, DT))
	if you then
		Body.step(you, CFrame.new(stops[leg].X - 4.2, you.stand, stops[leg].Z + 0.6) * CFrame.Angles(0, -1.2, 0), 0, false, DT)
	end
	local eye = if leg < 3 then Vector3.new(at.X + 9, 6, stops[leg].Z + 6) else Vector3.new(at.X - 6, 7, stops[leg].Z + 9.5)
	cams[f + 1] = { from = { eye.X, eye.Y, eye.Z }, at = { stops[leg].X + 0.2, 2.5, stops[leg].Z - 0.9 } }
	local row = {}
	-- (The same part is a new key each time it's asked for here: it's told apart by ==, once.)
	local up = game.Workspace:FindFirstChild("CarDoor")
	if f == 0 or up ~= doorUp then
		doorUp = up
		for _, from in if f == 0 then { folder, up } else { up } do
			for _, d in from:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					table.insert(order, d)
					table.insert(parts, Gui.partOf(d))
				end
			end
		end
	end
	for i, d in order do
		local ok, v = pcall(function()
			return if d.Parent then d.LocalTransparencyModifier else 1
		end)
		if not ok or type(v) ~= "number" or v < 0.5 then
			row[i] = { d.CFrame:GetComponents() }
		end
	end
	rows[f + 1] = row
end
for f, here in rows do
	local row = {}
	for i = 1, #order do
		local c = here[i] or { 0, -900, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	rows[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = 60, parts = parts, frames = rows, cams = cams, width = 24 }))
print(`filmed {#rows} frames, {#parts} parts`)

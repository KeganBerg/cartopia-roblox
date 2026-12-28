--!strict
-- Lantern Street on this player's client (shared/FathomStreet has the rules): their three shoals and
-- the eel, the great lamps they've lit, and the brass gear the fish bring down when all three are.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Street = require(Shared:WaitForChild("FathomStreet")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local FathomGears = require(script.Parent:WaitForChild("FathomGears")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomStreet = {}
local player = Players.LocalPlayer
local AWAY = CFrame.new(0, -5000, 0)

type Lamp = { flame: { any }, glow: PointLight, on: boolean? }
type Set = {
	folder: Folder,
	run: any,
	fish: { { { any } } }, -- a shoal's, each its pieces
	marks: { { any } },
	glows: { BasePart },
	head: { any },
	body: { { any } },
	lamps: { Lamp },
	gear: any?,
	sent: number,
	shown: boolean,
	told: { [string]: number },
}
local set: Set? = nil

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end
local function state(): any
	return Fathom.decode(player:GetAttribute("FathomState"))
end

local WORDS: { [string]: string } = {
	follow = "They like your lights! Lead them up to the lamp with their shape",
	spooked = "Too fast! The fish went back to hide",
	eel = "The eel scared them off! Wait in an alley until it's gone by",
	left = "The fish lost sight of your lights",
}
local function tell(s: Set, what: string)
	-- (The first one only once a visit, the rest at most every half a minute.)
	local last = s.told[what]
	local now = os.clock()
	if last and (what == "follow" or now - last < 30) then
		return
	end
	s.told[what] = now
	SandKit.toast(WORDS[what])
end

local function build(): Set
	local f = Instance.new("Folder")
	f.Name = "FathomStreet"
	f.Parent = workspace
	local had = state().lamps
	local s: Set = {
		folder = f,
		run = Street.run(player.UserId, { had[1] or nil, had[2] or nil, had[3] or nil } :: any),
		fish = {},
		marks = {},
		glows = {},
		head = {},
		body = {},
		lamps = {},
		gear = nil,
		sent = 0,
		shown = true,
		told = {},
	}
	for k, q in Street.KINDS do
		s.fish[k] = {}
		for i = 1, Street.N do
			s.fish[k][i] = SandKit.parts(Street.fish(k), AWAY, f)
		end
		s.marks[k] = SandKit.parts(Street.mark(k), AWAY, f)
		local g = SandKit.anchor(f, "ShoalGlow", 0, -5000, 0)
		SandKit.glow(g, q.c, 26, 1.8)
		s.glows[k] = g
		local at = CFrame.new(town(q.a, 0, q.b)) * CFrame.Angles(0, Street.lampYaw(k), 0)
		local mid = town(q.a, Street.LAMP_Y, q.b)
		s.lamps[k] = { flame = SandKit.parts(Street.flame(k), at, f), glow = SandKit.glow(SandKit.anchor(f, "LampGlow", mid.X, mid.Y, mid.Z), q.c, 60, 3), on = nil }
	end
	s.head = SandKit.parts(Street.eelHead(), AWAY, f)
	for i = 1, Street.LENGTHS do
		s.body[i] = SandKit.parts(Street.eelBody(i), AWAY, f)
	end
	return s
end

-- The eel's lengths along its way, `i` from its head (0).
function FathomStreet.eelFrame(s: number, i: number): CFrame
	local p, q = Street.eelAt(s - i * Street.APART), Street.eelAt(s - i * Street.APART + 1)
	return CFrame.lookAt(town(p.a, p.y, p.b), town(q.a, q.y, q.b), if math.abs(p.b - q.b) < 0.3 then Vector3.zAxis else Vector3.yAxis)
end

local function step(dt: number)
	local s = set
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not s or not root then
		return
	end
	local a, b = Fathom.toTown(root.Position.X, root.Position.Z)
	local near = math.abs(a) < 420 and b < 260
	if not near then
		if s.shown then
			s.shown = false
			for _, l in s.lamps do
				l.on = nil
			end
		end
		if s.run.led then
			FathomClient.hold(nil)
		end
		Street.step(s.run, dt, nil)
		return
	end
	s.shown = true
	local car: any = nil
	if player:GetAttribute("Driving") == true and not FathomClient.busy() and not FathomClient.room then
		local v, look = root.AssemblyLinearVelocity, root.CFrame.LookVector
		local l = math.max(1e-3, math.sqrt(look.X ^ 2 + look.Z ^ 2))
		car = { a = a, b = b, fa = look.X / l, fb = look.Z / l, speed = math.sqrt(v.X ^ 2 + v.Z ^ 2) }
	end
	local led = s.run.led
	local what, k = Street.step(s.run, math.min(dt, 0.1), car)
	if s.run.led ~= led then
		FathomClient.hold(if s.run.led then Street.SLOW else nil)
	end
	if what == "lit" and k then
		FathomClient.done(`lamp.{k}`)
		s.sent = os.clock()
		SandKit.sfx("sparkle")
		local n = Street.count(s.run.lit)
		SandKit.toast(if n == 3 then "All three lamps are lit! The fish found something for you" else `{n} of 3 great lamps lit`)
	elseif what and WORDS[what] then
		if what == "follow" then
			SandKit.sfx("sparkle")
		else
			SandKit.play("arcade-splash", 1.3, 0.25)
		end
		tell(s, what)
	end
	local had = state()
	-- (Said again if it didn't take.)
	if os.clock() - s.sent > 9 then
		for i = 1, 3 do
			if s.run.lit[i] and not had.lamps[i] then
				s.sent = os.clock()
				FathomClient.done(`lamp.{i}`)
				break
			end
		end
	end
	local t = workspace:GetServerTimeNow() % 86400
	local parts, cfs = {}, {}
	local function put(list: { any }, frame: CFrame)
		for _, q in list do
			table.insert(parts, q.part)
			table.insert(cfs, frame * q.rest)
		end
	end
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else root.Position
	local all = Street.count(s.run.lit) == 3
	for i, sh in s.run.shoals do
		-- (All lit: they come down and swim round the gear until it's taken.)
		local at = sh.at
		local wide = sh.wide
		if all and not had.gears.street then
			at = { a = Street.GEAR.a, y = Street.GEAR.y, b = Street.GEAR.b }
			wide = 1.3
		end
		local mid = town(at.a, at.y, at.b)
		for n, body in s.fish[i] do
			local x, y, z, yaw = Street.fishAt(i, n, t, wide)
			local frame = CFrame.new(mid + Vector3.new(x, y, z)) * CFrame.Angles(0, yaw, 0)
			local swing = math.sin(t * 11 + n * 1.3) * 0.45
			for _, q in body do
				table.insert(parts, q.part)
				table.insert(cfs, if q.tag == "tail" then frame * CFrame.new(0, 0, 0.7) * CFrame.Angles(0, swing, 0) * CFrame.new(0, 0, -0.7) * q.rest else frame * q.rest)
			end
		end
		s.glows[i].CFrame = CFrame.new(mid)
		-- (Its shape always square to whoever's looking.)
		put(s.marks[i], if sh.mode == "lit" then AWAY else CFrame.new(mid + Vector3.new(0, 5.6 + math.sin(t * 2 + i) * 0.3, 0)) * CFrame.Angles(0, math.atan2(mid.X - eye.X, mid.Z - eye.Z) + math.sin(t * 1.3 + i) * 0.25, 0))
	end
	put(s.head, FathomStreet.eelFrame(s.run.eel, 0))
	for i, body in s.body do
		put(body, FathomStreet.eelFrame(s.run.eel, i))
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	for i, l in s.lamps do
		local on = s.run.lit[i] == true
		if on ~= l.on then
			l.on = on
			l.glow.Enabled = on
			for _, q in l.flame do
				q.part.Transparency = if on then q.t else 1
			end
		end
	end
	if all and not s.gear then
		s.gear = FathomGears.stand(s.folder, "street", town(Street.GEAR.a, Street.GEAR.y, Street.GEAR.b), nil)
	end
	if s.gear then
		FathomGears.step(s.gear, t)
	end
end

function FathomStreet.start()
	if not Fathom.OPEN then
		return
	end
	local function moved()
		local now = player:GetAttribute("InFathom") == true
		if now and not set then
			set = build()
		elseif not now and set then
			set.folder:Destroy()
			set = nil
		end
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(moved)
	moved()
	RunService.Heartbeat:Connect(step)
end

return FathomStreet

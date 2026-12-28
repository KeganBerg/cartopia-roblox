--!strict
-- The people and cars of the Velora of 1955, on this player's client while they're in it: traffic
-- going round the square, cars parked along Main Street and in front of the drive-in's
-- screen, couples out strolling, the queue at the Bijou, the crowd that gathers at the Quill Motor
-- Works after nine. shared/PastLife says who is where at every moment of the evening, by the
-- server's clock, so everyone in the town sees the same evening; this draws it.
--
-- The cars are the game's real models (tools/servicecars' eight of the time), the people are the
-- townspeople's figures dressed by client/PastWear. Nothing's made until the player first arrives;
-- when they leave, all of it goes. One BulkMoveTo a frame, and a phone gets the smaller cast.
--
-- A car stops for anyone in the road in front of it, and makes up the time once they've moved on.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Past = require(Shared:WaitForChild("Past")) :: any
local Life = require(Shared:WaitForChild("PastLife")) :: any
local AvatarMeshes = require(script.Parent:WaitForChild("AvatarMeshes")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail")) :: any
local Crashes = require(script.Parent:WaitForChild("Crashes")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local PastWear = require(script.Parent:WaitForChild("PastWear")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local PastLife = {}
-- The server's clock (previews and checks pin it).
PastLife._now = function(): number
	return workspace:GetServerTimeNow()
end

local HIDDEN = CFrame.new(0, -10000, 0)
local CAR_FAR = 900 -- studs from the camera a car is drawn within
local FOLK_FAR = 260 -- ... and a person (their small pieces much closer: client/TownLife)
local FOLK_FAR_LOW = 170
local LAMPS_NEAR = 220 -- a car's headlights light the road this close to the camera
local LEG, SIT_HIP = TownLife.LEG :: number, TownLife.SIT_HIP :: number
local WALK = Past.Y + Past.WALK
local MESH_WAIT = 20 -- seconds the people wait for their hair and clothes to load, at most

type Ride = {
	c: any, -- shared/PastLife's Car
	key: string,
	model: Model,
	detail: any,
	late: number, -- seconds behind its time
	go: number, -- how fast it's going of its own pace (0 stopped, over 1 making up time)
	stuck: number, -- how long another car's been in its way
	free: number, -- how long it still minds only people, having been stuck too long
	at: CFrame,
	shown: boolean,
	lamps: { Light },
	lit: boolean,
}
type Still = { model: Model, detail: any, at: Vector3, home: CFrame, block: Part, truck: number?, gone: boolean }
type Soul = {
	w: any?, -- a Walker
	s: any?, -- or a Stander
	fig: any,
	phase: number,
	last: number, -- how far they'd walked last frame
	go: number, -- 0 standing, 1 walking, eased
	base: CFrame,
	shown: boolean,
	clear: number, -- how see-through they're drawn just now
	age: number?, -- one of the crowd for the drive home: how long they've been out
}

-- Set by client/PastRun: anything else in the streets that traffic stops for, by name ({ x, z, r });
-- which of the dozen trucks aren't in their bays; and the streets cleared of traffic ("main": only
-- the cars that use Main Street, "all": every one).
PastLife.extra = {} :: { [string]: { x: number, z: number, r: number } }
PastLife.hidden = {} :: { [number]: boolean }
PastLife.cleared = nil :: string?
-- Set by client/PastRun too: the town's out along Main Street to see the Tomorrow off.
PastLife.crowd = false
PastLife.watch = nil :: Vector3? -- what they're all looking at

local rides: { Ride } = {}
local stills: { Still } = {}
local souls: { Soul } = {}
local folder: Folder? = nil
local arrived = 0 -- when this visit began (os.clock)
local peopled = false

local function townCFrame(a: number, b: number, y: number, yaw: number): CFrame
	local x, z = Past.toWorld(a, b)
	return CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
end

-- ---- Making them ----------------------------------------------------------------------------------

-- A pair of headlights on a car: one soft pool of light ahead of it (its lamps are lit in the
-- model itself). Not on phones.
local function headlights(model: Model): { Light }
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if Detail.low() or not root then
		return {}
	end
	local holder = Instance.new("Attachment")
	holder.Name = "Headlights"
	holder.Parent = root
	holder.WorldCFrame = model:GetPivot() * CFrame.new(0, 2.4, 7.6) * CFrame.Angles(0.16, math.pi, 0)
	local l = Instance.new("SpotLight")
	l.Color = Color3.fromHex("#ffe2ae")
	l.Brightness = 1.4
	l.Range = 34
	l.Angle = 74
	l.Face = Enum.NormalId.Front
	l.Shadows = false
	l.Enabled = false
	l.Parent = holder
	return { l }
end

PastLife.headlights = headlights -- (client/PastRun's cars have them too)

-- An unseen box round a parked car, so nobody walks or drives through it.
local function bumper(at: CFrame, model: Model, parent: Instance): Part
	local size = model:GetExtentsSize()
	local p = Instance.new("Part")
	p.Name = "ParkedCar"
	p.Size = Vector3.new(size.X * 0.9, size.Y * 0.8, size.Z * 0.96)
	p.CFrame = at * CFrame.new(0, size.Y * 0.4, 0)
	p.Transparency = 1
	p.Anchored = true
	p.CanTouch, p.CanQuery = false, false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function buildCars(parent: Folder)
	local phone = Detail.low()
	for i, c in Life.CARS do
		if phone and not c.phone then
			continue
		end
		-- (nil until the model's been through its first publish.)
		local m, detail = WorldLife.trafficCar(c.model, c.color)
		if m then
			m.Name = `past{i}`
			local lamps = headlights(m)
			m:PivotTo(HIDDEN)
			m.Parent = parent
			table.insert(rides, { c = c, key = `past:{i}`, model = m, detail = detail, late = 0, go = 1, stuck = 0, free = 0, at = HIDDEN, shown = false, lamps = lamps, lit = false })
		end
	end
	for i, s in Life.parked() do
		if phone and not s.phone then
			continue
		end
		local m, detail = WorldLife.trafficCar(s.model, s.color)
		if m then
			m.Name = `pastparked{i}`
			-- (Turned about here and there, or a row of them looks stamped out.)
			local at = townCFrame(s.a, s.b, Past.Y, s.yaw + ((i * 7) % 5 - 2) * 0.012)
			m:PivotTo(at)
			m.Parent = parent
			table.insert(stills, { model = m, detail = detail, at = at.Position, home = at, block = bumper(at, m, parent), truck = s.truck, gone = false })
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
end

-- The crowd for the drive home, made when it's called out and gone when it isn't.
local crowded = false
local function crowd(parent: Folder)
	if PastLife.crowd == crowded then
		return
	end
	crowded = PastLife.crowd
	if not crowded then
		for i = #souls, 1, -1 do
			if souls[i].age then
				souls[i].fig.model:Destroy()
				table.remove(souls, i)
			end
		end
		return
	end
	task.spawn(function()
		local phone = Detail.low()
		for i, s in Life.CROWD do
			if not phone or s.phone then
				local fig = PastWear.figure(s.who, s.seed, parent, s.size, nil, false)
				table.insert(souls, { s = s, fig = fig, phase = s.seed * 1.7 % 20, last = -1, go = 0, base = HIDDEN, shown = true, clear = 0, age = 0 })
			end
			if i % 3 == 0 then
				task.wait()
				if not crowded or folder ~= parent then
					return
				end
			end
		end
	end)
end

local function buildPeople(parent: Folder)
	local phone = Detail.low()
	local made = 0
	local function add(o: any, w: any?, s: any?)
		if phone and not o.phone then
			return
		end
		local fig = PastWear.figure(o.who, o.seed, parent, o.size, o.holds, o.does == "sit" or o.does == "plug")
		table.insert(souls, { w = w, s = s, fig = fig, phase = o.seed * 1.7 % 20, last = -1, go = if w then 1 else 0, base = HIDDEN, shown = true, clear = 0 })
		made += 1
		if made % 4 == 0 then
			task.wait()
		end
	end
	for _, w in Life.WALKERS do
		add(w, w, nil)
	end
	for _, s in Life.STANDERS do
		add(s, nil, s)
	end
end

-- ---- The cars --------------------------------------------------------------------------------------

-- Anyone in the town's streets: where, and how much room they take.
local function inTheWay(): { { x: number, z: number, r: number } }
	local out = {}
	for _, p in Players:GetPlayers() do
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and Past.near(root.Position.X, root.Position.Z) then
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local seated = hum ~= nil and hum.SeatPart ~= nil
			table.insert(out, { x = root.Position.X, z = root.Position.Z, r = if seated then 7 else 2 })
		end
	end
	for _, e in PastLife.extra do
		table.insert(out, e)
	end
	return out
end

local LOOK = 26 -- how far ahead of its middle a driver looks
local HALF_LONG, HALF_WIDE = 8.2, 3.4

-- How far ahead of a car at `at` something at (x, z), r round, is (nil: not in its way).
local function ahead(at: CFrame, x: number, z: number, r: number): number?
	local rel = at:PointToObjectSpace(Vector3.new(x, at.Position.Y, z))
	if rel.Z > 0 and rel.Z < LOOK + r and math.abs(rel.X) < HALF_WIDE + r then
		return rel.Z - r - HALF_LONG
	end
	return nil
end

-- How clear of traffic the road is ahead of something at `at` (0 to 1).
function PastLife.room(at: CFrame): number
	local room = 1
	for _, o in rides do
		if o.shown then
			local d = ahead(at, o.at.X, o.at.Z, 5)
			if d then
				room = math.min(room, math.clamp((d - 2) / 10, 0, 1))
			end
		end
	end
	return room
end

local function driveCars(t: number, dt: number, eye: Vector3)
	local people = inTheWay()
	for i, r in rides do
		if PastLife.cleared == "all" or (PastLife.cleared == "main" and r.c.way <= 2) then
			if r.shown then
				r.shown = false
				r.model:PivotTo(HIDDEN)
			end
			r.at, r.late, r.go = HIDDEN, 0, 1
			continue
		end
		-- What pace it can go at: up to its time, or a little over to make some up.
		local want = if r.late > 0 then 1.4 else 1
		for _, p in people do
			local d = ahead(r.at, p.x, p.z, p.r)
			if d then
				want = math.min(want, math.clamp((d - 2.5) / 10, 0, 1))
			end
		end
		r.free = math.max(0, r.free - dt)
		if r.free <= 0 then
			local held = false
			for j, o in rides do
				if j ~= i and (r.late > 0 or o.late > 0) then
					local p = o.at.Position
					local d = ahead(r.at, p.X, p.Z, 5)
					if d and d < 14 then
						local k = math.clamp((d - 2) / 8, 0, 1)
						held = held or k < 0.2
						want = math.min(want, k)
					end
				end
			end
			-- (Two waiting on each other at a corner: one goes.)
			r.stuck = if held then r.stuck + dt else 0
			if r.stuck > 5 + i % 3 then
				r.stuck, r.free = 0, 4
			end
		end
		r.go += math.clamp(want - r.go, -dt * 2.6, dt * 0.9)
		if r.go > 1 and r.late <= 0 then
			r.go = 1
		end
		r.late = math.max(0, r.late + (1 - r.go) * dt)
		local a, b, yaw = Life.carAt(r.c, t, r.late)
		-- Badly behind with nobody watching: back to where it should be.
		if r.late > 12 and (townCFrame(a, b, Past.Y, 0).Position - eye).Magnitude > 420 then
			r.late, r.go = 0, 1
			a, b, yaw = Life.carAt(r.c, t, 0)
		end
		local home = townCFrame(a, b, Past.Y, yaw)
		local at = home
		-- (Knocked by the player's car: client/Crashes slides it, and brings it back.)
		local pushed, reset = Crashes.car(r.key, r.model, home, home, dt)
		if pushed and not reset then
			at = pushed
			r.go = 0
		end
		r.at = at
		local far = (at.Position - eye).Magnitude
		if far > CAR_FAR then
			if r.shown then
				r.shown = false
				r.model:PivotTo(HIDDEN)
			end
		else
			r.shown = true
			r.model:PivotTo(at)
			CarDetail.lod(r.detail, far)
			CarDetail.wheels(r.detail, at, dt)
		end
		local lit = far < LAMPS_NEAR
		if lit ~= r.lit then
			r.lit = lit
			for _, l in r.lamps do
				l.Enabled = lit
			end
		end
	end
	for _, s in stills do
		local gone = s.truck ~= nil and PastLife.hidden[s.truck] == true
		if gone ~= s.gone then
			s.gone = gone
			s.model:PivotTo(if gone then HIDDEN else s.home)
			s.block.CanCollide = not gone
		end
		CarDetail.lod(s.detail, (s.at - eye).Magnitude)
	end
end

-- ---- The people ------------------------------------------------------------------------------------

local STAND = { { 0, 0 }, { 0, 0 } }
local SIT = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }

-- An arm: raised forward by `up` (radians), and out from the body by `out`. side: -1 left, 1 right.
local function arm(side: number, up: number, out: number): CFrame
	return CFrame.Angles(-up, 0, 0) * CFrame.Angles(0, 0, side * out)
end

-- What some of them do that everyone does (client/PeopleMotion), when their hands are free.
local LIKE: { [string]: string } = { talk = "chat", wave = "wave", wait = "stand", sit = "sit" }

-- How someone standing about holds themselves at moment k.
local function manner(does: string, holds: string?, k: number): any
	local breathe = math.sin(k * 1.6) * 0.02
	local pose = {
		hip = LEG + math.sin(k * 1.6) * 0.003,
		lean = 0,
		twist = math.sin(k * 0.4) * 0.05,
		nod = 0,
		look = math.sin(k * 0.37) * 0.35,
		legs = STAND,
		arms = { arm(-1, 0.02, 0.09 + breathe), arm(1, 0.02, 0.09 + breathe) },
	}
	if does == "hands" then
		-- Hands clasped behind their back, rocking on their heels.
		pose.arms = { arm(-1, -0.5, -0.22), arm(1, -0.5, -0.22) }
		pose.lean = math.sin(k * 0.9) * 0.02 - 0.02
	elseif does == "talk" then
		-- Telling it with their hands, nodding along.
		local g = math.sin(k * 0.55) > -0.2
		local beat = math.sin(k * 3.1) * 0.16
		pose.arms[2] = if g then arm(1, 0.85 + beat, 0.05) else arm(1, 0.1, 0.1)
		pose.arms[1] = if g and math.sin(k * 0.9) > 0 then arm(-1, 0.7 - beat, 0.05) else pose.arms[1]
		pose.nod = math.max(0, math.sin(k * 2.2)) * 0.1
		pose.look = math.sin(k * 0.8) * 0.12
	elseif does == "cheer" then
		-- Both arms up, bouncing on their toes.
		local hop = math.abs(math.sin(k * 4.2))
		pose.arms = { arm(-1, 2.75 + math.sin(k * 8.4) * 0.16, 0.24), arm(1, 2.75 - math.sin(k * 8.4) * 0.16, 0.24) }
		pose.hip = LEG + hop * 0.05
		pose.nod = -0.1
	elseif does == "wave" then
		pose.arms[2] = arm(1, 2.8, 0.18 + math.sin(k * 6.5) * 0.3)
		pose.arms[1] = arm(-1, 0.05, 0.1)
		pose.lean = math.sin(k * 1.3) * 0.03
	elseif does == "clap" then
		local c = math.abs(math.sin(k * 6))
		pose.arms = { arm(-1, 1.25, -0.42 + c * 0.3), arm(1, 1.25, -0.42 + c * 0.3) }
		pose.nod = math.sin(k * 3) * 0.05
	elseif does == "point" then
		local up = math.sin(k * 0.45) > -0.35
		pose.arms[2] = if up then arm(1, 1.45 + math.sin(k * 2.3) * 0.04, 0) else arm(1, 0.1, 0.1)
		pose.look = math.sin(k * 0.45) * 0.25
		pose.nod = -0.06
	elseif does == "shout" then
		-- The paper up over his head, turning to call both ways along the street.
		pose.arms[2] = arm(1, 2.7 + math.sin(k * 4) * 0.14, 0.12)
		pose.twist = math.sin(k * 0.6) * 0.5
		pose.nod = -0.12
		pose.hip = LEG + math.max(0, math.sin(k * 4)) * 0.006
	elseif does == "wait" then
		-- Weight on one foot then the other, a look up the line, a look at the wrist.
		local late = math.max(0, math.sin(k * 0.31)) ^ 10
		pose.arms[1] = arm(-1, 0.05 + late * 0.95, 0.09 - late * 0.4)
		pose.nod = late * 0.35
		pose.look = if late > 0.3 then -0.3 else math.sin(k * 0.37) * 0.5
	elseif does == "plug" then
		-- At the switchboard: one hand up to a jack, then the other.
		pose.hip = SIT_HIP
		pose.legs = SIT
		local a, b = math.max(0, math.sin(k * 1.3)), math.max(0, -math.sin(k * 1.3))
		pose.arms = { arm(-1, 0.7 + a * 0.75, 0.05), arm(1, 0.7 + b * 0.75, 0.05) }
		pose.look = math.sin(k * 0.65) * 0.3
	elseif does == "sit" then
		pose.hip = SIT_HIP
		pose.legs = SIT
		pose.arms = if holds == "paper" then { arm(-1, 0.95 + breathe, -0.08), arm(1, 0.95 + breathe, -0.08) } else { arm(-1, 0.5, -0.12), arm(1, 0.5, -0.12) }
		pose.nod = if holds == "paper" then 0.3 else 0.05
		pose.look = math.sin(k * 0.4) * (if holds == "paper" then 0.12 else 0.5)
	end
	return pose
end

local function hideSoul(o: Soul, list: { BasePart }, cfs: { CFrame })
	if o.shown then
		o.shown = false
		TownLife.hideFigure(o.fig, list, cfs)
	end
end

local function drawSoul(o: Soul, t: number, dt: number, eye: Vector3, reach: number, list: { BasePart }, cfs: { CFrame })
	local k = t % 10000 + o.phase
	local pose
	if o.w then
		local a, b, yaw, gone = Life.walkerAt(o.w, t)
		local fresh = o.last < 0
		local step = gone - o.last
		o.last = gone
		local walking = fresh or step < 0 or step > 0.2 * dt
		o.go += math.clamp((if walking then 1 else 0) - o.go, -dt * 3.5, dt * 3.5)
		local go = o.go
		-- (Stopped at a window, they turn to look in it: away from the road.)
		local home = townCFrame(a, b, WALK, yaw)
		if (home.Position - eye).Magnitude > reach then
			hideSoul(o, list, cfs)
			return
		end
		o.base = home * CFrame.Angles(0, Life.windowSide(o.w) * (1 - go) * (1 - go) * 1.35, 0)
		pose = PeopleMotion.pose(o.fig, if go > 0.5 then "walk" else "stand", k, PeopleMotion.steps(o.fig, "walk", gone))
		pose.elbows = nil -- (what they're carrying is held in a straight arm)
	else
		local s = o.s
		local here = Life.present(s, Past.hour(t))
		local seat = s.seat
		local y = WALK + (s.y or 0) + (if seat then seat + 0.25 - SIT_HIP * o.fig.k else 0)
		o.base = townCFrame(s.a, s.b, y, s.yaw)
		if here <= 0 or (o.base.Position - eye).Magnitude > reach then
			hideSoul(o, list, cfs)
			return
		end
		-- (Coming and going with the crowd: a soft fade rather than a pop.)
		if o.age then
			-- The crowd turn to follow her as she goes by.
			o.age += dt
			here = math.min(here, o.age / 0.8)
			local to = o.base:PointToObjectSpace(PastLife.watch or eye)
			local turn = math.clamp(math.atan2(to.X, to.Z), -1.1, 1.1)
			o.go += (turn - o.go) * math.min(1, dt * 5)
			o.base *= CFrame.Angles(0, o.go, 0)
		end
		local clear = 1 - here
		if clear ~= o.clear then
			o.clear = clear
			for _, x in o.fig.model:GetDescendants() do
				if x:IsA("BasePart") or x:IsA("Decal") then
					x.Transparency = clear
				end
			end
		end
		local like = LIKE[s.does]
		if like and not s.holds then
			pose = PeopleMotion.pose(o.fig, like, k, nil, if like == "sit" then SIT_HIP else nil)
		else
			pose = manner(s.does, s.holds, k)
		end
	end
	o.shown = true
	TownLife.pose(o.fig, o.base, pose, eye, list, cfs)
end

-- ---- Coming and going ------------------------------------------------------------------------------

local building = false
local function build()
	local f = Instance.new("Folder")
	f.Name = "PastLife"
	f.Parent = workspace
	folder = f
	building = true
	arrived = os.clock()
	peopled = false
	task.spawn(function()
		buildCars(f)
		building = false
	end)
end

local function clearAway()
	for _, r in rides do
		Crashes.drop(r.key)
	end
	if folder then
		folder:Destroy()
	end
	folder = nil
	table.clear(rides)
	table.clear(stills)
	table.clear(souls)
	crowded = false
end

-- One frame of it (`eye` the camera's position, default the current camera's). Returned for
-- PastLife.start and the emulator (tools/emulate/past.luau).
function PastLife.attach(): (rawDt: number, eye: Vector3?) -> ()
	return function(rawDt: number, eyeAt: Vector3?)
		local cam = workspace.CurrentCamera
		local eye = eyeAt or (if cam then cam.CFrame.Position else Vector3.zero)
		if not Past.near(eye.X, eye.Z, 300) then
			if folder and not building then
				clearAway()
			end
			return
		end
		if not folder then
			build()
		end
		local f = folder :: Folder
		if not peopled and not building and (AvatarMeshes.ready() or os.clock() - arrived > MESH_WAIT) then
			peopled = true
			building = true
			task.spawn(function()
				buildPeople(f)
				building = false
			end)
		end
		local dt = math.min(rawDt, 0.1)
		local t = PastLife._now()
		if peopled and not building then
			crowd(f)
		end
		driveCars(t, dt, eye)
		local list, cfs = {}, {}
		local reach = if Detail.low() then FOLK_FAR_LOW else FOLK_FAR
		for _, o in souls do
			drawSoul(o, t, dt, eye, reach, list, cfs)
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- What's drawn just now (for the emulator's checks).
function PastLife._all(): ({ Ride }, { Still }, { Soul })
	return rides, stills, souls
end

function PastLife.start()
	if not Past.OPEN then
		return
	end
	local step = PastLife.attach()
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		PlaceSounds.place("past", function(p: Vector3): number
			return if Past.near(p.X, p.Z, 60) then 1 else 0
		end)
		-- (The wind up the radio mast: nothing at its foot, all of it by the third deck.)
		local Mast = require(script.Parent:WaitForChild("PastMast")) :: any
		PlaceSounds.place("pastMast", function(p: Vector3): number
			return math.clamp(((Mast.height(p) or 0) - 12) / 90, 0, 1)
		end)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return PastLife

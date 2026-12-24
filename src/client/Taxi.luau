--!strict
-- Taxi shifts in the world, on this player's own screen (shared/Jobs has the rules, server/Jobs
-- runs the shift and pays; client/Popups/Taxi is the shift card and the prize card):
--   - the rider waiting at the kerb outside their shop, waving, with a soft yellow ring on the road
--     where to pull up; they walk to the car when you stop, and step out and walk to the door at
--     the drop-off;
--   - the GPS line (client/CityGps) to the pickup and then each drop-off, in either city and along
--     the highway between them;
--   - "follow that car!": the car to follow pulling away from the kerb, with a violet FOLLOW tag;
--   - celebrity fares: two paparazzi cars on your tail, and their flash if they catch up (the server
--     takes a star off, up to three);
--   - the police after you with a rider aboard: the rider gets out (unpaid);
--   - the rank's START SHIFT prompt turned off while driving (E there gets you out of the car) and
--     reading END SHIFT while on one; your car called when a shift starts on foot.
--
--   Taxi.state()   -> { shift = city?, job = TaxiJob?, rank, done }, for the card
--   Taxi.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")

local Jobs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Jobs")) :: any
local CityGps = require(script.Parent.CityGps) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Ui = require(script.Parent.Ui)

local Taxi = {}

Taxi.RIDER_SHOW = 700 -- studs: the waiting rider is drawn within this
Taxi.WALK_SPEED = 9 -- the rider walking to and from the car (studs a second)
Taxi.PAP_SPEED = 33 -- the paparazzi (a quick driver gets away)
Taxi.PAP_CLOSE = 15 -- this close behind you...
Taxi.PAP_HOLD = 1.2 -- ...this long, and they get their photo
Taxi.PAP_COOL = 6
Taxi.PAP_BACK = 70 -- after a photo they drop back this far

local player = Players.LocalPlayer

local job: any = nil
local jobRaw: string? = nil
local folder: Folder? = nil

local function holder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "TaxiLife"
	nf.Parent = workspace
	folder = nf
	return nf
end

local function rootPart(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function driving(): boolean
	return player:GetAttribute("Driving") == true
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function remote(): RemoteEvent?
	local f = ReplicatedStorage:FindFirstChild("Cartopia")
	local r = f and f:FindFirstChild("Taxi")
	return if r and r:IsA("RemoteEvent") then r else nil
end

function Taxi.send(op: string)
	local r = remote()
	if r then
		r:FireServer(op)
	end
end

function Taxi.state(): any
	return {
		shift = player:GetAttribute("TaxiShift"),
		job = job,
		rank = tonumber(player:GetAttribute("TaxiRank")) or 1,
		done = tonumber(player:GetAttribute("TaxiDone")) or 0,
		gold = player:GetAttribute("TaxiLight") == true,
	}
end

-- The rider's look and lines (shared/Jobs.RIDERS / VIP).
function Taxi.rider(id: string?): any
	return (id and Jobs.BY_RIDER[id]) or Jobs.RIDERS[1]
end

-- The stop the fare is going to now: the pickup, or the drop-off being driven to.
function Taxi.target(j: any?): any?
	if not j then
		return nil
	end
	if j.phase == "pickup" then
		return Jobs.stop(j.from)
	elseif j.phase == "ride" then
		return Jobs.stop(j.to[j.k] or j.to[#j.to])
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- The people: the rider waiting at the kerb, walking to the car, and stepping out at the end.

type Walker = { folk: any, from: Vector3, to: Vector3, t: number, len: number, fadeAt: number, gone: boolean, yaw: number }
local waiting: { folk: any, key: string, stop: any }? = nil
local walkers: { Walker } = {}

local function dropWaiting()
	if waiting then
		waiting.folk.model:Destroy()
		waiting = nil
	end
end

local function buildRider(riderId: string, base: CFrame, name: string): any
	local r = Taxi.rider(riderId)
	local f = QuestFolk.build(name, r.look, base, holder())
	;(f :: any).waving = true
	QuestFolk.setHold(f, r.look.hold)
	return f
end

-- A walker from a to b (then fading), facing the way they walk.
local function walk(f: any, a: Vector3, b: Vector3, fadeAfter: number)
	local d = b - a
	local len = Vector3.new(d.X, 0, d.Z).Magnitude
	table.insert(walkers, { folk = f, from = a, to = b, t = 0, len = len, fadeAt = len / Taxi.WALK_SPEED + fadeAfter, gone = false, yaw = math.atan2(d.X, d.Z) })
	;(f :: any).waving = false
end

local function fadeModel(m: Model, a: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "QuestHead" then
			local was = d:GetAttribute("Was")
			if was == nil then
				d:SetAttribute("Was", d.Transparency)
				was = d.Transparency
			end
			d.Transparency = (was :: number) + (1 - (was :: number)) * a
		end
	end
end

-- The car's door side nearest the rider (where they walk to), on the ground.
local function carSide(at: Vector3): Vector3
	local r = rootPart()
	if not r then
		return at
	end
	local p = r.Position
	local right = r.CFrame.RightVector
	local side = if (at - p):Dot(right) >= 0 then 1 else -1
	return Vector3.new(p.X + right.X * side * 4, at.Y, p.Z + right.Z * side * 4)
end

local function stepPeople(dt: number, now: number, eye: Vector3?)
	if waiting then
		QuestFolk.update(waiting.folk, now, eye)
	end
	for k = #walkers, 1, -1 do
		local w = walkers[k]
		w.t += dt
		local f = math.clamp(w.t * Taxi.WALK_SPEED / math.max(w.len, 0.01), 0, 1)
		local p = w.from:Lerp(w.to, f)
		w.folk.base = CFrame.new(p) * CFrame.Angles(0, w.yaw, 0)
		QuestFolk.update(w.folk, now, nil)
		if w.t > w.fadeAt then
			local a = math.clamp((w.t - w.fadeAt) / 0.5, 0, 1)
			fadeModel(w.folk.model, a)
			if a >= 1 then
				w.folk.model:Destroy()
				table.remove(walkers, k)
			end
		end
	end
end

-- The waiting rider: drawn at the pickup while you're within RIDER_SHOW of it.
local function keepWaiting(j: any?, at: Vector3?)
	if not j or j.phase ~= "pickup" or not at then
		dropWaiting()
		return
	end
	local s = Jobs.stop(j.from)
	if not s then
		dropWaiting()
		return
	end
	local near = (Vector3.new(s.x, 0, s.z) - Vector3.new(at.X, 0, at.Z)).Magnitude < Taxi.RIDER_SHOW
	local key = `{j.id}:{j.from}`
	if waiting and (waiting.key ~= key or not near) then
		dropWaiting()
	end
	if near and not waiting then
		local base = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
		local f = buildRider(j.rider, base, `TaxiRider_{j.id}`)
		-- Their name and a hail over their head, so they're easy to pick out on a busy sidewalk.
		local tag = Instance.new("BillboardGui")
		tag.Name = "Hail"
		tag.Size = UDim2.fromOffset(200, 40)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
		tag.AlwaysOnTop = true
		tag.LightInfluence = 0
		tag.MaxDistance = 260
		tag.Adornee = f.head
		Ui.text({ Name = "Name", Text = `🚕 {Taxi.rider(j.rider).name}`, TextSize = 20, Stroke = 2, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = tag })
		tag.Parent = f.model
		waiting = { folk = f, key = key, stop = s }
	end
end

---------------------------------------------------------------------------------------------------
-- The ring on the road where to pull up (pickup and each drop-off).

local ring: BasePart? = nil
local ringKey = ""
local function keepRing(t: any?, key: string, now: number)
	if not t then
		if ring then
			ring:Destroy()
			ring = nil
		end
		ringKey = ""
		return
	end
	if not ring or ringKey ~= key then
		if ring then
			ring:Destroy()
		end
		local p = Instance.new("Part")
		p.Name = "PullUp"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromHex("#ffd23f")
		p.Size = Vector3.new(0.08, Jobs.NEAR * 1.2, Jobs.NEAR * 1.2)
		p.CFrame = CFrame.new(t.cx, t.cy + 0.12, t.cz) * CFrame.Angles(0, 0, math.pi / 2)
		p.Parent = holder()
		ring = p
		ringKey = key
	end
	-- (Breathing softly, so it reads as "here" without flashing.)
	;(ring :: BasePart).Transparency = 0.62 + 0.16 * math.sin(now * 3)
end

---------------------------------------------------------------------------------------------------
-- The GPS line.

local gpsKey = ""
local function keepGps(j: any?, t: any?)
	local mine = CityGps.target()
	local ours = mine ~= nil and type(mine.id) == "string" and string.sub(mine.id, 1, 5) == "taxi:"
	-- (Following a car: no line, you follow it. Off a fare: clear our line, leave anyone else's.)
	if not j or not t or (j.twist == "follow" and j.phase == "ride") then
		if ours then
			CityGps.setWay(nil)
		end
		gpsKey = ""
		return
	end
	local key = `taxi:{j.id}:{j.phase}:{j.k}`
	if key == gpsKey and (ours or mine ~= nil) then
		-- (Set, or the player chose a map pin of their own since: leave theirs.)
		return
	end
	gpsKey = key
	local last = j.phase == "ride" and j.k >= #j.to
	CityGps.setWay({
		id = key,
		name = t.name,
		icon = if j.phase == "pickup" then "🚕" elseif last then "🏁" else "📍",
		kind = "taxi",
		x = t.cx,
		y = t.cy,
		z = t.cz,
		way = function(x: number, z: number): { { number } }
			return Jobs.way(x, z, t)
		end,
		near = function(at: Vector3): boolean
			return Jobs.cityAt(at.X, at.Z) ~= nil
		end,
	})
end

---------------------------------------------------------------------------------------------------
-- "Follow that car!": the car pulls away LEAD_START after the pickup and drives to the drop-off.

local lead: { model: Model, detail: any, path: { { number } }, id: number, a: number? }? = nil
local function dropLead()
	if lead then
		lead.model:Destroy()
		lead = nil
	end
end

local function keepLead(j: any?, dt: number)
	if not j or j.twist ~= "follow" or j.phase ~= "ride" then
		dropLead()
		return
	end
	if not lead or lead.id ~= j.id then
		dropLead()
		local WorldLife = require(script.Parent.WorldLife) :: any
		local m, detail = WorldLife.everydayCar(j.id * 7 + 3)
		if not m then
			return
		end
		m.Name = "TaxiLead"
		-- Its tag: FOLLOW on a violet disc, seen over the traffic.
		local cf, size = m:GetBoundingBox()
		local anchor = Instance.new("Part")
		anchor.Name = "Tag"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = cf * CFrame.new(0, size.Y / 2 + 5, 0)
		anchor.Parent = m
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = anchor
		weld.Part1 = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
		weld.Parent = anchor
		local gui = Instance.new("BillboardGui")
		gui.Name = "Follow"
		gui.Size = UDim2.fromOffset(150, 44)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = 2000
		gui.Adornee = anchor
		local pill = Ui.new("Frame", { Name = "Pill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = CityGps.COLOR, Parent = gui }, { Ui.round(), Ui.stroke(3, Ui.WHITE) })
		Ui.text({ Name = "Words", Text = "👀 FOLLOW", TextSize = 22, Stroke = 2, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = pill })
		gui.Parent = anchor
		m.Parent = holder()
		lead = { model = m, detail = detail, path = Jobs.leadPath(j), id = j.id, a = nil }
	end
	local L = lead :: any
	if #L.path < 2 then
		return
	end
	local x, y, z, a = Jobs.leadAt(L.path, serverNow() - (j.rideAt or 0))
	-- (Its heading eases round the corners: the path's rounded bends still step a little.)
	if L.a then
		local d = (a - L.a + math.pi) % (2 * math.pi) - math.pi
		L.a = L.a + d * (1 - math.exp(-10 * dt))
	else
		L.a = a
	end
	local cf = CFrame.new(x, y, z) * CFrame.Angles(0, L.a, 0)
	L.model:PivotTo(cf)
	if L.detail then
		local CarDetail = require(script.Parent.CarDetail) :: any
		pcall(CarDetail.wheels, L.detail, cf, dt)
	end
end

---------------------------------------------------------------------------------------------------
-- Celebrity fares: two paparazzi cars on your tail. They follow your own trail at PAP_SPEED; stay
-- quicker than that and they fall behind, dawdle and they catch up and flash.

type Pap = { model: Model, detail: any, s: number, close: number, cool: number, flash: PointLight? }
local trail: { { number } } = {} -- { x, y, z, s } points you drove through
local trailLen = 0
local paps: { Pap } = {}
local papFor = -1
local snaps = 0
Taxi.onSnap = nil :: (() -> ())?

local function dropPaps()
	for _, p in paps do
		p.model:Destroy()
	end
	paps = {}
	trail = {}
	trailLen = 0
	papFor = -1
	snaps = 0
end

local function trailAt(s: number): (Vector3, number)
	if #trail == 0 then
		return Vector3.zero, 0
	end
	s = math.clamp(s, 0, trailLen)
	-- (Search from the end: the paparazzi are near the newest points.)
	for k = #trail, 2, -1 do
		local a, b = trail[k - 1], trail[k]
		if s >= a[4] then
			local len = b[4] - a[4]
			local f = if len > 1e-6 then (s - a[4]) / len else 0
			local p = Vector3.new(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f)
			return p, math.atan2(b[1] - a[1], b[3] - a[3])
		end
	end
	local p = trail[1]
	return Vector3.new(p[1], p[2], p[3]), 0
end

local function keepPaps(j: any?, dt: number)
	if not j or j.twist ~= "celebrity" or j.phase ~= "ride" then
		if #paps > 0 or #trail > 0 then
			dropPaps()
		end
		return
	end
	local r = rootPart()
	if not r then
		return
	end
	-- Your trail (the road under you: the car's root, lowered to the wheels).
	local p = r.Position
	local last = trail[#trail]
	if not last or (p.X - last[1]) ^ 2 + (p.Z - last[3]) ^ 2 > 4 then
		local d = if last then math.sqrt((p.X - last[1]) ^ 2 + (p.Z - last[3]) ^ 2) else 0
		trailLen += d
		table.insert(trail, { p.X, p.Y - 2.5, p.Z, trailLen })
		-- (Only the last stretch matters.)
		if #trail > 600 then
			table.remove(trail, 1)
		end
	end
	if papFor ~= j.id then
		dropPaps()
		papFor = j.id
		snaps = 0
		local WorldLife = require(script.Parent.WorldLife) :: any
		for i = 1, 2 do
			local m, detail = WorldLife.everydayCar(j.id * 13 + i * 5)
			if m then
				m.Name = "Paparazzi"
				local cf, size = m:GetBoundingBox()
				local cam = Instance.new("Part")
				cam.Name = "Flash"
				cam.Anchored = true
				cam.CanCollide = false
				cam.CanQuery = false
				cam.CanTouch = false
				cam.Transparency = 1
				cam.Size = Vector3.new(1, 1, 1)
				cam.CFrame = cf * CFrame.new(0, size.Y / 2 + 3, 0)
				cam.Parent = m
				local w = Instance.new("WeldConstraint")
				w.Part0 = cam
				w.Part1 = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
				w.Parent = cam
				local light = Instance.new("PointLight")
				light.Range = 22
				light.Brightness = 0
				light.Color = Color3.new(1, 1, 1)
				light.Parent = cam
				local gui = Instance.new("BillboardGui")
				gui.Name = "Camera"
				gui.Size = UDim2.fromOffset(44, 44)
				gui.AlwaysOnTop = true
				gui.LightInfluence = 0
				gui.MaxDistance = 600
				gui.Adornee = cam
				Ui.text({ Text = "📸", TextSize = 34, Size = UDim2.fromScale(1, 1), Parent = gui })
				gui.Parent = cam
				m.Parent = holder()
				-- (They start a little way back, one behind the other.)
				table.insert(paps, { model = m, detail = detail, s = -60 * i, close = 0, cool = 3, flash = light })
			end
		end
	end
	local CarDetail = require(script.Parent.CarDetail) :: any
	for _, pp in paps do
		pp.cool = math.max(0, pp.cool - dt)
		-- (Never past you, nor on top of each other.)
		pp.s = math.min(pp.s + Taxi.PAP_SPEED * dt, trailLen - 12)
		local gap = trailLen - pp.s
		local at, a = trailAt(math.max(0, pp.s))
		if pp.s < 0 then
			at = Vector3.new(0, -500, 0)
		end
		local cf = CFrame.new(at) * CFrame.Angles(0, a, 0)
		pp.model:PivotTo(cf)
		if pp.detail then
			pcall(CarDetail.wheels, pp.detail, cf, dt)
		end
		if gap <= Taxi.PAP_CLOSE and pp.s > 0 then
			pp.close += dt
		else
			pp.close = 0
		end
		if pp.flash then
			pp.flash.Brightness = math.max(0, pp.flash.Brightness - dt * 30)
		end
		if pp.close >= Taxi.PAP_HOLD and pp.cool <= 0 and snaps < 3 then
			snaps += 1
			pp.close, pp.cool = 0, Taxi.PAP_COOL
			pp.s -= Taxi.PAP_BACK
			if pp.flash then
				pp.flash.Brightness = 12
			end
			Taxi.send("snap")
			local hook = Taxi.onSnap
			if hook then
				task.spawn(hook)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- The rank's prompt: off while driving (E there gets you out of the car), END SHIFT on a shift.

local prompts: { ProximityPrompt } = {}
local function findPrompts()
	prompts = {}
	for _, spot in CollectionService:GetTagged("TaxiShift") do
		local p = spot:FindFirstChildWhichIsA("ProximityPrompt")
		if p then
			table.insert(prompts, p)
		end
	end
end

local function keepPrompts()
	local on = player:GetAttribute("TaxiShift") ~= nil
	for _, p in prompts do
		if p.Parent then
			p.Enabled = not driving()
			p.ActionText = if on then "End taxi shift" else "Start taxi shift"
		end
	end
end

---------------------------------------------------------------------------------------------------

local wantedSent = -1

-- The fare changed (the TaxiJob attribute): the people react.
local function onJob(j: any?)
	local was = job
	job = j
	local at: Vector3? = nil
	local r = rootPart()
	if r then
		at = r.Position
	end
	-- Picked up: the rider walks from the kerb to the car.
	if j and was and was.id == j.id and was.phase == "pickup" and j.phase == "ride" and waiting then
		local f = waiting.folk
		waiting = nil
		local from = f.base.Position
		walk(f, from, carSide(from), 0)
	end
	-- A group's drop-off (one gets out) or the last one (the fare's gone: was set, j nil or new).
	local dropped: any = nil
	if was and was.phase == "ride" then
		if j and j.id == was.id and j.k > was.k then
			dropped = Jobs.stop(was.to[was.k])
		elseif not j or j.id ~= was.id then
			-- (Paid, or failed: only walk them to the door when they got there.)
			local t = Jobs.stop(was.to[was.k] or was.to[#was.to])
			if t and at and (Vector3.new(t.cx, 0, t.cz) - Vector3.new(at.X, 0, at.Z)).Magnitude < Jobs.NEAR + 10 then
				dropped = t
			end
		end
	end
	if dropped and at then
		local from = carSide(Vector3.new(dropped.x, dropped.y, dropped.z))
		local f = buildRider(was.rider, CFrame.new(from), `TaxiOut_{was.id}_{was.k}`)
		walk(f, from, Vector3.new(dropped.x, dropped.y, dropped.z), 1.2)
	end
end

local function readJob()
	local raw = player:GetAttribute("TaxiJob")
	if raw == jobRaw then
		return
	end
	jobRaw = if type(raw) == "string" then raw else nil
	local j = nil
	if type(raw) == "string" then
		local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(v) == "table" then
			j = v
		end
	end
	onJob(j)
end

local function step(dt: number)
	local now = os.clock()
	local r = rootPart()
	local at = r and r.Position
	local j = job
	local t = Taxi.target(j)
	keepWaiting(j, at)
	stepPeople(dt, now, at)
	keepRing(t, if j then `{j.id}:{j.phase}:{j.k}` else "", now)
	keepGps(j, t)
	keepLead(j, dt)
	keepPaps(j, dt)
	keepPrompts()
	-- Wanted with a rider aboard: they get out at the next chance (unpaid).
	if j and j.phase == "ride" and wantedSent ~= j.id then
		local ok, Police = pcall(function()
			return require(script.Parent.Police) :: any
		end)
		if ok and Police and Police.state().stars > 0 then
			wantedSent = j.id
			Taxi.send("wanted")
		end
	end
end

-- Called when a shift starts: your car, if you're on foot.
local function onShift()
	local on = player:GetAttribute("TaxiShift") ~= nil
	if not on then
		dropWaiting()
		dropLead()
		dropPaps()
		local mine = CityGps.target()
		if mine and type(mine.id) == "string" and string.sub(mine.id, 1, 5) == "taxi:" then
			CityGps.setWay(nil)
		end
		gpsKey = ""
		return
	end
	if driving() then
		return
	end
	local GetIn = require(script.Parent.GetIn) :: any
	local _, parkedAt = GetIn.parked()
	local r = rootPart()
	if parkedAt and r and (parkedAt - r.Position).Magnitude < 90 then
		return
	end
	pcall(GetIn.call)
end

function Taxi.start()
	player:GetAttributeChangedSignal("TaxiJob"):Connect(readJob)
	player:GetAttributeChangedSignal("TaxiShift"):Connect(onShift)
	readJob()
	findPrompts()
	CollectionService:GetInstanceAddedSignal("TaxiShift"):Connect(function()
		task.defer(findPrompts)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(step, math.min(dt, 0.1))
		if not ok then
			warn(`[Cartopia] taxi: {err}`)
		end
	end)
end

-- For tests and previews.
Taxi._step = step
Taxi._onJob = onJob

return Taxi

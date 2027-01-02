--!strict
-- Someone home: people in the rooms behind the town's windows (client/WindowRooms builds the rooms
-- near the camera; shared/WindowRooms.spots says which have space for one). Each stays in their
-- room, strolling past the window and stopping now and then to look out of it. After dark they're
-- only in the rooms with the light on. A few at a time, drawn like the townspeople
-- (client/TownLife's figures), on this screen only, and none on phones or low graphics.

local RunService = game:GetService("RunService")

local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local PeopleMotion = require(script.Parent:WaitForChild("PeopleMotion")) :: any
local WindowRooms = require(script.Parent:WaitForChild("WindowRooms")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any

local WindowPeople = {}

local MOST = 5 -- at once, all buildings together
local EACH = 2 -- in one building
local SHARE = 0.55 -- of the rooms that could have someone in
local EVERY = 0.6 -- seconds between looks round
local SPEED = 2.1 -- studs a second, for someone as big as the people outside
local DARK = 0.5 -- night enough that only lit rooms show anyone

local HAIR = { "#3b2417", "#1f1a17", "#6b4423", "#a8743a" } -- (under the hat they'd have on outside)

type Who = {
	fig: any, spot: any, body: BasePart, rooms: Instance, pane: BasePart,
	u: number, to: number, v: number, heading: number, stride: number, wait: number, phase: number, seed: number, shown: boolean,
}

local function hash(a: number): number
	local n = math.sin(a * 12.9898 + 4.1414) * 43758.5453
	return n - math.floor(n)
end

-- Steady for a window, so the same rooms have someone in each time you come by.
local function seedOf(pane: BasePart): number
	local p = pane.CFrame.Position
	return math.floor(math.abs(p.X * 3 + p.Y * 7 + p.Z * 11)) % 9973
end

-- Where they stand, and which way is out of the window, as the world has it.
function WindowPeople.place(body: BasePart, s: any, u: number): (Vector3, Vector3, Vector3)
	local size = body.Size
	local at, out, along
	if s.axis == "X" then
		at, out, along = Vector3.new(s.sign * (size.X / 2 - s.w), s.floor, u), Vector3.new(s.sign, 0, 0), Vector3.zAxis
	else
		at, out, along = Vector3.new(u, s.floor, s.sign * (size.Z / 2 - s.w)), Vector3.new(0, 0, s.sign), Vector3.xAxis
	end
	return body.CFrame:PointToWorldSpace(at), body.CFrame:VectorToWorldSpace(out), body.CFrame:VectorToWorldSpace(along)
end

local function lit(pane: BasePart): boolean
	return pane.Material == Enum.Material.Neon
end

function WindowPeople.start()
	local home = Instance.new("Folder")
	home.Name = "WindowPeople"
	home.Parent = workspace
	local people: { Who } = {}
	local wait = 0

	local function add(e: any, seed: number)
		local p = TownLife.person(`{seed}:home`, "", { 0, 0 })
		if p.type == "dog" or p.type == "jogger" then
			p.type = "walker"
		end
		-- (Indoors: no hats.)
		if p.look.hair == "cap" or p.look.hair == "beanie" then
			p.look.hair = if p.look.woman then "long" else "short"
			p.colors.hair = HAIR[1 + seed % #HAIR]
		end
		local fig = TownLife.figure(p, home, e.spot.k)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide = false
				x.CanTouch = false
				x.CanQuery = false
				x.CastShadow = false
			end
		end
		local s = e.spot
		local u = s.u0 + (s.u1 - s.u0) * hash(seed)
		local _, out = WindowPeople.place(e.body, s, u)
		table.insert(people, {
			fig = fig, spot = s, body = e.body, rooms = e.rooms, pane = e.pane,
			u = u, to = u, v = 0, heading = math.atan2(out.X, out.Z), stride = 0, wait = 1 + hash(seed + 1) * 4, phase = hash(seed + 2) * 20, seed = seed, shown = true,
		})
	end

	local function look()
		-- (Put away with their rooms.)
		for i = #people, 1, -1 do
			local w = people[i]
			if not w.rooms.Parent or not w.pane.Parent or Detail.low() then
				w.fig.model:Destroy()
				table.remove(people, i)
			end
		end
		if Detail.low() or #people >= MOST then
			return
		end
		local dark = clock.nightAmount(clock.dayPhase(ClockShift.now())) > DARK
		local inside: { [Instance]: number } = {}
		local taken: { [Instance]: boolean } = {}
		for _, w in people do
			inside[w.rooms] = (inside[w.rooms] or 0) + 1
			taken[w.pane] = true
		end
		for _, e in WindowRooms.spots() do
			local seed = seedOf(e.pane)
			if #people < MOST and not taken[e.pane] and (inside[e.rooms] or 0) < EACH and hash(seed + 7) < SHARE and (not dark or lit(e.pane)) then
				inside[e.rooms] = (inside[e.rooms] or 0) + 1
				add(e, seed)
			end
		end
	end

	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait <= 0 then
			wait = EVERY
			look()
		end
		if #people == 0 then
			return
		end
		dt = math.min(dt, 0.1)
		local now = os.clock()
		local dark = clock.nightAmount(clock.dayPhase(ClockShift.now())) > DARK
		local list: { BasePart }, cfs: { CFrame } = {}, {}
		for _, w in people do
			if not w.rooms.Parent then
				continue
			end
			if dark and not lit(w.pane) then
				-- (Lights out: gone to bed.)
				if w.shown then
					TownLife.hideFigure(w.fig, list, cfs)
					w.shown = false
				end
				continue
			end
			w.shown = true
			local s = w.spot
			local k = s.k
			local left = w.to - w.u
			local _, out, along = WindowPeople.place(w.body, s, w.u)
			local what, effort = "stand", nil :: number?
			if math.abs(left) > 0.02 then
				-- Turned the way they're going first, then off.
				local way = along * math.sign(left)
				local want = math.atan2(way.X, way.Z)
				local by
				w.heading, by = PeopleMotion.turn(w.fig, w.heading, want, dt, w.v)
				if math.abs(by) < 0.5 then
					w.v = PeopleMotion.pace(w.v, SPEED * k, math.abs(left), dt)
					local go = math.min(w.v * dt, math.abs(left))
					w.u += go * math.sign(left)
					effort = PeopleMotion.effort(w.v, SPEED * k)
					w.stride += PeopleMotion.steps(w.fig, "walk", go, effort)
					what = "walk"
				end
			else
				-- Stopped: looking out for a while, then off to the room's other side.
				w.v = 0
				w.heading = PeopleMotion.turn(w.fig, w.heading, math.atan2(out.X, out.Z), dt, 0)
				w.wait -= dt
				if w.wait <= 0 then
					w.seed += 1
					w.wait = 3 + hash(w.seed) * 9
					if s.u1 > s.u0 then
						local far = if w.u < (s.u0 + s.u1) / 2 then s.u1 else s.u0
						w.to = far + ((s.u0 + s.u1) / 2 - far) * hash(w.seed + 3) * 0.4
					end
				end
			end
			local at = WindowPeople.place(w.body, s, w.u)
			local pose = PeopleMotion.pose(w.fig, what, now + w.phase, w.stride, nil, effort)
			TownLife.pose(w.fig, CFrame.new(at) * CFrame.Angles(0, w.heading, 0), pose, nil, list, cfs)
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return WindowPeople

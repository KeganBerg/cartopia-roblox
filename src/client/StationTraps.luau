--!strict
-- What moves in Station 13's five rooms (shared/StationThirteen has the rules, shared/StationRooms the
-- pieces; client/StationThirteen builds a room, moves the player between them and calls these): the gate
-- and its wheels, the live rail's sparks, the last train running, its beams and doors, the driver's brake,
-- and Leroy in the depot.
--
-- A room here is { dress(api), step(dt, u, y, v, now), answer(action, arg, result), clear() }, with
--   api.model, api.frame   what it's built in, and the room's frame
--   api.done               how many rooms they'd finished when they came in
--   api.ask(action, arg)   to server/StationThirteen
--   api.back(at, words)    behind a fade, back to { u, y (the floor), v } in the room
--   api.on(id)             on to another room
--   api.busy()             being moved: nothing should catch them

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Station = require(Shared:WaitForChild("StationThirteen")) :: any
local Rooms = require(Shared:WaitForChild("StationRooms")) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Traps = {}

export type Api = {
	model: Model,
	frame: CFrame,
	done: number,
	ask: (string, any) -> (),
	back: (any, string) -> (),
	on: (string) -> (),
	busy: () -> boolean,
}

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function hex(c: string): Color3
	return Color3.fromHex(c)
end
local function cases(): any
	local popups = script.Parent:FindFirstChild("Popups")
	local m = popups and popups:FindFirstChild("LineZero")
	return m and require(m :: any) :: any
end
local function spot(api: Api, name: string, at: any): Part
	local p = api.frame * CFrame.new(at.u, at.y, at.v)
	return SandKit.anchor(api.model, name, p.X, p.Y, p.Z)
end
-- ---- 1. The ticket hall ------------------------------------------------------------------------------

do
	local api: Api
	local leaves: { any } = {}
	local open: number? = nil -- how far the gate's swung (0 to 1), nil while it's locked
	local numbers = false

	local function swing(k: number)
		for i, s in { -1, 1 } do
			local G = Rooms.GATE
			SandKit.shift(leaves[i], api.frame * CFrame.new(s * G.w, 0, G.v) * CFrame.Angles(0, s * 1.75 * k, 0) * CFrame.new(-s * G.w / 2, 0, 0))
		end
	end
	local function solid(on: boolean)
		for _, list in leaves do
			for _, b in list do
				b.part.CanCollide = on and b.solid
			end
		end
	end
	Traps.hall = {
		dress = function(a: Api)
			api = a
			open, numbers = nil, false
			for i, s in { -1, 1 } do
				leaves[i] = SandKit.parts(Rooms.leaf(s), api.frame, api.model)
			end
			if api.done >= 1 then
				open = 1
				solid(false)
			end
			swing(open or 0)
			local W = Rooms.WHEELS
			local p = SandKit.prompt(spot(api, "GateSpot", W), "Turn the wheels", "The Gate", 12)
			p.Enabled = open == nil
			p.Triggered:Connect(function()
				local c = cases()
				if c then
					c.gate(function(code: string)
						api.ask("gate", code)
					end)
				end
			end)
			Traps.hall.prompt = p
		end,
		step = function(dt: number, u: number, _y: number, v: number)
			if not numbers then
				-- (Their numbers come with their case, which may still be on its way.)
				local c = cases()
				local hall = c and c.view().hall
				if hall then
					numbers = true
					SandKit.parts(Rooms.hallNumbers(hall.digits), api.frame, api.model)
				end
			end
			if open and open < 1 then
				open = math.min(1, open + dt / 2)
				swing(ease(open :: number))
			end
			if open == 1 and v > Rooms.GATE.v + 2 and math.abs(u) < Rooms.GATE.w and not api.busy() then
				local n = api.done
				api.on(if n >= 2 and n < #Station.ROOMS then Station.ROOMS[n + 1].id else "tunnel")
			end
		end,
		answer = function(action: string, _arg: any, result: string)
			if action ~= "gate" then
				return
			end
			local c = cases()
			if c then
				c.gateSays(result)
			end
			if result == "open" and not open then
				open = 0
				solid(false)
				Traps.hall.prompt.Enabled = false
				api.done = math.max(api.done, 1)
				SandKit.play("rescue-clunk", 0.7, 0.5)
				SandKit.play("rescue-rumble", 0.9, 0.35)
				SandKit.toast("The gate swings open 🚇")
			end
		end,
		clear = function()
			leaves = {}
			Traps.hall.prompt = nil
		end,
		prompt = nil :: any,
	}
end

-- ---- 2. The dark tunnel ------------------------------------------------------------------------------

do
	type Arc = { k: number, side: number, v0: number, v1: number, lamps: { BasePart }, floor: BasePart, light: PointLight, bolts: { { Attachment } }, beams: { Beam }, state: string }
	local api: Api
	local arcs: { Arc } = {}
	local flick = 0
	local asked = 0
	local BOLTS, JOINTS = 4, 5
	local CLEAR, WARN, LIVE = hex("#49d08b"), hex("#ff4a3a"), hex("#bfe6ff")

	local function make(k: number, side: number): Arc
		local v0, v1 = Rooms.stretch(k)
		local half = Rooms.TUNNEL.half
		local lamps = {}
		for _, b in SandKit.parts(Rooms.arcLamps(k, side), api.frame, api.model) do
			if b.part.Name == "ArcLamp" then
				b.part.Material = Enum.Material.Neon
				table.insert(lamps, b.part)
			end
		end
		-- The ground it covers: red before, white-blue while it's live.
		local floor = Instance.new("Part")
		floor.Name = "ArcGround"
		floor.Anchored = true
		floor.CanCollide, floor.CanQuery, floor.CanTouch, floor.CastShadow = false, false, false, false
		floor.Material = Enum.Material.Neon
		floor.Transparency = 1
		local wide = if side == 0 then half * 2 - 2 else half - 1.4
		floor.Size = Vector3.new(wide, 0.1, v1 - v0)
		floor.CFrame = api.frame * CFrame.new(if side == 0 then 0 else side * (half - 1 + 0.4) / 2, 1.06, (v0 + v1) / 2)
		floor.Parent = api.model
		local light = SandKit.glow(floor, "#a8d8ff", 34, 2.4)
		light.Enabled = false
		local bolts, beams = {}, {}
		for _ = 1, BOLTS do
			local joints = {}
			for j = 1, JOINTS do
				local at = Instance.new("Attachment")
				at.Parent = floor
				joints[j] = at
				if j > 1 then
					local b = Instance.new("Beam")
					b.Attachment0, b.Attachment1 = joints[j - 1], at
					b.Width0, b.Width1 = 0.42, 0.42
					b.Segments = 1
					b.FaceCamera = true
					b.LightEmission = 1
					b.Color = ColorSequence.new(hex("#dff2ff"))
					b.Transparency = NumberSequence.new(0.05)
					b.Enabled = false
					b.Parent = floor
					table.insert(beams, b)
				end
			end
			table.insert(bolts, joints)
		end
		return { k = k, side = side, v0 = v0, v1 = v1, lamps = lamps, floor = floor, light = light, bolts = bolts, beams = beams, state = "" }
	end
	-- Each bolt a new jagged way from the live rail to the wall.
	local function jag(a: Arc)
		local half = Rooms.TUNNEL.half
		local mid = a.floor.CFrame:ToObjectSpace(api.frame * CFrame.new(0, 0.9, (a.v0 + a.v1) / 2)).Position
		for i, joints in a.bolts do
			local s = if a.side == 0 then (if i % 2 == 0 then 1 else -1) else a.side
			local z = (math.random() - 0.5) * (a.v1 - a.v0 - 2)
			local top = 3 + math.random() * 5
			for j, at in joints do
				local t = (j - 1) / (JOINTS - 1)
				local loose = if j == 1 then 0 else 1.6
				at.Position = mid + Vector3.new(s * t * (half - 0.8), t * top + (math.random() - 0.5) * loose, z + (math.random() - 0.5) * loose * 1.6)
			end
		end
	end
	Traps.tunnel = {
		dress = function(a: Api)
			api = a
			asked = 0
			for k = 1, Station.STRETCHES do
				for _, side in if Station.halves(k) then { -1, 1 } else { 0 } do
					table.insert(arcs, make(k, side))
				end
			end
			local O = Rooms.OUT.tunnel
			SandKit.prompt(spot(api, "LadderSpot", { u = O.u, y = 6, v = O.v }), "Climb aboard", "The Last Train", 12).Triggered:Connect(function()
				if os.clock() - asked > 1 and not api.busy() then
					asked = os.clock()
					api.ask("done", "tunnel")
				end
			end)
		end,
		step = function(dt: number, u: number, y: number, v: number, now: number)
			flick -= dt
			local new = flick <= 0
			if new then
				flick = 0.06
			end
			for _, a in arcs do
				local state, t = Station.arcAt(a.k, a.side, now)
				local near = v > a.v0 - 120 and v < a.v1 + 60
				if state ~= a.state then
					a.state = state
					local live = state == "live"
					for _, l in a.lamps do
						l.Color = if live then LIVE elseif state == "warn" then WARN else CLEAR
					end
					a.floor.Color = if live then LIVE else WARN
					a.light.Enabled = live
					for _, b in a.beams do
						b.Enabled = live and near
					end
					if live and math.abs(v - (a.v0 + a.v1) / 2) < 44 then
						SandKit.play("snow-hit", 1.9, 0.16)
					end
				end
				if state == "warn" then
					a.floor.Transparency = 0.86 - 0.16 * math.sin(t * math.pi * 6) ^ 2 - 0.2 * t
				elseif state == "live" then
					a.floor.Transparency = 0.5 + 0.45 * t
					if new and near then
						jag(a)
					end
					if t > 0.04 and t < 0.94 and y < 11 and v > a.v0 and v < a.v1 and (a.side == 0 or (u * a.side > 0.4)) and not api.busy() then
						api.back({ u = 0, y = 0.6, v = a.v0 - 5 }, "Zapped! Wait for the green lamps ⚡")
					end
				else
					a.floor.Transparency = 1
				end
			end
		end,
		answer = function(action: string, arg: any, result: string)
			if action == "done" and arg == "tunnel" and result == "open" then
				api.on("train")
			end
		end,
		clear = function()
			table.clear(arcs)
		end,
	}
end

-- ---- What goes by the train --------------------------------------------------------------------------

type Pass = { list: { any }, n: number }
local function passing(api: Api, count: number, cab: boolean): { Pass }
	local out = {}
	for n = 0, count - 1 do
		out[n + 1] = { list = SandKit.parts(Rooms.passing(cab), api.frame, api.model), n = n }
	end
	return out
end
-- All of it `gone` studs along, kept round v = mid.
local function roll(api: Api, sets: { Pass }, gone: number, mid: number)
	local len = #sets * Rooms.PASS
	for _, s in sets do
		local v = mid - len / 2 + (s.n * Rooms.PASS - gone - mid + len / 2) % len
		SandKit.shift(s.list, api.frame * CFrame.new(0, 0, v))
	end
end

-- ---- 3. The last train -------------------------------------------------------------------------------

do
	type Door = { list: { any }, k: number, d: number, v: number, s: number, wall: BasePart, shut: boolean }
	local api: Api
	local sets: { Pass } = {}
	local beams: { { any } } = {}
	local beamAt: { number? } = {}
	local doors: { Door } = {}
	local car = 1 -- the furthest carriage they've got to
	local asked = 0
	local shoved = 0
	local hush = 0
	local T = Rooms.TRAIN

	local function start(k: number): any
		local v0 = Rooms.carAt(k)
		return { u = 0, y = (if Station.CAR[k] == "roof" then T.roof else T.deck) + 0.3, v = v0 + 3.4 }
	end
	Traps.train = {
		dress = function(a: Api)
			api = a
			car, asked = 1, 0
			sets = passing(api, 11, false)
			for i = 1, 2 do
				beams[i] = SandKit.parts(Rooms.beam(), api.frame * CFrame.new(0, -60, 0), api.model)
			end
			for k, kind in Station.CAR do
				if kind == "aisle" then
					for d = 1, Station.DOORS do
						local along, s = Rooms.doorAt(d)
						local v = Rooms.carAt(k) + along
						local wall = Instance.new("Part")
						wall.Name = "DoorStop"
						wall.Anchored, wall.Transparency = true, 1
						wall.CanQuery, wall.CanTouch, wall.CastShadow = false, false, false
						wall.Size = Vector3.new(Rooms.DOORWAY, 9, 0.6)
						wall.CFrame = api.frame * CFrame.new(0, T.deck + 4.6, v)
						wall.Parent = api.model
						table.insert(doors, { list = SandKit.parts(Rooms.aisleDoor(), api.frame, api.model), k = k, d = d, v = v, s = s, wall = wall, shut = true })
					end
				elseif k > 1 then
					-- (Something the legs can climb, inside the drawn ladder.)
					local truss = Instance.new("TrussPart")
					truss.Name = "LadderClimb"
					truss.Anchored, truss.Transparency, truss.CastShadow = true, 1, false
					truss.Size = Vector3.new(2, 12, 2)
					truss.CFrame = api.frame * CFrame.new(0, T.deck + 6, Rooms.carAt(k) - 1.2)
					truss.Parent = api.model
				end
			end
			local H = Rooms.HATCH
			SandKit.prompt(spot(api, "HatchSpot", { u = H.u, y = H.y + 1.6, v = H.v }), "Climb down", "The Driver's Cab", 9).Triggered:Connect(function()
				if os.clock() - asked > 1 and not api.busy() then
					asked = os.clock()
					api.ask("done", "train")
				end
			end)
		end,
		step = function(dt: number, u: number, y: number, v: number, now: number)
			roll(api, sets, now * Station.BEAM_SPEED % (#sets * Rooms.PASS), math.clamp(v, 60, 240))
			hush -= dt
			shoved -= dt
			local free = not api.busy()
			-- How far they've got: each carriage is a checkpoint.
			for k = car + 1, Station.CARS do
				local v0, v1 = Rooms.carAt(k)
				local floor = if Station.CAR[k] == "roof" then T.roof else T.deck
				if v > v0 + 1.5 and v < v1 and y > floor + 1.5 then
					car = k
				end
			end
			local at = Station.beams(now)
			for i, list in beams do
				local b = at[i]
				if b then
					SandKit.shift(list, api.frame * CFrame.new(0, 0, b))
					if hush <= 0 and b > v and b - v < 30 and y > T.roof then
						hush = 2
						SandKit.play("boost", 0.7, 0.12)
					end
					-- (Over the roofs: under it in the hatch or a gap between, or clean over the top.)
					local low = T.roof + Rooms.BEAM_LOW
					if free and v < Rooms.HATCH.v - 3 and math.abs(v - b) < 2 and y + 1.9 > low and y - 3 < low + 1.8 then
						free = false
						api.back(start(car), "Bonk! Drop into the yellow hatch when a beam comes 🚇")
					end
				elseif beamAt[i] then
					SandKit.shift(list, api.frame * CFrame.new(0, -60, 0))
				end
				beamAt[i] = b
			end
			for _, d in doors do
				if math.abs(d.v - v) < 120 then
					local k = Station.doorAt(d.k, d.d, now)
					SandKit.shift(d.list, api.frame * CFrame.new(d.s * Rooms.DOORWAY / 2, T.deck, d.v) * CFrame.Angles(0, (if d.s < 0 then 0 else math.pi) + d.s * k * 1.7, 0))
					local shut = k < Station.DOOR_CLEAR
					if shut ~= d.shut then
						d.shut = shut
						d.wall.CanCollide = shut
						if shut and math.abs(d.v - v) < 26 and y < T.roof then
							SandKit.play("rescue-clunk", 1.3, 0.1)
						end
					end
					-- Caught in the doorway: it knocks you back the way you came.
					if shut and free and shoved <= 0 and math.abs(v - d.v) < 1.5 and y > T.deck and y < T.roof and math.abs(u) < Rooms.DOORWAY / 2 then
						shoved = 0.8
						local _, root = SandKit.body()
						if root then
							root.CFrame += Vector3.new(0, 0, -5)
							root.AssemblyLinearVelocity = Vector3.new(0, 8, -14)
							SandKit.play("arcade-bump", 0.9, 0.25)
						end
					end
				end
			end
			-- (Stood on the last hatch: down they go, no beam to catch them there.)
			local H = Rooms.HATCH
			if free and math.abs(v - H.v) < 1.9 and math.abs(u - H.u) < 1.9 and y > H.y and y < H.y + 5 and os.clock() - asked > 1 then
				asked = os.clock()
				api.ask("done", "train")
			end
			-- Off the side, or down between the carriages.
			if free and y < T.deck + 1 and y > -30 then
				api.back(start(car), "Mind the gap! Back on board 🚇")
			end
		end,
		answer = function(action: string, arg: any, result: string)
			if action == "done" and arg == "train" and result == "open" then
				api.on("cab")
			end
		end,
		clear = function()
			table.clear(sets)
			table.clear(beams)
			table.clear(beamAt)
			table.clear(doors)
		end,
	}
end

-- ---- 4. The driver's cab -----------------------------------------------------------------------------

do
	type Drive = { speed: number, slow: number, mark: number, from: number, at: number?, result: string?, said: boolean }
	local api: Api
	local sets: { Pass } = {}
	local drive: Drive? = nil
	local idle = 0 -- how far she's rolled with nobody at the brake
	local gone = 0
	local hand: BasePart, lever: { any }, portal: { any }
	local prompt: ProximityPrompt
	local gauge: { zone: Frame, train: Frame, arrow: TextLabel, words: TextLabel }
	local asked = -100
	local clock = 0 -- the server's time, last frame
	local held: { cam: Enum.CameraType, fov: number }? = nil
	local IDLE = 60
	local L, D = Rooms.LEVER, Rooms.DIAL
	local AHEAD = 180 -- studs of the way to the mark (and past it) on the gauge, each end

	-- How far she's gone, and how fast she's going, `t` seconds into a drive.
	local function along(q: Drive, t: number): (number, number)
		local b = q.at
		if not b or t <= b then
			return q.speed * t, q.speed
		end
		local s = math.min(t - b, q.speed / q.slow)
		return q.speed * b + q.speed * s - q.slow * s * s / 2, q.speed - q.slow * s
	end
	local function leverAt(k: number)
		SandKit.shift(lever, api.frame * CFrame.new(L.u, L.y - 0.3, L.v) * CFrame.Angles(0.5 - 1.1 * k, 0, 0))
	end
	-- The view over the driver's shoulder while she's being driven.
	local function look(on: boolean)
		local cam = workspace.CurrentCamera
		local _, root = SandKit.body()
		if on and not held then
			held = { cam = cam.CameraType, fov = cam.FieldOfView }
			cam.CameraType = Enum.CameraType.Scriptable
			local eye = api.frame * CFrame.new(0.4, Rooms.TRAIN.deck + 7.6, -5.2)
			cam.CFrame = CFrame.lookAt(eye.Position, (api.frame * CFrame.new(0, Rooms.TRAIN.deck + 6.2, 9)).Position)
			cam.FieldOfView = 74
			if root then
				root.CFrame = api.frame * CFrame.new(L.u + 0.9, Rooms.TRAIN.deck + 3, L.v - 3.4) * CFrame.Angles(0, math.pi, 0)
				root.Anchored = true
			end
		elseif not on and held then
			cam.CameraType, cam.FieldOfView = held.cam, held.fov
			held = nil
			if root then
				root.Anchored = false
			end
		end
	end
	-- The board over the windscreen: the way to the mark, the train on it, and where she'd stop.
	local function board()
		local p = Instance.new("Part")
		p.Name = "BrakeGauge"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Color = hex("#23282a")
		p.Material = Enum.Material.SmoothPlastic
		p.Size = Vector3.new(11.4, 2.5, 0.2)
		p.CFrame = api.frame * CFrame.new(0, Rooms.TRAIN.roof - 1.9, 8.6)
		p.Parent = api.model
		local g = Instance.new("SurfaceGui")
		g.Name = "Gauge"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.LightInfluence = 0
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		g.Parent = p
		local W, H = 684, 150
		local back = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(W - 12, H - 12), BackgroundColor3 = hex("#1f4a36"), BorderSizePixel = 0, Parent = g }, { Ui.corner(18), Ui.stroke(6, hex("#b18b45")) })
		local words = Ui.text({ Name = "Words", Text = "", TextSize = 34, TextColor3 = hex("#f7efd6"), Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(W - 40, 44), Parent = back })
		local line = Ui.new("Frame", { Name = "Line", Position = UDim2.fromOffset(28, 90), Size = UDim2.fromOffset(W - 68, 16), BackgroundColor3 = hex("#f1e6c8"), BorderSizePixel = 0, ClipsDescendants = false, Parent = back }, { Ui.corner(8) })
		local zone = Ui.new("Frame", { Name = "Stop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 34), BackgroundColor3 = hex("#49d08b"), BorderSizePixel = 0, Parent = line }, { Ui.corner(10), Ui.stroke(4, hex("#f7efd6")) })
		local train = Ui.new("Frame", { Name = "Train", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(58, 30), BackgroundColor3 = hex("#c3cacc"), BorderSizePixel = 0, ZIndex = 3, Parent = line }, { Ui.corner(9), Ui.stroke(3, hex("#23282a")) })
		Ui.new("Frame", { Position = UDim2.fromOffset(0, 17), Size = UDim2.fromOffset(58, 6), BackgroundColor3 = hex("#2f8f5b"), BorderSizePixel = 0, ZIndex = 4, Parent = train })
		for k = 0, 2 do
			Ui.new("Frame", { Position = UDim2.fromOffset(7 + k * 16, 5), Size = UDim2.fromOffset(11, 9), BackgroundColor3 = hex("#ffdf9f"), BorderSizePixel = 0, ZIndex = 4, Parent = train }, { Ui.corner(2) })
		end
		local arrow = Ui.text({ Name = "StopsHere", Text = "▼", TextSize = 34, TextColor3 = hex("#ffd34d"), Stroke = 3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, 0, 0, -8), Size = UDim2.fromOffset(44, 34), ZIndex = 5, Parent = line })
		gauge = { zone = zone, train = train, arrow = arrow, words = words }
	end
	local function show(q: Drive?, went: number, speed: number)
		local over = q == nil
		gauge.zone.Visible, gauge.arrow.Visible = not over, not over and (q :: Drive).at == nil
		gauge.train.Visible = not over
		if q then
			local whole = q.mark + AHEAD
			local function x(s: number): number
				return math.clamp(s / whole, 0, 1)
			end
			gauge.zone.Position = UDim2.fromScale(x(q.mark), 0.5)
			gauge.zone.Size = UDim2.new(2 * Station.STOP_WINDOW / whole, 0, 0, 34)
			gauge.train.Position = UDim2.fromScale(x(went), 0.5)
			gauge.arrow.Position = UDim2.new(x(went + speed * speed / (2 * q.slow)), 0, 0, -8)
		end
	end
	local function ready(words: string)
		drive = nil
		look(false)
		gauge.words.Text = words
		prompt.ActionText, prompt.ObjectText = "Drive", "The Last Train"
		prompt.Enabled = true
		leverAt(0)
		show(nil, 0, 0)
	end
	Traps.cab = {
		dress = function(a: Api)
			api = a
			gone, idle, asked, held = 0, 0, -100, nil
			clock = workspace:GetServerTimeNow()
			sets = passing(api, 8, true)
			-- The dial's hand and the brake's handle.
			hand = Instance.new("Part")
			hand.Name = "DialHand"
			hand.Anchored = true
			hand.CanCollide, hand.CanQuery, hand.CanTouch, hand.CastShadow = false, false, false, false
			hand.Color = hex("#c8402f")
			hand.Material = Enum.Material.SmoothPlastic
			hand.Size = Vector3.new(0.14, 1.1, 0.08)
			hand.Parent = api.model
			lever = SandKit.parts({
				{ n = "BrakeArm", s = "Block", u = 0, y = 1.1, v = 0, w = 0.34, h = 2.4, d = 0.34, c = "#c9ced1", m = "Metal", lod = "near" },
				{ n = "BrakeKnob", s = "Ball", u = 0, y = 2.4, v = 0, w = 0.9, h = 0.9, d = 0.9, c = "#c8402f", m = "SmoothPlastic", lod = "near" },
			}, api.frame, api.model)
			-- The depot's mark: a lit gate over the track with its name.
			local green = { range = 34, brightness = 1.6, colour = "#8dffc0" }
			portal = SandKit.parts({
				{ n = "MarkPost", s = "Block", u = -9, y = 9, v = 0, w = 1, h = 18, d = 1, c = "#2a5743", m = "Metal", lod = "near" },
				{ n = "MarkPost", s = "Block", u = 9, y = 9, v = 0, w = 1, h = 18, d = 1, c = "#2a5743", m = "Metal", lod = "near" },
				{ n = "MarkBoard", s = "Block", u = 0, y = 19, v = 0, w = 19, h = 4, d = 0.8, c = "#1f4a36", m = "SmoothPlastic", lod = "near", text = "ASHGATE DEPOT", font = "Oswald", tc = "#f7efd6", ts = "none", pad = 0.12 },
				{ n = "MarkLamp", s = "Ball", u = -9, y = 15.6, v = -0.7, w = 1.6, h = 1.6, d = 1.6, c = "#8dffc0", m = "Neon", lod = "near", light = green },
				{ n = "MarkLamp", s = "Ball", u = 9, y = 15.6, v = -0.7, w = 1.6, h = 1.6, d = 1.6, c = "#8dffc0", m = "Neon", lod = "near", light = green },
				{ n = "MarkLine", s = "Block", u = 0, y = 0.5, v = 0, w = 22, h = 0.12, d = Station.STOP_WINDOW * 2, c = "#49d08b", m = "Neon", lod = "near", t = 0.45 },
			}, api.frame * CFrame.new(0, -80, 0), api.model)
			board()
			prompt = SandKit.prompt(spot(api, "BrakeSpot", { u = L.u, y = L.y + 1.4, v = L.v }), "Drive", "The Last Train", 14)
			prompt.Triggered:Connect(function()
				if api.busy() then
					return
				end
				local q = drive
				if not q then
					if clock - asked > 1.5 then
						asked = clock
						api.ask("start", "")
					end
				elseif q.at == nil then
					q.at = clock - q.from
					api.ask("brake", q.at)
					prompt.Enabled = false
					gauge.words.Text = "Brake on!"
					SandKit.play("rescue-clunk", 0.8, 0.45)
					SandKit.play("arcade-squeal", 0.55, 0.12)
				end
			end)
			ready("Take the brake")
		end,
		step = function(dt: number, _u: number, _y: number, _v: number, now: number)
			clock = now
			local q = drive
			local speed = IDLE
			if q then
				local t = clock - q.from
				local went
				went, speed = along(q, t)
				gone = went
				show(q, went, speed)
				SandKit.shift(portal, api.frame * CFrame.new(0, if q.mark - went < 226 then 0 else -80, math.min(226, q.mark - went) + 4))
				leverAt(if q.at then ease((t - q.at) / 0.3) else 0)
				if q.at == nil and went > q.mark + 90 then
					-- Never braked at all: straight on through.
					SandKit.toast("Straight past the depot! Round she comes again 🚇")
					idle = gone
					ready("Try again")
				elseif q.at and speed <= 0.01 and not q.said and t > q.at + q.speed / q.slow + 0.5 then
					local r = q.result
					if r == "open" then
						q.said = true
						gauge.words.Text = "Right on the mark!"
						SandKit.sfx("sparkle")
						task.delay(1.4, function()
							if drive == q then
								look(false)
								api.on("depot")
							end
						end)
					elseif r or t > q.at + q.speed / q.slow + 2.5 then
						q.said = true
						local off = math.floor(math.abs(Station.stopsAt(q, q.at)) + 0.5)
						local far = Station.stopsAt(q, q.at) > 0
						gauge.words.Text = if far then "Too late!" else "Too early!"
						SandKit.toast(if far then `{off} studs past it. Brake a little sooner! 🚇` else `{off} studs short. Brake a little later! 🚇`)
						task.delay(1.8, function()
							if drive == q then
								idle = gone
								ready("Try again")
							end
						end)
					end
				end
			else
				idle += IDLE * dt
				gone = idle
				SandKit.shift(portal, api.frame * CFrame.new(0, -80, 0))
			end
			roll(api, sets, gone % (#sets * Rooms.PASS), 98)
			local a = math.rad(-120 + 240 * math.clamp(speed / 90, 0, 1))
			hand.CFrame = api.frame * CFrame.new(D.u, D.y, D.v - 0.12) * CFrame.Angles(0, 0, a) * CFrame.new(0, 0.42, 0)
		end,
		answer = function(action: string, _arg: any, result: string)
			if action == "start" then
				local n = string.split(result, ",")
				local speed, slow, mark = tonumber(n[1]), tonumber(n[2]), tonumber(n[3])
				if speed and slow and mark and not drive then
					drive = { speed = speed, slow = slow, mark = mark, from = clock, at = nil, result = nil, said = false }
					look(true)
					gauge.words.Text = "Brake when the arrow is on green"
					prompt.ActionText, prompt.ObjectText = "Brake!", "One pull"
				end
			elseif action == "brake" and drive then
				drive.result = result
			end
		end,
		clear = function()
			look(false)
			drive = nil
			table.clear(sets)
		end,
	}
end

-- ---- 5. The depot ------------------------------------------------------------------------------------

do
	local api: Api
	local folk: any = nil
	local said = 0
	local bubble: { gui: BillboardGui, box: Frame, words: TextLabel }
	local spin = 0
	local prompt: ProximityPrompt
	local SAYS = {
		"You did it. You brought her home.",
		"Granddad drove her in 1978. They wanted her for scrap, so he hid her down here.",
		"He never got to finish that last ride. You just did it for him.",
		"See the car on the wagon? That was his. Now it's yours.",
	}
	Traps.SAYS = SAYS
	Traps.LAST_WORD = 3 -- seconds his last line has to itself

	-- What he says, over his head.
	local function makeBubble(head: BasePart)
		local g = Instance.new("BillboardGui")
		g.Name = "LeroySays"
		g.Size = UDim2.fromOffset(330, 118)
		g.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
		g.SizeOffset = Vector2.new(0, 0.5)
		g.LightInfluence = 0
		g.MaxDistance = 60
		g.AlwaysOnTop = true
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		g.Adornee = head
		g.Enabled = false
		local box = Ui.new("Frame", { Name = "Bubble", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(322, 96), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 2, Parent = g }, { Ui.corner(20) })
		Ui.new("Frame", { Name = "Tail", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(20, 20), Rotation = 45, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 1, Parent = box })
		local words = Ui.text({ Name = "Words", Text = "", Body = true, Weight = "heavy", TextSize = 20, TextColor3 = hex("#26323a"), TextWrapped = true, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 1, -16), ZIndex = 3, Parent = box })
		g.Parent = api.model
		bubble = { gui = g, box = box, words = words }
	end
	local function say(n: number)
		said = n
		bubble.words.Text = SAYS[n]
		bubble.gui.Enabled = true
		SandKit.sfx("click")
		if n >= #SAYS then
			prompt.Enabled = false
			-- (It counts now; the prize card waits for the line to be read: Popups/SecretPrize.)
			local player = Players.LocalPlayer
			player:SetAttribute("LeroyTalking", true)
			task.delay(Traps.LAST_WORD, function()
				player:SetAttribute("LeroyTalking", nil)
			end)
			api.ask("leroy", "")
			task.delay(9, function()
				if bubble.gui.Parent then
					bubble.gui.Enabled = false
					prompt.ActionText = "Talk"
					prompt.Enabled = true
					said = 0
				end
			end)
		else
			prompt.ActionText = "Go on"
		end
	end
	Traps.depot = {
		dress = function(a: Api)
			api = a
			said = 0
			local Quests = require(Shared:WaitForChild("SideQuests")) :: any
			local S = Rooms.LEROY
			local looks = table.clone(Quests.LOOKS.busker)
			looks.pose = "hold"
			local f = QuestFolk.build("busker", looks, api.frame * CFrame.new(S.u, S.y + 0.1, S.v) * CFrame.Angles(0, S.yaw + math.pi, 0), api.model)
			QuestFolk.setHold(f, "guitar")
			folk = f
			SandKit.nameTag(api.model, f.head, "Leroy")
			makeBubble(f.head)
			prompt = SandKit.prompt(spot(api, "LeroySpot", { u = S.u, y = 4, v = S.v - 1 }), "Talk", "Leroy", 12)
			prompt.Triggered:Connect(function()
				say(math.min(said + 1, #SAYS))
			end)
			-- The Express Zero on the last wagon.
			task.spawn(function()
				local ok, err = pcall(function()
					local Kit = require(script.Parent.ArcadeKit) :: any
					local m = Kit.car({ model = "expresszero", color = "#b0b7bd" }, 2.4, 1.15, api.model)
					local n = 0
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							n += 1
							d.Anchored, d.CanCollide = true, false
						end
					end
					if n < 3 then
						-- (Its model isn't in yet: nothing, rather than a plain box.)
						m:Destroy()
						return
					end
					local W = Rooms.WAGON
					m:PivotTo(api.frame * CFrame.new(W.u, W.y + 0.05, W.v))
				end)
				if not ok then
					warn("Station 13: the car:", err)
				end
			end)
		end,
		step = function(dt: number, u: number, y: number, v: number)
			spin += dt
			if folk then
				QuestFolk.update(folk, spin, (api.frame * CFrame.new(u, y + 1.5, v)).Position)
			end
		end,
		answer = function(action: string, _arg: any, result: string)
			if action == "leroy" and result == "open" then
				api.done = #Station.ROOMS
			end
		end,
		clear = function()
			folk = nil
		end,
	}
end

return Traps

--!strict
-- The Cartopia Raceway on the server (shared/Raceway has the layout; client/Raceway draws it):
--   - builds what the server must drive or write: the start gantry and its lights (the Grand
--     Prix's, lit by server/HubEvents), the Best Lap board on the grandstand's big screen, the
--     timing tower's lap record and the podium's three names;
--   - times free laps: anyone driving round gets a lap time each time they cross the line, after
--     passing every checkpoint in order. The best lap of all time is kept per player (an
--     OrderedDataStore "RacewayLap_v1", ms, lowest first; names in "TrialNames_v1"). Score only:
--     no money, gems or XP;
--   - takes players there: the Hub's RACEWAY gate (drive through it), the Race menu's and the
--     Warp menu's travel buttons, and the Grand Prix's GO (a free slot on the grid).
--
-- Remote (in ReplicatedStorage.Cartopia):
--   Raceway  RemoteEvent  server -> client: (event) with event.op one of
--              "start" { at }                       the line crossed: a lap's clock is running
--              "lap"   { ms, best, pb, place, rows } a lap done (rows: the board's top, { name, ms, place, me })
--              "off"   {}                           left the track or the car: no lap running
--              "arrive" { grid }                    just put at the raceway (on the grid or in the pits)
--            client -> server: ("travel")  go to the pit lane
--                              ("leave")   LEAVE RACE on free laps (client/RaceLock): no lap timing
--                                          till they leave the track or the car
-- The pure part (Laps) runs in the tests.

local Shared = if (getfenv(1) :: any).game then (game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local R = (if Shared then require(Shared:WaitForChild("Raceway")) else (require :: any)("../shared/Raceway")) :: any
local TrialRoutes = (if Shared then require(Shared:WaitForChild("TrialRoutes")) else (require :: any)("../shared/TrialRoutes")) :: any

local Raceway = {}

Raceway.TOP = 8 -- rows on the Best Lap board
Raceway.AWAY = 160 -- studs off the lap's middle (or out of the car): no lap running
Raceway.JUMP = 400 -- studs in one tick: a warp, not driving
local FRESH = 60

-- ---------------------------------------------------------------------------------------------
-- Free laps (pure)

export type Laps = {
	track: any, -- the lap's layout: shared/Raceway, or another track with the same functions
	points: { any }, -- one lap's checkpoints; the last is the line
	min: number, -- the quickest real lap (s)
	players: { [number]: { x: number, z: number, at: number, next: number, lapAt: number? } },
	after: { [number]: boolean }, -- who raced here and hasn't left the track since: no lap clock
}

-- track: the lap's layout (shared/Raceway by default; the Hub Circuit's laps use shared/HubCircuit):
-- checkpoints(1), minLap(), nearest(x, z), RADIUS, and toLocal(wx, wz) if its layout isn't in
-- world coordinates.
function Raceway.laps(track: any?): Laps
	local T = track or R
	return { track = T, points = T.checkpoints(1), min = T.minLap(), players = {}, after = {} }
end

-- One look at a player's car. busy: in a Grand Prix or a time trial (no lap timing then).
-- Returns the events for them (a "lap" here carries only ms; Raceway.record adds the rest).
function Raceway.tick(self: Laps, userId: number, wx: number, wz: number, driving: boolean, busy: boolean, now: number): { any }
	local out: { any } = {}
	-- (The Raceway's lap is in track space: shared/Raceway.)
	local T = self.track or R
	local x, z = wx, wz
	if T.toLocal then
		x, z = T.toLocal(wx, wz)
	end
	local p = self.players[userId]
	local d = T.nearest(x, z)
	-- After a race here the car rolls on over the line: the lap clock doesn't start then, as if the
	-- race were still on (Kegan, 2026-12-28), till they've driven off, got out or come back in.
	if not driving or d > Raceway.AWAY then
		self.after[userId] = nil
	elseif busy then
		self.after[userId] = true
	end
	if not driving or busy or d > Raceway.AWAY or self.after[userId] then
		if p then
			self.players[userId] = nil
			if p.lapAt then
				table.insert(out, { op = "off" })
			end
		end
		return out
	end
	if not p then
		self.players[userId] = { x = x, z = z, at = now, next = 1, lapAt = nil }
		return out
	end
	local px, pz, pt = p.x, p.z, p.at
	p.x, p.z, p.at = x, z, now
	if (x - px) ^ 2 + (z - pz) ^ 2 > Raceway.JUMP ^ 2 then
		-- A warp: start over at the next crossing.
		if p.lapAt then
			table.insert(out, { op = "off" })
		end
		p.lapAt, p.next = nil, 1
		return out
	end
	local n = #self.points
	local line = self.points[n]
	-- Over the line this tick, heading the right way (behind it before, on or past it now), and
	-- across the track, not round its end.
	local before = (px - line.x) * line.dx + (pz - line.z) * line.dz
	local after = (x - line.x) * line.dx + (z - line.z) * line.dz
	if before < 0 and after >= 0 then
		local f = before / (before - after)
		local cx, cz = px + (x - px) * f, pz + (z - pz) * f
		if (cx - line.x) ^ 2 + (cz - line.z) ^ 2 <= T.RADIUS * T.RADIUS then
			local t = pt + (now - pt) * f
			if p.lapAt and p.next == n then
				local ms = (t - p.lapAt) * 1000
				if ms / 1000 >= self.min then
					table.insert(out, { op = "lap", ms = ms })
				end
			end
			p.lapAt, p.next = t, 1
			table.insert(out, { op = "start", at = t })
			return out
		end
	end
	-- The next checkpoint (more than one only if they're close together).
	while p.next < n do
		local c = self.points[p.next]
		if not TrialRoutes.passed(px, pz, x, z, c.x, c.z, T.RADIUS) then
			break
		end
		p.next += 1
	end
	return out
end

function Raceway.leave(self: Laps, userId: number)
	self.players[userId] = nil
	self.after[userId] = nil
end

-- A free grid slot for a car coming to the Grand Prix: the first slot with no car within 8 studs
-- of it (taken: where the other cars are). nil when all twelve are full.
function Raceway.freeSlot(taken: { Vector3 }): any?
	for _, g in R.WORLD_GRID do
		local free = true
		for _, p in taken do
			if (p.X - g.x) ^ 2 + (p.Z - g.z) ^ 2 < 8 * 8 then
				free = false
				break
			end
		end
		if free then
			return g
		end
	end
	return nil
end

-- A free spot in the pit lane (R.ARRIVE) for a car arriving any time.
function Raceway.freeArrive(taken: { Vector3 }): any
	for _, g in R.WORLD_ARRIVE do
		local free = true
		for _, p in taken do
			if (p.X - g.x) ^ 2 + (p.Z - g.z) ^ 2 < 14 * 14 then
				free = false
				break
			end
		end
		if free then
			return g
		end
	end
	return R.WORLD_ARRIVE[1]
end

-- ---------------------------------------------------------------------------------------------
-- In Roblox: the parts the server keeps

-- (Colours made on first use: the tests load this file without Roblox's types.)
local INK: Color3, WHITE: Color3, RED: Color3
local function colours()
	if not INK then
		INK, WHITE, RED = Color3.fromHex("#14213d"), Color3.fromHex("#f5f5f0"), Color3.fromHex("#e0262f")
	end
end

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3, align: Enum.TextXAlignment?, name: string?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name or "Text"
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.LuckiestGuy
	l.TextColor3 = color
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	local SignText = require(Shared:WaitForChild("SignText")) :: any
	SignText.mark(l, "LuckiestGuy")
	l.Parent = parent
	return l
end

local function surface(p: BasePart, face: Enum.NormalId, ppu: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu
	g.LightInfluence = 0
	g.MaxDistance = 1200
	g.Parent = p
	return g
end

-- Builds the gantry, the board and the podium's names into world.Raceway. Returns the folder.
function Raceway.build(world: Instance): Instance
	colours()
	local folder = Instance.new("Model")
	folder.Name = "Raceway"
	local TOP = R.TOP
	-- The start gantry over the line, from the pit wall to past the left edge line: two steel
	-- towers, a beam with the raceway's name, and five pairs of start lights on each face
	-- (Light1..5 face the grid, LightB1..5 the other way). server/HubEvents lights them.
	local g = Instance.new("Model")
	g.Name = "Gantry"
	local z = R.START.z
	local xR = (R.PIT.laneX1 + R.PIT.x1) / 2 -- on the pit wall
	local xL = R.START.x + R.EDGE + 5
	local H = 26
	for _, x in { xR, xL } do
		newPart(g, "Tower", Vector3.new(3.8, H + 6, 3.8), CFrame.new(x, TOP + (H + 6) / 2, z), Color3.fromHex("#4b555f"), Enum.Material.Metal, true)
		newPart(g, "Cap", Vector3.new(4.4, 1, 4.4), CFrame.new(x, TOP + H + 6.5, z), RED)
	end
	local span = xL - xR
	local mid = (xL + xR) / 2
	local beam = newPart(g, "Beam", Vector3.new(span + 4, 7, 3), CFrame.new(mid, TOP + H, z), RED)
	-- Words: the grid side (-z) reads the raceway's name, the far side FINISH.
	local front = surface(beam, Enum.NormalId.Front, 14)
	label(front, "CARTOPIA RACEWAY", UDim2.fromScale(0.02, 0.08), UDim2.fromScale(0.96, 0.84), WHITE)
	local back = surface(beam, Enum.NormalId.Back, 14)
	label(back, "🏁 FINISH 🏁", UDim2.fromScale(0.02, 0.08), UDim2.fromScale(0.96, 0.84), WHITE)
	-- (Unturned, its Front face looks down -z: the grid's side.)
	newPart(g, "LightBar", Vector3.new(30, 5, 3.4), CFrame.new(mid, TOP + H - 6, z), INK, Enum.Material.Metal)
	for i = 1, 5 do
		for _, side in { -1, 1 } do
			local name = if side < 0 then `Light{i}` else `LightB{i}`
			for row = 0, 1 do
				local l = newPart(g, name, Vector3.new(3.6, 3.6, 0.6), CFrame.new(mid + (i - 3) * 5.6, TOP + H - 6 + (row - 0.5) * 2.2 + 0.0, z + side * 1.9), Color3.fromHex("#3a0d12"), Enum.Material.Neon)
				l.Shape = Enum.PartType.Cylinder
				l.Size = Vector3.new(0.6, 2, 2)
				l.CFrame = CFrame.new(mid + (i - 3) * 5.6, TOP + H - 6 + (row - 0.5) * 2.4, z + side * 1.9) * CFrame.Angles(0, math.pi / 2, 0)
			end
		end
	end
	-- The lap record on a board up the left tower, facing the grid.
	local rec = newPart(g, "Record", Vector3.new(14, 6, 0.6), CFrame.new(xL + 9, TOP + 16, z), INK)
	newPart(g, "RecordArm", Vector3.new(7, 0.6, 0.4), CFrame.new(xL + 4.5, TOP + 16, z), Color3.fromHex("#4b555f"), Enum.Material.Metal)
	-- (On both faces: from past the line its back was a blank dark board.)
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local rg = surface(rec, side, 20)
		label(rg, "LAP RECORD", UDim2.fromScale(0.04, 0.04), UDim2.fromScale(0.92, 0.36), Color3.fromHex("#ffd23f"))
		label(rg, "SET IT!", UDim2.fromScale(0.04, 0.44), UDim2.fromScale(0.92, 0.52), WHITE, nil, "Value")
	end
	g.Parent = folder

	-- The Best Lap board: the grandstand's big screen (client/Raceway draws its legs), facing the
	-- track (-x).
	local GS = R.GRANDSTAND
	local sx = GS.x0 + 8 * 5 + 3
	local sz = (GS.z0 + GS.z1) / 2
	local sy = TOP + (4 + 8 * 2.6 + 16) + 18 + 9
	local screen = newPart(folder, "BestLaps", Vector3.new(50, 20, 1.6), CFrame.lookAt(Vector3.new(sx, sy, sz), Vector3.new(sx - 1, sy, sz)), INK, Enum.Material.SmoothPlastic, true)
	newPart(folder, "BestLapsFrame", Vector3.new(52, 22, 1.2), CFrame.lookAt(Vector3.new(sx + 0.3, sy, sz), Vector3.new(sx - 1, sy, sz)), RED)
	local bg = surface(screen, Enum.NormalId.Front, 12)
	bg.MaxDistance = 1500
	label(bg, "🏁 BEST LAPS", UDim2.fromScale(0.04, 0.03), UDim2.fromScale(0.92, 0.18), Color3.fromHex("#ffd23f"))
	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromScale(0.05, 0.24)
	rows.Size = UDim2.fromScale(0.9, 0.74)
	rows.Parent = bg
	for i = 1, Raceway.TOP do
		local y = (i - 1) / Raceway.TOP
		label(rows, "", UDim2.fromScale(0, y), UDim2.fromScale(0.7, 1 / Raceway.TOP * 0.9), WHITE, Enum.TextXAlignment.Left, `Name{i}`)
		label(rows, "", UDim2.fromScale(0.7, y), UDim2.fromScale(0.3, 1 / Raceway.TOP * 0.9), WHITE, Enum.TextXAlignment.Right, `Time{i}`)
	end
	label(rows, "No laps yet: be the first!", UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.2), Color3.fromHex("#c6d7ee"), nil, "Empty")

	-- The podium's names (client/Raceway draws the podium: facing +x, 2 / 1 / 3 along z), over
	-- the heads of whoever stands on each step, so a name never covers its driver.
	local P = R.PODIUM
	for k, st in { { 2, -14, 8 }, { 1, 0, 12 }, { 3, 14, 5 } } do
		local at = Vector3.new(P.x + 0.5, TOP + 1 + st[3] + 8, P.z + st[2])
		local plate = newPart(folder, `Podium{st[1]}`, Vector3.new(13, 3, 0.3), CFrame.lookAt(at, at + Vector3.new(1, 0, 0)), INK)
		plate.Transparency = 0
		local pg = surface(plate, Enum.NormalId.Front, 20)
		label(pg, "", UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.94, 0.84), if st[1] == 1 then Color3.fromHex("#ffd23f") else WHITE, nil, "Name")
		local _ = k
	end
	-- Built in track space; into the city (shared/Raceway.PLACE).
	local P = R.PLACE
	local place = CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = place * d.CFrame
		end
	end
	folder.Parent = world
	return folder
end

-- Writes the board's rows ({ name, ms }, fastest first).
function Raceway.showBoard(folder: Instance, rows: { any })
	local screen = folder:FindFirstChild("BestLaps")
	local g = screen and screen:FindFirstChildOfClass("SurfaceGui")
	local list = g and g:FindFirstChild("Rows")
	if not list then
		return
	end
	for i = 1, Raceway.TOP do
		local r = rows[i]
		local n = list:FindFirstChild(`Name{i}`) :: TextLabel?
		local t = list:FindFirstChild(`Time{i}`) :: TextLabel?
		if n and t then
			n.Text = if r then `{i}. {r.name}` else ""
			t.Text = if r then TrialRoutes.format(r.ms) else ""
		end
	end
	local empty = list:FindFirstChild("Empty") :: TextLabel?
	if empty then
		empty.Visible = rows[1] == nil
	end
	local rec = folder:FindFirstChild("Gantry") and (folder :: any).Gantry:FindFirstChild("Record")
	for _, rg in if rec then rec:GetChildren() else {} do
		local v = rg:FindFirstChild("Value") :: TextLabel?
		if v then
			v.Text = if rows[1] then `{TrialRoutes.format(rows[1].ms)} {string.upper(rows[1].name)}` else "SET IT!"
		end
	end
end

-- Writes the last Grand Prix's top three over the podium.
function Raceway.showPodium(folder: Instance, names: { string })
	for i = 1, 3 do
		local plate = folder:FindFirstChild(`Podium{i}`)
		local g = plate and plate:FindFirstChildOfClass("SurfaceGui")
		local l = g and g:FindFirstChild("Name") :: TextLabel?
		if l then
			l.Text = names[i] or ""
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- In Roblox: running it

-- A track's Best Lap board and the players' best laps (all time, ms, lowest first) in the
-- OrderedDataStore storeName (names in "TrialNames_v1"). folder holds the board (BestLaps,
-- Gantry.Record: Raceway.showBoard). Returns record(player, ms) (a lap done: kept if it's their
-- best, the board updated, the player told over remote) and board(now) (the top rows, cached).
function Raceway.lapBoard(folder: Instance, storeName: string, remote: RemoteEvent): ((player: Player, ms: number) -> (), (now: number) -> { any })
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
	local best: { [number]: number } = {} -- all-time bests read or set this session
	local names: { [number]: string } = {}
	local cache: { at: number, rows: { any } }? = nil

	local function ordered(): any
		return DataStoreService:GetOrderedDataStore(storeName)
	end
	local function board(now: number): { any }
		if cache and now - cache.at < FRESH then
			return cache.rows
		end
		local rows = {}
		local ok, page = pcall(function()
			return ordered():GetSortedAsync(true, Raceway.TOP):GetCurrentPage()
		end)
		if ok and page then
			for i, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" and e.value > 0 then
					local name = names[id]
					if not name then
						local ok2, got = pcall(function()
							return DataStoreService:GetDataStore("TrialNames_v1"):GetAsync(tostring(id))
						end)
						name = if ok2 and type(got) == "string" then got else "Driver"
						names[id] = name
					end
					table.insert(rows, { id = id, name = name, ms = e.value, place = i })
				end
			end
		end
		cache = { at = now, rows = rows }
		return rows
	end
	local function pbOf(userId: number): number?
		if best[userId] then
			return best[userId]
		end
		local ok, got = pcall(function()
			return ordered():GetAsync(tostring(userId))
		end)
		if ok and type(got) == "number" and got > 0 then
			best[userId] = got
			return got
		end
		return nil
	end
	-- A lap done: keep it if it's their best, update the board, tell them.
	local function record(player: Player, ms: number)
		local id = player.UserId
		local prev = pbOf(id)
		local pb = prev == nil or ms < prev
		if pb then
			best[id] = ms
			names[id] = player.DisplayName
			pcall(function()
				ordered():UpdateAsync(tostring(id), function(old: any): number?
					if type(old) == "number" and old > 0 and old <= ms then
						return nil
					end
					return math.floor(ms + 0.5)
				end)
			end)
			pcall(function()
				DataStoreService:GetDataStore("TrialNames_v1"):SetAsync(tostring(id), player.DisplayName)
			end)
			if cache then
				local rows = table.clone(cache.rows)
				for i = #rows, 1, -1 do
					if rows[i].id == id then
						table.remove(rows, i)
					end
				end
				table.insert(rows, { id = id, name = player.DisplayName, ms = ms, place = 0 })
				table.sort(rows, function(a, b)
					return a.ms < b.ms
				end)
				while #rows > Raceway.TOP do
					table.remove(rows)
				end
				for i, r in rows do
					r.place = i
				end
				cache = { at = cache.at, rows = rows }
			end
		end
		local rows = board(os.clock())
		local view, place = {}, nil
		for _, r in rows do
			table.insert(view, { name = r.name, ms = r.ms, place = r.place, me = r.id == id })
			if r.id == id then
				place = r.place
			end
		end
		Raceway.showBoard(folder, rows)
		if player.Parent then
			remote:FireClient(player, { op = "lap", ms = ms, best = if pb then ms else prev, pb = pb, first = prev == nil, place = place, rows = view })
		end
	end
	return record, board
end

type Placer = (player: Player, cf: CFrame) -> boolean

-- place(player, cf): puts the player in their car at cf (init.server). busy(userId): in a time
-- trial or the Grand Prix. Returns the module's live bits for server/HubEvents.
function Raceway.start(remotes: Instance, world: Instance, place: Placer, busy: (userId: number) -> boolean)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Ev = require(Shared:WaitForChild("HubEvents")) :: any

	local folder = world:FindFirstChild("Raceway") or Raceway.build(world)
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Raceway"
	remote.Parent = remotes

	local laps = Raceway.laps()
	local record, board = Raceway.lapBoard(folder, "RacewayLap_v1", remote)

	-- Where every car is (for free slots).
	local function cars(except: Player?): { Vector3 }
		local out = {}
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and p ~= except then
				table.insert(out, root.Position)
			end
		end
		return out
	end
	local lastWarp: { [number]: number } = {}
	-- Who pressed LEAVE RACE on free laps and is still on the track in their car.
	local resting: { [number]: boolean } = {}
	local function arrive(player: Player, spot: any, grid: boolean): boolean
		local t = os.clock()
		if lastWarp[player.UserId] and t - lastWarp[player.UserId] < 3 then
			return false
		end
		lastWarp[player.UserId] = t
		local at = Vector3.new(spot.x, R.FLOOR_Y, spot.z)
		local ok = place(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz)))
		if ok then
			resting[player.UserId] = nil
			Raceway.leave(laps, player.UserId)
			remote:FireClient(player, { op = "arrive", grid = grid })
		end
		return ok
	end
	local api = {}
	-- To the pit lane (any time).
	function api.travel(player: Player): boolean
		return arrive(player, Raceway.freeArrive(cars(player)), false)
	end
	-- To a free grid slot (the Grand Prix's GO); the pit lane when it's full.
	function api.grid(player: Player): boolean
		local slot = Raceway.freeSlot(cars(player))
		if not slot then
			return api.travel(player)
		end
		return arrive(player, slot, true)
	end
	api.folder = folder

	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "travel" then
			api.travel(player)
		elseif op == "leave" then
			resting[player.UserId] = true
			Raceway.leave(laps, player.UserId)
			remote:FireClient(player, { op = "off" })
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		Raceway.leave(laps, player.UserId)
		lastWarp[player.UserId] = nil
		resting[player.UserId] = nil
	end)

	-- The board, every minute.
	task.spawn(function()
		while true do
			local ok, rows = pcall(board, os.clock())
			if ok then
				Raceway.showBoard(folder, rows)
			end
			task.wait(FRESH)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local driving = player:GetAttribute("Driving") == true
			if not root then
				Raceway.leave(laps, player.UserId)
				continue
			end
			local p = root.Position
			-- The Hub's gate: driving through it goes to the raceway (its grid while the Grand
			-- Prix is on).
			if driving and Ev.inGate(p.X, p.Z) and math.abs(p.Y) < 60 then
				local s = Ev.state(now)
				if s.id == "race" and s.phase == "live" then
					api.grid(player)
				else
					api.travel(player)
				end
				continue
			end
			if resting[player.UserId] and (not driving or R.nearest(p.X, p.Z) > Raceway.AWAY) then
				resting[player.UserId] = nil
			end
			local events = Raceway.tick(laps, player.UserId, p.X, p.Z, driving, busy(player.UserId) or resting[player.UserId] == true, now)
			for _, e in events do
				if e.op == "lap" then
					task.spawn(record, player, e.ms)
				else
					remote:FireClient(player, e)
				end
			end
		end
	end)
	return api
end

return Raceway

--!strict
-- The Cartopia Dragway's surroundings on this screen (shared/Dragway lays it out; server/World
-- builds the strip, the grandstand and the buildings), so looking round from the strip shows a
-- busy venue in woods rather than an empty snowfield (Kegan, 2026-12-23: "take up the user's FOV
-- ... no crappy assets"):
--
--   - its woods (the towns' own pine and oak, client/TownTrees): three rows round the cell's edges,
--     the back row tallest, clumps on the open land and oaks in the fan zone's bed, built within
--     TREES of the camera (only their biggest pieces past LITE);
--   - the crowd on the grandstand's benches: the Raceway's fans (client/Raceway.folk), in runs of
--     up to 12 seats. Within FOLK of the camera the game's own townspeople, seated, some clapping;
--     out to PLAIN a few plain parts each; nothing past that (as at the Hub Circuit);
--   - fans' cars in the car park (the game's own everyday cars, client/Raceway.parkPool), within
--     PARK of the camera;
--   - the fan zone's people (the same townspeople): queues at the food trucks, shoppers at the
--     merch tents, diners on the picnic benches, a few strolling, within FAN of the camera;
--   - each pit's race car under its canopy in the team's colours, four of the crew round it (as at
--     the Hub Circuit's garages), within PIT of the camera;
--   - the race teams' transporters at the back of each paddock pit: the Raceway's detailed trucks
--     (client/Raceway.transporter), more of each truck the nearer it is (MID, NEAR, FINE).
--
-- A little is built each frame (BUDGET), nearest first, so driving past never stalls a frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dragway = require(Shared:WaitForChild("Dragway")) :: any
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any
local RoadClear = require(Shared:WaitForChild("RoadClear")) :: any
local Signposts = require(Shared:WaitForChild("Signposts")) :: any
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local DragwayLife = {}

local TREES, TREES_PHONE = 900, 560
local LITE, LITE_PHONE = 320, 200
local FOLK, FOLK_PHONE = 150, 90
local FOLK_RUNS, FOLK_RUNS_PHONE = 10, 4 -- runs of townspeople at most (the nearest)
local PLAIN, PLAIN_PHONE = 600, 360
local FILL, FILL_PHONE = 0.7, 0.5 -- seats taken
local PARK, PARK_PHONE = 420, 240 -- the parked cars' reach
local PARKED = 0.48 -- bays taken
local MID, MID_PHONE = 900, 560 -- a transporter's body
local NEAR, NEAR_PHONE = 240, 140 -- its rims, cab, awning and guests
local FINE, FINE_PHONE = 80, 0 -- its handles, lug nuts, glasses
local FAN, FAN_PHONE = 260, 150
local PIT, PIT_PHONE = 260, 150 -- a pit's car and crew
-- The teams' cars under their canopies (in Dragway.TEAMS order: the muscle cars drag racers run).
DragwayLife.PIT_CARS = { "charger", "stallion", "rattler", "bandit", "charger", "stallion", "rattler", "bandit", "stallion", "charger" } -- the fan zone's people
local BUDGET = 0.0025 -- seconds a frame on building
local EVERY = 0.4 -- seconds between looks at what's wanted
local OUT = 1.12 -- built things go past this times their reach
local CAR_SCALE = 0.8 -- the size cars are parked at (server/Drive.SCALE)
local SEASON = Catalog.SEASON

type Run = { x: number, z: number, fans: { any }, plain: Model?, folk: Model? }
type Tree = { x: number, z: number, y: number, kind: string, scale: number }

-- Whether a tree reaching r at (x, z) keeps off the meadow's paths, its hill/pond/fire spots and
-- the things along the paths (client/MeadowProps), the roads and the crossroads signs.
local function meadowClear(x: number, z: number, r: number): boolean
	if RoadClear.blocked(x, z, r + 4) or Signposts.nearSmall(x, z, r + 6) then
		return false
	end
	if MeadowLand.pathDistance(x, z, 60) < MeadowLand.PATH_HALF + r + 3 then
		return false
	end
	for _, s in MeadowLand.spotsNear(x, z) do
		local keep = if s.kind == "hill" then MeadowLand.HILL.RUN + 20 elseif s.kind == "pond" then MeadowLand.POND_R + 24 else MeadowLand.FIRE_R + 24
		if (x - s.x) ^ 2 + (z - s.z) ^ 2 < (keep + r) ^ 2 then
			return false
		end
	end
	local C = MeadowLand.CELL
	local ix, iz = math.floor(x / C), math.floor(z / C)
	for dx = -1, 1 do
		for dz = -1, 1 do
			for _, p in MeadowLand.cell(ix + dx, iz + dz, SEASON) do
				if (x - p.x) ^ 2 + (z - p.z) ^ 2 < (r + 8 + (p.len or 0) / 2) ^ 2 then
					return false
				end
			end
		end
	end
	return true
end

DragwayLife.meadowClear = meadowClear -- (the Hub zones' trees keep off the same things: client/HubCrowds)

-- The trees to plant: shared/Dragway's, those on open meadow checked against what's there and
-- stood on its ground.
local function treeList(): { Tree }
	local out: { Tree } = {}
	for _, t in Dragway.trees() do
		local r = TownTrees.REACH * t[4]
		local y = t[5]
		if not y then
			if not meadowClear(t[1], t[2], r) then
				continue
			end
			y = MeadowLand.MEADOW_TOP + MeadowLand.groundTop(t[1], t[2], SEASON) - 0.3
		end
		table.insert(out, { x = t[1], z = t[2], y = y :: number, kind = t[3], scale = t[4] })
	end
	return out
end

-- The crowd's runs: every seat, some empty, in runs of up to 12 along a row.
local function plan(folk: any, fill: number): { Run }
	local runs: { Run } = {}
	local rng = Random.new(7301)
	local cur: { any } = {}
	local lastRow = -1
	local lastS: Vector3? = nil
	local function flush()
		if #cur > 0 then
			local mid = cur[(#cur + 1) // 2].cf.Position
			table.insert(runs, { x = mid.X, z = mid.Z, fans = cur })
		end
		cur = {}
	end
	for _, s in Dragway.seats() do
		local at = Vector3.new(s[1], Dragway.TOP + s[2], s[3])
		-- (A new run at each row and across each aisle.)
		if s[6] ~= lastRow or (lastS and (at - lastS).Magnitude > 4) then
			flush()
			lastRow = s[6]
		end
		lastS = at
		if rng:NextNumber() < fill then
			local cf = CFrame.lookAt(at, at + Vector3.new(s[4], 0, s[5]))
			table.insert(cur, folk.personOf(rng, cf))
			if #cur >= 12 then
				flush()
			end
		end
	end
	flush()
	return runs
end

-- A run's townspeople, seated (some clapping).
local function folkSpecs(r: Run, ri: number): { any }
	local specs = {}
	for k, p in r.fans do
		table.insert(specs, { p = p, kind = if (k + ri) % 3 == 0 then "sitclap" else "sit", dressed = true })
	end
	return specs
end

-- The bays with a car in them, and which car: { x, z, yaw, def, colour }.
local function parkPlan(pool: { any }): { { any } }
	local out = {}
	if #pool == 0 then
		return out
	end
	local rng = Random.new(5209)
	for _, b in Dragway.parkBays() do
		if rng:NextNumber() < PARKED then
			local def = pool[rng:NextInteger(1, #pool)]
			table.insert(out, { b[1], b[2], b[3] + rng:NextNumber(-0.05, 0.05), def, def.colors[rng:NextInteger(1, #def.colors)] })
		end
	end
	return out
end

local function noTouch(m: Instance, collide: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = collide
			d.CanQuery = collide
			d.CastShadow = false
		end
	end
end

-- A fan's car in its bay, or nil while its meshes are on their way.
local function buildCar(c: { any }): Model?
	local def = c[4]
	if not Builder.previewMeshes and not Builder.complete(def.id) then
		return nil
	end
	local cm = Builder.build(def.id)
	if not cm then
		return nil
	end
	if Builder.boxed(cm) then
		cm:Destroy()
		return nil
	end
	Paint.apply(cm, Paint.jobOf({ color = c[5] }))
	if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
		cm:ScaleTo(CAR_SCALE)
	end
	-- Solid, as the city's kerbside cars are: hit, it's shoved and stays (client/Crashes).
	noTouch(cm, true)
	cm:PivotTo(CFrame.new(c[1], Dragway.TOP, c[2]) * CFrame.Angles(0, c[3], 0))
	cm:SetAttribute("Parked", true)
	return cm
end

-- Pit i's race car (its team's colours) and crew, or nil while the car's meshes are on their way.
local function buildPit(folk: any, t: any, i: number): Model?
	local id = DragwayLife.PIT_CARS[i]
	if not Builder.previewMeshes and not Builder.complete(id) then
		return nil
	end
	local cm = Builder.build(id)
	if not cm then
		return nil
	end
	if Builder.boxed(cm) then
		cm:Destroy()
		return nil
	end
	local team = t.team
	local col, col2 = Color3.fromHex(team[2]), Color3.fromHex(team[3])
	Paint.apply(cm, { color = team[2], finish = "gloss", stripe = false })
	if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
		cm:ScaleTo(CAR_SCALE)
	end
	-- Under the canopy's middle, nose to the paddock's lane (the game's cars face +Z).
	local mid = (Dragway.CANOPY[1] + Dragway.CANOPY[2]) / 2
	local D = Dragway.PADDOCK
	local x, z = Dragway.toWorld((D.u0 + D.u1) / 2 + t.row * mid, t.s)
	local car = CFrame.new(x, Dragway.TOP, z) * CFrame.Angles(0, if t.row > 0 then math.pi / 2 else -math.pi / 2, 0)
	cm:PivotTo(car)
	noTouch(cm, true)
	local m = Instance.new("Model")
	m.Name = `Pit{i}`
	cm.Parent = m
	local rng = Random.new(5100 + i)
	local specs = {}
	local function crew(lx: number, lz: number, fx: number, fz: number, kind: string)
		local at = car * CFrame.new(lx, 0, lz)
		local look = car:VectorToWorldSpace(Vector3.new(fx, 0, fz))
		local p = folk.personOf(rng, CFrame.lookAt(at.Position, at.Position + look), col)
		p.pants = col2:Lerp(col, 0.35)
		p.cap = col2
		p.flag = nil
		table.insert(specs, { p = p, kind = kind, dressed = true })
	end
	crew(-5.2, 4, 1, 0, "crouch")
	crew(5.2, 4, -1, 0, "crouch")
	crew(-6.5, -6, 0.5, 1, "phone")
	crew(2.5, 10.5, -0.2, -1, "point")
	folk.build(m, specs)
	noTouch(m, true)
	-- (The crew aren't solid: only the car is.)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(cm) then
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	return m
end

-- One tier of a team's transporter.
local function buildTruck(raceway: any, t: any, i: number, tier: string): Model
	local m = Instance.new("Model")
	m.Name = `Truck{i}{tier}`
	local cf = CFrame.new(t.x, Dragway.TOP, t.z) * CFrame.Angles(0, t.yaw, 0)
	raceway.transporter(m, cf, t.team, tier, 8800 + i)
	noTouch(m, tier == "mid")
	return m
end

-- What to build, given everything's plan and where the camera is; calls want(d, fn) for each piece
-- wanted (d: how near, for the order) and takes down what's gone past its reach.
type State = {
	trees: { Tree },
	builtTrees: { [number]: { m: Model, lite: boolean } },
	runs: { Run },
	cars: { { any } },
	builtCars: { [number]: Model },
	pits: { any },
	trucks: { [string]: Model },
	fanFolk: Model?,
	pitCrews: { [number]: Model },
	folders: { [string]: Folder },
	reach: { [string]: number },
	folk: any,
	raceway: any,
}

local function look(st: State, eye: Vector3, want: (number, () -> ()) -> ())
	local R = st.reach
	local C = Dragway.CELL
	local cx, cz = (C.x0 + C.x1) / 2, (C.z0 + C.z1) / 2
	local far = Detail.distance(Vector3.new(cx, Dragway.TOP, cz), eye) > R.trees + 1000
	-- The trees.
	for i, t in st.trees do
		local d = if far then math.huge else Detail.distance(Vector3.new(t.x, t.y, t.z), eye)
		local have = st.builtTrees[i]
		if have and d > R.trees * OUT then
			have.m:Destroy()
			st.builtTrees[i] = nil
		elseif d <= R.trees then
			local lite = d > R.lite
			if not have or (have.lite and not lite) then
				want(d, function()
					local m = TownTrees.build(t.kind, t.scale, { lite = lite, solid = not lite, shadow = not lite })
					if not m then
						return
					end
					m:PivotTo(CFrame.new(t.x, t.y, t.z) * CFrame.Angles(0, (i * 2.399) % (2 * math.pi), 0))
					m.Parent = st.folders.trees
					local old = st.builtTrees[i]
					if old then
						old.m:Destroy()
					end
					st.builtTrees[i] = { m = m, lite = lite }
				end)
			end
		end
	end
	-- The crowd: plain fans out to PLAIN, the nearest few runs within FOLK as townspeople.
	local dist: { number } = {}
	local order: { number } = {}
	for ri, r in st.runs do
		dist[ri] = if far then math.huge else Detail.distance(Vector3.new(r.x, Dragway.TOP + 14, r.z), eye)
		table.insert(order, ri)
	end
	table.sort(order, function(a, b)
		return dist[a] < dist[b]
	end)
	local folkOk: { [number]: boolean } = {}
	for k = 1, math.min(R.folkRuns, #order) do
		folkOk[order[k]] = true
	end
	for ri, r in st.runs do
		local d = dist[ri]
		if r.plain and d > R.plain * OUT then
			r.plain:Destroy()
			r.plain = nil
		elseif not r.plain and d <= R.plain then
			want(d + 40, function()
				if r.plain then
					return
				end
				local m = Instance.new("Model")
				m.Name = "Fans"
				for _, p in r.fans do
					st.folk.seatedNear(m, p)
				end
				m.Parent = if r.folk then nil else st.folders.crowd
				r.plain = m
			end)
		end
		if r.folk and (d > R.folk * OUT or not folkOk[ri]) then
			r.folk:Destroy()
			r.folk = nil
			if r.plain then
				r.plain.Parent = st.folders.crowd
			end
		elseif not r.folk and d <= R.folk and folkOk[ri] then
			want(d, function()
				if r.folk then
					return
				end
				local m = Instance.new("Model")
				m.Name = "Folk"
				st.folk.build(m, folkSpecs(r, ri))
				m.Parent = st.folders.crowd
				r.folk = m
				if r.plain then
					r.plain.Parent = nil
				end
			end)
		end
	end
	-- The fans' cars.
	for i, c in st.cars do
		local d = if far then math.huge else Detail.distance(Vector3.new(c[1], Dragway.TOP + 2, c[2]), eye)
		local have = st.builtCars[i]
		if have and d > R.park * OUT then
			have:Destroy()
			st.builtCars[i] = nil
		elseif not have and d <= R.park then
			want(d + 30, function()
				if st.builtCars[i] then
					return
				end
				local m = buildCar(c)
				if m then
					m.Parent = st.folders.cars
					st.builtCars[i] = m
				end
			end)
		end
	end
	-- The fan zone's people, all at once (a few dozen).
	do
		local F = Dragway.FAN
		local fx, fz = Dragway.toWorld((F.u0 + F.u1) / 2, (F.s0 + F.s1) / 2)
		local d = if far then math.huge else Detail.distance(Vector3.new(fx, Dragway.TOP + 4, fz), eye)
		if st.fanFolk and d > R.fan * OUT then
			st.fanFolk:Destroy()
			st.fanFolk = nil
		elseif not st.fanFolk and d <= R.fan then
			want(d + 50, function()
				if st.fanFolk then
					return
				end
				local m = Instance.new("Model")
				m.Name = "FanZoneFolk"
				local rng = Random.new(3307)
				local specs = {}
				for _, f in Dragway.fanSpots() do
					local at = Vector3.new(f[1], Dragway.TOP + f[2], f[3])
					local p = st.folk.personOf(rng, CFrame.lookAt(at, at + Vector3.new(f[4], 0, f[5])))
					p.flag = nil
					table.insert(specs, { p = p, kind = f[6], dressed = true })
				end
				st.folk.build(m, specs)
				noTouch(m, false)
				m.Parent = st.folders.fan
				st.fanFolk = m
			end)
		end
	end
	-- The pits' cars and crews.
	for i, t in st.pits do
		local d = if far then math.huge else Detail.distance(Vector3.new(t.x, Dragway.TOP + 6, t.z), eye)
		local have = st.pitCrews[i]
		if have and d > R.pit * OUT then
			have:Destroy()
			st.pitCrews[i] = nil
		elseif not have and d <= R.pit then
			want(d + 20, function()
				if st.pitCrews[i] then
					return
				end
				local m = buildPit(st.folk, t, i)
				if m then
					m.Parent = st.folders.pits
					st.pitCrews[i] = m
				end
			end)
		end
	end
	-- The transporters, a tier at a time.
	for i, t in st.pits do
		local d = if far then math.huge else Detail.distance(Vector3.new(t.x, Dragway.TOP + 8, t.z), eye)
		for _, tier in { "mid", "near", "fine" } do
			local key = `{i}{tier}`
			local reach = R[tier]
			local have = st.trucks[key]
			if have and d > reach * OUT then
				have:Destroy()
				st.trucks[key] = nil
			elseif not have and d <= reach then
				want(d + (if tier == "mid" then 10 else 60), function()
					if st.trucks[key] then
						return
					end
					local m = buildTruck(st.raceway, t, i, tier)
					m.Parent = st.folders.trucks
					st.trucks[key] = m
				end)
			end
		end
	end
end

local function newState(low: boolean, phone: boolean, parent: Instance): State
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "DragwayLife"
	folder.Parent = parent
	local folders: { [string]: Folder } = {}
	for _, n in { "trees", "crowd", "cars", "trucks", "fan", "pits" } do
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = folder
		folders[n] = f
	end
	local pool = Raceway.parkPool()
	return {
		trees = treeList(),
		builtTrees = {},
		runs = plan(Raceway.folk, if phone then FILL_PHONE else FILL),
		cars = parkPlan(pool),
		builtCars = {},
		pits = Dragway.pits(),
		trucks = {},
		pitCrews = {},
		folders = folders,
		reach = {
			trees = if low then TREES_PHONE else TREES,
			lite = if low then LITE_PHONE else LITE,
			folk = if low then FOLK_PHONE else FOLK,
			folkRuns = if low then FOLK_RUNS_PHONE else FOLK_RUNS,
			plain = if low then PLAIN_PHONE else PLAIN,
			park = if low then PARK_PHONE else PARK,
			mid = if low then MID_PHONE else MID,
			near = if low then NEAR_PHONE else NEAR,
			fine = if low then FINE_PHONE else FINE,
			fan = if low then FAN_PHONE else FAN,
			pit = if low then PIT_PHONE else PIT,
		},
		folk = Raceway.folk,
		raceway = Raceway,
	}
end

function DragwayLife.start()
	local st = newState(Detail.low(), Detail.phone(), workspace)
	local jobs: { () -> () } = {}
	local acc = EVERY
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if acc >= EVERY then
			acc = 0
			local want: { { d: number, fn: () -> () } } = {}
			look(st, cam.CFrame.Position, function(d: number, fn: () -> ())
				table.insert(want, { d = d, fn = fn })
			end)
			table.sort(want, function(a, b)
				return a.d < b.d
			end)
			-- (Fresh each look: what's still wanted, nearest first.)
			jobs = {}
			for _, w in want do
				table.insert(jobs, w.fn)
			end
		end
		local t0 = os.clock()
		while #jobs > 0 and os.clock() - t0 < BUDGET do
			local fn = table.remove(jobs, 1) :: () -> ()
			fn()
		end
	end)
end

-- Builds everything wanted from `eye` at once (tools/emulate previews). PHONE=true: phone reaches.
function DragwayLife._preview(eye: Vector3, phone: boolean?): (Folder, number)
	local st = newState(phone == true, phone == true, workspace)
	local n = 0
	look(st, eye, function(_d: number, fn: () -> ())
		fn()
		n += 1
	end)
	return workspace:FindFirstChild("DragwayLife") :: Folder, n
end

return DragwayLife

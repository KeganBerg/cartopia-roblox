--!strict
-- The Hub Circuit's living bits on this screen (shared/HubCircuit lays it out; server/World builds
-- the track, the stands and the buildings):
--
--   - its trees (the towns' own pine and oak, client/TownTrees): a belt round the cell and clumps
--     on the infield, built within TREES of the camera (only their biggest pieces past LITE);
--   - the crowd in its three stands: the raceway's fans (client/Raceway.folk), in runs of up to 12
--     seats. Within FOLK of the camera they're the game's own townspeople, seated, some clapping;
--     out to PLAIN a few plain parts each (all that reads at that size); nothing past that.
--     In a lap race's big moments (client/TrackMoments: the start, a top-3 finish) they're on
--     their feet cheering (HubCircuit.setCheer);
--   - the crews in the ten team garages, within GARAGE of the camera: each team's race car on the
--     lift in their colours, five of the crew in team shirts round it (two at the front wheels,
--     one at the back, one on a tablet, one pointing), as at the Cartopia Raceway's garages;
--   - the teams' transporters in the paddock: the Raceway's detailed trucks (client/Raceway
--     .transporter), more of each truck the nearer it is (TRUCK_MID, TRUCK_NEAR, TRUCK_FINE).
--
-- A little is built each frame (BUDGET), nearest first, so driving past never stalls a frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HC = require(Shared:WaitForChild("HubCircuit")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local HubCircuit = {}

local TREES, TREES_PHONE = 1100, 640
local LITE = 320
local FOLK, FOLK_PHONE = 150, 90
local FOLK_RUNS, FOLK_RUNS_PHONE = 10, 4 -- runs of townspeople at most (the nearest)
local PLAIN, PLAIN_PHONE = 520, 300
local FILL, FILL_PHONE = 0.72, 0.5 -- seats taken
local BUDGET = 0.0025 -- seconds a frame on building
local EVERY = 0.4 -- seconds between looks at what's wanted
local OUT = 1.12 -- built things go past this times their reach
local GARAGE, GARAGE_PHONE = 260, 150 -- the garage crews' reach
local TRUCK_MID, TRUCK_MID_PHONE = 760, 480 -- a transporter's body
local TRUCK_NEAR, TRUCK_NEAR_PHONE = 220, 130 -- its rims, cab, awning and guests
local TRUCK_FINE, TRUCK_FINE_PHONE = 80, 0 -- its handles, lug nuts, glasses
local STAND_DROP = 1.4 -- a fan on their feet stands this far under the seat's top (on the row)
local CHEERS = { "cheer", "fist", "wave", "cheer", "fist", "wave", "cheer" }
local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)

-- The teams' cars on the garage lifts (in shared/HubCircuit's TEAMS order, colours from there).
HubCircuit.GARAGE_CARS = { "monoposto", "lemans", "monoposto", "gtr", "monoposto", "raiden", "monoposto", "ringmeister", "lemans", "gtr" }
local TEAM_COLOURS = {
	{ "#ffd400", "#14213d" }, { "#e53935", "#ffffff" }, { "#1e88e5", "#ffffff" }, { "#43a047", "#ff5252" }, { "#ff6d00", "#14213d" },
	{ "#3949ab", "#ffeb3b" }, { "#fdd835", "#c62828" }, { "#00acc1", "#ffffff" }, { "#8e24aa", "#b2ff59" }, { "#212121", "#00e676" },
}

local cheering = false
local wake: (() -> ())? = nil

type Run = { x: number, z: number, fans: { any }, plain: Model?, folk: Model? }

local function hexColor(h: string): Color3
	return Color3.fromHex(h)
end

-- The crowd's runs: every stand's seats, some empty, in runs of up to 12 along a row.
local function plan(fill: number): { Run }
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local runs: { Run } = {}
	for si, st in HC.STANDS do
		local rng = Random.new(900 + si)
		local seats = HC.seats(st)
		local cur: { any } = {}
		local lastRow = -1
		local function flush()
			if #cur > 0 then
				local mid = cur[(#cur + 1) // 2].cf.Position
				table.insert(runs, { x = mid.X, z = mid.Z, fans = cur })
			end
			cur = {}
		end
		for _, s in seats do
			if s[6] ~= lastRow then
				flush()
				lastRow = s[6]
			end
			if rng:NextNumber() < fill then
				local at = Vector3.new(s[1], HC.TOP + s[2], s[3])
				local cf = CFrame.lookAt(at, at + Vector3.new(s[4], 0, s[5]))
				table.insert(cur, folk.personOf(rng, cf))
				if #cur >= 12 then
					flush()
				end
			end
		end
		flush()
	end
	local _ = hexColor
	return runs
end

-- A run's townspeople: seated (some clapping), or on their feet cheering.
local function folkSpecs(r: Run, ri: number, up: boolean): { any }
	local specs = {}
	for k, p in r.fans do
		if up then
			local cf = p.cf * CFrame.new(0, -STAND_DROP, 0)
			table.insert(specs, { p = table.clone(p), kind = CHEERS[((k + ri) % #CHEERS) + 1], dressed = true })
			specs[#specs].p.cf = cf
		else
			table.insert(specs, { p = p, kind = if (k + ri) % 3 == 0 then "sitclap" else "sit", dressed = true })
		end
	end
	return specs
end

-- The middle of garage i's floor (x, z) and its lift's middle z.
local function garageAt(i: number): (number, number)
	local P = HC.PIT
	local gw = (P.gx1 - P.gx0) / 10
	return P.gx0 + (i - 0.5) * gw, P.gz0 + 20
end

-- Garage i's crew and car, or nil while the car's meshes are still on their way.
local function buildGarage(i: number, folk: any): Model?
	local id = HubCircuit.GARAGE_CARS[i]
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
	local col, col2 = Color3.fromHex(TEAM_COLOURS[i][1]), Color3.fromHex(TEAM_COLOURS[i][2])
	local m = Instance.new("Model")
	m.Name = `Garage{i}`
	local mx, gz = garageAt(i)
	local TOP = HC.TOP
	Paint.apply(cm, { color = TEAM_COLOURS[i][1], finish = "gloss", stripe = false })
	if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
		cm:ScaleTo(CAR_SCALE)
	end
	-- On the lift's arms, nose to the lane (-z; models face +Z).
	cm:PivotTo(CFrame.new(mx, TOP + 1.6, gz) * CFrame.Angles(0, math.pi, 0))
	for _, d in cm:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	cm.Parent = m
	local rng = Random.new(4100 + i)
	local specs = {}
	local function crew(x: number, z: number, lx: number, lz: number, kind: string)
		local at = Vector3.new(x, TOP, z)
		local p = folk.personOf(rng, CFrame.lookAt(at, at + Vector3.new(lx, 0, lz)), col)
		p.pants = col2:Lerp(col, 0.35)
		p.cap = col2
		p.flag = nil
		table.insert(specs, { p = p, kind = kind, dressed = true })
	end
	crew(mx - 5.5, gz - 4.5, 1, 0, "crouch")
	crew(mx + 5.5, gz - 4.5, -1, 0, "crouch")
	crew(mx - 5.5, gz + 5, 1, 0, "kneel")
	crew(mx + 7.5, gz - 11, -0.4, 1, "phone")
	crew(mx - 3, gz - 14, 0.3, 1, "point")
	folk.build(m, specs)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	return m
end

-- One tier ("mid", "near", "fine") of transporter i.
local function buildTruck(Raceway: any, i: number, tier: string): Model
	local t = HC.trucks()[i]
	local m = Instance.new("Model")
	m.Name = `Truck{i}{tier}`
	Raceway.transporter(m, CFrame.new(t.x, HC.TOP, t.z) * CFrame.Angles(0, t.yaw, 0), t.team, tier, 9100 + i)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = tier == "mid"
			d.CanQuery = tier == "mid"
			d.CastShadow = false
		end
	end
	return m
end

-- On their feet (a lap race's start, a top-3 finish) or back in their seats.
function HubCircuit.setCheer(on: boolean)
	if cheering ~= on then
		cheering = on
		if wake then
			wake()
		end
	end
end

function HubCircuit.start()
	local phone = Detail.phone()
	local low = Detail.low()
	local treeReach = if low then TREES_PHONE else TREES
	local folkReach = if low then FOLK_PHONE else FOLK
	local plainReach = if low then PLAIN_PHONE else PLAIN
	local folkRuns = if low then FOLK_RUNS_PHONE else FOLK_RUNS
	local garageReach = if low then GARAGE_PHONE else GARAGE
	local truckReach = {
		mid = if low then TRUCK_MID_PHONE else TRUCK_MID,
		near = if low then TRUCK_NEAR_PHONE else TRUCK_NEAR,
		fine = if low then TRUCK_FINE_PHONE else TRUCK_FINE,
	}
	local trucks: { [string]: Model } = {}
	local garages: { [number]: Model } = {}
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local runs = plan(if phone then FILL_PHONE else FILL)
	-- (Not by a crossroads sign's panel, shared/Signposts.)
	local Signposts = require(Shared:WaitForChild("Signposts")) :: any
	local trees = {}
	for _, t in HC.trees() do
		if not Signposts.nearSmall(t[1], t[2], 14 + 6.6 * t[4]) then
			table.insert(trees, t)
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "HubCircuitLife"
	folder.Parent = workspace
	local treeFolder = Instance.new("Folder")
	treeFolder.Name = "Trees"
	treeFolder.Parent = folder
	local crowdFolder = Instance.new("Folder")
	crowdFolder.Name = "Crowd"
	crowdFolder.Parent = folder

	local garageFolder = Instance.new("Folder")
	garageFolder.Name = "Garages"
	garageFolder.Parent = folder

	local builtTrees: { [number]: { m: Model, lite: boolean } } = {}
	local jobs: { () -> () } = {}

	-- What's wanted from here, nearest first, into jobs.
	local function look(eye: Vector3)
		-- Far off (over the whole cell's reach): take everything down.
		local C = HC.CELL
		local cx, cz = (C.x0 + C.x1) / 2, (C.z0 + C.z1) / 2
		local far = Detail.distance(Vector3.new(cx, HC.TOP, cz), eye) > treeReach + 1000
		local want: { { d: number, key: string, fn: () -> () } } = {}
		for i, t in trees do
			local d = if far then math.huge else Detail.distance(Vector3.new(t[1], HC.TOP, t[2]), eye)
			local have = builtTrees[i]
			if have and d > treeReach * OUT then
				have.m:Destroy()
				builtTrees[i] = nil
			elseif d <= treeReach then
				local lite = d > LITE
				if not have or (have.lite and not lite) then
					local key = `t{i}`
					do
						table.insert(want, {
							d = d,
							key = key,
							fn = function()
								local m = TownTrees.build(t[3], t[4], { lite = lite, solid = not lite, shadow = not lite })
								if not m then
									return
								end
								m:PivotTo(CFrame.new(t[1], HC.LAWN_TOP, t[2]) * CFrame.Angles(0, (i * 2.399) % (2 * math.pi), 0))
								m.Parent = treeFolder
								local old = builtTrees[i]
								if old then
									old.m:Destroy()
								end
								builtTrees[i] = { m = m, lite = lite }
							end,
						})
					end
				end
			end
		end
		-- The nearest few runs within FOLK may be townspeople.
		local dist: { number } = {}
		local order: { number } = {}
		for ri, r in runs do
			dist[ri] = if far then math.huge else Detail.distance(Vector3.new(r.x, HC.TOP + 10, r.z), eye)
			table.insert(order, ri)
		end
		table.sort(order, function(a, b)
			return dist[a] < dist[b]
		end)
		local folkOk: { [number]: boolean } = {}
		for k = 1, math.min(folkRuns, #order) do
			folkOk[order[k]] = true
		end
		for ri, r in runs do
			local d = dist[ri]
			-- The plain fans.
			if r.plain and d > plainReach * OUT then
				r.plain:Destroy()
				r.plain = nil
			elseif not r.plain and d <= plainReach then
				local key = `p{ri}`
				table.insert(want, {
					d = d + 40,
					key = key,
					fn = function()
						local m = Instance.new("Model")
						m.Name = "Fans"
						for _, p in r.fans do
							folk.seatedNear(m, p)
						end
						m.Parent = crowdFolder
						r.plain = m
						if r.folk then
							m.Parent = nil
						end
					end,
				})
			end
			-- The townspeople up close (the plain ones hidden meanwhile); rebuilt on their feet or
			-- back in their seats when the crowd's mood changes (the old ones stay till then).
			if r.folk and (d > folkReach * OUT or not folkOk[ri]) then
				r.folk:Destroy()
				r.folk = nil
				if r.plain then
					r.plain.Parent = crowdFolder
				end
			elseif d <= folkReach and folkOk[ri] and (not r.folk or (r :: any).up ~= cheering) then
				local key = `f{ri}`
				local up = cheering
				table.insert(want, {
					d = if r.folk then d - 1000 else d,
					key = key,
					fn = function()
						local m = Instance.new("Model")
						m.Name = "Folk"
						folk.build(m, folkSpecs(r, ri, up))
						m.Parent = crowdFolder
						if r.folk then
							r.folk:Destroy()
						end
						r.folk = m;
						(r :: any).up = up
						if r.plain then
							r.plain.Parent = nil
						end
					end,
				})
			end
		end
		-- The garage crews.
		for i = 1, 10 do
			local gx, gz = garageAt(i)
			local d = if far then math.huge else Detail.distance(Vector3.new(gx, HC.TOP + 6, gz), eye)
			local have = garages[i]
			if have and d > garageReach * OUT then
				have:Destroy()
				garages[i] = nil
			elseif not have and d <= garageReach then
				table.insert(want, {
					d = d + 20,
					key = `g{i}`,
					fn = function()
						if garages[i] then
							return
						end
						local m = buildGarage(i, folk)
						if m then
							m.Parent = garageFolder
							garages[i] = m
						end
					end,
				})
			end
		end
		-- The transporters, a tier at a time.
		for i, t in HC.trucks() do
			local d = if far then math.huge else Detail.distance(Vector3.new(t.x, HC.TOP + 8, t.z), eye)
			for _, tier in { "mid", "near", "fine" } do
				local key = `{i}{tier}`
				local have = trucks[key]
				if have and d > truckReach[tier] * OUT then
					have:Destroy()
					trucks[key] = nil
				elseif not have and d <= truckReach[tier] then
					table.insert(want, {
						d = d + (if tier == "mid" then 10 else 60),
						key = `k{key}`,
						fn = function()
							if trucks[key] then
								return
							end
							local m = buildTruck(Raceway, i, tier)
							m.Parent = garageFolder
							trucks[key] = m
						end,
					})
				end
			end
		end
		table.sort(want, function(a, b)
			return a.d < b.d
		end)
		-- (Fresh each look: what's still wanted, nearest first.)
		jobs = {}
		for _, w in want do
			table.insert(jobs, w.fn)
		end
	end

	local acc = EVERY
	wake = function()
		acc = EVERY
	end
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if acc >= EVERY then
			acc = 0
			look(cam.CFrame.Position)
		end
		local t0 = os.clock()
		while #jobs > 0 and os.clock() - t0 < BUDGET do
			local fn = table.remove(jobs, 1) :: () -> ()
			fn()
		end
	end)
end

-- Builds everything wanted from `eye` at once (tools/emulate previews).
function HubCircuit._preview(eye: Vector3, phone: boolean?)
	local TREES = if phone then TREES_PHONE else TREES
	local FOLK = if phone then FOLK_PHONE else FOLK
	local FOLK_RUNS = if phone then FOLK_RUNS_PHONE else FOLK_RUNS
	local PLAIN = if phone then PLAIN_PHONE else PLAIN
	local FILL = if phone then FILL_PHONE else FILL
	local TRUCK_MID = if phone then TRUCK_MID_PHONE else TRUCK_MID
	local TRUCK_NEAR = if phone then TRUCK_NEAR_PHONE else TRUCK_NEAR
	local TRUCK_FINE = if phone then TRUCK_FINE_PHONE else TRUCK_FINE
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local folder = Instance.new("Folder")
	folder.Name = "HubCircuitLife"
	folder.Parent = workspace
	local runs = plan(FILL)
	local order = {}
	for ri, r in runs do
		table.insert(order, { ri, Detail.distance(Vector3.new(r.x, HC.TOP + 10, r.z), eye) })
	end
	table.sort(order, function(a, b)
		return a[2] < b[2]
	end)
	local near = {}
	for k = 1, math.min(FOLK_RUNS, #order) do
		near[order[k][1]] = true
	end
	for ri, r in runs do
		local d = Detail.distance(Vector3.new(r.x, HC.TOP + 10, r.z), eye)
		local m = Instance.new("Model")
		if d <= FOLK and near[ri] then
			local specs = {}
			for _, sp in folkSpecs(r, ri, cheering) do
				table.insert(specs, sp)
			end
			folk.build(m, specs)
		elseif d <= PLAIN then
			for _, p in r.fans do
				folk.seatedNear(m, p)
			end
		end
		m.Parent = folder
	end
	for i, t in HC.trees() do
		local d = Detail.distance(Vector3.new(t[1], HC.TOP, t[2]), eye)
		if d <= TREES then
			local m = TownTrees.build(t[3], t[4], { lite = d > LITE, solid = false, shadow = false })
			if m then
				m:PivotTo(CFrame.new(t[1], HC.LAWN_TOP, t[2]) * CFrame.Angles(0, (i * 2.399) % (2 * math.pi), 0))
				m.Parent = folder
			end
		end
	end
	for i, t in HC.trucks() do
		local d = Detail.distance(Vector3.new(t.x, HC.TOP + 8, t.z), eye)
		for tier, reach in { mid = TRUCK_MID, near = TRUCK_NEAR, fine = TRUCK_FINE } do
			if d <= reach then
				buildTruck(Raceway, i, tier).Parent = folder
			end
		end
	end
	for i = 1, 10 do
		local gx, gz = garageAt(i)
		if Detail.distance(Vector3.new(gx, HC.TOP + 6, gz), eye) <= GARAGE then
			local g = buildGarage(i, folk)
			if g then
				g.Parent = folder
			end
		end
	end
end

return HubCircuit

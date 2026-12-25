--!strict
-- Scrapyard Bowl's surroundings on this screen (shared/Derby lays it out; server/World builds the
-- bowl, the stands, the pits and the scrapyard), so the derby is a busy venue in woods:
--
--   - its woods (the towns' own pine and oak, client/TownTrees), built within TREES of the camera;
--   - the crowd on both stands: the Raceway's fans (client/Raceway.folk), in runs of up to 12
--     seats; townspeople, some clapping, within FOLK, a few plain parts each out to PLAIN;
--   - fans' cars in the car park (the game's own everyday cars), within PARK;
--   - the marshals on their corner platforms, waving their flags; the crew in the pits and the
--     queue at PITSTOP DOGS, within PITS;
--   - Crash Callahan, the promoter, by the entry arch: talk to him (E) for the rules card and to
--     pick your number and car (client/Popups/Derby, through DerbyLife.onCallahan).
--
-- A little is built each frame (BUDGET), nearest first.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Derby = require(Shared:WaitForChild("Derby")) :: any
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local DerbyLife = {}

-- (Set by client/Popups/Derby: talking to Callahan opens the rules and your number and car.)
DerbyLife.onCallahan = nil :: (() -> ())?

DerbyLife.CALLAHAN = {
	skin = "#c68642",
	shirt = "#fafafa",
	pants = "#263238",
	top = "jacket",
	coat = "#c62828",
	hair = "short",
	hairColour = "#3e2723",
	hat = "top",
	hatColour = "#212121",
	beard = "#4e342e",
	sash = "#ffd400",
}

local TREES, TREES_PHONE = 900, 560
local LITE, LITE_PHONE = 320, 200
local FOLK, FOLK_PHONE = 150, 90
local FOLK_RUNS, FOLK_RUNS_PHONE = 10, 4
local PLAIN, PLAIN_PHONE = 600, 360
local FILL, FILL_PHONE = 0.72, 0.5
local PARK, PARK_PHONE = 420, 240
local PARKED = 0.5
local PITS, PITS_PHONE = 300, 180
local BUDGET = 0.0025
local EVERY = 0.4
local OUT = 1.12
local CAR_SCALE = 0.8

type Run = { x: number, z: number, fans: { any }, plain: Model?, folk: Model? }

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

local function plan(folk: any, fill: number): { Run }
	local runs: { Run } = {}
	local rng = Random.new(7709)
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
	for _, s in Derby.seats() do
		local at = Vector3.new(s[1], Derby.TOP + s[2], s[3])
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

local function parkPlan(pool: { any }): { { any } }
	local out = {}
	if #pool == 0 then
		return out
	end
	local rng = Random.new(6113)
	for _, b in Derby.parkBays() do
		if rng:NextNumber() < PARKED then
			local def = pool[rng:NextInteger(1, #pool)]
			table.insert(out, { b[1], b[2], b[3] + rng:NextNumber(-0.05, 0.05), def, def.colors[rng:NextInteger(1, #def.colors)] })
		end
	end
	return out
end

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
	noTouch(cm, true)
	cm:PivotTo(CFrame.new(c[1], Derby.TOP, c[2]) * CFrame.Angles(0, c[3], 0))
	cm:SetAttribute("Parked", true)
	return cm
end

-- The pits' people and the marshals (one model: a few dozen figures).
local function buildPits(folk: any): Model
	local m = Instance.new("Model")
	m.Name = "PitFolk"
	local rng = Random.new(4421)
	local specs = {}
	for _, f in Derby.pitFolk() do
		local at = Vector3.new(f[1], Derby.TOP + f[2], f[3])
		local p = folk.personOf(rng, CFrame.lookAt(at, at + Vector3.new(f[4], 0, f[5])))
		p.flag = nil
		table.insert(specs, { p = p, kind = f[6], dressed = true })
	end
	-- The marshals: orange vests, a yellow flag each.
	for _, mk in Derby.marshals() do
		local at = Vector3.new(mk[1], Derby.TOP + mk[2], mk[3])
		local p = folk.personOf(rng, CFrame.lookAt(at, at + Vector3.new(mk[4], 0, mk[5])), Color3.fromHex("#ff6d00"))
		p.flag = Color3.fromHex("#ffd400")
		p.cap = Color3.fromHex("#212121")
		table.insert(specs, { p = p, kind = "wave", dressed = true })
	end
	folk.build(m, specs)
	noTouch(m, false)
	return m
end

type State = {
	trees: { any },
	builtTrees: { [number]: { m: Model, lite: boolean } },
	runs: { Run },
	cars: { { any } },
	builtCars: { [number]: Model },
	pits: Model?,
	folders: { [string]: Folder },
	reach: { [string]: number },
	folk: any,
}

local function look(st: State, eye: Vector3, want: (number, () -> ()) -> ())
	local R = st.reach
	local far = Detail.distance(Vector3.new(Derby.CX, Derby.TOP, Derby.CZ), eye) > R.trees + 900
	for i, t in st.trees do
		local d = if far then math.huge else Detail.distance(Vector3.new(t[1], Derby.TOP, t[2]), eye)
		local have = st.builtTrees[i]
		if have and d > R.trees * OUT then
			have.m:Destroy()
			st.builtTrees[i] = nil
		elseif d <= R.trees then
			local lite = d > R.lite
			if not have or (have.lite and not lite) then
				want(d, function()
					local m = TownTrees.build(t[3], t[4], { lite = lite, solid = not lite, shadow = not lite })
					if not m then
						return
					end
					m:PivotTo(CFrame.new(t[1], Derby.TOP - 0.3, t[2]) * CFrame.Angles(0, (i * 2.399) % (2 * math.pi), 0))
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
	local dist: { number } = {}
	local order: { number } = {}
	for ri, r in st.runs do
		dist[ri] = if far then math.huge else Detail.distance(Vector3.new(r.x, Derby.TOP + 10, r.z), eye)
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
				local specs = {}
				for k, p in r.fans do
					table.insert(specs, { p = p, kind = if (k + ri) % 3 == 0 then "sitclap" else "sit", dressed = true })
				end
				st.folk.build(m, specs)
				m.Parent = st.folders.crowd
				r.folk = m
				if r.plain then
					r.plain.Parent = nil
				end
			end)
		end
	end
	for i, c in st.cars do
		local d = if far then math.huge else Detail.distance(Vector3.new(c[1], Derby.TOP + 2, c[2]), eye)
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
	do
		local px, pz = Derby.toWorld(0, 190)
		local d = if far then math.huge else Detail.distance(Vector3.new(px, Derby.TOP + 4, pz), eye)
		if st.pits and d > R.pits * OUT then
			st.pits:Destroy()
			st.pits = nil
		elseif not st.pits and d <= R.pits then
			want(d + 50, function()
				if st.pits then
					return
				end
				local m = buildPits(st.folk)
				m.Parent = st.folders.pits
				st.pits = m
			end)
		end
	end
end

local function newState(low: boolean, phone: boolean, parent: Instance): State
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "DerbyLife"
	folder.Parent = parent
	local folders: { [string]: Folder } = {}
	for _, n in { "trees", "crowd", "cars", "pits", "callahan" } do
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = folder
		folders[n] = f
	end
	return {
		trees = Derby.trees(),
		builtTrees = {},
		runs = plan(Raceway.folk, if phone then FILL_PHONE else FILL),
		cars = parkPlan(Raceway.parkPool()),
		builtCars = {},
		pits = nil,
		folders = folders,
		reach = {
			trees = if low then TREES_PHONE else TREES,
			lite = if low then LITE_PHONE else LITE,
			folk = if low then FOLK_PHONE else FOLK,
			folkRuns = if low then FOLK_RUNS_PHONE else FOLK_RUNS,
			plain = if low then PLAIN_PHONE else PLAIN,
			park = if low then PARK_PHONE else PARK,
			pits = if low then PITS_PHONE else PITS,
		},
		folk = Raceway.folk,
	}
end

-- Crash Callahan by the arch, facing the drive, a clipboard in hand; talk to him (E).
local function callahan(parent: Instance, prompt: boolean): any
	local QuestFolk = require(script.Parent:WaitForChild("QuestFolk")) :: any
	local x, z = Derby.toWorld(Derby.NPC.u, Derby.NPC.v)
	local base = CFrame.new(x, Derby.TOP, z) * CFrame.Angles(0, 0, 0)
	local ok, f = pcall(QuestFolk.build, "derby:callahan", DerbyLife.CALLAHAN, base, parent)
	if not ok or not f then
		return nil
	end
	pcall(QuestFolk.setHold, f, "clipboard")
	-- A solid post round him, so cars stop at him.
	local hit = Instance.new("Part")
	hit.Name = "FolkHit"
	hit.Shape = Enum.PartType.Cylinder
	hit.Size = Vector3.new(6, 2.6, 2.6)
	hit.CFrame = base * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, math.pi / 2)
	hit.Anchored = true
	hit.Transparency = 1
	hit.CanQuery = false
	hit.CanTouch = false
	hit.CastShadow = false
	hit.Parent = parent
	if prompt and f.head then
		local p = Instance.new("ProximityPrompt")
		p.ActionText = "Talk"
		p.ObjectText = "Crash Callahan"
		p.KeyboardKeyCode = Enum.KeyCode.E
		p.GamepadKeyCode = Enum.KeyCode.ButtonX
		p.HoldDuration = 0
		p.MaxActivationDistance = 16
		p.RequiresLineOfSight = false
		p.Triggered:Connect(function()
			if DerbyLife.onCallahan then
				pcall(DerbyLife.onCallahan :: () -> ())
			end
		end)
		p.Parent = f.head
	end
	return f
end

function DerbyLife.start()
	local st = newState(Detail.low(), Detail.phone(), workspace)
	local QuestFolk = require(script.Parent:WaitForChild("QuestFolk")) :: any
	local npc = callahan(st.folders.callahan, true)
	local jobs: { () -> () } = {}
	local acc = EVERY
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		if npc then
			local x, z = Derby.toWorld(Derby.NPC.u, Derby.NPC.v)
			if (eye - Vector3.new(x, eye.Y, z)).Magnitude < 260 then
				pcall(QuestFolk.update, npc, os.clock(), eye)
			end
		end
		if acc >= EVERY then
			acc = 0
			local want: { { d: number, fn: () -> () } } = {}
			look(st, eye, function(d: number, fn: () -> ())
				table.insert(want, { d = d, fn = fn })
			end)
			table.sort(want, function(a, b)
				return a.d < b.d
			end)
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

-- Builds everything wanted from `eye` at once (tools/emulate previews).
function DerbyLife._preview(eye: Vector3, phone: boolean?): (Folder, number)
	local st = newState(phone == true, phone == true, workspace)
	local n = 0
	look(st, eye, function(_d: number, fn: () -> ())
		fn()
		n += 1
	end)
	local f = callahan(st.folders.callahan, false)
	if f then
		local QuestFolk = require(script.Parent:WaitForChild("QuestFolk")) :: any
		pcall(QuestFolk.update, f, 1, eye)
	end
	return workspace:FindFirstChild("DerbyLife") :: Folder, n
end

return DerbyLife

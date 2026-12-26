--!strict
-- Life round the Hub's stunt park and Car Soccer pitch (shared/StuntPark, shared/SoccerField):
--   - fans in their stands, the Raceway's (client/Raceway.folk): a few plain parts each out to
--     PLAIN, and within FOLK of the camera the nearest rows as the game's own townspeople, some
--     clapping. Soccer's home stand is left empty for players to sit in;
--   - two rows of the towns' own trees (client/TownTrees) on the open meadow behind each, so
--     neither ends at a bare field.
-- A little is built each frame (BUDGET), nearest first, and goes again once it's well out of reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StuntPark = require(Shared:WaitForChild("StuntPark")) :: any
local SoccerField = require(Shared:WaitForChild("SoccerField")) :: any
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local DragwayLife = require(script.Parent:WaitForChild("DragwayLife")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local HubCrowds = {}

local PLAIN, PLAIN_PHONE = 420, 240
local FOLK, FOLK_PHONE = 110, 70
local FOLK_RUNS, FOLK_RUNS_PHONE = 6, 2 -- runs of townspeople at most (the nearest)
local TREES, TREES_PHONE = 700, 420
local LITE, LITE_PHONE = 260, 160 -- past this only a tree's biggest pieces
local RUN = 10 -- fans to a run
local OUT = 1.15
local EVERY = 0.4
local BUDGET = 0.002

type Run = { at: Vector3, fans: { any }, plain: Model?, folk: Model? }
type Tree = { at: Vector3, kind: string, scale: number, turn: number, m: Model?, lite: boolean }
type State = { runs: { Run }, trees: { Tree }, folder: Folder, folk: any, reach: { [string]: number } }

-- The fans, in runs along each row (a new run past an empty stretch or a gangway).
local function runsOf(folk: any, seats: { { number } }, fill: number, seed: number, apart: number): { Run }
	local rng = Random.new(seed)
	local out: { Run } = {}
	local cur: { any } = {}
	local lastRow = -1
	local last: Vector3? = nil
	local function flush()
		if #cur > 0 then
			table.insert(out, { at = cur[(#cur + 1) // 2].cf.Position, fans = cur })
		end
		cur = {}
	end
	for _, s in seats do
		local at = Vector3.new(s[1], s[2], s[3])
		if s[6] ~= lastRow or (last and (at - last).Magnitude > apart) or #cur >= RUN then
			flush()
			lastRow = s[6]
		end
		last = at
		if rng:NextNumber() < fill then
			local p = folk.personOf(rng, CFrame.lookAt(at, at + Vector3.new(s[4], 0, s[5])))
			table.insert(cur, p)
		end
	end
	flush()
	return out
end

-- The tree rows: behind the stunt park's two far edges and round the soccer pitch's ends and back,
-- wherever the meadow is clear.
function HubCrowds.trees(): { Tree }
	local out: { Tree } = {}
	local rng = Random.new(2611)
	local function row(x0: number, z0: number, x1: number, z1: number, offset: number)
		local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
		local n = math.max(1, math.floor((b - a).Magnitude / 30))
		for k = 0, n do
			local p = a:Lerp(b, math.clamp((k + offset) / n, 0, 1)) + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
			local kind = if rng:NextNumber() < 0.6 then "pine" else "oak"
			local scale = rng:NextNumber(1.7, 2.5)
			local r = TownTrees.REACH * scale
			if StuntPark.inside(p.X, p.Z, r + 5) or SoccerField.covers(p.X, p.Z, r + 14) or not DragwayLife.meadowClear(p.X, p.Z, r) then
				continue
			end
			local y = MeadowLand.MEADOW_TOP + MeadowLand.groundTop(p.X, p.Z, Catalog.SEASON) - 0.3
			table.insert(out, { at = Vector3.new(p.X, y, p.Z), kind = kind, scale = scale, turn = rng:NextNumber(0, 2 * math.pi), lite = false })
		end
	end
	local x0, x1, z0, z1 = StuntPark.rectXZ()
	for i, d in { 24, 52 } do
		local o = (i - 1) * 0.5
		row(x0 - d, z0 - 10, x0 - d, z1 + d, o)
		row(x0, z1 + d, x1 + 10, z1 + d, o)
	end
	x0, x1, z0, z1 = SoccerField.rectXZ()
	for i, d in { 52, 80 } do
		local o = (i - 1) * 0.5
		row(x0 - d, z1, x0 - d, z0 - d, o)
		row(x1 + d, z1, x1 + d, z0 - d, o)
		row(x0 - 20, z0 - d - 42, x1 + 20, z0 - d - 42, o)
	end
	return out
end

local function look(st: State, eye: Vector3, want: (number, () -> ()) -> ())
	local R = st.reach
	for _, t in st.trees do
		local d = Detail.distance(t.at, eye)
		if t.m and d > R.trees * OUT then
			t.m:Destroy()
			t.m = nil
		elseif d <= R.trees then
			local lite = d > (if t.m and not t.lite then R.lite * OUT else R.lite)
			if not t.m or t.lite ~= lite then
				want(d, function()
					local m = TownTrees.build(t.kind, t.scale, { lite = lite, solid = not lite, shadow = not lite and not Detail.low() })
					if not m then
						return
					end
					m:PivotTo(CFrame.new(t.at) * CFrame.Angles(0, t.turn, 0))
					m.Parent = st.folder
					if t.m then
						t.m:Destroy()
					end
					t.m, t.lite = m, lite
				end)
			end
		end
	end
	local order: { { d: number, r: Run } } = {}
	for _, r in st.runs do
		table.insert(order, { d = Detail.distance(r.at, eye), r = r })
	end
	table.sort(order, function(a, b)
		return a.d < b.d
	end)
	for i, o in order do
		local r, d = o.r, o.d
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
				m.Parent = if r.folk then nil else st.folder
				r.plain = m
			end)
		end
		local close = i <= R.folkRuns
		if r.folk and (d > R.folk * OUT or not close) then
			r.folk:Destroy()
			r.folk = nil
			if r.plain then
				r.plain.Parent = st.folder
			end
		elseif not r.folk and close and d <= R.folk then
			want(d, function()
				if r.folk then
					return
				end
				local specs = {}
				for k, p in r.fans do
					table.insert(specs, { p = p, kind = if (k + i) % 3 == 0 then "sitclap" else "sit", dressed = true })
				end
				local m = Instance.new("Model")
				m.Name = "Folk"
				st.folk.build(m, specs)
				m.Parent = st.folder
				r.folk = m
				if r.plain then
					r.plain.Parent = nil
				end
			end)
		end
	end
end

local function newState(low: boolean, parent: Instance): State
	local folk = (require(script.Parent:WaitForChild("Raceway")) :: any).folk
	local folder = Instance.new("Folder")
	folder.Name = "HubCrowds"
	folder.Parent = parent
	local runs = runsOf(folk, StuntPark.seats(), if low then 0.28 else 0.45, 4177, 5)
	table.move(runsOf(folk, SoccerField.awaySeats(), if low then 0.4 else 0.62, 4178, 12), 1, 1000, #runs + 1, runs)
	return {
		runs = runs,
		trees = HubCrowds.trees(),
		folder = folder,
		folk = folk,
		reach = {
			plain = if low then PLAIN_PHONE else PLAIN,
			folk = if low then FOLK_PHONE else FOLK,
			folkRuns = if low then FOLK_RUNS_PHONE else FOLK_RUNS,
			trees = if low then TREES_PHONE else TREES,
			lite = if low then LITE_PHONE else LITE,
		},
	}
end

function HubCrowds.start()
	local st: State? = nil
	local jobs: { () -> () } = {}
	local acc = EVERY
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		if acc >= EVERY then
			acc = 0
			-- (Both stand within 700 studs of the Hub's middle: nothing to do from further off.)
			if not st then
				if math.max(math.abs(eye.X), math.abs(eye.Z)) > 1500 then
					return
				end
				st = newState(Detail.low(), workspace)
			end
			local want: { { d: number, fn: () -> () } } = {}
			look(st :: State, eye, function(d: number, fn: () -> ())
				table.insert(want, { d = d, fn = fn })
			end)
			table.sort(want, function(a, b)
				return a.d < b.d
			end)
			jobs = {}
			for i = #want, 1, -1 do
				table.insert(jobs, want[i].fn)
			end
		end
		local t0 = os.clock()
		while #jobs > 0 and os.clock() - t0 < BUDGET do
			(table.remove(jobs) :: () -> ())()
		end
	end)
end

-- Builds everything wanted from `eye` at once (tools/emulate previews).
function HubCrowds._preview(eye: Vector3, phone: boolean?): (Folder, number)
	local st = newState(phone == true, workspace)
	local n = 0
	look(st, eye, function(_d: number, fn: () -> ())
		fn()
		n += 1
	end)
	return st.folder, n
end

return HubCrowds

--!strict
-- The Hub Circuit's living bits on this screen (shared/HubCircuit lays it out; server/World builds
-- the track, the stands and the buildings):
--
--   - its trees (the towns' own pine and oak, client/TownTrees): a belt round the cell and clumps
--     on the infield, built within TREES of the camera (only their biggest pieces past LITE);
--   - the crowd in its three stands: the raceway's fans (client/Raceway.folk), in runs of up to 12
--     seats. Within FOLK of the camera they're the game's own townspeople, seated, some clapping;
--     out to PLAIN a few plain parts each (all that reads at that size); nothing past that.
--
-- A little is built each frame (BUDGET), nearest first, so driving past never stalls a frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HC = require(Shared:WaitForChild("HubCircuit")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local HubCircuit = {}

local TREES, TREES_PHONE = 760, 480
local LITE = 320
local FOLK, FOLK_PHONE = 150, 90
local FOLK_RUNS, FOLK_RUNS_PHONE = 10, 4 -- runs of townspeople at most (the nearest)
local PLAIN, PLAIN_PHONE = 520, 300
local FILL, FILL_PHONE = 0.72, 0.5 -- seats taken
local BUDGET = 0.0025 -- seconds a frame on building
local EVERY = 0.4 -- seconds between looks at what's wanted
local OUT = 1.12 -- built things go past this times their reach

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

function HubCircuit.start()
	local phone = Detail.phone()
	local low = Detail.low()
	local treeReach = if low then TREES_PHONE else TREES
	local folkReach = if low then FOLK_PHONE else FOLK
	local plainReach = if low then PLAIN_PHONE else PLAIN
	local folkRuns = if low then FOLK_RUNS_PHONE else FOLK_RUNS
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
			-- The townspeople up close (the plain ones hidden meanwhile).
			if r.folk and (d > folkReach * OUT or not folkOk[ri]) then
				r.folk:Destroy()
				r.folk = nil
				if r.plain then
					r.plain.Parent = crowdFolder
				end
			elseif not r.folk and d <= folkReach and folkOk[ri] then
				local key = `f{ri}`
				table.insert(want, {
					d = d,
					key = key,
					fn = function()
						local m = Instance.new("Model")
						m.Name = "Folk"
						local specs = {}
						for k, p in r.fans do
							table.insert(specs, { p = p, kind = if (k + ri) % 3 == 0 then "sitclap" else "sit", dressed = true })
						end
						folk.build(m, specs)
						m.Parent = crowdFolder
						r.folk = m
						if r.plain then
							r.plain.Parent = nil
						end
					end,
				})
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
function HubCircuit._preview(eye: Vector3)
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
			for k, p in r.fans do
				table.insert(specs, { p = p, kind = if (k + ri) % 3 == 0 then "sitclap" else "sit", dressed = true })
			end
			folk.build(m, specs)
		elseif d <= PLAIN then
			for _, p in r.fans do
				folk.seatedNear(m, p)
			end
		end
		m.Parent = folder
	end
end

return HubCircuit

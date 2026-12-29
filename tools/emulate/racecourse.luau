--!nocheck
-- Drives each street race's course through client/WorldLife's traffic with the roads cleared for it
-- (WorldLife.clearCourse, client/Trials) and says how clear they are: how near any traffic car still
-- on the course comes to the racer, how many leave it by turning off and how many fade out, that
-- nobody pulls out onto it, and that the city's back to normal after.
--
--   lune run tools/emulate/racecourse.luau build/place.rbxl [race id, or all] [speed] [keep]
--
-- keep: leaves the traffic be, to compare.

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local only = process.args[2] or "all"
local SPEED = tonumber(process.args[3] or "70")
local keep = process.args[4] == "keep"

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	-- (Only whether it's in front is asked.)
	local at = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -at.Z), at.Z < 0
end)
local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
local me = Instance.new("Player")
me.Name = "Player1"
me.UserId = 1
game:GetService("Players").LocalPlayer = me
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local CityLife = emu.require(Client.CityLife)
local city = CityLife.attach()
local RaceCourse = emu.require(RS.Shared.RaceCourse)
local InView = emu.require(Client.InView)
local cam = game.Workspace.CurrentCamera
InView.now = function()
	return InView.of(cam.CFrame, 60, { X = 1280, Y = 720 })
end

local list = {}
local SR = emu.require(RS.Shared.StoryRace)
for _, r in SR.LIST do
	table.insert(list, { id = r.id, path = r.path, cps = r.cps })
end
local ADR = emu.require(RS.Shared.AfterDarkRace)
for _, spot in emu.require(RS.Shared.AfterDark).SPOTS do
	for _, rv in ADR.RIVALS do
		local r = ADR.byId[`{spot.id}:{rv.id}`]
		table.insert(list, { id = r.id, path = r.path, cps = r.cps })
	end
end
for k, r in emu.require(RS.Shared.Phantom).ROUTES do
	table.insert(list, { id = `phantom{k}`, path = r.path, cps = r.cps })
end
local bad = 0
for _, r in list do
	if only ~= "all" and only ~= r.id then
		continue
	end
	local path = r.path
	local at = {}
	local total = 0
	for k = 1, #path do
		if k > 1 then
			total += math.sqrt((path[k][1] - path[k - 1][1]) ^ 2 + (path[k][2] - path[k - 1][2]) ^ 2)
		end
		at[k] = total
	end
	local j = 1
	local function put(s)
		while j < #path - 1 and at[j + 1] < s do
			j += 1
		end
		local a, b = path[j], path[j + 1]
		local f = math.clamp((s - at[j]) / math.max(1e-6, at[j + 1] - at[j]), 0, 1)
		local p = Vector3.new(a[1] + (b[1] - a[1]) * f, a[3] + 3, a[2] + (b[2] - a[2]) * f)
		local dir = Vector3.new(b[1] - a[1], 0, b[2] - a[2]).Unit
		-- (Turned by its heading: Lune's CFrame.lookAt faces the other way.)
		cam.CFrame = CFrame.new(p - dir * 26 + Vector3.new(0, 10, 0)) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0) * CFrame.Angles(-0.2, 0, 0)
		return p
	end
	-- Traffic as it is round the box, for a while before.
	local dt = 1 / 15
	local p = put(0)
	for _ = 1, 25 / dt do
		clock += dt
		roads(dt, cam.CFrame.Position, p, false)
		city(dt, cam.CFrame.Position, clock)
	end
	local line = { Vector3.new(path[1][1], path[1][3], path[1][2]) }
	for _, c in r.cps do
		table.insert(line, Vector3.new(c[1], c[2], c[3]))
	end
	local courses = {}
	for _, n in WorldLife._nets() do
		local own = {}
		for _, q in line do
			local l = n.frame:PointToObjectSpace(q)
			table.insert(own, { l.X, l.Z, n.name == "world" })
		end
		courses[n.name] = RaceCourse.build(n, own)
	end
	if not keep then
		WorldLife.clearCourse(line)
	end
	local function on(c)
		local course = courses[c.net.name]
		return c.shown and c.idle <= 0 and not c.taken and course and RaceCourse.on(course, c.along, c.line, c.s)
	end
	local first, onto, faded, turned, nearest, met = 0, 0, 0, 0, math.huge, 0
	local was, fading, from = {}, {}, {}
	for _, c in WorldLife._cars do
		if on(c) then
			first += 1
			was[c] = true
		end
	end
	local clearAt, queue = nil, 0
	for k = 1, (3 + total / SPEED) / dt do
		clock += dt
		local s = math.max(0, k * dt - 3) * SPEED
		p = put(math.min(s, total))
		roads(dt, cam.CFrame.Position, p, false)
		city(dt, cam.CFrame.Position, clock)
		local n, waiting = 0, 0
		for _, c in WorldLife._cars do
			local is = on(c)
			if is then
				n += 1
				if not was[c] and k > 60 then
					onto += 1
					print("  onto", r.id, c.uid, c.net.name, c.along, c.line, math.floor(c.s), c.dir, "from", from[c], "t", math.floor(k * dt * 10) / 10 - 3)
				end
				if (c.gone or 0) < 0.8 and s > 0 then
					local d = (c.shown.Position - p).Magnitude
					nearest = math.min(nearest, d)
					if d < 40 then
						met += 1
						if d < 30 then
							print("  near", r.id, c.uid, c.along, c.line, math.floor(c.s), c.dir, `v{math.floor(c.v)} gone {c.gone} bend {c.bend ~= nil} {math.floor(d)} studs at {math.floor(k * dt * 10) / 10 - 3}`)
						end
					end
				end
			elseif was[c] and c.shown and not fading[c] then
				turned += 1
			end
			if c.gone and not fading[c] then
				faded += 1
			end
			from[c] = `{c.along}{c.line} {math.floor(c.s)} {c.dir} v{math.floor(c.v)} hold {c.hold} bend {c.bend ~= nil}`
			fading[c] = c.gone ~= nil or nil
			was[c] = is or nil
			if not is and c.hold and c.v < 1 and c.shown then
				waiting += 1
			end
		end
		queue = math.max(queue, waiting)
		if n == 0 and not clearAt then
			clearAt = k * dt - 3
		end
	end
	WorldLife.clearCourse(nil)
	local moved = 0
	local v0 = {}
	for _ = 1, 40 / dt do
		clock += dt
		roads(dt, cam.CFrame.Position, p, false)
		city(dt, cam.CFrame.Position, clock)
	end
	for _, c in WorldLife._cars do
		if c.gone then
			bad += 1
			print("PROBLEM still faded after", c.uid)
		end
		if on(c) then
			moved += 1
		end
	end
	local city = {}
	for name, c in courses do
		local n = 0
		for _ in c.crossings do
			n += 1
		end
		table.insert(city, `{name} {n} crossings`)
	end
	print(string.format("%-10s %5.0f studs (%s): %d cars on it at the start, clear %s; turned off %d, faded %d, came onto it %d; nearest to the racer %.0f studs (%d car-frames within 40); most waiting at its lights %d; %d back on it 40 s after", r.id, total, table.concat(city, ", "), first, if clearAt then string.format("%.1f s after GO", clearAt) else "NEVER", turned, faded, onto, nearest, met, queue, moved))
end
print(if bad == 0 then "racecourse: done" else `racecourse: {bad} problems`)

--!strict
-- Other players' towns come to life too: their cars drive round their roads, as the owner sees them
-- (client/TownLife runs the owner's own town from their save). Without this a visited town's cars
-- sat where the server parks them, full size and nose to tail in the road, looking like a pile-up.
--
-- The server publishes what's needed on each town's folder (server/TownView "Life": roads,
-- buildings, cars with their PI and stalled state, the town's traffic pace) and the lane out to the
-- world's roads ("Link"). Here the nearest other town or two run the same traffic sim
-- (Shared.Game.scene_traffic_sim) and move the server's car models, at their town size; its cars
-- not out on the road (past the cap) are hidden. Like TownLife, it only ever moves models on this
-- player's screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local lualib = require(Game:WaitForChild("lualib_bundle")) :: any
local data = require(Game:WaitForChild("data")) :: any
local placement = require(Game:WaitForChild("placement")) :: any
local sim = require(Game:WaitForChild("scene_traffic_sim")) :: any
local walk = require(Game:WaitForChild("walkGraph")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail"))
local Crashes = require(script.Parent:WaitForChild("Crashes"))
local Detail = require(script.Parent:WaitForChild("Detail"))

local AwayLife = {}

local S = Catalog.SCALE
local HIDDEN = CFrame.new(0, -10000, 0)
-- As TownLife: buses run the school routes, beaters under LOW_PI live at the trailers.
local SCHOOLS = { "school", "highschool", "university" }
local LOW_PI = 40
-- Cars out on a visited town's roads at once (fewer than the owner's own 30), and how many towns.
local MAX_CARS = 18
local MAX_CARS_LOW = 10
local TOWNS = 2
local TOWNS_LOW = 1
-- How near the camera a town's middle must be to run (a town reaches ~560 from its middle).
local NEAR = 1100
local FAR = 1300 -- ...and how far before it stops again

local function map(t: { [string]: any }): any
	local m = lualib.__TS__New(lualib.Map)
	for k, v in t do
		m:set(k, v)
	end
	return m
end

type Town = {
	folder: Folder,
	origin: Vector3,
	traffic: any,
	key: string, -- the Life/Link text last read
	scale: { [string]: number },
	details: { [string]: CarDetail.Detail },
	easing: { [string]: { from: CFrame, left: number } },
	hidden: { [string]: boolean },
}

local running: { [Folder]: Town } = {}

-- The town's traffic set from what its folder publishes (again whenever that changes).
local function update(t: Town)
	local life = t.folder:GetAttribute("Life")
	local link = t.folder:GetAttribute("Link")
	local key = `{life}|{link}`
	if key == t.key or type(life) ~= "string" then
		return
	end
	t.key = key
	local ok, info: any = pcall(HttpService.JSONDecode, HttpService, life :: string)
	if not ok or type(info) ~= "table" then
		return
	end
	local roads = table.clone(info.roads or {})
	if type(link) == "string" and link ~= "" then
		for _, k in string.split(link, ";") do
			table.insert(roads, k)
		end
	end
	local buildings = info.buildings or {}
	t.traffic:setTown(roads, buildings, placement.turnOf)
	local cars: { any } = info.cars or {}
	local pace = tonumber(info.pace) or 1
	local order: { any } = table.clone(cars)
	table.sort(order, function(a, b)
		return (a.pi or 0) < (b.pi or 0)
	end)
	local slow: { [string]: boolean } = {}
	for i = 1, math.ceil(#order / 3) do
		slow[order[i].uid] = true
	end
	local specs = {}
	for _, c in cars do
		local def = data.carDef(c.model)
		local size = (Catalog.TOWN_SIZE or {})[c.model] or { 0.8, 0.45, 0.8 }
		local pi = c.pi or 30
		t.scale[c.uid] = size[3]
		table.insert(specs, {
			uid = c.uid,
			len = size[1],
			wid = size[2],
			cruise = (1.1 + pi / 45) * pace,
			stalled = c.stalled == true,
			low = pi < LOW_PI or slow[c.uid] == true,
			favors = if def and def.body == "bus" then SCHOOLS else nil,
		})
	end
	local cap = if Detail.low() then MAX_CARS_LOW else MAX_CARS
	local max = math.min(cap, math.max(3, math.floor(#roads * 0.5)))
	-- Stalled cars first (the sim keeps them), then the rest in order, up to the cap.
	local kept = {}
	for pass = 1, 2 do
		for _, sp in specs do
			if #kept < max and (sp.stalled == true) == (pass == 1) then
				table.insert(kept, sp)
			end
		end
	end
	t.traffic:setCars(kept, max)
	local homes = {}
	for _, b in buildings do
		if b.car then
			homes[b.car] = b.uid
		end
	end
	t.traffic.homes = map(homes)
end

local function start(folder: Folder): Town
	local traffic = lualib.__TS__New(sim.Traffic)
	traffic.walkers = walk.pedestrianCrossings
	local t: Town = {
		folder = folder,
		origin = folder:GetAttribute("Origin") :: any,
		traffic = traffic,
		key = "",
		scale = {},
		details = {},
		easing = {},
		hidden = {},
	}
	update(t)
	return t
end

-- Moves a town's cars on by dt and draws them where its sim has them.
local function step(t: Town, dt: number, eye: Vector3)
	update(t)
	t.traffic:step(dt)
	local cars = t.folder:FindFirstChild("Cars")
	if not cars then
		return
	end
	for _, m in cars:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local a = t.traffic.agents:get(m.Name)
		if not a then
			-- Not out on the road: hidden (re-checked every frame, as the server parks its models
			-- again whenever the town changes).
			if m:GetPivot().Position.Y > HIDDEN.Position.Y + 1 then
				m:PivotTo(HIDDEN)
			end
			continue
		end
		local k = (t.scale[m.Name] or 0.8) * math.max(0.01, a.show)
		if math.abs(m:GetScale() - k) > 0.001 then
			m:ScaleTo(k)
		end
		local tilt = if a.stalled and a.tow == 0 then 0.06 else 0
		local at = t.origin + Vector3.new(a.x * S, 0.02 * S, a.z * S)
		local pose = CFrame.new(at) * CFrame.Angles(0, a.yaw, 0) * CFrame.Angles(0, 0, tilt)
		-- Knocked aside by a player's car (client/Crashes), it eases back into its lane after.
		local back = t.easing[m.Name]
		local shown = if back then back.from:Lerp(pose, 1 - math.clamp(back.left / 1.2, 0, 1) ^ 2) else pose
		local crashed = Crashes.car(`away:{m.Name}`, m, shown, pose, dt)
		if crashed then
			a.v = 0
			shown = crashed
			t.easing[m.Name] = { from = crashed, left = 1.2 }
		elseif back then
			back.left -= dt
			if back.left <= 0 then
				t.easing[m.Name] = nil
			end
		end
		m:PivotTo(shown)
		local d = t.details[m.Name]
		if not d or d.model ~= m then
			d = CarDetail.track(m)
			t.details[m.Name] = d
		end
		if d then
			CarDetail.lod(d, (at - eye).Magnitude)
			CarDetail.wheels(d, m:GetPivot(), dt)
		end
	end
end

-- Puts every car of a town that isn't running out of sight. The server parks them full size,
-- sideways across the road and nose to tail (TownView._renderCars), which from a distance looked
-- like cars stuck all over the roads; a town's cars only show while its traffic drives them.
local function hideCars(folder: Folder)
	local cars = folder:FindFirstChild("Cars")
	if not cars then
		return
	end
	for _, m in cars:GetChildren() do
		if m:IsA("Model") and m:GetPivot().Position.Y > HIDDEN.Position.Y + 1 then
			m:PivotTo(HIDDEN)
		end
	end
end

-- Stops running a town: its cars go out of sight (not left frozen mid-road, nor back on the
-- server's parked spots).
local function stop(t: Town)
	running[t.folder] = nil
	for _, d in t.details do
		Crashes.drop(`away:{d.model.Name}`)
	end
	if t.folder.Parent then
		hideCars(t.folder)
	end
end

-- How often the towns that aren't running are checked again (the server parks their cars again
-- whenever the town changes, and cars stream in at the server's spots).
local HIDE_EVERY = 0.5
local hideLeft = 0

-- One frame: the nearest other towns to the camera run, the rest stop.
function AwayLife.step(dt: number, eye: Vector3)
	local towns = workspace:FindFirstChild("Towns")
	if not towns then
		return
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId
	local near: { { f: Folder, d: number } } = {}
	local others: { Folder } = {}
	for _, f in towns:GetChildren() do
		if not f:IsA("Folder") or f:GetAttribute("Owner") == me then
			continue
		end
		table.insert(others, f)
		local o = f:GetAttribute("Origin")
		if typeof(o) ~= "Vector3" or type(f:GetAttribute("Life")) ~= "string" then
			continue
		end
		local d = Vector2.new(o.X - eye.X, o.Z - eye.Z).Magnitude
		if d < (if running[f] then FAR else NEAR) then
			table.insert(near, { f = f, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local keep: { [Folder]: boolean } = {}
	for i = 1, math.min(#near, if Detail.low() then TOWNS_LOW else TOWNS) do
		keep[near[i].f] = true
	end
	for f, t in running do
		if not keep[f] or not f.Parent then
			stop(t)
		end
	end
	hideLeft -= dt
	if hideLeft <= 0 then
		hideLeft = HIDE_EVERY
		for _, f in others do
			if not keep[f] then
				hideCars(f)
			end
		end
	end
	for f in keep do
		local t = running[f]
		if not t then
			t = start(f)
			running[f] = t
		end
		step(t, dt, eye)
	end
end

-- For the emulator.
AwayLife._running = running

function AwayLife.start()
	RunService.RenderStepped:Connect(function(rawDt: number)
		local cam = workspace.CurrentCamera
		if cam then
			AwayLife.step(math.min(rawDt, 0.1), cam.CFrame.Position)
		end
	end)
end

return AwayLife

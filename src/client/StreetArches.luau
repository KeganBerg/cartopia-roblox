--!strict
-- Draws the Themed Streets (shared/ThemedStreets) of every town near you: the arch with the street's
-- name where it starts and ends, and strings of flags over the road between, from the smooth shapes in
-- tools/models/props/streets.mjs. server/TownView says where on the town's folder (attribute
-- "Streets"). They're on this screen only, in the way of nothing: cars, people and taps go through.
--
-- When a street of your own forms, or reaches its bigger pay, its arches rise out of the pavement and
-- its name comes up with what it pays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Themed = require(Shared:WaitForChild("ThemedStreets")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local SignKit = require(script.Parent.SignKit) :: any
local Detail = require(script.Parent.Detail)
local Prefs = require(script.Parent.Prefs) :: any

local StreetArches = {}

local GROUND = 0.7 -- the sidewalk's top, over the town's ground
local REACH, REACH_LOW = 1500, 800 -- how far off a town's arches are drawn (its middle, in studs)
local RISE = 0.9 -- seconds an arch takes to come up
local ROLES = {
	arch = { "post", "board", "trim" },
	flags = { "post", "trim", "rope", "a", "b", "c" },
}

local function colour(theme: any, role: string): Color3
	local hex = if role == "rope" then "#e8ecf2"
		elseif role == "a" then theme.flags[1]
		elseif role == "b" then theme.flags[2]
		elseif role == "c" then theme.flags[3] or theme.flags[1]
		else theme[role]
	return Color3.fromHex(hex)
end

-- Whether its shapes are in (nothing stands there until they are: a grey box over a road would read
-- as a glitch).
function StreetArches.ready(kind: string, lanes: number): boolean
	for _, role in ROLES[kind] do
		local name = `streets:{kind}{lanes}:{role}`
		if not Builder.has(name) or not Builder.complete(name) then
			return false
		end
	end
	return true
end

-- One arch or string of flags, standing at `at` (the middle of the road, on the pavement), the road
-- running along its z.
function StreetArches.build(stand: any, at: CFrame): Model
	local theme = Themed.BY_ID[stand.theme]
	local model = Instance.new("Model")
	model.Name = if stand.kind == "arch" then "StreetArch" else "StreetFlags"
	for _, role in ROLES[stand.kind] do
		local piece = Builder.build(`streets:{stand.kind}{stand.lanes}:{role}`)
		for _, p in if piece then piece:GetDescendants() else {} do
			if p:IsA("BasePart") then
				p.Name = role
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
				p.CastShadow = role ~= "rope"
				p.Material = Enum.Material.SmoothPlastic
				p.Color = colour(theme, role)
				p.CFrame = at * p.CFrame
				p.Parent = model
			end
		end
		if piece then
			piece:Destroy()
		end
	end
	if stand.kind == "arch" then
		-- The name on both faces, standing off the board a little in the trim's colour.
		local wide, tall = if stand.lanes == 2 then 30 else 14.6, if stand.lanes == 2 then 4.3 else 3.5
		for _, out in { 0, math.pi } do
			local face = at * CFrame.Angles(0, out, 0) * CFrame.new(0, 15.05, -0.56)
			SignKit.letters(model, face, wide, tall, theme.name, { tc = Color3.new(1, 1, 1), ts = Color3.fromHex("#14171d"), side = Color3.fromHex(theme.trim), layers = if Detail.low() then 1 else 3, step = 0.07 })
		end
	end
	return model
end

type Town = { folder: Instance, text: string, out: Folder, models: { [string]: Model } }
local home: Folder? = nil
local towns: { [Instance]: Town } = {}
local rising: { { model: Model, parts: { { p: BasePart, cf: CFrame } }, t: number } } = {}

local function rise(model: Model)
	local parts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, { p = p, cf = p.CFrame })
			p.CFrame = p.CFrame - Vector3.new(0, 20, 0)
		end
	end
	table.insert(rising, { model = model, parts = parts, t = 0 })
end

local function stepRising(dt: number)
	for i = #rising, 1, -1 do
		local r = rising[i]
		r.t += dt / RISE
		-- (Up, a touch past its place, and settled.)
		local k = math.min(1, r.t) - 1
		local up = 1 + 2.1 * k ^ 3 + 1.1 * k ^ 2
		for _, e in r.parts do
			e.p.CFrame = e.cf - Vector3.new(0, 20 * (1 - up), 0)
		end
		if r.t >= 1 or not r.model.Parent then
			table.remove(rising, i)
		end
	end
end

-- Brings one town's arches in line with what its folder says. Returns false while shapes are missing.
local function update(t: Town, mine: boolean, first: boolean): boolean
	local origin, tile, grid = t.folder:GetAttribute("Origin"), t.folder:GetAttribute("TileSize"), t.folder:GetAttribute("Grid")
	if typeof(origin) ~= "Vector3" or type(tile) ~= "number" or type(grid) ~= "number" then
		return false
	end
	local keep: { [string]: boolean } = {}
	local all = true
	for _, s in Themed.read(t.text) do
		local key = `{s.theme},{s.kind},{s.axis},{s.x},{s.z},{s.lanes}`
		keep[key] = true
		if t.models[key] then
			continue
		end
		if not StreetArches.ready(s.kind, s.lanes) then
			all = false
			continue
		end
		local at = CFrame.new((origin :: Vector3) + Vector3.new((s.x - (grid - 1) / 2) * tile, GROUND, (s.z - (grid - 1) / 2) * tile))
			* CFrame.Angles(0, if s.axis == "x" then math.pi / 2 else 0, 0)
		local model = StreetArches.build(s, at)
		t.models[key] = model
		if mine and not first and not (Prefs.reduceMotion and Prefs.reduceMotion()) then
			rise(model)
		end
		model.Parent = t.out
	end
	for key, m in t.models do
		if not keep[key] then
			m:Destroy()
			t.models[key] = nil
		end
	end
	return all
end

-- Once in a while: the towns in reach, drawn or taken away.
function StreetArches.look(eye: Vector3)
	local all = workspace:FindFirstChild("Towns")
	local seen: { [Instance]: boolean } = {}
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId
	local reach = if Detail.low() then REACH_LOW else REACH
	for _, f in if all then all:GetChildren() else {} do
		local origin = f:GetAttribute("Origin")
		local mine = f:GetAttribute("Owner") == me
		if typeof(origin) ~= "Vector3" then
			continue
		end
		-- (Your own always: the town view looks from far off.)
		if not mine and ((origin :: Vector3) - eye).Magnitude > reach then
			continue
		end
		seen[f] = true
		local text = f:GetAttribute("Streets")
		local t = towns[f]
		local first = t == nil or t.text == "?"
		if not t then
			local out = Instance.new("Folder")
			out.Name = f.Name
			out.Parent = home
			t = { folder = f, text = "?", out = out, models = {} }
			towns[f] = t
		end
		if type(text) == "string" and text ~= t.text then
			t.text = text
			if not update(t, mine, first) then
				t.text = "?" -- (tried again next time round)
			end
		end
	end
	for f, t in towns do
		if not seen[f] then
			t.out:Destroy()
			towns[f] = nil
		end
	end
end

-- The street among `after`'s whose shops earn more than any of them did in `before`, if there is one
-- (shared/ThemedStreets.find on each).
function StreetArches.grown(before: any, after: any): any
	for _, st in after.streets do
		if st.pay > 0 then
			local was = 0
			for _, uid in st.uids do
				local o = before.of[uid]
				if o and o.theme == st.theme then
					was = math.max(was, o.pay)
				end
			end
			if st.pay > was then
				return st
			end
		end
	end
	return nil
end

function StreetArches.start()
	local folder = Instance.new("Folder")
	folder.Name = "StreetArches"
	folder.Parent = workspace
	home = folder
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		if #rising > 0 then
			stepRising(dt)
		end
		wait -= dt
		if wait <= 0 then
			wait = 0.5
			local cam = workspace.CurrentCamera
			if cam then
				StreetArches.look(cam.CFrame.Position)
			end
			-- (Their full-detail shapes, when they've come since one was built: a little now and then.)
			for _, t in towns do
				for _, m in t.models do
					for _, p in m:GetChildren() do
						if p:IsA("BasePart") then
							Builder.sharpenPart(p)
						end
					end
				end
			end
		end
	end)

	-- The name coming up when one of yours forms or grows.
	local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
	local Remote = require(script.Parent.Remote) :: any
	local PlaceBanner = require(script.Parent.PlaceBanner) :: any
	local last: any, buildings: any, roads: any = nil, nil, nil
	Remote.changed:Connect(function()
		local s = store.useGame.getState()
		if not s.buildings or not s.roads or (s.buildings == buildings and s.roads == roads) then
			return
		end
		buildings, roads = s.buildings, s.roads
		local now = Themed.find(buildings, roads)
		local st = last and StreetArches.grown(last, now)
		last = now
		if st then
			PlaceBanner.show(st.theme.name, `Every shop on it earns {Themed.payText(st.pay)} coins`)
		end
	end)
end

return StreetArches

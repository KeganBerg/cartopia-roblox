--!nocheck
-- The city's service vehicles and motorbikes roll their wheels in traffic (client/CarDetail):
-- each is built, moved along the road a second, and its wheel pieces are checked turned.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/svcwheels.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
local Catalog = emu.require(RS.Shared.Models.Catalog)
local CarDetail = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.CarDetail)

local bad = 0
for _, id in { "svc:police", "svc:ambulance", "svc:bus", "svc:boxtruck", "svc:garbage", "svc:snowplow", "fireline", "bike:zippy", "bike:baron" } do
	local m = Builder.build(id)
	if not m then
		print(`  FAIL {id}: not built`)
		bad += 1
		continue
	end
	m.Parent = game.Workspace
	m:SetAttribute("Model", if id:sub(1, 5) == "bike:" then id:sub(6) else id)
	m:SetAttribute("Build", id)
	local d = CarDetail.track(m)
	m:ScaleTo(0.8)
	local names = {}
	for _, n in Catalog.WHEELS[id] or {} do
		names[tostring(n)] = true
	end
	local function wheelUps()
		local t = {}
		for _, p in m:GetChildren() do
			if names[p.Name] then
				t[p.Name] = p.CFrame.UpVector
			end
		end
		return t
	end
	local before = wheelUps()
	local cf = CFrame.new(0, 0, 0)
	for _ = 1, 30 do
		cf = cf * CFrame.new(0, 0, 1) -- 60 studs a second along the car's nose (+Z)
		m:PivotTo(cf)
		CarDetail.wheels(d, cf, 1 / 60)
	end
	local after = wheelUps()
	local turned, n = 0, 0
	for k, up in before do
		n += 1
		if after[k] and up:Dot(after[k]) < 0.99 then
			turned += 1
		end
	end
	local ok = n >= 2 and turned == n
	if not ok then
		bad += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {id}: {turned} of {n} wheel pieces rolled`)
end
assert(bad == 0, `{bad} vehicles' wheels didn't roll`)
print("svcwheels: all ok")

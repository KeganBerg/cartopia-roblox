--!nocheck
-- Films the line outside the nightclub moving up as its front is let in (client/TownLife inLine), for
-- tools/emulate/film.mjs, and prints how far shoes flat on the ground slide and how close two get.
--
--   lune run tools/emulate/queue.luau build/place.rbxl build/queue.json
--
-- PEOPLE=5, SECONDS=16, FPS=30 (moved at 60 all the same).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, Instance = roblox.Vector3, roblox.Instance
local PEOPLE, SECONDS, FPS = tonumber(process.env.PEOPLE or "") or 5, tonumber(process.env.SECONDS or "") or 16, tonumber(process.env.FPS or "") or 30
local emu = Emu.load(process.args[1])
local game = emu.game
require("./faces")(emu)
local RS = game:GetService("ReplicatedStorage")
local clock = emu.require(RS.Shared.Game.clock)
local NOW = 1760000000000
while not (clock.isNight(NOW) and clock.isNight(NOW + 60000)) do
	NOW += 10000
end
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local TownLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
local Gui = require("./gui")
local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local club = { dest = { kind = "club", key = "club", def = "club" }, center = { 0, 0 }, turn = 0 }
local LOOKS = { { "human", "jacket", "short" }, { "blocky", "hoodie", "spiky" }, { "human", "tee", "ponytail" }, { "blocky", "polo", "cap" }, { "human", "stripe", "curly" } }
local people, q = {}, {}
for n = 1, PEOPLE do
	local p = TownLife._person(`p{n * 7919}`, "1", { 0, 0 })
	local l = LOOKS[(n - 1) % #LOOKS + 1]
	p.look.body, p.look.top, p.look.hair, p.look.woman = l[1], l[2], l[3], n == 3
	p.type, p.state, p.queue, p.sit = "walker", "queue", "club", false
	-- (Where they'd join: along the pavement past the line's end.)
	p.pos = { -0.5 + (n - 1) * 0.3 + 0.9 + n * 0.25, 0.95 }
	p.dogPos, p.heading, p.stride = { 0, 0 }, -math.pi / 2, n * 1.3
	p.fig = TownLife._figure(p, folder)
	people[n], q[n] = p, p
end
TownLife._queues.club = q
local floor = Instance.new("Part")
floor.Size, floor.CFrame, floor.Color = Vector3.new(60, 1, 24), roblox.CFrame.new(0, -0.5, 8), roblox.Color3.fromRGB(150, 150, 156)
floor.Parent = folder
local parts, frames, order = {}, {}, {}
local was, slid, on, most, close, spin = {}, 0, 0, 0, math.huge, 0
for f = 0, SECONDS * 60 - 1 do
	TownLife._club(club, 1 / 60)
	local list, cfs = {}, {}
	for _, p in people do
		if p.state == "walk" and not p.steps[p.si] then
			p.state = "inside"
		end
		local h = p.heading
		if p.state ~= "inside" then
			TownLife._updatePerson(nil, nil, p, 1 / 60, true)
		end
		spin = math.max(spin, math.abs(math.atan2(math.sin(p.heading - h), math.cos(p.heading - h))) * 60)
		TownLife._draw(Vector3.zero, p, f / 60, nil, list, cfs)
	end
	for i, x in list do
		x.CFrame = cfs[i]
	end
	for i, p in people do
		for _, b in p.fig.bits do
			if b.foot and b.part.Size.Y < 0.1 then
				local cf = b.part.CFrame
				local flat = p.state ~= "inside" and cf.UpVector.Y > 0.9995 and cf.Position.Y - b.part.Size.Y / 2 < 0.015
				if flat and was[b] then
					local d = (cf.Position - was[b]).Magnitude
					slid += d
					on += 1 / 60
					most = math.max(most, d * 60)
				end
				was[b] = if flat then cf.Position else nil
			end
		end
		for k = i + 1, #people do
			local o = people[k]
			if p.state ~= "inside" and o.state ~= "inside" then
				close = math.min(close, 10 * math.sqrt((p.pos[1] - o.pos[1]) ^ 2 + (p.pos[2] - o.pos[2]) ^ 2))
			end
		end
	end
	if f % (60 // FPS) == 0 then
		if f == 0 then
			for _, d in folder:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(order, d)
					table.insert(parts, Gui.partOf(d))
				end
			end
		end
		local row = {}
		for i, d in order do
			for j, c in { d.CFrame:GetComponents() } do
				row[(i - 1) * 12 + j] = math.round(c * 10000) / 10000
			end
		end
		table.insert(frames, row)
	end
end
print(string.format("shoes on the ground slide %.2f studs a second (most %.1f); nearest two people %.1f studs; fastest turn %.1f rad/s", slid / on, most, close, spin))
fs.writeFile(process.args[2], serde.encode("json", { fps = FPS, parts = parts, frames = frames, width = 30 }))

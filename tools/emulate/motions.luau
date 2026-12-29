--!nocheck
-- Films townspeople moving, for tools/emulate/film.mjs to draw: a line of them, each doing one thing.
--
--   lune run tools/emulate/motions.luau build/place.rbxl build/motions.json walk,jog,stand,sit,wave
--   node tools/emulate/film.mjs <folder with three and playwright> build/motions.json build/motions.mp4
--
-- Each move is shown by both body styles, side by side. "walk", "jog", "stand" and "sit" are drawn as
-- the town draws them (client/TownLife); any other is that clip by name (shared/PeopleMoves).
-- (skate, clasped, ski, poling, swim, paddle, guard, dance and fan:<pose> are the ones worked out as they go.)
-- "trip": sets off, round a corner, stops, turns round where they stand and sits (client/TownLife's own moving).
-- SECONDS=4, FPS=60. It also says how far a shoe slides while it's on the ground.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place, out, what = process.args[1], process.args[2], process.args[3] or "walk,jog,stand,sit,wave"
local SECONDS, FPS = tonumber(process.env.SECONDS or "") or 4, tonumber(process.env.FPS or "") or 60
local FROM = tonumber(process.env.FROM or "") or 0
local GAP = tonumber(process.env.GAP or "") or 3.6
local TURN = math.rad(tonumber(process.env.TURN or "") or 0)
local emu = Emu.load(place)
local game = emu.game
require("./faces")(emu)
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local TownLife = emu.require(Client.TownLife)
local PeopleMotion = Client:FindFirstChild("PeopleMotion") and emu.require(Client.PeopleMotion)
local Gui = require("./gui")

local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local LOOKS = {
	{ "human", "jacket", "short", false, nil, false },
	{ "blocky", "hoodie", "spiky", false, nil, false },
	{ "human", "tee", "ponytail", true, nil, true },
	{ "blocky", "polo", "cap", false, nil, true },
	{ "human", "stripe", "curly", true, nil, false },
	{ "blocky", "jacket", "ponytail", true, nil, false },
	{ "human", "hoodie", "beanie", false, nil, false },
	{ "blocky", "tee", "curly", false, nil, false },
	{ "human", "tee", "long", true, "skirt", false },
	{ "blocky", "stripe", "bun", true, "skirt", false },
}
local people, seats = {}, {}
local doing = string.split(what, ",")
local both = process.env.STYLE == nil
for i, d in doing do
	for j = 1, if both then 2 else 1 do
		local n = #people + 1
		local l = LOOKS[if both then (n - 1) % #LOOKS + 1 else ((i - 1) * 2 + (if process.env.STYLE == "human" then 0 else 1)) % #LOOKS + 1]
		local p = TownLife._person(`p{n * 7919}`, "1", { 0, 0 })
		p.look.body, p.look.top, p.look.hair, p.look.woman, p.look.skirt, p.look.shorts = l[1], l[2], l[3], l[4], l[5], l[6]
		if l[3] ~= "beanie" then
			p.colors.hair = ({ "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c" })[n % 5 + 1]
		end
		p.type = if d == "jog" then "jogger" elseif d == "dog" then "dog" else "walker"
		p.state = if d == "walk" or d == "jog" or d == "dog" then "walk" else "linger"
		p.sit = string.sub(d, 1, 3) == "sit"
		p.stride = n * 1.1
		p.heading = TURN
		if d == "trip" then
			p.state, p.speed = "walk", 0.78
			p.steps, p.si = { { p = { 0, 1.4 } }, { p = { 1.4, 1.4 } } }, 1
			p.dest = { kind = "park", key = "x", def = "bench" }
		end
		p.fig = TownLife._figure(p, folder)
		people[n] = { p = p, d = d, n = n }
	end
end
for _, q in people do
	q.x = (q.n - (#people + 1) / 2) * GAP
	if q.p.sit then
		local seat = Instance.new("Part")
		seat.Size = Vector3.new(2.6, 0.3, 1.3)
		seat.CFrame = CFrame.Angles(0, 0, 0) * CFrame.new(q.x, 2.88 - 0.72, 0) * CFrame.Angles(0, TURN, 0) * CFrame.new(0, 0, -0.35)
		seat.Color = roblox.Color3.fromRGB(140, 94, 58)
		seat.Parent = folder
		-- (Where the town's benches are: people.luau has the same seat.)
		seat.CFrame += Vector3.new(0, 0.72, 0)
	end
end

local S, K = 10, 5.3 / 0.69
local frames, parts, order = {}, {}, nil
local slide = {}
local clockNow = 100 + FROM
for f = 0, SECONDS * FPS - 1 do
	local now = clockNow + f / FPS
	for _, q in people do
		local p = q.p
		if q.d == "trip" then
			if f == 0 then
				p.pos = { q.x / S, 0 }
				for _, s in p.steps do
					s.p[1] += q.x / S
				end
			end
			if p.state == "walk" and p.steps[p.si] then
				TownLife._updatePerson(nil, nil, p, 1 / FPS, false)
			elseif p.state == "walk" then
				p.state, p.v, p.left, p.face, p.timer, q.since = "linger", 0, 0, -math.pi / 2, 1e9, now
			else
				TownLife._updatePerson(nil, nil, p, 1 / FPS, false)
				p.sit = now - q.since > 1.4
			end
		else
			p.pos = { q.x / S, 0 }
		end
		if q.d == "trip" then
			-- (Nothing goes by under them: they go.)
		elseif p.state == "walk" then
			-- (On a treadmill: the ground would go by at this speed.)
			local v = if p.type == "jogger" then 9 else 4.5
			q.gone = (q.gone or 0) + v / FPS
			p.stride += v / FPS / K * (if p.type == "jogger" then 10 else 14)
			p.dogPos = { p.pos[1] + 0.2 * math.cos(TURN) + 0.3 * math.sin(TURN), 0.3 * math.cos(TURN) }
			p.dogHeading = TURN
		end
		local list, cfs = {}, {}
		if q.d == "trip" or q.d == "walk" or q.d == "jog" or q.d == "stand" or q.d == "sit" or q.d == "dog" then
			TownLife._draw(Vector3.zero, p, now, nil, list, cfs)
		elseif q.d == "skate" or q.d == "clasped" then
			local pose, w = PeopleMotion.skate(p.fig, now * 2.4 + q.n, q.d == "clasped")
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN + w * 0.1, 0) * CFrame.new(w * 0.3, 0, 0) * CFrame.Angles(0, 0, -w * 0.05), pose, nil, list, cfs)
		elseif q.d == "swim" or q.d == "paddle" then
			TownLife.pose(p.fig, CFrame.new(q.x, 2, 0) * CFrame.Angles(0, TURN, 0) * CFrame.new(0, 0, -2.4) * CFrame.Angles(1.45, 0, 0), PeopleMotion.swim(now + q.n, q.d == "paddle", TownLife.LEG), nil, list, cfs)
		elseif q.d == "ski" or q.d == "poling" then
			-- (Turn after turn, or shuffling along on the flat.)
			local lean = if q.d == "ski" then math.sin(now * 2) * 0.5 else 0
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN, 0) * CFrame.Angles(0, 0, -lean), PeopleMotion.ski(p.fig, if q.d == "ski" then 0.6 else 0.18, lean, if q.d == "ski" then 0 else math.sin(now * 4.2)), nil, list, cfs)
		elseif q.d == "guard" then
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN, 0), PeopleMotion.guard(p.fig, true, now, 7), nil, list, cfs)
		elseif string.sub(q.d, 1, 4) == "fan:" then
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN, 0), emu.require(Client.Raceway)._fan(string.sub(q.d, 5), now, q.n), nil, list, cfs)
		elseif q.d == "dance" then
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN, 0), emu.require(Client.ClubLife)._dance(q.n, now * 2, math.max(0, 1 - now % 1 * 3), now), nil, list, cfs)
		else
			TownLife.pose(p.fig, CFrame.new(q.x, 0, 0) * CFrame.Angles(0, TURN, 0), PeopleMotion.pose(p.fig, q.d, now, nil, if p.sit then TownLife.SIT_HIP else nil), nil, list, cfs)
		end
		for i, x in list do
			x.CFrame = cfs[i]
		end
		if q.d == "trip" and not p.sit then
			-- (Each shoe flat on the ground, from one picture to the next.)
			for _, b in p.fig.bits do
				if b.foot and b.part.Size.Y < 0.1 then
					local cf = b.part.CFrame
					local flat = cf.UpVector.Y > 0.9995 and cf.Position.Y - b.part.Size.Y / 2 < 0.015
					if q[b] and flat then
						local s = slide[q.n] or { 0, 0, 0 }
						slide[q.n] = { s[1] + (cf.Position - q[b]).Magnitude, s[2] + 1 / FPS, 0 }
					end
					q[b] = if flat then cf.Position else nil
				end
			end
		elseif p.state == "walk" then
			-- The lowest point of each shoe's sole, and whether it stays where it is on the ground.
			for _, b in p.fig.bits do
				if b.foot and b.part.Size.Y < 0.3 then
					local cf, h = b.part.CFrame, b.part.Size / 2
					local low = math.huge
					for _, z in { -h.Z, 0, h.Z } do
						low = math.min(low, (cf * Vector3.new(0, -h.Y, z)).Y)
					end
					local was = q[b]
					if was and cf.UpVector.Y > 0.9995 and was.flat and low < 0.1 then
						local d = math.abs((cf.Position.X * math.sin(TURN) + cf.Position.Z * math.cos(TURN) + q.gone) - was.mid)
						local s = slide[q.n] or { 0, 0, 0 }
						slide[q.n] = { s[1] + d, s[2] + 1 / FPS, math.min(s[3], low) }
					end
					q[b] = { low = low, flat = cf.UpVector.Y > 0.9995, mid = cf.Position.X * math.sin(TURN) + cf.Position.Z * math.cos(TURN) + q.gone }
				end
			end
		end
	end
	if not order then
		order = {}
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(order, d)
				table.insert(parts, Gui.partOf(d))
			end
		end
	end
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f + 1] = row
end
for _, q in people do
	local s = slide[q.n]
	if s and s[2] > 0 then
		print(string.format("%s %s: a shoe flat on the ground slides %.2f studs a second, lowest %.2f", q.p.look.body, q.d, s[1] / s[2], s[3]))
	end
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, width = #people * GAP }))
print(`filmed {#people} people, {#order} parts, {#frames} frames`)

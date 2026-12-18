--!nocheck
-- Draws Meridian Arena (shared/Arena, client/Arena, client/ArenaGame) on its block downtown with
-- the city round it, a game on (players, ball, scoreboards) and the scoreboard card:
--
--   lune run tools/emulate/arena.luau build/place.rbxl
--
-- writes build/arena.json (parts), build/arena-<view>-cam.json and build/arena-<n>-gui.json.
-- AT=<seconds into the game> picks the moment (default: a drive in the 2nd quarter). PHONE=1
-- draws what a phone draws. SIZE=844x390 lays the card out at a phone's size. Cameras are in
-- arena space (x across the court, z along it, y up from the floor), written in the world.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local A = emu.require(RS.Shared.Arena)
local League = emu.require(RS.Shared.HoopsLeague)
local Builder = emu.require(RS.Shared.Models.Builder)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true

local function AW(x, y, z)
	local wx, wz = A.toWorld(x, z)
	return Vector3.new(wx, A.FLOOR + y, wz)
end

-- The game: day 40's (a regular-season game), AT seconds after tip-off.
local DAY = tonumber(process.env.DAY or "40")
local AT = tonumber(process.env.AT or "420")
local NOW = DAY * League.DAY + League.TIP + AT
_G.serverTimeNow = function()
	return NOW
end

-- The city round it: streets, kerbs, sidewalks; towers as plain boxes.
local Metro = emu.require(RS.Shared.Metro)
local ground = Instance.new("Folder")
ground.Name = "Ground"
ground.Parent = game.Workspace
local MID = AW(0, 0, 0)
local function near(x, z, r)
	return (x - MID.X) ^ 2 + (z - MID.Z) ^ 2 < r * r
end
local function part(cf, size, hex, mat)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = Enum.Material[mat or "SmoothPlastic"] or Enum.Material.SmoothPlastic
	p.Parent = ground
	return p
end
if process.env.NO_CITY == nil then
	for _, q in Metro.fixed("summer") do
		if not q.hidden and near(q.x, q.z, 1400) then
			part(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.ry or 0, 0) * CFrame.Angles(q.rx or 0, 0, 0), Vector3.new(q.w, q.h, q.d), q.c, q.m)
		end
	end
	-- Each block's own ground and sidewalks (client/Farmland draws these from Metro.spots), the
	-- plain blocks of them.
	for _, sp in Metro.spots("summer") do
		if near(sp.x, sp.z, 700) then
			local f = CFrame.new(sp.x, sp.y - 0.6, sp.z) * CFrame.Angles(0, sp.yaw or 0, 0) -- (FarmProps.SINK)
			for _, q in sp.pieces do
				if q.s == "Block" and q.w and q.h and q.d then
					part(f * CFrame.new(q.u or 0, q.y or 0, q.v or 0) * CFrame.Angles(0, q.ry or 0, 0), Vector3.new(q.w, q.h, q.d), q.c or "#999999", q.m)
				end
			end
		end
	end
	for _, t in Metro.towers(false) do
		if near(t[1], t[3], 1400) then
			part(CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
		end
	end
end

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
if process.env.PHONE then
	-- (client/Detail: a phone-sized screen.)
	game.Workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(844, 390)
end
local CArena = emu.require(Client.Arena)
local step = CArena.attach()
-- (Every tier from all round; the last eye, the camera's, picks the live fans.)
local EYE = { 30, 9, 30 }
if process.env.EYE then
	local x, y, z = string.match(process.env.EYE, "([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
	EYE = { tonumber(x), tonumber(y), tonumber(z) }
end
local eyes = { { 0, 30, 60 }, { 50, 20, 0 }, { -50, 20, 0 }, { 0, 20, -70 }, { 120, 10, 0 }, EYE }
for _, e in eyes do
	step(AW(e[1], e[2], e[3]), true)
end
-- A sample league table (the server's HoopsTable), so the boards can show it.
game.Workspace:SetAttribute("HoopsTable", '{"day":40,"played":5,"rows":[[1,5,0],[3,4,1],[6,3,2],[2,3,2],[4,2,3],[5,2,3],[7,1,4],[8,0,5]]}')
local okGame, Game = pcall(function() return emu.require(Client:FindFirstChild("ArenaGame")) end)
local gameStep
if okGame and Game and Game.attach then
	gameStep = Game.attach()
	-- Two steps a frame apart, so the players' speeds (their strides) are known.
	local fake = 100
	Game._clock(function()
		return fake
	end)
	gameStep(NOW - 1 / 30, AW(EYE[1], EYE[2], EYE[3]))
	fake += 1 / 30
	gameStep(NOW, AW(EYE[1], EYE[2], EYE[3]))
elseif not okGame then
	print("ArenaGame:", Game)
end
Emu.resumeWaits()
CArena._animate(tonumber(process.env.FAN_T or "1.3"), AW(EYE[1], EYE[2], EYE[3]))

local parts = {}
_G.emuPartNames = process.env.NAMES ~= nil
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/arena.json", serde.encode("json", { parts = parts }))
local per = {}
local total = 0
local af = game.Workspace:FindFirstChild("Arena")
for _, m in (af and af:GetChildren() or {}) do
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	total += n
	if process.env.COUNT then
		print(m.Name, n)
	end
end
if process.env.COUNT then
	local live, plain, nl, np = 0, 0, 0, 0
	for _, seg in CArena._segments do
		if seg.model then
			local n = 0
			for _, d in seg.model:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			if seg.state == "live" then
				live += n
				nl += 1
			else
				plain += n
				np += 1
			end
		end
	end
	local tiers = {}
	for _, seg in CArena._segments do
		tiers[seg.state] = (tiers[seg.state] or 0) + 1
	end
	if process.env.SEGDBG then
		for _, seg in CArena._segments do
			if seg.fans[1].seat.row >= 100 then
				print("courtside", seg.x, seg.z, seg.state, seg.d)
			end
		end
	end
	print(`crowd: live {nl} segments {live} parts, plain {np} segments {plain} parts`, serde.encode("json", tiers))
end
print(`arena: {#parts} parts in the picture, {total} drawn by client/Arena, live fans {CArena._live()}`)

local function cam(name, from, at, fov)
	from, at = AW(from[1], from[2], from[3]), AW(at[1], at[2], at[3])
	fs.writeFile(`build/arena-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 8000 }))
end
cam("aerial", { 420, 300, -260 }, { 0, 0, 0 }, 55)
cam("front", { 190, 12, -40 }, { 40, 22, 0 }, 70)
cam("street", { 150, 7, 90 }, { 60, 18, 0 }, 70)
cam("bowl", { 0, 30, 76 }, { 0, 4, 0 }, 70)
cam("court", { 30, 9, 30 }, { -6, 4, -10 }, 70)
cam("courtside", { 26, 4, 4 }, { 0, 5, -30 }, 70)
cam("basket", { 6, 6, -28 }, { 0, 8, -42 }, 70)
cam("jumbo", { 30, 14, 20 }, { 0, 29, 0 }, 70)
cam("upper", { 70, 46, -10 }, { 0, 6, 0 }, 70)
cam("seats", { 10, 12, 50 }, { 40, 10, 30 }, 70)
cam("concourse", { 72, 4.5, 16 }, { 60, 4, 50 }, 75)
cam("snack", { 66, 4.5, -10 }, { 70, 4, -40 }, 75)
cam("tunnel", { -20, 5, -40 }, { -36, 3, -56 }, 70)
cam("top", { 30, 520, 0.5 }, { 30, 0, 0 }, 60)
cam("pickup", { 30, 10, 122 }, { 0, 6, 150 }, 70)
cam("store", { 58 - 0.6 * 16, 6, -93 + 0.8 * 16 }, { 58, 6, -93 }, 70)
cam("restroom", { -83.8 + 13, 6, 30 }, { -83.8, 7, 30 }, 65)
cam("bar", { 58 - 0.6 * 18, 6, 93 - 0.8 * 18 }, { 58, 5, 93 }, 75)
cam("table", { 0, 7, 12 }, { -26, 2, 0 }, 60)
cam("statue", { 168, 7, 30 }, { 142.5, 11, 42 }, 50)
cam("tent", { 172, 8, -84 }, { 150, 4, -98 }, 60)
cam("rafters", { 0, 20, -50 }, { 0, 40, 0 }, 75)
-- Close-ups of the concourse stands (signs, menus, queues) from the concourse.
for _, st in A.STANDS do
	local nx, nz = st.nx, st.nz
	local tx, tz = -nz, nx
	cam(`stand-{st.id}`, { st.x + nx * 16 + tx * 3, 7, st.z + nz * 16 + tz * 3 }, { st.x, 8, st.z }, 70)
	cam(`blade-{st.id}`, { st.x + nx * 6 + tx * 18, 7.5, st.z + nz * 6 + tz * 18 }, { st.x + nx * 4 + tx * 9, 8, st.z + nz * 4 + tz * 9 }, 60)
	cam(`queue-{st.id}`, { st.x + nx * 12 + tx * 6, 9, st.z + nz * 12 + tz * 6 }, { st.x + nx * 4, 1, st.z + nz * 4 }, 60)
	cam(`rack-{st.id}`, { st.x + nx * 7 + tx * 4, 4.5, st.z + nz * 7 + tz * 4 }, { st.x - tx * 1, 2, st.z - nz * 1 }, 60)
end
cam("boxoffice", { 91 + 8 + 16, 6, -46 + 6 }, { 91 + 8, 6, -46 }, 60)
cam("back", { -150, 30, 30 }, { -91, 26, 0 }, 60)
cam("cart", { 107 + 26 + 6, 6, 64 + 16 }, { 107 + 26, 2.5, 64 }, 60)
cam("brow", { 140, 22, 8 }, { 92, 28, 0 }, 50)
cam("flags", { 150, 9, -34 }, { 125, 15, -13 }, 55)
do
	local dm = A.CONCOURSE_D + 6.5
	local x, z, _, _, tx, tz = A.at(dm, A.around(dm) * 0.5 / 6)
	cam("hang", { x + tx * 14, 5, z + tz * 14 }, { x, A.CEILING - 2.6, z }, 55)
	cam("hang2", { x - tx * 14, 5, z - tz * 14 }, { x, A.CEILING - 2.6, z }, 55)
end
cam("walk", { 175, 9, -20 }, { 100, 12, 0 }, 70)
cam("entrance", { 96, 6, 0 }, { 70, 6, 0 }, 75)
cam("rimS", { 16, 8, -18 }, { 0, 6, -38 }, 65)
cam("rimN", { -16, 8, 18 }, { 0, 6, 38 }, 65)
cam("bench", { -6, 6, -2 }, { -30, 3, -10 }, 70)
cam("atrium", { 101, 6, 6 }, { 91, 19, 0 }, 75)
cam("endball", { 30, 40, -150 }, { 0, 30, -114 }, 55)
cam("benchH", { -20, 4.5, -10 }, { -29.5, 2, -10 }, 70)
cam("benchA", { -20, 4.5, 10 }, { -29.5, 2, 10 }, 70)
cam("benchSide", { -25, 3, -20 }, { -29.5, 2, -10 }, 60)
cam("benchTop", { -24, 16, 0.1 }, { -29.5, 0, 0 }, 70)
cam("fansLow", { -26, 3, 20 }, { -50, 8, 30 }, 70)
cam("fansUp", { 40, 26, -40 }, { 75, 30, -60 }, 70)
cam("fansMid", { 20, 6, 0 }, { 60, 10, 10 }, 70)
cam("courtFans", { 14, 5, -20 }, { 30, 2, 0 }, 65)
print("cameras written")

-- ---------- Screens ----------
-- Each kind of board in the building (the jumbotron's face, a TV, the marquee, a shot clock) laid
-- out flat at its own size in pixels: build/arena-board-<kind>-gui.json (render with an empty
-- scene and SIZE=<w>x<h> as printed).
if okGame and Game and Game._boards then
	local done = {}
	for _, b in Game._boards do
		if done[b.kind] then
			continue
		end
		done[b.kind] = true
		local sg = b.part:FindFirstChild("Board")
		local p = b.part
		local face = sg.Face
		local w, h
		if face == Enum.NormalId.Left or face == Enum.NormalId.Right then
			w, h = p.Size.Z, p.Size.Y
		elseif face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then
			w, h = p.Size.X, p.Size.Z
		else
			w, h = p.Size.X, p.Size.Y
		end
		local W, H = math.floor(w * sg.PixelsPerStud), math.floor(h * sg.PixelsPerStud)
		local scr = Instance.new("ScreenGui")
		local holder = sg:FindFirstChild("Root"):Clone()
		holder.Parent = scr
		-- (render.mjs doesn't do TextScaled: each label gets the size that fits its box.)
		local function fit(node, pw, ph)
			for _, c in node:GetChildren() do
				if c:IsA("GuiObject") then
					local cw = c.Size.X.Scale * pw + c.Size.X.Offset
					local ch = c.Size.Y.Scale * ph + c.Size.Y.Offset
					if c:IsA("TextLabel") and c.TextScaled then
						c.TextScaled = false
						c.TextSize = math.max(6, math.floor(math.min(ch * 0.82, cw / math.max(1, #c.Text * 0.62))))
					end
					fit(c, cw, ch)
				end
			end
		end
		fit(scr, W, H)
		fs.writeFile(`build/arena-board-{b.kind}-gui.json`, serde.encode("json", { nodes = Gui.dump(scr, W, H), bubbles = {} }))
		print(`board {b.kind}: {W}x{H}`)
	end
end

-- (The score card at the top of the screen: tools/emulate/clicks.luau's TOP_SHOTS, top-arena.)

--!nocheck
-- The Old Town park in today's Velora (shared/OldTown, client/OldTown) in the emulator, as a player
-- with these marks sees it, for tools/emulate/render.mjs:
--
--   MARKS=home,neon2,oak,name lune run tools/emulate/oldtown.luau build/place.rbxl <u,y,v> <u,y,v of what's looked at> <out.json> [season]
--
-- (u, v) from the park's middle, y over its lawn. Its trees and lamps are the game's own when the
-- model build has them, else stand-ins. Prints the camera for render.mjs.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local args = process.args
local function three(text)
	local n = string.split(text, ",")
	return tonumber(n[1]), tonumber(n[2]), tonumber(n[3])
end
_G.serverTimeNow = function()
	return 0
end
local emu = Emu.load(args[1] or "build/place.rbxl")
require("./faces")(emu)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
emu.require(Client.AvatarMeshes).preview = not Builder.has("avatar:hHead")
Builder.loadMeshes(1)
local Gui = require("./gui")
local Metro, OldTown = emu.require(RS.Shared.Metro), emu.require(RS.Shared.OldTown)
local Marks, Rooms = emu.require(RS.Shared.PastMarks), emu.require(RS.Shared.Interiors)
local Farmland, InsidePeople = emu.require(Client.Farmland), emu.require(Client.InsidePeople)
Marks.set(process.env.MARKS or "", process.env.WHO or "PLAYERNAME")
local season = args[5] or "winter"
local night = process.env.NIGHT == "1"

local function world(u, y, v)
	local x, y0, z = OldTown.world(u, v)
	return Vector3.new(x, y0 + y, z)
end
local eye, look = world(three(args[2])), world(three(args[3]))
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, look)

local parts = {}
local function draw(piece, frame)
	if piece.who then
		return
	end
	if piece.s == "Model" then
		local sc = piece.sc or 1
		for _, q in { { 0, 2.6, 0, 1.2, 5.6, 1.2, "#6b4a30" }, { 0, 9, 0, 9, 9, 9, "#4f7f3c" }, { 1.8, 12, 1, 6, 6, 6, "#5b8c46" } } do
			local p = Farmland.make({ n = "StandIn", s = if q[2] < 5 then "Block" else "Ball", u = piece.u + q[1] * sc, y = (piece.y or 0) + q[2] * sc, v = piece.v + q[3] * sc, w = q[4] * sc, h = q[5] * sc, d = q[6] * sc, c = q[7], m = "Grass" }, frame)
			table.insert(parts, Gui.partOf(p))
		end
		return
	end
	local p = Farmland.make(piece, frame)
	if p and p.Transparency < 1 then
		local lit = night and p:GetAttribute("Night")
		if lit then
			p.Color = Color3.fromHex(lit)
			p.Material = roblox.Enum.Material.Neon
		end
		table.insert(parts, Gui.partOf(p))
	end
end
local SINK = 0.6
local function spots(list, reach)
	for _, s in list do
		local at = Vector3.new(s.x, s.y - SINK, s.z)
		local d = (at - eye).Magnitude
		if d < reach then
			local frame = CFrame.new(at) * CFrame.Angles(0, s.yaw or 0, 0)
			for _, p in s.pieces or s.make() do
				if (if d < 330 then p.lod ~= "mid" and (p.lod ~= "fine" or d < 130) else p.lod ~= "near" and p.lod ~= "fine") then
					draw(p, frame)
				end
			end
		end
	end
end
spots(OldTown.spots(), 2000)
spots(Metro.spots(season, true), 520)
for _, q in Metro.props() do
	local at = Vector3.new(q.x, q.y, q.z)
	if (at - eye).Magnitude < 330 then
		local frame = CFrame.new(at) * CFrame.Angles(0, q.yaw, 0)
		local m = if Builder.has(q.name) then Builder.build(q.name) else nil
		if m then
			m:ScaleTo(q.scale)
			m:PivotTo(frame)
			m.Parent = game.Workspace
		elseif string.find(q.name, "@") then
			draw({ s = "Model", u = 0, y = 0, v = 0, sc = q.scale }, frame)
		elseif q.name == "prop:lamp" then
			draw({ n = "Lamp", s = "Block", u = 0, y = 6, v = 0, w = 0.5, h = 12, d = 0.5, c = "#2b2f33" }, frame)
		end
	end
end
for _, u in OldTown.units() do
	if u.shown() then
		local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
		local pieces, people = Rooms.unit(u.kind, u.w, u.seed, u.sign)
		for _, p in pieces do
			p.ts = p.ts or "none"
			draw(p, frame)
		end
		local m = Instance.new("Model")
		m.Parent = game.Workspace
		InsidePeople.fill(m, frame, people, u.seed)
		InsidePeople.once(eye)
	end
end
-- Nana June, and the bronze (client/OldTown).
if Client:FindFirstChild("OldTown") then
	-- (CAR=<model>: stands in for the Tomorrow till she's been through her first publish.)
	if process.env.CAR then
		emu.require(Client.OldTown)._model = process.env.CAR
	end
	emu.require(Client.OldTown)._draw(game.Workspace)
end
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Position.Y > -1000 then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile(args[4], serde.encode("json", { parts = parts, lights = {} }))
print(`{#parts} parts`)
print(`CAM \{"from":[{eye.X},{eye.Y},{eye.Z}],"at":[{look.X},{look.Y},{look.Z}]`)

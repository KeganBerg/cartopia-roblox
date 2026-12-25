--!nocheck
-- A Hot Dog Cart pitch (client/Business) for render.mjs: FOR LEASE (its board and the gold hoop)
-- or someone's, open, with its queue and the front customer's order bubble.
--   lune run tools/emulate/biz3d.luau build/place.rbxl <lease|open|cafe> [out.json]
--   node tools/emulate/render.mjs <web> build/biz3d-<case>.json out.png build/biz3d-<case>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Instance, Vector3, Vector2, CFrame, Color3, UDim2, Enum = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Color3, roblox.UDim2, roblox.Enum

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local case = process.args[2] or "open"
local out = process.args[3] or `build/biz3d-{case}.json`
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local board = Instance.new("Folder")
board.Name = "BizSpots"
board.Parent = RS
if case == "open" then
	board:SetAttribute("cart_1", "99|2|1|3|hotdog,soda|4|Hot Diggity")
elseif case == "closed" then
	board:SetAttribute("cart_1", "99|5|0|0||3|Doggo Deluxe")
end
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Business = emu.require(client.Business)
local folder = Instance.new("Folder")
folder.Name = "Businesses"
folder.Parent = game.Workspace
local function part(size, at, hex, mat)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = at
	p.Color = Color3.fromHex(hex)
	if mat then
		p.Material = mat
	end
	p.Anchored = true
	p.Parent = folder
	return p
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(1280, 800)
game.Workspace.CurrentCamera = cam
local from, at
if case == "depot" then
	-- Market St Supply: the sidewalk (the street at +z), the deli's front behind, the road.
	part(Vector3.new(60, 0.6, 16), CFrame.new(0, -0.3, 0), "#b9b2a6", Enum.Material.Concrete)
	part(Vector3.new(60, 0.4, 20), CFrame.new(0, -0.6, 18), "#3b3d42", Enum.Material.Concrete)
	part(Vector3.new(60, 24, 1), CFrame.new(0, 12, -6), "#a0522d", Enum.Material.SmoothPlastic)
	part(Vector3.new(16, 9, 0.3), CFrame.new(0, 5, -5.4), "#9fd3e8", Enum.Material.SmoothPlastic)
	from = Vector3.new(4, 9, 26)
	at = Vector3.new(1, 2.5, 0)
	if process.env.TOP then
		-- The TOP BUSINESS board's rows (TOP=0: no one yet this week).
		local rem = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia") or Instance.new("Folder")
		rem.Name = "Cartopia"
		rem.Parent = game:GetService("ReplicatedStorage")
		local rows = { { n = "TurboTessa", c = 412800 }, { n = "kbergy", c = 288150 }, { n = "NoodleKing_77", c = 201400 }, { n = "Mo", c = 96300 }, { n = "SpeedyShopkeeperXL", c = 41250 }, { n = "bean", c = 9800 } }
		rem:SetAttribute("BizBoard", if process.env.TOP == "0" then "[]" else game:GetService("HttpService"):JSONEncode(rows))
		from = Vector3.new(-10, 7.5, 20)
		at = Vector3.new(-14, 5, 0)
	end
	Business._depot(folder, process.env.SORT)
	if process.env.TOP then
		Business._writeTopBoard()
	end
elseif case == "garage" or case == "garagelease" or case == "garagelift" then
	-- The tuning garage's lot on Auto Row, as the car wash's.
	part(Vector3.new(120, 1, 60), CFrame.new(0, -0.5, -10), "#7a9a4a", Enum.Material.Grass)
	part(Vector3.new(80, 0.2, 46), CFrame.new(0, 0.1, 3), "#b9b2a6", Enum.Material.Pavement)
	part(Vector3.new(120, 0.3, 10), CFrame.new(0, 0.15, 30), "#c9c3b8", Enum.Material.Pavement)
	part(Vector3.new(120, 0.2, 22), CFrame.new(0, 0.1, 46), "#3b3d42", Enum.Material.Asphalt)
	if case ~= "garagelease" then
		board:SetAttribute("garage_1", "99|5|1|1|wing|4|Torque Town")
	end
	local frame = CFrame.new(0, 0.2, 0)
	from = Vector3.new(tonumber(process.env.EX) or 26, tonumber(process.env.EY) or 26, tonumber(process.env.EZ) or 62)
	at = Vector3.new(tonumber(process.env.AX) or -4, tonumber(process.env.AY) or 6, tonumber(process.env.AZ) or -6)
	Business._scene(folder, "garage", 1, frame, from)
	if case == "garagelift" then
		-- (The customer's car up on the lift, a few seconds into its job.)
		local BizGarage = emu.require(client.BizGarage)
		local pl = Business._place("garage", 1)
		for _ = 1, 60 do
			BizGarage.step(pl, 0, 0.1)
		end
	end
elseif case == "dealer" or case == "dealerlease" then
	-- The dealership's lot on Auto Row, as the garage's.
	part(Vector3.new(120, 1, 60), CFrame.new(0, -0.5, -10), "#7a9a4a", Enum.Material.Grass)
	part(Vector3.new(80, 0.2, 46), CFrame.new(0, 0.1, 3), "#b9b2a6", Enum.Material.Pavement)
	part(Vector3.new(120, 0.3, 10), CFrame.new(0, 0.15, 30), "#c9c3b8", Enum.Material.Pavement)
	part(Vector3.new(120, 0.2, 22), CFrame.new(0, 0.1, 46), "#3b3d42", Enum.Material.Asphalt)
	if case == "dealer" then
		board:SetAttribute("dealer_1", "99|2|1|2|hyper|4|Prestige Motors")
	end
	local frame = CFrame.new(0, 0.2, 0)
	from = Vector3.new(tonumber(process.env.EX) or 26, tonumber(process.env.EY) or 26, tonumber(process.env.EZ) or 66)
	at = Vector3.new(tonumber(process.env.AX) or -4, tonumber(process.env.AY) or 6, tonumber(process.env.AZ) or -4)
	Business._scene(folder, "dealer", 1, frame, from)
elseif case == "wash" or case == "washlease" then
	-- The car wash's lot on Auto Row: paved, the sidewalk and the suburb street in front (+z).
	part(Vector3.new(120, 1, 60), CFrame.new(0, -0.5, -10), "#7a9a4a", Enum.Material.Grass)
	part(Vector3.new(80, 0.2, 46), CFrame.new(0, 0.1, 3), "#b9b2a6", Enum.Material.Pavement)
	part(Vector3.new(120, 0.3, 10), CFrame.new(0, 0.15, 30), "#c9c3b8", Enum.Material.Pavement)
	part(Vector3.new(120, 0.2, 22), CFrame.new(0, 0.1, 46), "#3b3d42", Enum.Material.Asphalt)
	if case == "wash" then
		board:SetAttribute("wash_1", "99|3|1|1|wash|4|Suds and Duds")
	end
	local frame = CFrame.new(0, 0.2, 0)
	from = Vector3.new(tonumber(process.env.EX) or 30, tonumber(process.env.EY) or 34, tonumber(process.env.EZ) or 78)
	at = Vector3.new(tonumber(process.env.AX) or -4, 4, tonumber(process.env.AZ) or -6)
	Business._scene(folder, "wash", 1, frame, from)
	if process.env.MARKS then
		-- (Where the owner stands, the hoop and the paying car, for a check from above.)
		local BS = emu.require(RS.Shared.BizSpots)
		part(Vector3.new(2, 5, 2), CFrame.new(BS.WASH_STAND[1], 2.7, BS.WASH_STAND[2]), "#1e88e5")
		part(Vector3.new(5.6, 0.4, 5.6), CFrame.new(BS.WASH_RING[1], 0.4, BS.WASH_RING[2]), "#ffd54f")
		part(Vector3.new(6, 4, 13), CFrame.new(BS.WASH_CAR[1], 2.2, BS.WASH_CAR[2]) * CFrame.Angles(0, math.pi / 2, 0), "#e53935")
	end
else
	-- The park: lawn, the east path (12 wide along x) and a lamp post either side.
	part(Vector3.new(80, 1, 60), CFrame.new(0, -0.5, 0), "#5d8f3a", Enum.Material.Grass)
	part(Vector3.new(80, 0.4, 12), CFrame.new(0, 0.2, 0), "#cfc8bd", Enum.Material.Pavement)
	local frame = CFrame.new(0, 0.4, 0)
	from = Vector3.new(9, 7.5, 19)
	at = Vector3.new(-1.5, 3.2, 0)
	Business._scene(folder, "cart", 1, frame, from)
end
cam.CFrame = CFrame.lookAt(from, at)
cam.ViewportSize = Vector2.new(1280, 800)
-- (The boards as the emulator draws them: on the screen's layer, sized in pixels for this camera.)
local gui = Instance.new("ScreenGui")
gui.Parent = player.PlayerGui
for _, b in folder:GetDescendants() do
	if b:IsA("BillboardGui") then
		local host = b.Parent
		local dist = (host.CFrame.Position - from).Magnitude
		local pxPerStud = 800 / (2 * dist * math.tan(math.rad(35)))
		b.Size = UDim2.fromOffset(b.Size.X.Scale * pxPerStud, b.Size.Y.Scale * pxPerStud)
		b.Adornee = host
		b.Parent = player.PlayerGui
	end
end
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	-- (render.mjs hangs on cylinders: left out of the picture.)
	if d:IsA("BasePart") and d.Transparency < 1 and not (d:IsA("Part") and d.Shape == Enum.PartType.Cylinder) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts, camera = { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = 70 } }))
fs.writeFile(`build/biz3d-{case}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, 1280, 800), bubbles = {} }))
print(`wrote {out}: {#parts} parts`)

--!nocheck
-- Draws client/StreetClocks' dial on a street clock's face card (the one shared/DistrictKit.clock
-- puts on each drum) and writes the dial's frames out, for a picture of both faces:
--
--   lune run tools/emulate/streetclocks.luau build/place.rbxl [hours]
--
-- Writes build/streetclocks.json: per face, the SurfaceGui's sizing and its frame tree (scale
-- positions/sizes, colours, rotations, corners, strokes, gradients).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local hours = tonumber(process.args[2]) or 10.15
game:GetService("Lighting").ClockTime = hours
local Clocks = emu.require(game.StarterPlayer.StarterPlayerScripts.Client.StreetClocks)

-- The face card as client/Farmland builds it: 2.7 x 2.7 x 0.96, unseen, tagged, gilt trim.
local part = Instance.new("Part")
part.Name = "ClockFace"
part.Anchored = true
part.Size = Vector3.new(2.7, 2.7, 0.96)
part.CFrame = CFrame.new(0, 12.6, 0)
part.Transparency = 1
part:SetAttribute("ClockTrim", "#c9a45c")
part.Parent = game.Workspace
part:AddTag("StreetClock")

-- The emulator's CollectionService has no tag lookups: find tagged parts by walking the place.
local none = { Connect = function() return { Disconnect = function() end } end }
pcall(roblox.implementMethod, "CollectionService", "GetTagged", function(_, tag)
	local out = {}
	for _, d in game:GetDescendants() do
		if d:HasTag(tag) then
			table.insert(out, d)
		end
	end
	return out
end)
pcall(roblox.implementMethod, "CollectionService", "GetInstanceAddedSignal", function() return none end)
pcall(roblox.implementMethod, "CollectionService", "GetInstanceRemovedSignal", function() return none end)

Clocks.start()

local function node(g)
	local n = {
		name = g.Name,
		class = g.ClassName,
		pos = { g.Position.X.Scale, g.Position.Y.Scale },
		size = { g.Size.X.Scale, g.Size.Y.Scale },
		anchor = { g.AnchorPoint.X, g.AnchorPoint.Y },
		rot = g.Rotation,
		z = g.ZIndex,
		bg = g.BackgroundColor3:ToHex(),
		clear = g.BackgroundTransparency,
		kids = {},
	}
	for _, c in g:GetChildren() do
		if c:IsA("UICorner") then
			n.corner = c.CornerRadius.Scale
		elseif c:IsA("UIStroke") then
			n.stroke = { c.Color:ToHex(), c.Thickness, c.Transparency }
		elseif c:IsA("UIGradient") then
			n.grad = { c.Color.Keypoints[1].Value:ToHex(), c.Color.Keypoints[#c.Color.Keypoints].Value:ToHex(), c.Rotation }
		elseif c:IsA("GuiObject") then
			table.insert(n.kids, node(c))
		end
	end
	return n
end

local faces = {}
for _, gui in part:GetChildren() do
	if gui:IsA("SurfaceGui") then
		local kids = {}
		for _, c in gui:GetChildren() do
			if c:IsA("GuiObject") then
				table.insert(kids, node(c))
			end
		end
		table.insert(faces, {
			name = gui.Name,
			face = tostring(gui.Face),
			sizing = tostring(gui.SizingMode),
			pps = gui.PixelsPerStud,
			px = { part.Size.X * gui.PixelsPerStud, part.Size.Y * gui.PixelsPerStud },
			kids = kids,
		})
	end
end
fs.writeFile("build/streetclocks.json", serde.encode("json", { hours = hours, faces = faces }))
print(`streetclocks: {#faces} faces drawn at {hours} h`)
assert(#faces == 2, "the clock face card should carry a dial on both sides")

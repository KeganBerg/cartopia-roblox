--!strict
-- The picture of a prize part, the exact thing the player gets (Kegan's rule, 2026-12-14: show
-- the item, not a generic symbol): the game's own baked coin/gem/parts/fuel art (Icons.picture),
-- the Crate Depot's crate, a glowing potion, or the emoji. (Roblox has no 🪙.)
-- Used by Daily Rewards (Panels/Login) and the Advent Calendar's gift card (Panels/Advent).
-- kind: "coin", "bigcoin", "bucks", "parts", "fuel", "crate:<id>", "potion:<id>", or anything
-- else for the plain emoji `icon`.

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Crates = require(script.Parent.Crates) :: any

local RewardPic = {}

local INK = Color3.fromHex("#14213d")

-- Potion glows (shared/RollOdds potion ids).
local POTION_GLOW = { lucky = "#3ddc84", super = "#b06bff", mega = "#ff4fa3", miracle = "#ffd23f" }

-- A part's picture, size px square, centred on `at`: the game's own baked coin/gem/parts/fuel art
-- (Icons.picture), the Crate Depot's crate, a glowing potion, or the emoji. (Roblox has no 🪙.)
function RewardPic.draw(kind: string, icon: string, parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local holder = Ui.new("Frame", { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local base = string.match(kind, "^(%a+)")
	local id = string.match(kind, ":(%a+)$")
	if kind == "coin" or kind == "bucks" or kind == "parts" or kind == "fuel" then
		local img = Icons.picture(kind, holder, size)
		img.Position = UDim2.fromScale(0, 0)
		for _, d in (img :: Instance):GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = z
			end
		end
		img.ZIndex = z
	elseif kind == "bigcoin" then
		-- A stack: three baked coins, fanned.
		for i, off in { { -0.22, 0.12 }, { 0.22, 0.12 }, { 0, -0.1 } } do
			local c = Icons.picture("coin", holder, math.floor(size * 0.72))
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.5 + off[1], 0.5 + off[2])
			c.ZIndex = z + i
		end
	elseif base == "crate" and id then
		local w = math.floor(size * 0.86)
		local crate = Crates.crateIcon(holder, id, w, math.floor(w * 0.8), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55) })
		if crate then
			for _, d in crate:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = z + 1
				end
			end
			crate.ZIndex = z
		else
			Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
		end
	elseif base == "potion" then
		local glow = Color3.fromHex(POTION_GLOW[id or ""] or "#3ddc84")
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = glow, BackgroundTransparency = 0.35, ZIndex = z, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		Ui.text({ Text = icon, TextSize = size * 0.66, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = -12, ZIndex = z + 1, Parent = holder })
	else
		Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
	end
	return holder
end

return RewardPic

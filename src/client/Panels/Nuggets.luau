--!strict
-- The Sundown Badlands' gold nugget tracker (client/FindsPanel with shared/DesertNuggets): the
-- nugget counter in the desert opens it (client/DesertNuggets, Hud.open("nuggets")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FindsPanel = require(script.Parent.Parent.FindsPanel) :: any
local Nuggets = require(script.Parent.Parent.DesertNuggets) :: any
local Set = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DesertNuggets")) :: any

local Panel = {}
Panel.id = "nuggets"

function Panel.open(ctx: any): Instance
	return FindsPanel.open({
		set = Set,
		title = "Gold Nuggets",
		icon = "⛏️",
		picture = Nuggets.picture,
		tile = "#fdf1dc",
		edge = "#e3bd85",
		chip = "#fbe3bd",
		chipInk = "#9a5a1a",
		bar = { "#ffd968", "#e0912a" },
	}, ctx)
end

return Panel

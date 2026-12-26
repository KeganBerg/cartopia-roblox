--!strict
-- Mango Key's seashell tracker (client/FindsPanel with shared/IslandShells): the 🐚 counter on the
-- island opens it (client/IslandShells, Hud.open("shells")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FindsPanel = require(script.Parent.Parent.FindsPanel) :: any
local Set = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any

local Panel = {}
Panel.id = "shells"

function Panel.open(ctx: any): Instance
	return FindsPanel.open({
		set = Set,
		title = "Seashells",
		icon = "🐚",
		tile = "#e9f7f8",
		edge = "#9fd6dc",
		chip = "#d4f1f4",
		chipInk = "#0f8fa8",
		bar = { "#6fe3ee", "#1aa0b4" },
	}, ctx)
end

return Panel

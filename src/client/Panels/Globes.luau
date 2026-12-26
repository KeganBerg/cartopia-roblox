--!strict
-- Snowcrest Peaks' snow globe tracker (client/FindsPanel with shared/SnowGlobes): the
-- globe counter at the resort opens it (client/SnowGlobes, Hud.open("globes")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FindsPanel = require(script.Parent.Parent.FindsPanel) :: any
local Globes = require(script.Parent.Parent.SnowGlobes) :: any
local Set = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SnowGlobes")) :: any

local Panel = {}
Panel.id = "globes"

function Panel.open(ctx: any): Instance
	return FindsPanel.open({
		set = Set,
		title = "Snow Globes",
		icon = "❄️",
		picture = Globes.picture,
		tile = "#e4f2fc",
		edge = "#9cc6e4",
		chip = "#cfe6f7",
		chipInk = "#1f5f92",
		bar = { "#8fdcff", "#3f8fe0" },
	}, ctx)
end

return Panel

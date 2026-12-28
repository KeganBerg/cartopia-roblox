--!strict
-- The tracker of what Blackgull's inmates hid (client/FindsPanel with shared/PrisonStashes): the ones
-- found, each its own picture, and a blank with a hint for each still hidden. The stash counter on the
-- island opens it (client/PrisonStashes, Hud.open("stashes")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FindsPanel = require(script.Parent.Parent.FindsPanel) :: any
local Stashes = require(script.Parent.Parent.PrisonStashes) :: any
local Ui = require(script.Parent.Parent.Ui)

local Panel = {}
Panel.id = "stashes"

function Panel.open(ctx: any): Instance
	-- (Only read when it's opened: the prison's lists are long.)
	local Set = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrisonStashes")) :: any
	return FindsPanel.open({
		set = Set,
		title = "Hidden Stashes",
		icon = "🎒",
		picture = function(parent: Instance, size: number, at: UDim2, z: number): GuiObject
			return Stashes.picture(parent, "tin", size, at, z)
		end,
		album = function(parent: Instance, s: any, w: number)
			local h = w * 2 / 3
			local card = Ui.new("Frame", { Name = "Found", Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex("#33475a"), Parent = parent }, { Ui.corner(8), Ui.stroke(2.5, Color3.fromHex("#1b2a38")) })
			Stashes.picture(card, s.kind, h - 26, UDim2.new(0.5, 0, 0.5, -13), 3)
			Ui.text({ Name = "What", Text = s.name, TextSize = 18, Position = UDim2.new(0, 6, 1, -32), Size = UDim2.new(1, -12, 0, 26), ZIndex = 4, Parent = card })
		end,
		tile = "#e6edf3",
		edge = "#a9bccb",
		chip = "#d3dfe9",
		chipInk = "#2c4a63",
		bar = { "#9fc0d8", "#46708f" },
	}, ctx)
end

return Panel

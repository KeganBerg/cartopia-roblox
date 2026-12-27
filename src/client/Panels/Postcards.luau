--!strict
-- The album of 1955's vintage postcards (client/FindsPanel with shared/PastCards): the ones found, each
-- with its own view, and a blank with a hint for each still out there. The postcard counter in 1955 opens
-- it (client/PastCards, Hud.open("postcards")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FindsPanel = require(script.Parent.Parent.FindsPanel) :: any
local Cards = require(script.Parent.Parent.PastCards) :: any
local Set = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PastCards")) :: any

local Panel = {}
Panel.id = "postcards"

function Panel.open(ctx: any): Instance
	return FindsPanel.open({
		set = Set,
		title = "Postcards",
		icon = "✉️",
		picture = Cards.picture,
		album = function(parent: Instance, s: any, w: number)
			Cards.face(parent, s.kind, 0, 0, w, 3)
		end,
		tile = "#e4f3ee",
		edge = "#9ccfc0",
		chip = "#cdeae0",
		chipInk = "#1f6a5c",
		bar = { "#8fe0c8", "#3aa08c" },
	}, ctx)
end

return Panel

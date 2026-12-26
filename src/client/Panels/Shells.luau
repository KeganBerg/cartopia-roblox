--!strict
-- Mango Key's seashell tracker (shared/IslandShells, client/HuntPanel): the 🐚 counter on the island
-- opens it (Hud.open("shells")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HuntPanel = require(script.Parent.Parent.HuntPanel) :: any
local Shells = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any

local Panel = {}
Panel.id = Shells.PANEL

function Panel.open(ctx: any): Instance
	return HuntPanel.open(Shells, ctx)
end

return Panel

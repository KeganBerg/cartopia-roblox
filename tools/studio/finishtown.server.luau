--!nocheck
-- The town finishes' Studio check, server side (tools/studio/finishtownbuild.py): the player's town
-- becomes two streets of houses and shops at mixed levels, on the starter town's roads.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
workspace:SetAttribute("SeaPhase", 0.12) -- (early afternoon: walls lit from the side)
local TOWN = {
	{ "house", 5, 12, 2 }, { "cottage", 6, 12, 1 }, { "townhouse", 7, 12, 3 }, { "duplex", 8, 12, 2 }, { "cabin", 9, 12, 1 },
	{ "victorian", 10, 12, 3 }, { "bungalow", 11, 12, 1 }, { "condos", 12, 12, 3 }, { "library", 14, 12, 3 }, { "firehouse", 16, 12, 2 }, { "coffee", 18, 12, 1 },
	{ "diner", 5, 10, 1 }, { "market", 7, 10, 5 }, { "bowling", 9, 10, 3 }, { "pizza", 11, 10, 3 }, { "laundry", 12, 10, 1 }, { "lube", 13, 10, 3 }, { "police", 14, 10, 1 }, { "motel", 16, 10, 1 },
	{ "villa", 5, 5, 1 }, { "cinema", 7, 5, 1 }, { "school", 9, 5, 3 }, { "cityhall", 11, 5, 3 }, { "garage", 13, 5, 1 }, { "showroom", 15, 5, 1 },
}
local function go(player)
	local ok, snap
	repeat
		task.wait(1)
		ok, snap = pcall(function()
			return _G.LkTowns:snapshot(player.UserId)
		end)
	until ok and snap and snap.save
	task.wait(3)
	local towns, store = _G.LkTowns, require(RS.Shared.Game.store).useGame
	print("FINISH town", pcall(function()
		towns:_with(player.UserId, function()
			local list = {}
			for i, t in TOWN do
				table.insert(list, { uid = `ft{i}`, def = t[1], x = t[2], z = t[3], level = t[4] })
			end
			store.setState({ buildings = list, level = 50, fuel = 90, coins = 100000, tutorial = 99, updatedAt = os.time() * 1000 })
		end)
	end))
	task.wait(8)
	player:SetAttribute("FinishReady", true)
end
game:GetService("Players").PlayerAdded:Connect(go)
for _, p in game:GetService("Players"):GetPlayers() do
	task.spawn(go, p)
end

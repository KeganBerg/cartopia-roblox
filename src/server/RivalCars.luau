--!strict
-- Campaign bosses' cars for sale (shared/RaceUnlocks; Kegan's pick, 2026-12-22). Once a chapter's
-- boss is beaten, their own car in their paint can be bought once from the Cars menu's Rivals
-- tab, at that model's normal showroom price in coins. The car joins the town like any other
-- (rival = the chapter's id marks it), so it races, drives, upgrades and paints as usual; racing
-- it still follows the licence rule (shared/Licence).
--
-- Remotes (in ReplicatedStorage.Cartopia):
--   RivalCar  RemoteFunction  client -> server: ("buy", chapter) -> ok, why
--             why: "beat" (boss not beaten), "owned", "coins", "busy"

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local RaceUnlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceUnlocks")) :: any

local RivalCars = {}

type Deps = {
	towns: any,
	data: any,
	-- The game store's useGame (setState inside towns:_with).
	gameStore: any,
	-- Writes the town and sends it to the player (server/init saveId, push).
	save: (number) -> (),
	push: (Player) -> (),
	now: () -> number,
}

-- One buy at a time per player: a second press while the first is saving is turned away.
local busy: { [number]: boolean } = {}

-- Buys chapter ci's boss car for this player: ok, why.
function RivalCars.buy(deps: Deps, player: Player, ci: any): (boolean, string?)
	local userId = player.UserId
	if type(ci) ~= "number" or ci ~= math.floor(ci) or not RaceUnlocks.BOSSES[ci] then
		return false, "beat"
	end
	if busy[userId] or not deps.towns:isOpen(userId) then
		return false, "busy"
	end
	busy[userId] = true
	local ok, okBuy, why = pcall(deps.towns._with, deps.towns, userId, function(s: any): (boolean, string?)
		local can, reason = RaceUnlocks.canBuy(deps.data, s, ci)
		if not can then
			return false, reason
		end
		local _, model = RaceUnlocks.boss(deps.data, ci)
		local price = RaceUnlocks.price(deps.data, ci)
		local cars = table.clone(s.cars or {})
		local uid = "v" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
		table.insert(cars, { uid = uid, model = model, color = RaceUnlocks.BOSSES[ci].paint, rival = RaceUnlocks.BOSSES[ci].chapter, upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
		local stats = table.clone(s.stats or {})
		stats.carsBought = (stats.carsBought or 0) + 1
		deps.gameStore.setState({ cars = cars, coins = (s.coins or 0) - price, stats = stats, updatedAt = deps.now() })
		return true, nil
	end)
	busy[userId] = nil
	if not ok then
		warn(`[Cartopia] rival car: {okBuy}`)
		return false, "busy"
	end
	if okBuy then
		deps.save(userId)
		deps.push(player)
	end
	return okBuy, why
end

function RivalCars.start(remotes: Instance, deps: Deps)
	local fn = Instance.new("RemoteFunction")
	fn.Name = "RivalCar"
	fn.Parent = remotes
	fn.OnServerInvoke = function(player: Player, op: any, ci: any): (boolean, string?)
		if op == "buy" then
			return RivalCars.buy(deps, player, ci)
		end
		return false, "beat"
	end
end

return RivalCars

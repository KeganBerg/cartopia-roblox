--!strict
-- The purchase splash: once Roblox's prompt is paid and the server has added the pack, the
-- "Jackpot burst" card Kegan picked (2026-12-21, Popups/Jackpot): the car (its real model) big in
-- the middle with its name, then the gems, coins and parts the pack paid as tiles counting up. A gem
-- pack (no car) shows a big gem with its count. Packs paid together (the last three) show together:
-- their cars side by side, their gems, coins and parts added up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Remote = require(script.Parent.Parent.Remote)
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot)

local Bought = {}

local function show(ctx: any, rows: { any }, done: () -> ())
	-- What the shown packs (the last three) paid, added up; each new car once (the server only
	-- sends a car they didn't already have).
	local cars: { string } = {}
	local gems, coins, parts = 0, 0, 0
	for i = math.max(1, #rows - 2), #rows do
		local r = rows[i]
		if r.car and not table.find(cars, r.car) then
			table.insert(cars, r.car)
		end
		gems += r.bucks or 0
		coins += r.coins or 0
		parts += r.parts or 0
	end
	-- The tiles under the hero: gems (unless they're the hero), coins, parts.
	local tiles: { Jackpot.Tile } = {}
	if #cars > 0 and gems > 0 then
		table.insert(tiles, { pic = "bucks", value = gems })
	end
	if coins > 0 then
		table.insert(tiles, { pic = "coin", value = coins })
	end
	if parts > 0 then
		table.insert(tiles, { pic = "parts", value = parts })
	end
	Jackpot.show(ctx, { head = "Purchase successful!", cars = cars, gems = gems, tiles = tiles, button = "Continue" }, function()
		-- Packs paid while this showed get their own turn.
		local now = store.useGame.getState().bought
		if now == rows then
			store.useGame.setState({ bought = {} })
		end
		done()
	end)
end
Bought.show = show

function Bought.start(ctx: any)
	local function look()
		local rows = store.useGame.getState().bought
		if type(rows) == "table" and #rows > 0 then
			Kit.push(ctx, "bought", 0, function(done)
				local now = store.useGame.getState().bought
				if type(now) ~= "table" or #now == 0 then
					done()
					return
				end
				show(ctx, now, done)
			end)
		end
	end
	Remote.changed:Connect(look)
	look()
end

return Bought

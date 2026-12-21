--!strict
-- The purchase splash: once Roblox's prompt is paid and the server has added the pack, the pack
-- opening Kegan picked (2026-12-21, Popups/PackOpen): the pack shakes, bursts, and what it paid
-- flips over card by card (the car itself, the gems, coins and parts counting up). Packs paid
-- together (the last three) show together: their cars side by side, the rest added up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Remote = require(script.Parent.Parent.Remote)
local Kit = require(script.Parent.Kit)
local PackOpen = require(script.Parent.PackOpen)

local Bought = {}

local function show(ctx: any, rows: { any }, done: () -> ())
	-- What the shown packs (the last three) paid, added up; each new car once (the server only
	-- sends a car they didn't already have). The pack on screen is the last one bought.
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
	PackOpen.show(ctx, { head = "Purchase successful!", pack = rows[#rows].pack, cars = cars, gems = gems, coins = coins, parts = parts, button = "Continue" }, function()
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

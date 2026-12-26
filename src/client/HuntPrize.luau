--!strict
-- A hunt's prize for finding them all (server/Hunt "prize"), on the Jackpot look every reward uses
-- (Popups/Jackpot), showing exactly what's won: the coins, the gems, the title and the paint's own
-- swatch. Waits its turn behind other pop-ups and any open menu or race (Popups/Kit queue).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Popups.Kit)
local Sfx = require(script.Parent.Sounds.Sfx)

local HuntPrize = {}

function HuntPrize.card(H: any, ctx: any, done: () -> ())
	local Jackpot = require(script.Parent.Popups.Jackpot) :: any
	local P = H.PRIZE
	Jackpot.show(ctx, {
		head = H.PRIZE_WORDS,
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		gems = P.gems,
		tiles = {
			{ pic = "coin", value = P.coins },
			{ pic = "title", words = P.title, weight = 1.8 },
			{ pic = "skin:" .. P.skin, label = P.skinName, weight = 1.4 },
		},
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function HuntPrize.start(H: any, ctx: any)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local remote = remotes:WaitForChild(H.REMOTE, 60) :: RemoteEvent?
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(function(e: any)
			if type(e) ~= "table" or e.op ~= "prize" then
				return
			end
			Kit.push(ctx, H.ATTR, 6, function(done)
				HuntPrize.card(H, ctx, done)
			end, function(): boolean
				return not Kit.menuOpen(ctx) and not Kit.racing()
			end)
		end)
	end)
end

return HuntPrize

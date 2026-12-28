--!strict
-- The prize for all 15 of Blackgull's stashes (server/PrisonStashes "prize"), on the Jackpot
-- look every reward uses (Popups/Jackpot), showing exactly what's won: the coins, the gems and the
-- Jailbird Stripes paint's own swatch. Waits its turn behind other pop-ups and any open menu or race
-- (Popups/Kit queue).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gull = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Blackgull")) :: any
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Popup = {}

local function set(): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrisonStashes")) :: any
end

local function card(ctx: any, done: () -> ())
	local Set = set()
	local Jackpot = require(script.Parent.Jackpot) :: any
	local P = Set.PRIZE
	Jackpot.show(ctx, {
		head = `All {Set.TOTAL} stashes!`,
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		gems = P.gems,
		tiles = {
			{ pic = "coin", value = P.coins },
			{ pic = "skin:" .. P.skin, label = P.skinName, weight = 1.4 },
		},
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- (Previews: the card straight away.)
Popup._card = card

function Popup.start(ctx: any)
	if not Gull.OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local remote = remotes:WaitForChild("PrisonStash", 60) :: RemoteEvent?
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(function(e: any)
			if type(e) ~= "table" or e.op ~= "prize" then
				return
			end
			Kit.push(ctx, "desertSet", 6, function(done)
				card(ctx, done)
			end, function(): boolean
				return not Kit.menuOpen(ctx) and not Kit.racing()
			end)
		end)
	end)
end

return Popup

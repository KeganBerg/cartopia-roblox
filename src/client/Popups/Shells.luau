--!strict
-- Mango Key's prize for all 30 seashells (server/IslandShells "prize"), on the Jackpot look every
-- reward uses (Popups/Jackpot), showing exactly what's won: the coins, the gems, the Beachcomber
-- title and the Coral Reef paint's own swatch. Waits its turn behind other pop-ups and any open
-- menu or race (Popups/Kit queue).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shells = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Popup = {}

local function card(ctx: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	local P = Shells.PRIZE
	Jackpot.show(ctx, {
		head = `All {Shells.TOTAL} seashells!`,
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

-- (Previews: the card straight away.)
Popup._card = card

function Popup.start(ctx: any)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local remote = remotes:WaitForChild("IslandShell", 60) :: RemoteEvent?
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(function(e: any)
			if type(e) ~= "table" or e.op ~= "prize" then
				return
			end
			Kit.push(ctx, "islandShells", 6, function(done)
				card(ctx, done)
			end, function(): boolean
				return not Kit.menuOpen(ctx) and not Kit.racing()
			end)
		end)
	end)
end

return Popup

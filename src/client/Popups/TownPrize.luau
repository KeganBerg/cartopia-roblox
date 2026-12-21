--!strict
-- The prize card for last week's Top Towns (server/Ratings prizes, paid by init.server's
-- townPrize.pay): the server sets the player's "TownPrize" attribute
-- ("<n>|<place>|<json { car?, bucks, crates?, title }>") once it has paid, and this card shows
-- exactly what went in: the car itself (its real model), the crates as the Crate Depot's own
-- crates, the gems, and the "Town of the Week" title for 1st, on the Jackpot card (Popups/Jackpot).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Jackpot = require(script.Parent.Jackpot)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local TownPrize = {}

local CRATE_COLORS = {
	gold = { "#ffe27a", "#f0a21a", "#a8650a" },
	diamond = { "#b9f3ff", "#4fb6e8", "#2a6fa6" },
}

-- The prize card (place 0: taking part), in the Jackpot look (Kegan 2026-12-21: the flat cream
-- card "not good enough"): the banner in the place's medal colour, the car big in the middle, then
-- the crates (the Crate Depot's own), the gems counting up and the title as tiles.
function TownPrize.show(ctx: any, place: number, got: any, done: () -> ())
	local crates: { { id: string, n: number } } = {}
	for id, n in got.crates or {} do
		table.insert(crates, { id = id, n = n })
	end
	table.sort(crates, function(a, b)
		return a.id < b.id
	end)
	local cars = if got.car and data.carDef(got.car) then { got.car } else {}
	local gems = got.bucks or 0
	local tiles: { Jackpot.Tile } = {}
	for _, c in crates do
		table.insert(tiles, { pic = `crate:{c.id}`, emoji = "📦", label = `x{c.n}`, colors = CRATE_COLORS[c.id] or Jackpot.TILE.crate })
	end
	if #cars > 0 and gems > 0 then
		table.insert(tiles, { pic = "bucks", value = gems })
	end
	if got.title then
		table.insert(tiles, { pic = "title", words = "Town of the Week", weight = 1.8 })
	end
	local banner = if place == 1 then Jackpot.BANNER.gold elseif place == 2 then Jackpot.BANNER.silver elseif place == 3 then Jackpot.BANNER.bronze else Jackpot.BANNER.blue
	Jackpot.show(ctx, {
		head = if place > 0 then `#{place} in Top Towns!` else "Thanks for playing!",
		banner = banner,
		cars = cars,
		gems = gems,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function TownPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen: any = nil
	local function check()
		local raw = player:GetAttribute("TownPrize")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local place, json = string.match(raw, "^%d+|(%d+)|(.*)$")
		if not place or not json then
			return
		end
		local ok, got = pcall(HttpService.JSONDecode, HttpService, json)
		if not ok or type(got) ~= "table" then
			return
		end
		-- Ranked after the welcome-back cards (paid on join); never over the plot picker or a menu.
		Kit.push(ctx, "townPrize", 6, function(done)
			TownPrize.show(ctx, tonumber(place) or 0, got, done)
		end, function()
			return not Picking.active() and not Kit.menuOpen(ctx)
		end)
	end
	player:GetAttributeChangedSignal("TownPrize"):Connect(check)
	-- (Paid on join, maybe before this started.)
	check()
end

return TownPrize

--!strict
-- The New Year's Eve prize card (shared/Fireworks; Kegan's pick 2026-12-23): after watching a
-- fireworks show from the Hub, server/FireworksWatch gives the "Class of 2027" title and the
-- Fireworks 2027 aura and sets the player's "FireworksPrize" attribute; this card shows exactly
-- those, on the Jackpot card (Popups/Jackpot): the aura's own orb big in the middle, the title as
-- it shows over your head. Its button wears the aura.

local Players = game:GetService("Players")

local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Jackpot = require(script.Parent.Jackpot)
local SecretPrize = require(script.Parent.SecretPrize) :: any
local Remote = require(script.Parent.Parent.Remote)
local Fireworks = require(script.Parent.Parent.Fireworks) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local FireworksPrize = {}

FireworksPrize.AURA = "ev_fireworks"
FireworksPrize.TITLE = "Class of 2027"

function FireworksPrize.show(ctx: any, done: () -> ())
	return Jackpot.show(ctx, {
		head = "Happy New Year!",
		banner = Jackpot.BANNER.gold,
		hero = {
			name = "Fireworks 2027 Aura",
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local size = math.min(w, h) - 40
				local o, conn = SecretPrize.orb(box, FireworksPrize.AURA, size, UDim2.fromScale(0.5, 0.5))
				o.ZIndex = 5
				return conn
			end,
		},
		tiles = { { pic = "title", words = FireworksPrize.TITLE, weight = 1.8 } },
		button = "Wear it!",
		sound = Sfx.win,
	}, function()
		task.spawn(function()
			pcall(Remote.social, "wear", FireworksPrize.AURA, true)
		end)
		done()
	end)
end

function FireworksPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen: any = player:GetAttribute("FireworksPrize")
	player:GetAttributeChangedSignal("FireworksPrize"):Connect(function()
		local raw = player:GetAttribute("FireworksPrize")
		if raw == seen or raw == nil then
			return
		end
		seen = raw
		-- After the show's last bursts (never a card over the finale), then never over the plot
		-- picker or a menu.
		task.spawn(function()
			while Fireworks.showing() do
				task.wait(1)
			end
			task.wait(2)
			Kit.push(ctx, "fireworksPrize", 6, function(done)
				FireworksPrize.show(ctx, done)
			end, function()
				return not Picking.active() and not Kit.menuOpen(ctx)
			end)
		end)
	end)
end

return FireworksPrize

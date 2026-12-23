--!nocheck
-- A police chase on the HUD (client/Popups/Chase, client/Police), from clicks.luau with
-- CHASE_SHOTS=1 SHOTS=1 (PHONE=1 for a phone on its side): the WANTED bar at three stars, losing
-- them, being busted at four, the ESCAPED card (a three-star escape with its new title) and the
-- BUSTED card. Writes build/shot-m-chase-*-gui.json; render each with an empty scene.
return function(emu, signalFor, hud, player, shot, pw, ph)
	local game = emu.game
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Police = emu.require(client.Police)
	local RS = game:GetService("RunService")
	local s = Police._state
	-- (Named m-… so the shot is of the HUD, whatever screen an earlier check left behind.)
	local suffix = if pw then "-phone" else ""
	local function tag_(n)
		return "m-chase-" .. n .. suffix
	end
	local function frame(n)
		for _ = 1, n or 2 do
			signalFor(RS, "RenderStepped"):Fire(1 / 60)
		end
		-- (The harness doesn't step tweens: pop-ins are run to the end.)
		for _, d in hud.gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent and d.Parent.Name ~= "Root" then
				d.Scale = 1
			end
		end
	end
	local function state(stars, bounty, losing, hiding, bust)
		s.stars, s.bounty, s.losing, s.hiding, s.bust = stars, bounty, losing or 0, hiding or 0, bust or 0
		frame()
	end
	hud.ctx.close()
	state(3, 1800)
	shot(tag_("wanted"), nil, pw, ph)
	state(3, 1800, 0.62)
	shot(tag_("losing"), nil, pw, ph)
	state(4, 3200, 0, 0, 0.7)
	shot(tag_("bust"), nil, pw, ph)
	state(5, 6000, 0, 0.45)
	shot(tag_("hiding"), nil, pw, ph)
	state(0, 0)
	frame()
	-- The cards.
	player:SetAttribute("ChasePrize", `1|{game:GetService("HttpService"):JSONEncode({ stars = 3, coins = 1800, xp = 90, gems = 0, title = "Getaway Driver", five = 0 })}`)
	frame(4)
	shot(tag_("escaped"), nil, pw, ph)
	hud.ctx.close()
	local Kit = emu.require(client.Popups.Kit)
	pcall(function()
		for _, g in hud.gui:GetDescendants() do
			if g.Name == "Overlay" then
				g:Destroy()
			end
		end
	end)
	player:SetAttribute("ChasePrize", `2|{game:GetService("HttpService"):JSONEncode({ stars = 5, coins = 6000, xp = 220, gems = 15, title = "Most Wanted", five = 42 })}`)
	frame(4)
	shot(tag_("escaped5"), nil, pw, ph)
	s.result = { kind = "busted", stars = 4, bounty = 3200 }
	frame(4)
	shot(tag_("busted"), nil, pw, ph)
	print("[chase] shots done", Kit ~= nil)
end

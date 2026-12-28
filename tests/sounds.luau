--!nocheck
-- Tests for the game's sound: the store's sfx.* calls reach the player's client with the town's
-- snapshot (Towns), and the nightclub picks the web's track for each night (ClubSet).

local Towns = require("../src/server/Towns")
local ClubSet = require("../src/shared/ClubSet")
local Js = require("../src/shared/Game/__js")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

-- clubSet.ts trackOf for nights -40 .. 399 with the web's 18 tracks.
local WEB = {7,15,0,8,10,8,15,12,3,16,5,7,14,11,0,2,4,13,1,6,9,17,16,15,11,12,7,5,3,8,6,2,4,14,9,13,1,17,0,10,6,3,13,16,5,1,11,12,4,14,9,8,15,2,17,7,10,0,1,0,17,13,12,3,11,16,4,6,2,14,8,9,5,10,7,15,5,17,15,12,9,14,7,4,1,2,0,16,3,6,13,10,8,11,1,13,16,14,7,9,8,5,4,17,10,15,6,0,3,11,2,12,7,4,1,15,12,2,6,14,13,16,0,5,9,3,10,17,11,8,17,11,1,5,0,9,2,8,6,7,15,13,3,10,4,16,12,14,15,1,13,14,0,11,4,3,17,5,16,6,9,7,10,12,8,2,7,2,16,15,13,1,11,10,4,12,9,6,17,0,3,8,5,14,11,16,15,13,12,1,9,6,0,5,4,8,14,2,17,7,10,3,12,14,5,8,1,2,9,0,4,17,11,6,13,15,3,16,7,10,6,12,1,13,9,8,2,14,15,0,4,7,17,10,11,16,5,3,13,2,1,4,5,17,7,8,3,11,9,0,14,10,12,15,16,6,17,3,13,6,1,5,2,11,16,8,7,0,14,4,10,9,15,12,8,16,5,0,9,17,15,3,2,6,7,12,14,4,11,10,1,13,7,1,0,9,12,15,10,4,17,11,5,14,8,13,3,2,6,16,9,4,2,10,12,11,16,14,17,7,8,1,6,3,15,13,0,5,12,0,4,8,2,7,1,15,17,10,13,6,9,11,5,14,3,16,13,12,8,15,9,14,7,4,6,1,11,16,2,10,5,17,3,0,13,11,10,16,3,15,9,4,1,12,7,8,6,5,0,2,17,14,11,0,7,4,2,9,16,3,17,10,5,12,14,15,13,1,6,8,17,9,5,15,14,7,11,0,13,8,2,10,3,1,6,12,4,16,9,13,14,17,11,16,2,0,12,5,10,1,8,4,15,3,6,7,12,7,16,2}

return function(test)
	test("sounds: the club plays the web's track each night", function()
		for i, want in WEB do
			expectEq(ClubSet.trackOf(i - 41, 18), want, `night {i - 41}`)
		end
	end)

	test("sounds: the club's light cues match its recordings", function()
		local Cues = require("../src/shared/ClubCues")
		local Assets = require("../src/shared/AudioAssets")
		local keys = {}
		for key, e in Assets.club do
			if e.loop then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		expectEq(#Cues.TRACKS, #keys, "a cue list for every club recording")
		for i, key in keys do
			local t = Cues.TRACKS[i]
			-- One pass of the 64-bar arrangement at the track's tempo is the recording's loop.
			local secs = Cues.CYCLE_BARS * 4 * 60 / t.bpm
			expectEq(math.abs(secs - Assets.club[key].loop.length) < 0.01, true, `{key} is {t.name}'s 64 bars`)
			expectEq(#t.notes.kick, Cues.CYCLE_BARS * 16, `{key}: a mark a sixteenth`)
		end
		-- Deep house: four on the floor, none through the breakdown (bars 32-39).
		local deep = Cues.TRACKS[1].notes.kick
		expectEq(string.sub(deep, 1, 16), "9000900090009000", "Deep's first bar")
		expectEq(string.find(string.sub(deep, 32 * 16 + 1, 40 * 16), "9") == nil, true, "no kick in the breakdown")
	end)

	test("sounds: the store's sounds go out once with the snapshot", function()
		local now = Js.JsDate.UTC(2026, 9, 17, 12)
		Js.setClock(function()
			return now
		end)
		local store = require("../src/shared/Game/store")
		local sound = require("../src/shared/Game/lib_sound")
		local towns = Towns.new(store, function()
			return now
		end, sound)
		towns:open(7, nil)
		towns:snapshot(7)
		expectEq(towns:run(7, "placeBuilding", "rescue", 12, 12), true, "builds Rusty's")
		local snap = towns:snapshot(7)
		expectEq(#snap.sounds > 0, true, "a sound for building")
		expectEq(snap.sounds[1][1], "click", "placing a building clicks, as on the web")
		expectEq(#towns:snapshot(7).sounds, 0, "sent only once")
		expectEq(sound.heard, nil, "nothing listens outside an action")
		towns:close(7)
	end)

	test("sounds: every newer feature's sound is in the features sprite", function()
		local Assets = require("../src/shared/AudioAssets")
		local f = Assets.sprites.features
		assert(f, "a features sprite")
		-- The names client/Sounds/Sfx plays (tools/audio/synth.mjs makes them).
		for _, name in { "roll-tick", "roll-pull", "roll-riser", "roll-shiny", "potion", "luck-up", "aura", "shout", "key-found", "title", "trade-request", "trade-put", "trade-ready", "trade-unready", "trade-tick", "trade-done", "trade-cancel", "event-bell", "snow-throw", "snow-hit", "advent-open", "stunt-trick", "stunt-perfect", "ball-kick", "goal", "whistle", "shop-bell", "car-wash", "paint-spray", "boss", "confetti", "sparkle" } do
			local r = f.regions[name]
			assert(r and r.length > 0.05 and r.length < 6, `{name} is in the sprite`)
			assert(Assets.sprites.sfx.regions[name] == nil, `{name} isn't also in the old sprite`)
		end
		for _, tier in { "common", "uncommon", "rare", "epic", "legendary", "mythic", "celestial", "divine" } do
			assert(f.regions[`roll-reveal-{tier}`], `a reveal for {tier}`)
		end
		local crowd = f.regions["hub-crowd-loop"]
		assert(crowd and crowd.loop and crowd.length > 10, "the hub's crowd loops")
		local roar = Assets.sprites.storm and Assets.sprites.storm.regions["tornado-loop"]
		assert(roar and roar.loop and roar.length > 10, "the tornado's roar loops, in a sprite of its own")
		local prison = Assets.sprites.prison
		for _, name in { "foghorn", "pipe-knock", "prison-spoon", "prison-gate", "prison-ratchet", "prison-start" } do
			assert(prison and prison.regions[name], `{name} is in Blackgull's sprite`)
		end
		local mine = Assets.sprites.mine
		for _, name in { "canary-song", "cart-roll", "cart-roll-loop", "mine-switch", "mine-gems", "mine-lantern", "mine-hop", "mine-hiss", "mine-winch", "mine-crash", "mine-stamp", "mine-bats", "mine-rumble" } do
			assert(mine and mine.regions[name], `{name} is in Canary Deep's sprite`)
		end
		assert(mine.regions["cart-roll-loop"].loop, "the cart's wheels loop")
		-- The softer remakes go by the names of the sounds they replace.
		local soft = Assets.sprites.soft
		for _, name in { "click", "menu-open", "menu-close", "coin", "buy", "error", "reward", "level-up", "roll-reveal-legendary" } do
			local r = soft and soft.regions[name]
			assert(r and r.length > 0.05 and r.length < 6, `{name} has a softer remake`)
			assert(Assets.sprites.sfx.regions[name] or f.regions[name], `{name} replaces an older sound`)
		end
		-- The old effects keep their sprite (and its uploaded id), untouched.
		assert(Assets.sprites.sfx.regions.coin and Assets.sprites.sfx.id ~= 0, "the old sprite stays")
	end)
end

--!nocheck
-- Tests for shared/SkyPick: the sky never shows a face the server hasn't looked up (a decal's own
-- id draws pitch black), and the server keeps asking for pictures Roblox turned away.

local SkyPick = require("../src/shared/SkyPick")
local SkyImages = require("../src/shared/Models/SkyImages")

local function step(d, base)
	local faces = {}
	for i, f in SkyPick.FACES do
		faces[f] = base + i
	end
	return { d = d, haze = "#000000", faces = faces }
end

return function(test)
	test("sky: no step shows until all six faces are looked up (Roblox's own sky meanwhile)", function()
		local steps = { step(0.5, 100), step(0.1, 200) }
		assert(SkyPick.pick(steps, 0.1, function()
			return nil
		end) == nil)
		-- Five of six faces known is still not enough: the sixth would be black.
		local five = function(id)
			return if id == 206 then nil else `rbxassetid://{id + 1000}`
		end
		local s = SkyPick.pick({ steps[2] }, 0.1, five)
		assert(s == nil)
	end)
	test("sky: the nearest fully looked-up step shows, with the images, never the decal ids", function()
		local steps = { step(0.5, 100), step(0.3, 200), step(0.1, 300) }
		local known = function(id)
			return if id >= 300 then nil else `rbxassetid://{id + 1000}`
		end
		local s, images = SkyPick.pick(steps, 0.1, known)
		assert(s == steps[2], "falls back to the nearest step that is ready")
		for _, f in SkyPick.FACES do
			assert(images[f] == `rbxassetid://{s.faces[f] + 1000}`)
		end
		local all = function(id)
			return `rbxassetid://{id + 1000}`
		end
		assert(SkyPick.pick(steps, 0.1, all) == steps[3])
		assert(SkyPick.pick(steps, 0.48, all) == steps[1])
	end)
	test("sky: a face not uploaded yet (id 0) never shows", function()
		local s = step(0.2, 400)
		s.faces.Up = 0
		assert(SkyPick.images(s, function(id)
			return `rbxassetid://{id}`
		end) == nil)
	end)
	test("sky: the server looks up now's sky first, then the times nearest it", function()
		local order = SkyPick.order(SkyImages.steps, 0.1)
		assert(#order == #SkyImages.steps)
		assert(order[1].d == 0.1)
		for i = 2, #order do
			assert(math.abs(order[i].d - 0.1) >= math.abs(order[i - 1].d - 0.1))
		end
		assert(SkyPick.distance(0) == 0.5 and SkyPick.distance(0.5) == 0)
	end)
	test("sky: a turned-away look-up is tried again, more slowly, never giving up fast", function()
		local total = 0
		for tries = 1, 6 do
			local w = SkyPick.retryAfter(tries)
			assert(w >= 5 and w <= 120)
			if tries > 1 then
				assert(w >= SkyPick.retryAfter(tries - 1))
			end
			total += w
		end
		assert(total >= 60, "keeps trying for at least a minute")
		assert(SkyPick.retryAfter(50) == 120)
	end)
end

--!nocheck
-- Tests for the townspeople's dogs' joints (shared/DogShapes, made by tools/models/props/dogs.mjs):
-- client/Dogs stands, sits and walks a dog by them.

local DogShapes = require("../src/shared/DogShapes")

return function(test)
	test("dogs: every breed's legs reach the ground, and not by much more", function()
		local n = 0
		for breed, j in DogShapes.BREEDS do
			n += 1
			local drop = j.front[2] - j.ankle
			for _, legs in { { j.a1, j.b1 }, { j.a2, j.b2 } } do
				local long = legs[1] + legs[2]
				assert(long > drop and long < drop * 1.2, `{breed}: legs {long} for a {drop} drop`)
			end
			assert(j.front[3] > 0 and j.hind[3] < 0, `{breed}: shoulders ahead of hips`)
			assert(j.neck[2] > j.front[2] and j.head[2] > 0 and j.head[3] > 0, `{breed}: head up and ahead`)
			assert(j.tail[3] < j.hind[3], `{breed}: tail behind the hips`)
			-- (Beside a 5.3-stud person: no taller than their chest.)
			local tall = j.neck[2] + j.head[2]
			assert(tall > 0.7 and tall < 2.6, `{breed} stands {tall}`)
		end
		assert(n == 7, `{n} breeds`)
	end)

	test("dogs: each part of a coat has a code colour of its own", function()
		local seen = {}
		for role, hex in DogShapes.ROLES do
			assert(string.match(hex, "^#%x%x%x%x%x%x$"), `{role} {hex}`)
			assert(not seen[hex], `{role} and {seen[hex]} share {hex}`)
			seen[hex] = role
		end
	end)
end

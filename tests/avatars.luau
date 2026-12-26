--!nocheck
-- The townspeople's avatar pieces (shared/AvatarShapes, made by tools/models/props/avatar.mjs) and
-- the blocky style's pictures (shared/AvatarFaces, made by tools/avatarfaces/build.mjs).

local Shapes = require("../src/shared/AvatarShapes")
local Faces = require("../src/shared/AvatarFaces")

return function(test)
	test("avatars: every piece both styles wear has a shape", function()
		local want = { "hHead", "hChest", "hChestF", "hHips", "hHipsF", "hArm", "hHand", "hThigh", "hShin", "hShoe", "hSole", "hSleeve", "hEyes", "bBraids", "hStripes", "hStripesF", "hCollar" }
		for _, face in { "Smile", "Calm", "Smirk", "Happy" } do
			table.insert(want, "hFace" .. face)
		end
		for _, style in { "h", "b" } do
			for _, name in { "HairShort", "HairLong", "HairCurly", "HairPony", "HairBraids", "HairBun", "HairSpiky", "HairBuzz", "Beanie", "Cap", "Jacket", "Hood", "Pocket", "Skirt", "Lap" } do
				table.insert(want, style .. name)
			end
		end
		for _, name in want do
			local s = Shapes.SHAPES[name]
			assert(s, `no shape for {name}`)
			for i = 1, 3 do
				assert(s.size[i] > 0 and s.size[i] < 3, `{name} is {s.size[i]} studs on side {i}`)
				assert(math.abs(s.centre[i]) < 2.5, `{name}'s middle is {s.centre[i]} studs from its joint`)
			end
		end
	end)

	test("avatars: the human style is a person's height, its limbs reaching joint to joint", function()
		local K = Shapes.K
		local function span(name)
			local s = Shapes.SHAPES[name]
			return s.centre[2] - s.size[2] / 2, s.centre[2] + s.size[2] / 2
		end
		local thighLow, thighTop = span("hThigh")
		assert(thighLow <= -Shapes.THIGH * K and thighTop > 0, "the thigh stops short of the hip or the knee")
		local shinLow, shinTop = span("hShin")
		assert(shinLow <= -Shapes.SHIN * K and shinTop > 0, "the shin stops short of the knee or the ankle")
		local soleLow = span("hSole")
		assert(math.abs(soleLow + Shapes.ANKLE * K) < 0.05, `the sole is {soleLow + Shapes.ANKLE * K} studs off the ground`)
		local _, headTop = span("hHead")
		local tall = (Shapes.ANKLE + Shapes.SHIN + Shapes.THIGH + 0.27) * K + headTop
		assert(tall > 5 and tall < 6.2, `{tall} studs tall`)
	end)

	test("avatars: the blocky style's faces and tee prints are all listed", function()
		for _, key in { "smile", "grin", "chill", "wink", "joy", "freckle", "cool", "shy" } do
			assert(type(Faces.faces[key]) == "number", `no face {key}`)
		end
		for _, key in { "star", "bolt", "heart", "car" } do
			assert(type(Faces.tees[key]) == "number", `no print {key}`)
		end
	end)
end

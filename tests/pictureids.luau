--!nocheck
-- The pictures looked up ahead (src/shared/PictureIds.luau). A pair with a wrong number shows as a
-- blank card in the game, so each has to look like what it is. (A picture uploaded since isn't in the
-- list and that's fine: the server looks it up.)
local PictureIds = require("../src/shared/PictureIds")

return function(test)
	test("picture ids: every uploaded picture leads to an image of its own", function()
		local n, images = 0, {}
		for picture, image in PictureIds do
			n += 1
			for _, id in { picture, image } do
				assert(type(id) == "number" and id % 1 == 0 and id >= 1e12 and id < 2 ^ 53, `{picture} = {image} isn't an id`)
			end
			assert(picture ~= image, `{picture} leads to itself`)
			assert(not images[image], `{picture} and {images[image]} lead to the same image`)
			images[image] = picture
		end
		assert(n > 0, "the list is empty")
		for picture in PictureIds do
			assert(not images[picture], `{picture} is listed as a picture and as an image`)
		end
	end)
end

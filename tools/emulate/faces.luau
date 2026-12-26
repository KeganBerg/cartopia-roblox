--!nocheck
-- Gives the townspeople's faces and tee prints (shared/AvatarFaces) stand-in ids in the emulator,
-- so figures wear their Decals there before the pictures are uploaded; tools/emulate/render.mjs
-- draws each stand-in id (900000000 + its place in build/avatarfaces/list.json) from its picture.
-- Call it once after Emu.load: require("./faces")(emu)

local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(emu)
	local ok, text = pcall(fs.readFile, "build/avatarfaces/list.json")
	if not ok then
		return
	end
	emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMeshes).preview = true
	local Faces = emu.require(emu.game:GetService("ReplicatedStorage").Shared.AvatarFaces)
	for i, item in serde.decode("json", text) do
		local key = string.gsub(item.key, "^tee%-", "")
		local group = if string.sub(item.key, 1, 4) == "tee-" then Faces.tees else Faces.faces
		if group[key] ~= nil then
			group[key] = 900000000 + i
		end
	end
end

-- Looks up the image inside every uploaded picture the game shows, for src/shared/PictureIds.luau.
--
-- Open Cloud names a picture by its decal's id, and only code running in Roblox can say which image
-- is inside it. A server used to look all of them up after it started, so pictures came in late
-- (the Race menu's four doors were blank on a phone, 2026-12-28). Run this now and then instead:
--
-- 1. Build the place (rojo build -o x.rbxl) and open it in Studio, signed in as the game's owner.
-- 2. Run this in the command bar or through the Studio MCP, in Edit mode. Nothing is changed.
-- 3. It prints lines "PICID <decal>=<image>" and at the end "PICID-DONE <found> of <asked>". They're
--    also in Studio's log (%LOCALAPPDATA%\Roblox\logs), to copy from exactly.
-- 4. node tools/studio/picture-ids.mjs <file with those lines>
--
-- Pictures uploaded since the last run still work: the server looks those up (server/Pictures).

local RS = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local AT_ONCE = 12

local ids: { number } = {}
local seen: { [number]: boolean } = {}
local function gather(t: any, depth: number)
	for _, v in t do
		if type(v) == "table" and depth < 6 then
			gather(v, depth + 1)
		elseif type(v) == "number" and v >= 1e11 and v % 1 == 0 and not seen[v] then
			seen[v] = true
			table.insert(ids, v)
		end
	end
end
for _, name in { "AuraTextures", "CityTextures", "AvatarFaces", "IconImages", "WorldMapArt", "PlotMapArt", "CallCardLooks", "TrophyArt" } do
	gather(require(RS.Shared[name]) :: any, 0)
end
gather((require(RS.Shared.Models.Catalog) :: any).TEXTURES, 0)

local at, found, running = 0, 0, AT_ONCE
for _ = 1, AT_ONCE do
	task.spawn(function()
		while at < #ids do
			at += 1
			local id = ids[at]
			for _ = 1, 3 do
				local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
				if ok and model then
					local decal = model:FindFirstChildWhichIsA("Decal", true)
					local image = decal and string.match(decal.Texture, "(%d+)%s*$")
					model:Destroy()
					if image then
						found += 1
						print(`PICID {string.format("%d", id)}={image}`)
					end
					break
				end
				task.wait(1)
			end
		end
		running -= 1
	end)
end
while running > 0 do
	task.wait(0.2)
end
print(`PICID-DONE {found} of {#ids}`)

--!nocheck
-- Studio only: looks up the image inside each aura and trophy picture, as server/Pictures does in
-- the game, and counts the ones Roblox won't give.
local InsertService = game:GetService("InsertService")
local Shared = game:GetService("ReplicatedStorage").Shared
local queue = {}
for key, t in require(Shared.AuraTextures) do
	table.insert(queue, { key, t.id })
end
local Art = require(Shared.TrophyArt)
for key, id in Art.ids do
	table.insert(queue, { key, id })
end
for key, ids in Art.big.ids do
	for i, id in ids do
		table.insert(queue, { `{key} big{i}`, id })
	end
end
local total, done, bad = #queue, 0, 0
for _ = 1, 8 do
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1)
			local ok, model
			for try = 1, 3 do
				ok, model = pcall(InsertService.LoadAsset, InsertService, job[2])
				if ok then
					break
				end
				task.wait(try)
			end
			local decal = ok and model:FindFirstChildWhichIsA("Decal", true)
			if decal then
				workspace:SetAttribute(`Splash{job[2]}`, decal.Texture)
			else
				bad += 1
				warn(`AURALAB picture failed: {job[1]} {job[2]} {if ok then "no decal inside" else model}`)
			end
			done += 1
			workspace:SetAttribute("LabPictures", `{done} of {total}, {bad} failed`)
		end
	end)
end

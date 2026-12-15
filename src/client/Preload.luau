--!strict
-- Downloads every mesh, texture and picture under some folders before they're shown, in a few
-- batches at once so one slow download doesn't hold up the rest (the same way the loading screen,
-- first/Loading, fetches a returning player's town). Used when a new player's town is built after
-- they pick a plot (client/Popups/Claim): shown straight away, its buildings were still
-- downloading, so the far half of the town was only grey ground and shadows for a few seconds.

local ContentProvider = game:GetService("ContentProvider")

local Preload = {}

local BATCHES = 8

-- The content ids under each root (meshes, textures, decals, pictures).
function Preload.ids(roots: { Instance? }): { string }
	local wanted: { [string]: boolean } = {}
	for _, root in roots do
		if root then
			for _, d in root:GetDescendants() do
				local ids: { string } = {}
				if d:IsA("MeshPart") then
					ids = { d.MeshId, d.TextureID }
				elseif d:IsA("Decal") then -- Textures too
					ids = { d.Texture }
				elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
					ids = { d.Image }
				elseif d:IsA("SpecialMesh") then
					ids = { d.MeshId, d.TextureId }
				end
				for _, id in ids do
					if id ~= "" then
						wanted[id] = true
					end
				end
			end
		end
	end
	local list: { string } = {}
	for id in wanted do
		table.insert(list, id)
	end
	return list
end

-- Fetches them; returns once all are in or after `secs` seconds, whichever is first.
-- progress(done, total) is called as each one comes in.
function Preload.run(roots: { Instance? }, secs: number, progress: ((number, number) -> ())?)
	local list = Preload.ids(roots)
	local total, done, running = #list, 0, 0
	if total == 0 then
		return
	end
	for b = 1, BATCHES do
		local batch = {}
		for i = b, total, BATCHES do
			table.insert(batch, list[i])
		end
		if #batch > 0 then
			running += 1
			task.spawn(function()
				pcall(ContentProvider.PreloadAsync, ContentProvider, batch, function()
					done += 1
					if progress then
						progress(done, total)
					end
				end)
				running -= 1
			end)
		end
	end
	local stop = os.clock() + secs
	while running > 0 and os.clock() < stop do
		task.wait(0.1)
	end
end

return Preload

--!strict
-- Downloads every mesh, texture and picture under some folders before they're shown, in a few
-- batches at once so one slow download doesn't hold up the rest (the same way the loading screen,
-- first/Loading, fetches a returning player's town). Used when a new player's town is built after
-- they pick a plot (client/Popups/Claim): shown straight away, its buildings were still
-- downloading, so the far half of the town was only grey ground and shadows for a few seconds.

local ContentProvider = game:GetService("ContentProvider")

local Preload = {}

local BATCHES = 8

-- What to fetch under each root: one instance for each new mesh, texture or picture (meshes,
-- textures, decals, pictures), and how many different ids that is. Instances, not id strings:
-- PreloadAsync takes a bare id string for a picture, so every mesh id handed over as a string
-- failed ("Asset type does not match requested type", ~110 warnings on join, Studio check
-- 2026-12-25) and those meshes weren't fetched early at all.
function Preload.ids(roots: { Instance? }): ({ Instance }, number)
	local seen: { [string]: boolean } = {}
	local list: { Instance } = {}
	local n = 0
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
				local new = false
				for _, id in ids do
					if id ~= "" and not seen[id] then
						seen[id] = true
						n += 1
						new = true
					end
				end
				if new then
					table.insert(list, d)
				end
			end
		end
	end
	return list, n
end

-- Fetches them; returns once all are in or after `secs` seconds, whichever is first.
-- progress(done, total) is called as each one comes in.
function Preload.run(roots: { Instance? }, secs: number, progress: ((number, number) -> ())?)
	local list, ids = Preload.ids(roots)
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
				-- (Called once per id fetched, a mesh's and its texture's each.)
				pcall(ContentProvider.PreloadAsync, ContentProvider, batch, function()
					done = math.min(done + 1, ids)
					if progress then
						progress(done, ids)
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

-- Starts fetching them and answers straight away with a wait: call it to hold until all are in, or
-- until `secs` seconds have passed since the start.
function Preload.start(roots: { Instance? }): (number) -> ()
	local began, done = os.clock(), false
	task.spawn(function()
		Preload.run(roots, 30)
		done = true
	end)
	return function(secs: number)
		while not done and os.clock() - began < secs do
			task.wait(0.05)
		end
	end
end

return Preload

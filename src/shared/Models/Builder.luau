--!strict
-- Builds Roblox models from Catalog: the web game's own buildings and cars, converted part for
-- part by tools/models/build.mjs.
--
-- Blocks, cylinders and balls are plain parts. Meshes are copies of MeshParts the server loads
-- from the uploaded mesh packs (Builder.loadMeshes); a mesh whose pack isn't uploaded or didn't
-- load shows as a box of its size and colour instead.
--
-- Every model is built once as a template and cloned after that.

local Catalog = require(script.Parent.Catalog)
local Meshes = require(script.Parent.Meshes)
local Scenery = require(script.Parent.Scenery)
local RaceScenery = require(script.Parent.RaceScenery)
local Insert = require(script.Parent.Insert)
local ShapesWait = require(script.Parent.Parent.ShapesWait)
local TownNeeds = require(script.Parent.Parent.TownNeeds)
local LowBench = require(script.Parent.Parent.LowBench)
local GlobeCrown = require(script.Parent.GlobeCrown)
local Pictures = require(script.Parent.Parent.Pictures)
local Paint = require(script.Parent.Paint)

local Builder = {}

-- Written by the model build (tools/models/build.mjs); empty in a build from before mods.
local MOD_DROPS: { [string]: any } = (Catalog :: any).MOD_DROPS or {}
local WHEELS: { [string]: any } = (Catalog :: any).WHEELS or {}
local SPINS: { [string]: any } = (Catalog :: any).SPINS or {}
local PANEL_DROPS: { [string]: any } = (Catalog :: any).PANEL_DROPS or {}
local TRIM: { [string]: any } = (Catalog :: any).TRIM or {}
local TAIL = "#ff1744" -- a tail lamp's red
local MUDFLAP = 0.5 -- studs: red reaching lower than this is the rally car's mud flaps, not a lamp
-- Parts left out in some seasons (part index -> seasons): marked "Hide" for client/SeasonLook.
local SEASON_HIDE: { [string]: { [number]: string } } = (Catalog :: any).SEASON_HIDE or {}

local templates: { [string]: Model } = {}
local meshParts: { [string]: MeshPart } = {}
-- Templates built while some of their meshes hadn't arrived (stand-in boxes in them): dropped as
-- soon as a mesh arrives, so the next build of that model uses the real shapes.
local boxed: { [string]: boolean } = {}

local function meshArrived()
	for name in boxed do
		templates[name] = nil
	end
	table.clear(boxed)
end

-- How far each mesh pack has got: loading, or done (loaded). A pack that failed is left out, so
-- it can be tried again.
local packState: { [number]: "loading" | "done" } = {}

-- Whether a loaded mesh came in the shape it was made: its own size (MeshSize) in the same
-- proportions as the converter recorded (Meshes.MESHES). A mesh Roblox imported turned on its side
-- or squashed would be stretched by its part's size into long beams across the sky, so one that
-- doesn't fit is treated as not loaded and left out. Only the countryside's meshes are checked,
-- where a missing piece is simply not drawn (a town would show a box).
local sceneryMeshes: { [string]: boolean }? = nil
local function fits(d: MeshPart): boolean
	if not sceneryMeshes then
		local set = {}
		for _, list in { Scenery.MODELS, RaceScenery.MODELS } do
			for _, parts in list do
				for _, p in parts do
					if p[1] == "m" then
						set[p[13]] = true
					end
				end
			end
		end
		sceneryMeshes = set
	end
	if not (sceneryMeshes :: any)[d.Name] then
		return true
	end
	local want = Meshes.MESHES[d.Name]
	local ok, got = pcall(function()
		return d.MeshSize
	end)
	if not want or not ok or typeof(got) ~= "Vector3" or got.Magnitude < 1e-6 then
		return true
	end
	local lo, hi = math.huge, 0
	for _, axis in { "X", "Y", "Z" } do
		local w, g = (want.size :: any)[axis], (got :: any)[axis]
		-- (Very thin sides are left out: the converter rounds them up.)
		if w > 0.2 then
			local r = math.max(g, 1e-6) / w
			lo = math.min(lo, r)
			hi = math.max(hi, r)
		end
	end
	return hi == 0 or hi / lo < 1.5
end

-- Loads mesh packs (server only) and shares a copy of each mesh with the clients through
-- ReplicatedStorage.MeshLibrary once that exists. Calls back after each pack.
local function loadPacks(assets: { number }, each: (() -> ())?, priority: Insert.Priority?)
	for _, asset in assets do
		packState[asset] = "loading"
		task.spawn(function()
			local model, err = Insert.load(asset, priority)
			packState[asset] = if model then "done" else nil
			if model then
				local library = game:GetService("ReplicatedStorage"):FindFirstChild("MeshLibrary")
				for _, d in model:GetDescendants() do
					if d:IsA("MeshPart") and not meshParts[d.Name] and fits(d) then
						meshParts[d.Name] = d
						meshArrived()
						if library then
							local copy = d:Clone()
							copy.Parent = library
						end
					end
				end
			else
				warn(`[Cartopia] mesh pack {asset} didn't load: {err}`)
			end
			if each then
				each()
			end
		end)
	end
end

-- The packs only the race venues (RaceScenery) and Rusty's rescue lot ("rescue:" models) use,
-- found once: nobody sees them until a race starts or they go searching, so a new server doesn't
-- hold its first players up for them (Builder.loadVenues).
local venuePacks: { [number]: boolean }? = nil
local function venueOnly(): { [number]: boolean }
	if venuePacks then
		return venuePacks
	end
	local function assetsOf(list: { [string]: { any } }, into: { [number]: boolean }, rescue: boolean?)
		for name, parts in list do
			if rescue ~= nil and (string.sub(name, 1, 7) == "rescue:") ~= rescue then
				continue
			end
			for _, p in parts do
				local m = p[1] == "m" and Meshes.MESHES[p[13]]
				if m and m.asset ~= 0 then
					into[m.asset] = true
				end
			end
		end
	end
	local elsewhere: { [number]: boolean } = {}
	assetsOf(Catalog.MODELS, elsewhere, false)
	assetsOf(Scenery.MODELS, elsewhere)
	local set: { [number]: boolean } = {}
	assetsOf(RaceScenery.MODELS, set)
	assetsOf(Catalog.MODELS, set, true)
	for asset in elsewhere do
		set[asset] = nil
	end
	venuePacks = set
	return set
end

-- The packs these models' meshes are in (names as in shared/TownNeeds), but for a car's mod packs
-- and the far land's, which load at their own time.
local function assetsFor(names: { string }): { [number]: boolean }
	local want: { [string]: boolean } = {}
	for _, name in names do
		want[name] = true
	end
	local set: { [number]: boolean } = {}
	for name, parts in Catalog.MODELS do
		if TownNeeds.has(want, name) then
			for _, p in parts do
				local m = p[1] == "m" and Meshes.MESHES[p[13]]
				if m and m.asset ~= 0 and not (m :: any).lazy and not (m :: any).late then
					set[m.asset] = true
				end
			end
		end
	end
	return set
end

-- Puts these models' packs ahead of the rest still to load (server only, once Builder.loadMeshes has
-- asked for them). Returns whether they're all in, to be asked again until they are: false for good
-- if one of them failed, so whoever waits on it needs another way out.
function Builder.fetchFirst(names: { string }): () -> boolean
	local set = assetsFor(names)
	Insert.hurry(set)
	return function()
		for asset in set do
			if packState[asset] ~= "done" then
				return false
			end
		end
		return true
	end
end

-- Loads every uploaded mesh pack (server only: InsertService). Waits for all of them, up to
-- timeout seconds, calling progress(done, total) as each one finishes. Safe to call more than once.
-- playable is called once, as soon as players' towns can be drawn: when they're all in, or when a
-- few slow packs are holding up the rest (shared/ShapesWait). The clients' library is up by then, and
-- what's still coming reaches it as it lands; a town drawn meanwhile with stand-in boxes is drawn
-- again (TownView.redrawBoxed). first: models whose packs are asked for before the others (as
-- Builder.fetchFirst).
function Builder.loadMeshes(timeout: number?, progress: ((done: number, total: number) -> ())?, playable: (() -> ())?, first: { string }?)
	local byAsset: { [number]: boolean } = {}
	local venues = venueOnly()
	for _, m in Meshes.MESHES do
		-- A car's mod pack waits until that car needs it (Builder.loadFor), the race venues and the
		-- rescue lot until the rest is in (Builder.loadVenues), and the far land behind them
		-- (Builder.loadLate).
		if m.asset ~= 0 and not (m :: any).lazy and not (m :: any).late and not venues[m.asset] then
			byAsset[m.asset] = true
		end
	end
	local list = {}
	local ahead = if first then assetsFor(first) else {}
	for asset in byAsset do
		if ahead[asset] then
			table.insert(list, 1, asset)
		else
			table.insert(list, asset)
		end
	end
	local total = #list
	local left = total
	if progress then
		progress(0, total)
	end
	local landed = os.clock()
	loadPacks(list, function()
		left -= 1
		landed = os.clock()
		if progress then
			progress(total - left, total)
		end
	end, "shapes")
	local start = os.clock()
	local shared = false
	while left > 0 and os.clock() - start < (timeout or 60) do
		task.wait(0.1)
		local now = os.clock()
		if not shared and playable and ShapesWait.enough(total - left, total, now - start, now - landed) then
			shared = true
			table.clear(templates)
			Builder.shareMeshes()
			playable()
		end
	end
	-- Templates built before the meshes arrived used boxes; build them again.
	table.clear(templates)
	Builder.shareMeshes()
	if playable and not shared then
		playable()
	end
end

function Builder.shareMeshes()
	-- A copy of every mesh for the clients (they can't load assets themselves), which draw the
	-- countryside locally (Builder.useLibrary).
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	if not ReplicatedStorage:FindFirstChild("MeshLibrary") then
		local library = Instance.new("Folder")
		library.Name = "MeshLibrary"
		for key, part in meshParts do
			local copy = part:Clone()
			copy.Name = key
			copy.Parent = library
		end
		library.Parent = ReplicatedStorage
	end
end

-- Loads the race venues' and the rescue lot's own mesh packs (server only), after
-- Builder.loadMeshes, waiting up to timeout seconds for them. One opened before they're in fills
-- in as they arrive.
function Builder.loadVenues(timeout: number?)
	local list = {}
	for asset in venueOnly() do
		if not packState[asset] then
			table.insert(list, asset)
		end
	end
	local left = #list
	loadPacks(list, function()
		left -= 1
	end)
	local start = os.clock()
	while left > 0 and os.clock() - start < (timeout or 60) do
		task.wait(0.2)
	end
end

-- On a client: takes the meshes the server shares (see loadMeshes), waiting up to timeout seconds
-- for them. Returns whether they arrived.
-- Loads the far land's mesh packs (server only), after Builder.loadMeshes: the clients draw it
-- (client/Horizon) once every one of its meshes is in the library.
-- priority: Insert's queue to join (default "last"; the server asks "normal" ahead of the race
-- venues' packs, so a new server's far land isn't stuck behind them).
function Builder.loadLate(priority: Insert.Priority?)
	local seen: { [number]: boolean } = {}
	local list = {}
	for _, m in Meshes.MESHES do
		if m.asset ~= 0 and (m :: any).late and not seen[m.asset] then
			seen[m.asset] = true
			table.insert(list, m.asset)
		end
	end
	loadPacks(list, nil, priority or "last")
end

-- Roblox draws a MeshPart in less detail the further its middle is from the camera (Automatic
-- render fidelity). A race venue's meshes are merged over hundreds of studs of roadside, so their
-- middles are far off even where they pass the car: the crowd came out as bare boxes and balls,
-- the trees, fences and lift towers vanished and the mountains went flat. Swaps every race venue
-- mesh for a copy drawn at full detail (server only, after Builder.loadMeshes), a few at a time
-- in the background, and hands each one on to the clients through MeshLibrary as it's made.
-- Call it again for meshes whose packs came in late; each mesh is only asked for once.
local sharpened: { [string]: boolean } = {}
-- How many swaps worked and failed so far (also MeshLibrary's SharpMade/SharpFailed attributes,
-- to look at in a live server's console).
local sharpMade, sharpFailed = 0, 0

-- Swaps each of these meshes for a full-detail copy, workers (default six) at a time, handing each
-- on to the clients through MeshLibrary; returns once all are through (yields; server only).
local function sharpen(keys: { string }, workers: number?)
	local found, AssetService = pcall(game.GetService, game, "AssetService")
	if not found or #keys == 0 then
		return
	end
	local library = game:GetService("ReplicatedStorage"):FindFirstChild("MeshLibrary")
	local options = {
		RenderFidelity = Enum.RenderFidelity.Precise,
		CollisionFidelity = Enum.CollisionFidelity.Box,
	}
	-- Roblox now types the mesh as Content; a plain id string is tried too, for engines before it.
	local ContentType: any = (Content :: any)
	local function tryCreate(id: string): (boolean, any)
		local ok, made = false, nil
		if ContentType and ContentType.fromUri then
			ok, made = pcall(function()
				return (AssetService :: any):CreateMeshPartAsync(ContentType.fromUri(id), options)
			end)
		end
		if not ok or not made then
			ok, made = pcall(function()
				return (AssetService :: any):CreateMeshPartAsync(id, options)
			end)
		end
		return ok, made
	end
	-- A request Roblox never answers mustn't hold its worker for good (Studio 2026-12-26: the
	-- wheels' copies stopped at 134 with nothing failed): after CALL_WAIT seconds it counts as
	-- refused and the worker moves on; a late answer is dropped.
	local CALL_WAIT = 30
	local function create(id: string): (boolean, any)
		local result: { any }? = nil
		local waiter = coroutine.running()
		local waiting, parked = true, false
		task.spawn(function()
			local ok, made = tryCreate(id)
			if waiting then
				result = { ok, made }
				waiting = false
				if parked then
					task.spawn(waiter)
				end
			elseif made then
				made:Destroy()
			end
		end)
		if waiting then
			local timer = task.delay(CALL_WAIT, function()
				if waiting then
					waiting = false
					task.spawn(waiter)
				end
			end)
			parked = true
			coroutine.yield()
			pcall(task.cancel, timer)
		end
		if result then
			return result[1], result[2]
		end
		return false, "no answer in " .. CALL_WAIT .. " s"
	end
	local function one(key: string)
		local old = meshParts[key]
		-- (Once a dozen have failed and none worked, Roblox isn't making any: the rest are left.)
		if sharpMade == 0 and sharpFailed >= 12 then
			sharpFailed += 1
			return
		end
		-- (Retried, a little later each time: Roblox refuses some when asked for hundreds at once.)
		local ok, made = false, nil
		for attempt = 1, 3 do
			ok, made = create(old.MeshId)
			if ok and made then
				break
			end
			task.wait(attempt * 2)
		end
		if not ok or not made then
			sharpFailed += 1
			if sharpFailed == 1 then
				warn(`[Cartopia] couldn't sharpen mesh {key}: {made}`)
			end
			if library then
				library:SetAttribute("SharpFailed", sharpFailed)
				library:SetAttribute("SharpError", tostring(made):sub(1, 200))
			end
			return
		end
		sharpMade += 1
		if library then
			library:SetAttribute("SharpMade", sharpMade)
		end
		made.Name = key
		made.Anchored = true
		made.CanCollide = false
		meshParts[key] = made
		if library then
			local was = library:FindFirstChild(key)
			made:Clone().Parent = library
			if was then
				was:Destroy()
			end
		end
	end
	local nextKey, running = 0, math.min(workers or 6, #keys)
	local finished = Instance.new("BindableEvent")
	for _ = 1, running do
		task.spawn(function()
			while nextKey < #keys do
				nextKey += 1
				one(keys[nextKey])
			end
			running -= 1
			if running == 0 then
				finished:Fire()
			end
		end)
	end
	if running > 0 then
		finished.Event:Wait()
	end
	finished:Destroy()
end

-- The meshes of these Scenery/RaceScenery models not sharpened yet (and marks them).
local function unsharpened(models: { [string]: { any } }, only: string?): { string }
	local keys: { string } = {}
	for name, parts in models do
		if only and name ~= only then
			continue
		end
		-- (The web's plain strips only stand in till the sculpted ones are here, Builder.venue.)
		if models["race:scene-" .. name:sub(6)] then
			continue
		end
		-- (Dozens of palms and tufts of dune grass stand in sight at once: Roblox's own detail suits them.)
		if name:sub(1, 14) == "race:kart-palm" or name == "race:kart-marram" then
			continue
		end
		for _, p in parts do
			local key = p[13]
			-- (The far land's backing too: left at Roblox's own detail, its coarse copy poked through
			-- the full-detail land in jagged slabs.)
			if p[1] == "m" and not sharpened[key] and meshParts[key] then
				sharpened[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

local sharpening = false
-- True while Builder.sharpenHorizon is at work: the race venues wait for it (see sharpenRaces).
local horizonBusy = false
-- True till the countryside's far copy is sharp (or given up on): the wheels wait for it (see
-- sharpenWheels), so it has all of Roblox's meshes-at-a-time to itself.
local landscapeBusy = false
local LANDSCAPE_FIRST = 120 -- seconds the wheels wait for the countryside's far copy at most
-- How many full-detail copies the countryside's far copy asks for at once: the twelve the wheels
-- and the far land shared between them before (six each), only for the land players look out on
-- first. (24 at once was no sooner in Studio, 2026-12-26: Roblox makes ~40-50 a second whatever.)
local LANDSCAPE_WORKERS = 12
local HORIZON_FIRST = 240 -- seconds the race venues wait for the far land at most
function Builder.sharpenRaces()
	if sharpening then
		return
	end
	sharpening = true
	task.spawn(function()
		-- The far land first: it's round every player from their first second in a new server,
		-- while a race venue is only seen once a race starts (and drawn meanwhile at Roblox's own
		-- detail). Sharpened together, the two shared Roblox's few meshes at a time and the
		-- countryside's far copy stayed hidden for a minute and more (client/Horizon waits for it).
		local waited = os.clock()
		while horizonBusy and os.clock() - waited < HORIZON_FIRST do
			task.wait(1)
		end
		local keys = unsharpened(RaceScenery.MODELS)
		if #keys > 0 then
			sharpen(keys)
		end
		sharpening = false
	end)
end

-- The far land (Scenery "horizon:land", client/Horizon) is merged into big patches, each drawn
-- 4,000 to 15,000 studs off, so Automatic fidelity always drew them at their coarsest: each patch
-- was simplified on its own, its edges pulled away from its neighbours', and the sky showed
-- through in black jagged cracks down the hills. Waits (up to timeout seconds) for the far
-- land's late packs (Builder.loadLate), swaps its meshes for full-detail copies (about 200,000
-- triangles in all), then sets MeshLibrary's HorizonSharp, for the clients to draw it again.
-- The countryside's far copy goes first and gets its own MeshLibrary attribute, LandscapeSharp:
-- client/Horizon leaves it out until it's sharp (so the countryside past the streaming radius is
-- bare till then), while the web's far land is drawn at once and only looks better sharp.
-- MeshLibrary's LandscapeSharpAt / HorizonSharpAt: seconds after the server started (time()).
function Builder.sharpenHorizon(timeout: number)
	-- The countryside's far copy and the web game's far land (both drawn by client/Horizon).
	local keys = { "horizon:landscape", "horizon:land" }
	if not Scenery.MODELS["horizon:land"] then
		return
	end
	horizonBusy = true
	landscapeBusy = Scenery.MODELS["horizon:landscape"] ~= nil
	local deadline = os.clock() + timeout
	local library = game:GetService("ReplicatedStorage"):FindFirstChild("MeshLibrary")
	for _, key in keys do
		-- Each one as soon as its own packs have come in (the countryside's copy doesn't wait for
		-- the far land's). A mesh not uploaded yet (asset 0), or whose pack failed or is done
		-- without it, isn't waited for: one missing pack held the whole far land back (hidden on
		-- every client) for the full timeout (Studio 2026-12-26: 564 of its meshes at asset 0).
		while os.clock() < deadline do
			local missing = false
			for _, p in Scenery.MODELS[key] or {} do
				if p[1] == "m" and not meshParts[p[13]] then
					local m = Meshes.MESHES[p[13]]
					if m and m.asset ~= 0 and packState[m.asset] == "loading" then
						missing = true
						break
					end
				end
			end
			if not missing then
				break
			end
			task.wait(1)
		end
		if Scenery.MODELS[key] then
			sharpen(unsharpened(Scenery.MODELS, key), if key == "horizon:landscape" then LANDSCAPE_WORKERS else nil)
		end
		if key == "horizon:landscape" then
			landscapeBusy = false
			if library then
				library:SetAttribute("LandscapeSharpAt", math.floor(time() * 10) / 10)
				library:SetAttribute("LandscapeSharp", true)
			end
		end
	end
	horizonBusy = false
	landscapeBusy = false
	if library then
		library:SetAttribute("HorizonSharpAt", math.floor(time() * 10) / 10)
		library:SetAttribute("HorizonSharp", true)
	end
end

-- Every car's wheels: the tyres and rims Catalog.WHEELS names, and the whole of each rims mod
-- (a "mod:<car>:<rims>" model, which takes the stock rims' place: its MOD_DROPS are the car's RIMS).
-- Left at Roblox's own (Automatic) detail, a 3-stud wheel is simplified so hard that close up it
-- showed as a plain cylinder with a flat grey face, no tread, rim or spokes (Kegan, 2026-12-11).
-- These are drawn at full detail instead (Builder.sharpenWheels); built wheel parts carry their
-- mesh's key as the "Sharp" attribute so a car built before that can catch up (sharpenParts).
local RIMS: { [string]: { number } } = (Catalog :: any).RIMS or {}
local wheelSet: { [string]: boolean }? = nil
local function wheelKeys(): { [string]: boolean }
	if wheelSet then
		return wheelSet
	end
	local set: { [string]: boolean } = {}
	local function sameList(a: { number }, b: { number }): boolean
		if #a ~= #b then
			return false
		end
		for i, v in a do
			if b[i] ~= v then
				return false
			end
		end
		return true
	end
	for car, ids in WHEELS do
		local parts = Catalog.MODELS[car]
		if not parts then
			continue
		end
		for _, i in ids do
			local p = parts[i]
			if p and p[1] == "m" then
				set[p[13]] = true
			end
		end
		local rims = RIMS[car]
		for mod, dropped in MOD_DROPS[car] or {} do
			local fitted = rims and sameList(dropped, rims) and Catalog.MODELS[`mod:{car}:{mod}`]
			if fitted then
				for _, p in fitted do
					if p[1] == "m" then
						set[p[13]] = true
					end
				end
			end
		end
	end
	-- (And the townspeople's dogs, the animals, the gold nuggets, the star over cars on show and the motor museum's exhibits, client/Dogs and client/AnimalMeshes: small meshes seen close up, their coats' colours cut
	-- along lines that Roblox's own coarser copies would pull apart into gaps.)
	for name, parts in Catalog.MODELS do
		if string.sub(name, 1, 5) == "dogs:" or string.sub(name, 1, 8) == "animals:" or string.sub(name, 1, 8) == "nuggets:" or string.sub(name, 1, 8) == "markers:" or string.sub(name, 1, 8) == "streets:" or string.sub(name, 1, 9) == "motor:car" then
			for _, p in parts do
				if p[1] == "m" then
					set[p[13]] = true
				end
			end
		end
	end
	-- (And the bare winter trees: a coarser copy of a thin twig is a stray splinter in the air. The far
	-- ones have their own simple mesh, so full detail is cheap: tools/models/props/nature.mjs.)
	for name, parts in Catalog.MODELS do
		if string.sub(name, 1, 11) == "nature:tree" or string.sub(name, 1, 10) == "nature:far" then
			for _, p in parts do
				if p[1] == "m" then
					set[p[13]] = true
				end
			end
		end
	end
	-- (And the Sparkplug Customs cars' paint with the two-tones lying on it: a coarser copy of either
	-- would bulge through the other.)
	for name, parts in Catalog.MODELS do
		if string.sub(name, 1, 3) == "cw_" or string.sub(name, 1, 7) == "kit:cw_" then
			local tone = string.find(name, ":tone:", 1, true) ~= nil
			for _, p in parts do
				local look = p[1] == "m" and Catalog.LOOKS[p[12]]
				if look and (tone or look.paint) then
					set[p[13]] = true
				end
			end
		end
	end
	wheelSet = set
	return set
end
Builder.wheelKeys = wheelKeys

-- One part's full-detail mesh, if it's made by now and the part hasn't got it (also for a copy some
-- module keeps to clone from, which no search of the world finds: client/Dogs, client/AnimalMeshes).
function Builder.sharpenPart(d: Instance): boolean
	if not d:IsA("MeshPart") or d.RenderFidelity == Enum.RenderFidelity.Precise then
		return false
	end
	local key = d:GetAttribute("Sharp")
	local sharp = type(key) == "string" and meshParts[key]
	if not sharp or sharp.RenderFidelity ~= Enum.RenderFidelity.Precise then
		return false
	end
	local cf, size = d.CFrame, d.Size
	local ok = pcall(function()
		(d :: any):ApplyMesh(sharp)
	end)
	if ok then
		d.Size = size
		d.CFrame = cf
	end
	return ok
end

-- Puts the full-detail wheels on parts built before they were made: every wheel part under
-- these roots still at Roblox's own detail takes its full-detail mesh (MeshPart:ApplyMesh keeps
-- the part itself, so turning-wheel rigs and leaning copies still hold it). Returns how many.
function Builder.sharpenParts(roots: { Instance }): number
	local n = 0
	for _, root in roots do
		for _, d in root:GetDescendants() do
			if Builder.sharpenPart(d) then
				n += 1
			end
		end
	end
	return n
end

-- Swaps every car's wheel meshes loaded so far for full-detail copies (server only, yields), then
-- puts them on the cars already built. Call again after a car's lazy mod packs load (loadFor):
-- each mesh is only asked for once.
local wheelsBusy, wheelsAgain = false, false
function Builder.sharpenWheels()
	if wheelsBusy then
		wheelsAgain = true
		return
	end
	wheelsBusy = true
	-- After the countryside's far copy (Builder.sharpenHorizon): on a new server that's what every
	-- player looks out on from their first second, and client/Horizon leaves it out till it's sharp,
	-- while wheels at Roblox's own detail are only plainer close up.
	local waited = os.clock()
	while landscapeBusy and os.clock() - waited < LANDSCAPE_FIRST do
		task.wait(0.5)
	end
	repeat
		wheelsAgain = false
		local keys: { string } = {}
		for key in wheelKeys() do
			if not sharpened[key] and meshParts[key] then
				sharpened[key] = true
				table.insert(keys, key)
			end
		end
		if #keys > 0 then
			sharpen(keys)
			-- Models built from here on use them...
			table.clear(templates)
			-- ...and the ones already out catch up.
			local roots: { Instance } = { workspace }
			local library = game:GetService("ReplicatedStorage"):FindFirstChild("ModelLibrary")
			if library then
				table.insert(roots, library)
			end
			Builder.sharpenParts(roots)
		end
	until not wheelsAgain
	wheelsBusy = false
end

-- Goes up each time a mesh reaches a client after Builder.useLibrary (late packs, a car's mods,
-- Builder.sharpenRaces), so a model it keeps can be built again.
Builder.meshVersion = 0

-- On a client, the cars already drawn here (the town, garage and card viewports, the driven car's
-- leaning copy) take full-detail wheels as they arrive from the server: one pass a second at most.
local catchUpQueued = false
local function clientCatchUp()
	if catchUpQueued then
		return
	end
	catchUpQueued = true
	task.delay(1, function()
		catchUpQueued = false
		local roots: { Instance } = { workspace }
		local library = game:GetService("ReplicatedStorage"):FindFirstChild("ModelLibrary")
		if library then
			table.insert(roots, library)
		end
		local player = game:GetService("Players").LocalPlayer
		local gui = player and player:FindFirstChildOfClass("PlayerGui")
		if gui then
			table.insert(roots, gui)
		end
		Builder.sharpenParts(roots)
	end)
end

function Builder.useLibrary(timeout: number?): boolean
	local library = game:GetService("ReplicatedStorage"):WaitForChild("MeshLibrary", timeout or 60)
	if not library then
		return false
	end
	for _, d in library:GetChildren() do
		if d:IsA("MeshPart") and fits(d) then
			meshParts[d.Name] = d
		end
	end
	table.clear(templates)
	-- Meshes the server loads later (a car's mods, Builder.loadFor) arrive one by one. So do the
	-- race venues' and far land's full-detail copies (Builder.sharpenRaces, sharpenHorizon), replacing
	-- the ones already here: race and far-land models built from then on use them.
	library.ChildAdded:Connect(function(d: Instance)
		if d:IsA("MeshPart") and fits(d) then
			if meshParts[d.Name] and meshParts[d.Name] ~= d then
				local wheel = wheelKeys()[d.Name] == true
				for name in templates do
					if wheel or name:sub(1, 5) == "race:" or name:sub(1, 8) == "horizon:" then
						templates[name] = nil
					end
				end
				if wheel then
					clientCatchUp()
				end
			end
			meshParts[d.Name] = d
			meshArrived()
			Builder.meshVersion += 1
		end
	end)
	Builder.meshVersion += 1 -- (What was tried before the library came can be tried again.)
	return true
end

-- Finds a mesh: one already taken, or (on a client) one that has reached the shared library since.
-- A big library replicates over a while after the folder itself turns up, so a model built early
-- can be missing meshes that arrive later.
local function findMesh(key: string): MeshPart?
	local hit = meshParts[key]
	if hit then
		return hit
	end
	local library = game:GetService("ReplicatedStorage"):FindFirstChild("MeshLibrary")
	local d = library and library:FindFirstChild(key)
	if d and d:IsA("MeshPart") and fits(d) then
		meshParts[key] = d
		meshArrived()
		return d
	end
	return nil
end

-- Whether every mesh of a model has arrived, so a build of it now has no stand-in boxes.
function Builder.complete(name: string): boolean
	if Builder.previewMeshes then
		return true
	end
	local parts = Catalog.MODELS[name]
	if not parts then
		return true
	end
	for _, p in parts do
		if p[1] == "m" and not findMesh(p[13]) then
			return false
		end
	end
	return true
end

-- Whether a built model has stand-in boxes for meshes that hadn't arrived when it was built.
function Builder.boxed(model: Instance): boolean
	if Builder.previewMeshes then
		return false
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Mesh") ~= nil and not d:IsA("MeshPart") then
			return true
		end
	end
	return false
end

-- Loads the mesh packs of a car itself (server only) when some of its meshes are missing (their
-- pack failed or is still queued), waiting up to timeout seconds. Returns whether they're all in.
function Builder.loadCar(car: string, timeout: number?): boolean
	local parts = Catalog.MODELS[car]
	if not parts or Builder.complete(car) then
		return true
	end
	for _, p in parts do
		local m = p[1] == "m" and not meshParts[p[13]] and Meshes.MESHES[p[13]]
		if m and m.asset ~= 0 and not packState[m.asset] then
			loadPacks({ m.asset }, nil, "first")
		end
	end
	local start = os.clock()
	while not Builder.complete(car) and os.clock() - start < (timeout or 8) do
		task.wait(0.1)
	end
	return Builder.complete(car)
end

-- The packs each car's mods are in, found once.
local modPacks: { [string]: { number } } = {}

local function packsOf(car: string): { number }
	local hit = modPacks[car]
	if hit then
		return hit
	end
	local seen: { [number]: boolean } = {}
	local assets: { number } = {}
	-- (And a Sparkplug Customs base car's fronts, backs, hoods and two-tones, "kit:<car>:", in the same packs.)
	local mods, panels, kits = `mod:{car}:`, `panel:{car}:`, `kit:{car}:`
	for name, parts in Catalog.MODELS do
		if name:sub(1, #mods) == mods or name:sub(1, #panels) == panels or name:sub(1, #kits) == kits then
			for _, p in parts do
				local m = p[1] == "m" and Meshes.MESHES[p[13]]
				if m and m.asset ~= 0 and not seen[m.asset] then
					seen[m.asset] = true
					table.insert(assets, m.asset)
				end
			end
		end
	end
	modPacks[car] = assets
	return assets
end

-- Whether a car's mod packs have all loaded (true when it has none to load).
function Builder.modsReady(car: string): boolean
	for _, a in packsOf(car) do
		if packState[a] ~= "done" then
			return false
		end
	end
	return true
end

-- Loads the mesh packs of a car's mods (server only), waiting up to timeout seconds. The meshes
-- reach the clients through MeshLibrary.
function Builder.loadFor(car: string, timeout: number?)
	local assets = packsOf(car)
	for _, a in assets do
		if not packState[a] then
			-- Counted done even if it failed, so the town isn't drawn again and again waiting for it.
			loadPacks({ a }, function()
				packState[a] = "done"
			end, "first")
		end
	end
	local start = os.clock()
	while not Builder.modsReady(car) and os.clock() - start < (timeout or 20) do
		task.wait(0.1)
	end
	-- Its rims mods' wheels at full detail too, in the background.
	if game:GetService("RunService"):IsServer() then
		task.spawn(Builder.sharpenWheels)
	end
end

-- Loads the shapes of a car's door (client/CarDoor; server only), in the background. They reach the
-- clients through MeshLibrary.
function Builder.loadDoor(car: string)
	for _, name in { `door:{car}`, `shell:{car}`, `door:{car}:panels`, `shell:{car}:panels` } do
		for _, p in Catalog.MODELS[name] or {} do
			local m = p[1] == "m" and not meshParts[p[13]] and Meshes.MESHES[p[13]]
			if m and m.asset ~= 0 and not packState[m.asset] then
				loadPacks({ m.asset }, nil, "first")
			end
		end
	end
end

-- Whether a mesh has a real MeshPart (false: it's drawn as a box).
function Builder.hasMesh(key: string): boolean
	return (meshParts :: any)[key] ~= nil
end

local function color(hex: string): Color3
	return Color3.fromHex(hex)
end

local function addText(part: BasePart, text: { text: string, fg: string, bg: string })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- the web game's +Z side, which faces the street
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	-- The web game paints chequers (the finish line, the flag) as rows of ▚ in its sign font; Roblox's
	-- fonts have no such letter, so they're drawn as squares: two rows, two squares a letter.
	local _, checks = string.gsub(text.text, "▚", "")
	if checks > 0 and string.gsub(text.text, "[▚%s]", "") == "" then
		local cols = checks * 2
		gui:SetAttribute("Checker", cols)
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = color(text.bg)
		back.BorderSizePixel = 0
		back.Parent = gui
		for i = 0, cols - 1 do
			for j = 0, 1 do
				if (i + j) % 2 == 1 then
					local cell = Instance.new("Frame")
					cell.Position = UDim2.fromScale(i / cols, j / 2)
					cell.Size = UDim2.fromScale(1 / cols, 0.5)
					cell.BackgroundColor3 = color(text.fg)
					cell.BorderSizePixel = 0
					cell.Parent = back
				end
			end
		end
		gui.Parent = part
		return
	end
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = color(text.bg)
	label.BorderSizePixel = 0
	label.TextColor3 = color(text.fg)
	label.Text = text.text
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.Parent = label
	local SignText = require(script.Parent.Parent:WaitForChild("SignText")) :: any
	SignText.mark(label, "LuckiestGuy")
	label.Parent = gui
	gui.Parent = part
end

-- ---- Curtain glass ----
-- The glass walls of the office towers, the hospital, the condos and the landmarks (the web's
-- glassMat: curtainTex over a tint) keep their windows: the web's window picture (Catalog.TEXTURES
-- curtain, four panes across and four floors up) tiled over each face at the web's size
-- (look.glass = studs across, studs up) and tinted the glass's colour, as three.js multiplies the
-- picture by it. Faces the picture doesn't cover (roofs, the thin edges) take the picture's
-- average colour times the tint, so they match from afar. After dark client/WindowLights lights
-- about half the panes (curtainGlow); in Rave Mode the penthouse (look.club) glows the club's
-- colour (client/Rave).
local CURTAIN_AVG = Color3.fromRGB(184, 196, 203)
local CURTAIN: { image: number, span: number, name: string }? = ((Catalog :: any).TEXTURES or {}).curtain
local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
-- Models with curtain glass, whose copies need their pictures set again (Builder.build).
local pictured: { [string]: boolean } = {}

local function curtain(part: BasePart, look: any)
	local t = CURTAIN
	if not t or t.image == 0 then
		return
	end
	local tint = color(look.color)
	part.Color = Color3.new(tint.R * CURTAIN_AVG.R, tint.G * CURTAIN_AVG.G, tint.B * CURTAIN_AVG.B)
	part.Reflectance = 0.08
	part:AddTag("Curtain")
	if look.club then
		part:SetAttribute("Club", true)
	end
	-- A pane drawn as a thin box shows the picture on its two broad faces; a shaped piece (an
	-- extruded shaft, a crown) is projected on from all four sides, the way it was drawn.
	local size = part.Size
	local faces = SIDES
	if not part:IsA("MeshPart") then
		if size.Z <= 0.5 and size.Z < size.X then
			faces = { Enum.NormalId.Front, Enum.NormalId.Back }
		elseif size.X <= 0.5 and size.X < size.Z then
			faces = { Enum.NormalId.Left, Enum.NormalId.Right }
		end
	end
	for _, face in faces do
		local across = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then size.Z else size.X
		local tex = Instance.new("Texture")
		tex.Name = "Curtain"
		tex.Face = face
		tex.Texture = Pictures.content(t.image)
		tex:SetAttribute("Picture", t.image)
		tex.StudsPerTileU = look.glass[1]
		tex.StudsPerTileV = look.glass[2]
		-- Whole panes in from both edges, and a floor line at the top.
		tex.OffsetStudsU = (look.glass[1] - across % look.glass[1]) / 2
		tex.OffsetStudsV = (look.glass[2] - size.Y % look.glass[2])
		tex.Color3 = tint
		-- Which image it is, for the preview tools (tools/emulate/render.mjs).
		tex:SetAttribute("Pattern", t.name)
		tex.Parent = part
	end
end

-- For a part whose look isn't in Catalog.LOOKS: Catalog and the scenery files are written by the
-- same model build, but a merge can pair one build's Catalog with another's scenery, and a grey
-- piece is better than a race that won't start.
local NO_LOOK = { color = "#9e9e9e", transparency = 0, material = "SmoothPlastic" }

local function makePart(p: { any }): BasePart
	local kind: string = p[1]
	local cf = CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8])
	local size = Vector3.new(p[9], p[10], p[11])
	local look = Catalog.LOOKS[p[12]] or NO_LOOK
	local part: BasePart
	if kind == "m" then
		local template = meshParts[p[13]]
		if template then
			part = template:Clone()
			;(part :: MeshPart).TextureID = ""
			-- The packs' materials come in as SurfaceAppearance, which would hide the look's colour.
			for _, child in part:GetChildren() do
				if child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
		else
			-- Not uploaded yet (or didn't load): a box of the mesh's size stands in.
			part = Instance.new("Part")
			part:SetAttribute("Mesh", p[13])
		end
		if wheelKeys()[p[13]] then
			part:SetAttribute("Sharp", p[13])
		end
	elseif kind == "c" then
		local c = Instance.new("Part")
		c.Shape = Enum.PartType.Cylinder
		part = c
	elseif kind == "s" then
		local s = Instance.new("Part")
		s.Shape = Enum.PartType.Ball
		part = s
	else
		part = Instance.new("Part")
		if kind == "e" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end
	part.Size = size
	if kind == "m" and part:IsA("MeshPart") then
		-- Roblox's glTF import turns the geometry half round about Y, so a mesh placed as the web
		-- game places it lands mirrored through its own middle; turn it back.
		part.CFrame = cf * CFrame.Angles(0, math.pi, 0)
	else
		part.CFrame = cf
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color(look.color)
	part.Transparency = look.transparency
	part.Material = (Enum.Material :: any)[look.material]
	-- Glass (car windows, shop windows) catches the sky like real glass does (client/DayNight's sky
	-- reflections light it).
	if look.material == "Glass" then
		part.Reflectance = 0.12
	end
	-- Kept cheap for big towns: only the town's Hit boxes take clicks and rays, and pieces smaller
	-- than a stud or so cast no shadow (from the town view nobody sees it, and each one costs).
	part.CanQuery = false
	part.CastShadow = look.transparency < 0.5 and math.max(size.X, size.Y, size.Z) > 1.5
	if look.paint then
		part:SetAttribute("Paint", true)
	end
	if look.tone then
		-- (A Sparkplug Customs two-tone: its own colour, in the paint's finish. Paint.apply.)
		part:SetAttribute("Tone", look.tone)
	end
	if look.text then
		addText(part, look.text)
	end
	if look.glass then
		curtain(part, look)
	end
	if look.live then
		-- (A piece that moves, client/LandmarkLife: what it's part of, and where that stands.)
		part:SetAttribute("Live", look.live)
	end
	if p[14] then
		-- (Which of the model's parked cars it's a piece of, for server/TownView.)
		part:SetAttribute("Vehicle", p[14])
	end
	return part
end

-- Set by the preview tools (tools/emulate), which draw every mesh from its geometry, so stand-in
-- boxes count as the real thing there.
Builder.previewMeshes = false

-- Whether a model of that name exists: "pizza@1" for buildings (id@level), "pip" for cars.
function Builder.has(name: string): boolean
	return Catalog.MODELS[name] ~= nil or Scenery.MODELS[name] ~= nil or RaceScenery.MODELS[name] ~= nil
end

-- More models to build from (a building's grown levels, server/Levels/<id>, which only the server
-- draws), alongside Catalog's own.
function Builder.addModels(models: { [string]: any })
	for name, parts in models do
		Catalog.MODELS[name] = parts
	end
end

-- A building's model at a level, falling back to the nearest level converted. block: a merged
-- block's scale ("2x1x1", "1x1x2", "2x2x2"), for the model drawn for that block ("id@level/block").
function Builder.buildingName(id: string, level: number?, block: string?): string?
	for l = math.clamp(level or 1, 1, 10), 1, -1 do
		local name = if block then `{id}@{l}/{block}` else `{id}@{l}`
		if Catalog.MODELS[name] then
			return name
		end
	end
	return nil
end

local function template(name: string): Model?
	local hit = templates[name]
	if hit then
		return hit
	end
	local merged = Scenery.MODELS[name] or RaceScenery.MODELS[name]
	local parts = Catalog.MODELS[name] or merged
	if not parts then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	-- A countryside or race venue mesh covers a whole patch of ground, so a stand-in box would bury
	-- the town or the road: those are left out until their mesh is uploaded.
	-- Racing stripes and hats as boxes would bury the car, so they wait for their meshes too.
	-- Mods and custom paint panels too, and one missing meshes isn't kept, so it fills in once they
	-- arrive.
	local mod = name:sub(1, 4) == "mod:" or name:sub(1, 6) == "panel:"
	local scenery = (merged ~= nil or mod or name:sub(1, 7) == "stripe:" or name:sub(1, 4) == "hat:") and not Builder.previewMeshes
	-- A car's parts and its mods' are named by their place in the list, which Catalog.MOD_DROPS,
	-- WHEELS, PANEL_DROPS, TRIM and SPINS point at.
	-- (And a door's, by Catalog.DOORS.)
	local numbered = mod or name:sub(1, 5) == "door:" or name:sub(1, 6) == "shell:" or MOD_DROPS[name] ~= nil or WHEELS[name] ~= nil or PANEL_DROPS[name] ~= nil or TRIM[name] ~= nil or SPINS[name] ~= nil
	-- A car's headlight glass, and its tail lamps (every car's are the one red): client/CarLamps lights
	-- them at night.
	local heads = TRIM[name] and TRIM[name].lights
	local car = TRIM[name] ~= nil or WHEELS[name] ~= nil
	local missing = false
	local stood = false
	local hide = SEASON_HIDE[name]
	for i, p in parts do
		local absent = p[1] == "m" and not findMesh(p[13])
		if absent then
			stood = true
		end
		if scenery and absent then
			missing = true
		else
			local part = makePart(p)
			if part:GetAttribute("Club") ~= nil or part:FindFirstChild("Curtain") then
				pictured[name] = true
			end
			if part:GetAttribute("Club") ~= nil then
				-- (So client/ClubLife finds the penthouse without looking through every part.)
				model:SetAttribute("Club", true)
			end
			if numbered then
				part.Name = tostring(i)
			end
			local look = car and Catalog.LOOKS[p[12]]
			if look and ((heads and table.find(heads, i)) or look.color == TAIL and not look.paint and p[3] - p[10] / 2 > MUDFLAP) then
				part:AddTag("CarLamp")
			end
			if hide and hide[i] then
				part:SetAttribute("Hide", hide[i])
			end
			part.Parent = model
		end
	end
	model.WorldPivot = CFrame.new()
	if name == "landmark:globe" then
		-- Its globe and lit band, whose pictures the model build can't carry (GlobeCrown).
		GlobeCrown.dress(model)
	end
	if name == LowBench.NAME then
		LowBench.set(model, -LowBench.LOW)
	end
	-- (A race circuit with patches missing says so: client/KartWorld draws a plain road until then.)
	if missing and merged then
		model:SetAttribute("Partial", true)
	end
	if not ((mod or merged ~= nil) and missing) then
		templates[name] = model
		if stood and not Builder.previewMeshes then
			boxed[name] = true
		end
	end
	return model
end

-- A drag strip's street and its far horizon: the sculpted ones ("race:scene-<venue>",
-- tools/models/props/venueart.mjs), or the web's plain ones while any of those meshes isn't in, so a
-- strip never shows with pieces missing. dist: "half" or "mile" (nil when the build has no such strip).
function Builder.venue(id: string, dist: string?): (Model?, Model?)
	for _, prefix in { "race:scene-", "race:" } do
		local plain = prefix == "race:"
		local scene = Builder.build(if dist then `{prefix}{id}:{dist}` else `{prefix}{id}`)
		local far = scene and (plain or not scene:GetAttribute("Partial")) and Builder.build(`{prefix}{id}:far`) or nil
		if plain or (scene and far and not scene:GetAttribute("Partial") and not far:GetAttribute("Partial")) then
			return scene, far
		end
	end
	return nil, nil
end

-- Drops a model's kept template, so its next build reads its parts again (a Sparkplug Customs
-- build refitted under the same name, shared/CustomCars). Its mods and panels go too.
function Builder.forget(name: string)
	templates[name] = nil
	boxed[name] = nil
	local prefix = `:{name}:`
	for k in templates do
		if string.find(k, prefix, 1, true) then
			templates[k] = nil
		end
	end
	modPacks[name] = nil
end

-- A new copy of a model, centred on its lot at the origin. paint recolours a car's body.
function Builder.build(name: string, paint: Color3?): Model?
	local t = template(name)
	if not t then
		return nil
	end
	local model = t:Clone()
	if paint then
		Builder.paint(model, paint)
	end
	if pictured[name] then
		-- (The server may look the window picture up after the model was first built: each copy
		-- swaps it in when it does, Shared.Pictures.)
		for _, d in model:GetDescendants() do
			if d:IsA("Texture") then
				local id = d:GetAttribute("Picture")
				if type(id) == "number" then
					Pictures.set(d, "Texture", id)
				end
			end
		end
	end
	return model
end

-- As Builder.build, for a caller that keeps the only copy it needs: the model itself rather than
-- a copy of a kept one, unless something has already built it (client/ModelShelf's whole catalog
-- would otherwise be held twice over).
function Builder.take(name: string, paint: Color3?): Model?
	if templates[name] or pictured[name] then
		return Builder.build(name, paint)
	end
	local model = template(name)
	if not model or pictured[name] then
		return Builder.build(name, paint)
	end
	templates[name] = nil
	if paint then
		Builder.paint(model, paint)
	end
	return model
end

function Builder.paint(model: Model, paint: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			d.Color = paint
		end
	end
	Paint.coatStock(model)
end

return Builder

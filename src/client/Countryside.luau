--!strict
-- The countryside round the player's town, as the web game's Outskirts.tsx draws it: wild meadow
-- on the plots they haven't bought, a split-rail fence along the town line with lantern posts and
-- a gravel lane wherever a road leaves town, and past the last plot a forest ring with a farm and
-- a lake, out to open country dotted with trees.
--
-- The forest and each plot's meadow are the web game's own scenery, converted by
-- tools/models/build.mjs (Shared.Models.Scenery). It's drawn here on the client, for this
-- player's town only: it never changes the game, and nobody else needs a copy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Catalog = require(Shared.Models:WaitForChild("Catalog")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local TownLink = require(Shared:WaitForChild("TownLink")) :: any

local Countryside = {}

local S = Catalog.SCALE -- studs per web unit
local PLOT, PLOT_MIN, PLOT_MAX, TILE, GRID = data.PLOT, data.PLOT_MIN, data.PLOT_MAX, data.TILE, data.GRID
local HALF_TILE = TILE / 2
local PLOT_W = PLOT * TILE
local FRAME_BUDGET = 0.008 -- seconds of wild plots built per frame
local WOOD = Color3.fromHex(if Catalog.SEASON == "winter" then "#6d5a50" else "#8d6e63")

-- World edge (web units) of plot index p, west or north side, with the grid centred on the origin.
local function edge(p: number): number
	return (p * PLOT - (GRID - 1) / 2) * TILE - HALF_TILE
end

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = size.Y > 1.5
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- Only roads on a plot's edge tiles can leave town (scene/townExits.ts).
local function exitsOf(roads: { string }): { [string]: boolean }
	local out = {}
	for _, k in roads do
		local x, z = string.match(k, "^(-?%d+),(-?%d+)$")
		if x and z then
			local ix, iz = (tonumber(x) :: number) % PLOT, (tonumber(z) :: number) % PLOT
			if ix == 0 or ix == PLOT - 1 or iz == 0 or iz == PLOT - 1 then
				out[k] = true
			end
		end
	end
	return out
end

-- The split-rail fence round the owned plots (Outskirts.tsx TownLine), in web units from the
-- town's middle, drawn into `into` at origin.
local function townLine(into: Instance, origin: Vector3, land: { string }, roads: { string })
	local owned: { [string]: boolean } = {}
	for _, k in land do
		owned[k] = true
	end
	local road = exitsOf(roads)
	local isRoad: { [string]: boolean } = {}
	for _, k in roads do
		isRoad[k] = true
	end
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z) * S
	end
	local post = Vector3.new(0.09, 0.62, 0.09) * S
	local function fenceRun(x0: number, z0: number, alongX: boolean, len: number)
		local t = 0
		while t <= len + 1e-6 do
			local x, z = if alongX then x0 + t else x0, if alongX then z0 else z0 + t
			block(into, post, CFrame.new(at(x, 0.31, z)), WOOD)
			if t + 1.6 <= len + 1e-6 then
				for _, y in { 0.22, 0.46 } do
					local mid = at(if alongX then x + 0.8 else x, y, if alongX then z else z + 0.8)
					local size = if alongX then Vector3.new(1.62, 0.05, 0.04) * S else Vector3.new(0.04, 0.05, 1.62) * S
					block(into, size, CFrame.new(mid), WOOD)
				end
			end
			t += 1.6
		end
	end
	local gates: { { x: number, z: number, along: boolean, out: number, open: boolean } } = {}
	for _, key in land do
		local sx, sz = string.match(key, "^(-?%d+),(-?%d+)$")
		if not sx then
			continue
		end
		local px, pz = tonumber(sx) :: number, tonumber(sz) :: number
		local x0, z0 = edge(px), edge(pz)
		-- Each side: its neighbour plot (dx, dz), whether the fence runs along x, the coordinate it
		-- sits at, and the tile on that edge at step i.
		type Side = { dx: number, dz: number, alongX: boolean, fixed: number, tileAt: (number) -> string }
		local sides: { Side } = {
			{ dx = 0, dz = -1, alongX = true, fixed = z0, tileAt = function(i: number) return `{px * PLOT + i},{pz * PLOT}` end },
			{ dx = 0, dz = 1, alongX = true, fixed = z0 + PLOT_W, tileAt = function(i: number) return `{px * PLOT + i},{pz * PLOT + PLOT - 1}` end },
			{ dx = -1, dz = 0, alongX = false, fixed = x0, tileAt = function(i: number) return `{px * PLOT},{pz * PLOT + i}` end },
			{ dx = 1, dz = 0, alongX = false, fixed = x0 + PLOT_W, tileAt = function(i: number) return `{px * PLOT + PLOT - 1},{pz * PLOT + i}` end },
		}
		for _, side in sides do
			local dx, dz, alongX, fixed, tileAt = side.dx, side.dz, side.alongX, side.fixed, side.tileAt
			if owned[`{px + dx},{pz + dz}`] then
				continue
			end
			-- Walk the edge tile by tile; fence the stretches between road exits.
			local runStart = 0
			for i = 0, PLOT do
				local exit = i < PLOT and road[tileAt(i)] == true
				if i == PLOT or exit then
					local len = (i - runStart) * TILE - (if exit then 0.3 else 0) - (if runStart > 0 then 0.3 else 0)
					local from = (if alongX then x0 else z0) + runStart * TILE + (if runStart > 0 then 0.3 else 0)
					if len > 0.5 then
						fenceRun(if alongX then from else fixed, if alongX then fixed else from, alongX, len)
					end
					if exit then
						local c = (if alongX then x0 else z0) + i * TILE + HALF_TILE
						-- Open: the road carries on past the town line (the lane out to the world's
						-- roads, shared/TownLink), so no gravel lane over it.
						local tx, tz = string.match(tileAt(i), "^(-?%d+),(-?%d+)$")
						local open = isRoad[`{(tonumber(tx) :: number) + dx},{(tonumber(tz) :: number) + dz}`] == true
						table.insert(gates, { x = if alongX then c else fixed, z = if alongX then fixed else c, along = alongX, out = if alongX then dz else dx, open = open })
					end
					runStart = i + 1
				end
			end
		end
	end
	-- Each road out of town gets a gravel lane running off into the country and two lantern posts.
	for _, g in gates do
		local ux, uz = if g.along then 0 else g.out, if g.along then g.out else 0
		-- In the shared world (server/World) it stops short of the world's textured ground past
		-- the town's land: nothing may lie on a Texture.
		local len = if workspace:FindFirstChild("World") then 11.5 else 14
		if g.open then
			len = 0
		end
		local laneSize = if g.along then Vector3.new(1.6, 0.02, len) else Vector3.new(len, 0.02, 1.6)
		if len > 0 then
			block(into, laneSize * S, CFrame.new(at(g.x + ux * len / 2, 0.005, g.z + uz * len / 2)), Color3.fromHex("#b49a7c"), Enum.Material.Pebble)
		end
		for _, sd in { -1, 1 } do
			local px = if g.along then sd * (HALF_TILE + 0.15) else 0
			local pz = if g.along then 0 else sd * (HALF_TILE + 0.15)
			local x, z = g.x + px, g.z + pz
			local pole = block(into, Vector3.new(1.1, 0.11, 0.11) * S, CFrame.new(at(x, 0.55, z)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#5d4037"))
			pole.Shape = Enum.PartType.Cylinder
			local bulb = block(into, Vector3.new(0.16, 0.18, 0.16) * S, CFrame.new(at(x, 1.16, z)), Color3.fromHex("#ffe082"), Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromHex("#ffcc80")
			light.Range = 12
			light.Brightness = 1.2
			light.Shadows = false
			light.Parent = bulb
			block(into, Vector3.new(0.2, 0.06, 0.2) * S, CFrame.new(at(x, 1.28, z)) * CFrame.Angles(0, math.pi / 4, 0), Color3.fromHex("#263238"))
		end
	end
end

-- Draws the countryside round a town whose middle is at origin, into parent. Returns a function
-- that brings the wild plots and the fence up to date with a save.
function Countryside.draw(origin: Vector3, parent: Instance): (save: any) -> ()
	local root = Instance.new("Folder")
	root.Name = "Countryside"
	root.Parent = parent

	-- The forest ring reaches 2,000 studs out: in the shared world (server/World) it would cover
	-- the neighbours' towns, so there the land between towns is the world's own.
	local forest = if workspace:FindFirstChild("World") then nil else Builder.build("outskirts:forest")
	if forest then
		forest:PivotTo(CFrame.new(origin))
		forest.Parent = root
	end

	local wilds = Instance.new("Folder")
	wilds.Name = "Wilds"
	wilds.Parent = root
	local fence = Instance.new("Folder")
	fence.Name = "TownLine"
	fence.Parent = root
	local plots: { [string]: Model } = {}
	local lastFence = ""
	local lastLane = ""

	-- Drawn before a new server's last few shapes were in: some plants may be missing, so the plots
	-- are drawn again once they are.
	local partial = false

	return function(save: any)
		if not save then
			return
		end
		if partial and workspace:GetAttribute("ShapesReady") == true then
			for k, m in plots do
				m:Destroy()
				plots[k] = nil
			end
		end
		partial = workspace:GetAttribute("ShapesReady") ~= true
		local land: { string } = save.land or {}
		local owned: { [string]: boolean } = {}
		for _, k in land do
			owned[k] = true
		end
		-- In the shared world, the lane out to the world's roads (shared/TownLink): through the
		-- fence like any road out of town, and clear of the wild meadow's plants.
		local roads: { string } = save.roads or {}
		local laneSet: { [string]: boolean } = {}
		if workspace:FindFirstChild("World") then
			local all, lane = TownLink.roadsFor(origin.X, origin.Z, roads, TownLink.blockedOf(save.buildings or {}, data.buildingDef))
			roads = all
			for _, k in lane do
				laneSet[k] = true
			end
			local laneKey = table.concat(lane, ";")
			if laneKey ~= lastLane then
				lastLane = laneKey
				for k, m in plots do
					m:Destroy()
					plots[k] = nil
				end
			end
		end
		-- Wild meadow on the plots not bought that touch the town; buying one clears it. Only
		-- those: all 48 plots of wild meadow were thousands of trees and stones, too many for
		-- phones and slow PCs, and the plots further out are bare meadow anyway once zoomed in.
		local function touches(px: number, pz: number): boolean
			for dx = -1, 1 do
				for dz = -1, 1 do
					if owned[`{px + dx},{pz + dz}`] then
						return true
					end
				end
			end
			return false
		end
		local drawAt = os.clock()
		local frameAt, frames, built = drawAt, 0, 0
		for px = PLOT_MIN, PLOT_MAX do
			for pz = PLOT_MIN, PLOT_MAX do
				local k = `{px},{pz}`
				local wild = not owned[k] and touches(px, pz)
				if not wild and plots[k] then
					plots[k]:Destroy()
					plots[k] = nil
				elseif wild and not plots[k] then
					local m = Builder.build(`wilds:{k}`)
					if m then
						-- No shadows: thin blades in the shadow map drew dark, blocky smears over
						-- the meadow, and every shadow-casting piece is drawn twice a frame.
						for _, d in m:GetDescendants() do
							if d:IsA("BasePart") then
								d.CastShadow = false
								d.CanTouch = false
								d.CanQuery = false
							end
						end
						m:PivotTo(CFrame.new(origin))
						TownLink.clearWilds(m, origin.X, origin.Z, laneSet)
						m.Parent = wilds
						plots[k] = m
						built += 1
					end
					-- A frame now and then, so the loading screen keeps moving smoothly while
					-- the countryside is drawn behind it. (Not one per plot: on a phone joining,
					-- frames run 50-100 ms, so a big town's ring of wild plots held the loading
					-- screen for seconds.)
					if os.clock() - frameAt > FRAME_BUDGET then
						task.wait()
						frameAt = os.clock()
						frames += 1
					end
				end
			end
		end
		if built > 0 then
			root:SetAttribute("DrawInfo", string.format("%d plots %.1fs %d frames", built, os.clock() - drawAt, frames))
		end
		-- The fence only moves when the land or a road out of town changes.
		local exits = {}
		for k in exitsOf(roads) do
			table.insert(exits, k)
		end
		table.sort(exits)
		local sorted = table.clone(land)
		table.sort(sorted)
		local key = table.concat(sorted, ";") .. "|" .. table.concat(exits, ";")
		if key ~= lastFence then
			lastFence = key
			fence:ClearAllChildren()
			townLine(fence, origin, land, roads)
		end
	end
end

function Countryside.start()
	local Town = require(script.Parent.Town)
	local Remote = require(script.Parent.Remote) :: any
	task.spawn(function()
		local folder: Folder? = nil
		while not folder do
			folder = Town.folder()
			if not folder then
				task.wait(0.1)
			end
		end
		Builder.useLibrary(60)
		local refresh = Countryside.draw((folder :: Folder):GetAttribute("Origin") :: any, workspace)
		-- Marked drawn after its first town, for the loading screen (ReplicatedFirst/Loading).
		local function update(save: any)
			refresh(save)
			local root = workspace:FindFirstChild("Countryside")
			if save and root then
				root:SetAttribute("Drawn", true)
			end
		end
		Remote.changed:Connect(function(snap)
			update(snap.save)
		end)
		if Remote.last then
			update(Remote.last.save)
		end
		if workspace:GetAttribute("ShapesReady") ~= true then
			workspace:GetAttributeChangedSignal("ShapesReady"):Once(function()
				task.wait(1) -- (the last shapes reach this device too)
				if Remote.last then
					update(Remote.last.save)
				end
			end)
		end
	end)
end

return Countryside

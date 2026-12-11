--!strict
-- The farmsteads out in the farmland past the countryside's mountains (shared/Landscape.FARMS,
-- what stands on each from shared/FarmProps), drawn on this player's client by distance:
--
--   near (under NEAR studs)  every piece: porches, windows, fences, bales, tractors, cows, trees
--   mid  (under MID studs)   a farm's simple shape: house and barn as boxes with roofs, silos
--   further                  nothing (the land itself streams out at the world's
--                            StreamingTargetRadius, 1,024, so a farm drawn past that would float)
--
-- Each farm's pieces are made the first time it's needed. Near pieces are dropped again once the
-- camera is well away (OUT_NEAR), so only the farms round the player ever hold their detail; the
-- simple shapes are kept (a few parts each). Windmill sails turn while they're drawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local FarmProps = require(Shared:WaitForChild("FarmProps")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local Farmland = {}

local NEAR, OUT_NEAR = 450, 560
local MID, OUT_MID = 1000, 1100
local SINK = 0.6 -- everything stands this far into the yard, so no gap shows under a wall

type Farm = {
	at: Vector3,
	frame: CFrame,
	pieces: { any },
	near: Model?,
	mid: Model?,
	blades: { any },
}

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- One piece as a part, at frame (the yard's level, along the road, away from it).
local function make(p: any, frame: CFrame): (BasePart, CFrame)
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	part.CFrame = cf
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanTouch = false
	part.CanQuery = p.solid == true
	part.CastShadow = p.shadow == true
	return part, cf
end

local function build(f: Farm, lod: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = if lod == "near" then "Near" else "Mid"
	for _, p in f.pieces do
		if p.lod == lod or p.lod == "both" then
			local part, cf = make(p, f.frame)
			if lod == "mid" then
				-- Far off: no shadows, nothing to bump into but the main walls.
				part.CastShadow = false
			end
			if p.spin then
				-- Turn about the hub: the blade's own frame, spun about its v axis.
				table.insert(f.blades, { part = part, base = f.frame * CFrame.new(p.u, p.y, p.v), spin = p.spin, rz = p.rz or 0 } :: any)
			end
			part.Parent = m
		end
	end
	m.Parent = parent
	return m
end

local function dropBlades(f: Farm, model: Model)
	for i = #f.blades, 1, -1 do
		if f.blades[i].part:IsDescendantOf(model) then
			table.remove(f.blades, i)
		end
	end
end

function Farmland.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "Farmland"
		folder.Parent = workspace
		local farms: { Farm } = {}
		for _, f in Landscape.FARMS do
			local at = Vector3.new(f.x, f.y - SINK, f.z)
			table.insert(farms, {
				at = at,
				frame = CFrame.fromMatrix(at, Vector3.new(f.ax, 0, f.az), Vector3.yAxis),
				pieces = FarmProps.pieces(f.kind, f.seed, Catalog.SEASON),
				blades = {},
			})
		end
		local wait = 0
		local spin = 0
		RunService.RenderStepped:Connect(function(dt)
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			wait -= dt
			if wait <= 0 then
				wait = 0.5
				local eye = cam.CFrame.Position
				for _, f in farms do
					local d = Vector2.new(f.at.X - eye.X, f.at.Z - eye.Z).Magnitude
					d = math.max(d, math.abs(eye.Y - f.at.Y) * 0.5)
					local wantNear = if f.near then d < OUT_NEAR else d < NEAR
					local wantMid = not wantNear and (if f.mid and f.mid.Parent then d < OUT_MID else d < MID)
					if wantNear and not f.near then
						f.near = build(f, "near", folder)
					elseif not wantNear and f.near then
						local near = f.near :: Model
						dropBlades(f, near)
						near:Destroy()
						f.near = nil
					end
					if wantMid then
						local mid = f.mid or build(f, "mid", folder)
						f.mid = mid
						mid.Parent = folder
					elseif f.mid then
						local mid = f.mid :: Model
						mid.Parent = nil
					end
				end
			end
			-- The sails of the windmills that are drawn.
			spin += dt
			local list: { BasePart } = {}
			local cfs: { CFrame } = {}
			for _, f in farms do
				for _, b in f.blades do
					local bb = b :: any
					if bb.part.Parent and bb.part.Parent.Parent then
						table.insert(list, bb.part)
						table.insert(cfs, bb.base * CFrame.Angles(0, 0, bb.rz + spin * bb.spin * 2 * math.pi))
					end
				end
			end
			if #list > 0 then
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	end)
end

return Farmland

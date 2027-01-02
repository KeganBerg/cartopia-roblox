--!strict
-- Velora City's and Downtown Highvale's street life that stands still: the game's own models along its sidewalks and in
-- its parks (shared/Metro.props): parked cars (the real traffic cars, painted), the towns' trees and
-- pines, street lamps, hydrants, bins, bike racks, news boxes, planters and parking meters. Built on
-- this player's client only near them (trees from further off than the small things), nearest
-- first, and never as stand-in boxes: a model whose meshes haven't arrived yet waits for them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game:WaitForChild("data")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local MetroEdge = require(Shared:WaitForChild("MetroEdge")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
local Catalog = require(Shared.Models:WaitForChild("Catalog")) :: any
local Nature = require(Shared:WaitForChild("Nature")) :: any
local PlantedTrees = require(Shared:WaitForChild("PlantedTrees")) :: any
local PropHits = require(Shared:WaitForChild("PropHits")) :: any
local Grand = require(Shared.Models:WaitForChild("Grand")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local FadeIn = require(script.Parent:WaitForChild("FadeIn"))
local Knocks = require(script.Parent:WaitForChild("Knocks"))

local CityProps = {}

local CELL = 200 -- the lookup grid
local SLACK = 80 -- built within a prop's reach, cleared past reach + this
local MOST = 420 -- built at once, nearest first
local PER_TICK = 40 -- built per check (spreads the work over a few frames)
local BUDGET = 0.003 -- seconds of a frame that may go on building; the rest waits for the next frame
local LEAD = 1.5 -- seconds ahead, at the player's speed, that props count as near (built before you reach them)
-- Phones and low graphics settings (client/Detail): fewer at once, and each kind only out to
-- LOW_REACH (trees still read from down the street; hydrants and meters only up close).
local MOST_LOW = 220
local LOW_REACH = 450
-- ... and at most this many parts in all (a suburb house is 45-150 parts, a hydrant 6), the
-- nearest first; and the suburbs' houses and roadside shops only out to HOUSE_LOW.
local PARTS_LOW = 1600
local HOUSE_LOW = 320
local SMALL_LOW = 200
local SMALL = { ["prop:hydrant"] = true, ["prop:bin"] = true, ["prop:meter"] = true, ["prop:news"] = true, ["prop:planter"] = true, ["prop:bikes"] = true, ["prop:mail"] = true }
local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)
-- A street lamp's head after dark: the colour its glass glows (client/WindowLights lights it, as the
-- city's lanterns, through the dusk). By day it keeps the model's own dim glass.
local LAMP_NIGHT = "#ffd27a"
-- What a player bumps into and a car stops at: a parked car's own parts (client/Crashes shoves it
-- by them), and for every other kind the plain invisible shapes fitted to it (shared/PropHits),
-- never its meshes (a mesh collides as its whole box: the lamp's curved pole stood an invisible
-- wall out over the kerb).

-- A suburb home's or roadside shop's own pieces a player stands on and bumps into, as in the towns
-- (server/TownView): its blocks and wedges as drawn (not glass-thin or tiny bits), and its roof's
-- meshes, which collide as their own shape (the packs' meshes keep Roblox's hull, exact for a
-- roof). Before 2026-12-18 only the box below its roof was solid: a player on a pitched roof sank
-- through the shingles to the top of the walls. Other meshes (shrubs, lamps, mailboxes) stay
-- clear. `box` is its main walls (MetroEdge lot core, already scaled): a mesh counts as roof when
-- it starts near or over their top and spans a fifth of their footprint.
local function solidHome(m: Model, box: { number })
	local at = m:GetPivot()
	local top, area = box[5], box[3] * box[4]
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d.Name == "Solid" or d.Name == "Hit" then
			continue
		end
		local s = d.Size
		if d.Transparency >= 0.9 or s.X + s.Y + s.Z < 3 then
			continue
		end
		if d:IsA("MeshPart") then
			local cf = at:ToObjectSpace(d.CFrame)
			local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
			local hx = math.abs(rx.X) * s.X + math.abs(ry.X) * s.Y + math.abs(rz.X) * s.Z
			local hy = math.abs(rx.Y) * s.X + math.abs(ry.Y) * s.Y + math.abs(rz.Y) * s.Z
			local hz = math.abs(rx.Z) * s.X + math.abs(ry.Z) * s.Y + math.abs(rz.Z) * s.Z
			if cf.Position.Y - hy / 2 < top - 2 or hx * hz < area * 0.2 then
				continue
			end
		end
		d.CanCollide = true
		d.CanQuery = true
	end
end

-- box: a solid box cars stop at, { x, z, width, depth, top } in the model's frame (the suburbs'
-- houses and shops, shared/MetroEdge: their meshes aren't solid).
type Prop = { name: string, x: number, y: number, z: number, yaw: number, seed: number, scale: number, reach: number, box: { number }?, paint: { [string]: string }?, at: Vector3, model: Model?, parts: number?, meet: string?, knock: string?, light: string?, slim: boolean? }

-- The everyday cars the roads' traffic uses (client/WorldLife's pool).
local function carPool(): { any }
	local out = {}
	for _, c in data.CARS do
		if not c.bucks and (c.price or 0) > 0 and c.price <= 22000 and c.colors and #c.colors > 0 then
			table.insert(out, c)
		end
	end
	table.sort(out, function(a, b)
		return a.price < b.price
	end)
	return out
end

-- The model in this season: parts the season leaves out dropped and what it adds put on (as
-- server/Landscape and client/TrialScenery do).
local function seasoned(m: Model, name: string)
	local season = Catalog.SEASON
	if not season then
		return
	end
	for _, d in m:GetDescendants() do
		local hide = d:GetAttribute("Hide")
		if typeof(hide) == "string" and string.find(hide, season, 1, true) then
			d:Destroy()
		end
	end
	local extra = Builder.build(`season:{name}:{season}`)
	if extra then
		for _, d in extra:GetChildren() do
			d.Parent = m
		end
		extra:Destroy()
	end
end

-- Builds one prop, or nil while its meshes are still on their way.
local function build(p: Prop, pool: { any }): Model?
	local m: Model?
	if p.name == "car" then
		if #pool == 0 then
			return nil
		end
		local def = pool[p.seed % #pool + 1]
		if not Builder.complete(def.id) then
			return nil
		end
		m = Builder.build(def.id)
		if m then
			Paint.apply(m, Paint.jobOf({ color = def.colors[(p.seed // 7) % #def.colors + 1] }))
			if math.abs(m:GetScale() - CAR_SCALE) > 1e-3 then
				m:ScaleTo(CAR_SCALE)
			end
		end
	elseif string.match(p.name, "^%a+@%d+$") and not Catalog.MODELS[p.name] then
		-- A suburb home in an upgraded design: the server's copy (ModelLibrary.Suburbs), once there.
		local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
		local suburbs = lib and lib:FindFirstChild("Suburbs")
		local copy = suburbs and suburbs:FindFirstChild(p.name)
		if not copy then
			return nil
		end
		m = copy:Clone() :: Model
		if p.scale ~= 1 then
			m:ScaleTo(m:GetScale() * p.scale)
		end
	else
		-- (Trees: shared/Nature's own, a lighter copy on phones.)
		local kind = if p.slim then "street" else PlantedTrees.KIND[p.name]
		local salt = Nature.saltAt(p.x, p.z)
		local wild = kind ~= nil and PlantedTrees.has(kind, salt, Catalog.SEASON, Detail.low())
		if not wild and not Builder.complete(p.name) then
			return nil
		end
		m = if wild then PlantedTrees.build(kind, salt, Catalog.SEASON, Detail.low()) else Builder.build(p.name)
		if wild and m and p.scale ~= 1 then
			m:ScaleTo(m:GetScale() * p.scale)
		elseif m then
			seasoned(m, p.name)
			if p.name == "tree@1" or p.name == "pine@1" then
				-- The web tree's flat ground disc (a white snow circle in winter) sat on the paving
				-- like a sticker: the city's trees stand in their own grates instead (shared/Metro).
				local foot = m:GetPivot()
				for _, d in m:GetDescendants() do
					if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder and d.Size.X < 0.3 and math.abs(foot:PointToObjectSpace(d.CFrame.Position).Y) < 1 then
						d:Destroy()
					end
				end
			end
			if p.scale ~= 1 then
				m:ScaleTo(m:GetScale() * p.scale)
			end
		end
	end
	if not m then
		return nil
	end
	if Builder.boxed(m) then
		m:Destroy()
		return nil
	end
	local solid = p.name == "car"
	local paint = p.paint
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			-- (A suburb home's own colours: MetroEdge.paintOf.)
			local to = paint and paint["#" .. string.lower(d.Color:ToHex())]
			if to then
				d.Color = Color3.fromHex(to)
			end
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = solid
			d.CanQuery = solid
			-- (Only the trees' shadows read from the street; the small things' cost more than they show.)
			d.CastShadow = p.name == "tree@1" or p.name == "pine@1"
			if p.name == "prop:lamp" and d.Material == Enum.Material.Neon then
				d:SetAttribute("Night", p.light or LAMP_NIGHT)
				d:AddTag("Lantern")
			end
		end
	end
	-- (Set down onto the sidewalk: the web's props stand on its lot slab, shared/PropHits.FOOT.)
	local foot = (PropHits.FOOT[p.name] or 0) * p.scale
	m:PivotTo(CFrame.new(p.x, p.y - foot, p.z) * CFrame.Angles(0, p.yaw, 0))
	local shapes = PropHits.shapes(p.name, p.scale)
	if shapes then
		local at = m:GetPivot()
		for _, h in shapes do
			local hit = Instance.new("Part")
			hit.Name = "Hit"
			hit.Anchored = true
			hit.Transparency = 1
			hit.CanCollide = true
			hit.CanTouch = false
			hit.CastShadow = false
			if h.round then
				-- (A cylinder lies along its X: stood up.)
				hit.Shape = Enum.PartType.Cylinder
				hit.Size = Vector3.new(h.size[2], h.size[1], h.size[3])
				hit.CFrame = at * CFrame.new(h.at[1], h.at[2], h.at[3]) * CFrame.Angles(0, 0, math.pi / 2)
			else
				hit.Size = Vector3.new(h.size[1], h.size[2], h.size[3])
				hit.CFrame = at * CFrame.new(h.at[1], h.at[2], h.at[3])
			end
			hit.Parent = m
		end
	end
	local gives = PropHits.knocks(p.name, p.scale)
	if gives and p.knock ~= "" then
		-- A car driven into it knocks it over (with whatever hangs on it: shared/Metro's `knock`).
		Knocks.mark(m, p.knock or `{gives}|{math.floor(p.x * 10)},{math.floor(p.z * 10)}`, true)
	end
	if p.name == "car" then
		-- Hit, it's shoved like any car and stays where it stops (client/Crashes).
		m:SetAttribute("Parked", true)
	end
	if p.box then
		local b = p.box
		-- Its windows real glass that lights up at night, as the towns' and the city's services'.
		Grand.glazeModel(m)
		solidHome(m, b)
		local solid = Instance.new("Part")
		solid.Name = "Solid"
		solid.Anchored = true
		solid.Transparency = 1
		solid.CanCollide = true
		solid.CanQuery = false
		solid.CanTouch = false
		solid.CastShadow = false
		solid.Size = Vector3.new(b[3], b[5], b[4])
		solid.CFrame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.yaw, 0) * CFrame.new(b[1], b[5] / 2, b[2])
		solid.Parent = m
	end
	return m
end

function CityProps.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "CityProps"
		folder.Parent = workspace
		local pool = carPool()
		local grid: { [number]: { Prop } } = {}
		local function key(ix: number, iz: number): number
			return (ix + 1000) * 4096 + (iz + 1000)
		end
		local farthest = 0
		-- (A list a frame, each takes a while to work out: they start as the player's town comes in.)
		local all = Metro.props()
		task.wait()
		for _, q in Downtown.props(Landscape) do
			table.insert(all, q)
		end
		task.wait()
		-- The suburbs round the city (shared/MetroEdge): its houses, roadside shops, yard trees,
		-- mailboxes and street lamps.
		for _, q in MetroEdge.props() do
			table.insert(all, q)
		end
		task.wait()
		for _, q in all do
			local p = q :: Prop
			p.at = Vector3.new(p.x, p.y, p.z)
			farthest = math.max(farthest, p.reach)
			local k = key(math.floor(p.x / CELL), math.floor(p.z / CELL))
			grid[k] = grid[k] or {}
			table.insert(grid[k], p)
		end
		local span = math.ceil((farthest + SLACK) / CELL)
		local built: { Prop } = {}
		local wait = 0
		local last: Vector3? = nil
		local pace = Vector3.zero -- the speed the look-ahead uses
		local lastAt = os.clock()
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.35
			local start = os.clock()
			local low = Detail.low()
			local most = if low then MOST_LOW else MOST
			local function reachOf(q: Prop): number
				if not low then
					return q.reach
				end
				return math.min(q.reach, if SMALL[q.name] then SMALL_LOW elseif q.box then HOUSE_LOW else LOW_REACH)
			end
			local cam = workspace.CurrentCamera
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			-- Where the player will be LEAD seconds on at their speed: a prop counts as near as the
			-- nearer of now and then, so the street ahead is dressed before it's reached.
			local now = os.clock()
			local vel = if last then (p - last) / math.max(now - lastAt, 1 / 60) else Vector3.zero
			last, lastAt = p, now
			vel = Vector3.new(vel.X, 0, vel.Z)
			if vel.Magnitude > 400 then -- (a teleport, not driving)
				vel = Vector3.zero
				pace = Vector3.zero
			elseif vel.Magnitude >= pace.Magnitude then
				pace = vel
			else
				-- (Slowing or stopping: eased back over a few seconds, so what was dressed ahead is
				-- let go a little at a time, not all at once the moment the player stops.)
				pace = pace:Lerp(vel, 0.18)
			end
			local ahead = p + pace * LEAD
			local function near(at: Vector3): number
				return math.min(Detail.distance(at, p), Detail.distance(at, ahead))
			end
			-- Clear what's been left behind (everything, once out of the city).
			local inCity = Metro.inside(p.X, p.Z, farthest) or MetroEdge.near(p.X, p.Z, farthest) or Downtown.inside(Landscape, p.X, p.Z, farthest)
			-- (After Dark's meet tonight: the diner's customers' cars make way for it, shared/
			-- AfterDark; client/AfterDark sets the attribute while it's on.)
			local meetHere = workspace:GetAttribute("AfterDark")
			for i = #built, 1, -1 do
				local b = built[i]
				if not inCity or near(b.at) > reachOf(b) + SLACK or (b.meet ~= nil and b.meet == meetHere) then
					if b.model then
						FadeIn.out(b.model)
						b.model = nil
					end
					table.remove(built, i)
				end
			end
			if not inCity then
				return
			end
			-- Build the nearest missing ones within reach.
			local want: { { prop: Prop, d: number } } = {}
			local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
			for ix = cx - span, cx + span do
				for iz = cz - span, cz + span do
					for _, q in grid[key(ix, iz)] or {} do
						if not q.model and not (q.meet ~= nil and q.meet == meetHere) then
							local d = near(q.at)
							if d < reachOf(q) then
								table.insert(want, { prop = q, d = d })
							end
						end
					end
				end
			end
			if #want == 0 then
				return
			end
			-- Nearest first, and what the camera looks towards before what's behind it.
			local look = if cam then cam.CFrame.LookVector else Vector3.zAxis
			local function urgency(w: { prop: Prop, d: number }): number
				local to = Vector3.new(w.prop.at.X - p.X, 0, w.prop.at.Z - p.Z)
				local m = to.Magnitude
				local facing = if m > 1 then (to.X * look.X + to.Z * look.Z) / m else 1
				return w.d * (1.6 - 0.6 * facing)
			end
			for _, w in want do
				(w :: any).u = urgency(w)
			end
			table.sort(want, function(a, b)
				return (a :: any).u < (b :: any).u
			end)
			local made = 0
			local partsNow = 0
			for _, b in built do
				partsNow += b.parts or 0
			end
			local partsMost = if low then PARTS_LOW else math.huge
			for _, w in want do
				if made >= PER_TICK then
					break
				end
				if os.clock() - start > BUDGET then
					-- (Out of this frame's share: the rest next frame, not in 0.35 s.)
					wait = 0
					break
				end
				-- Full (by count, or on a phone by parts): make room by dropping the furthest ones
				-- built, if they're further than this.
				local blocked = false
				while #built >= most or partsNow >= partsMost do
					local far, fi = -1, 0
					for i, b in built do
						local d = near(b.at)
						if d > far then
							far, fi = d, i
						end
					end
					if fi == 0 or far <= w.d then
						blocked = true
						break
					end
					local b = built[fi]
					if b.model then
						FadeIn.out(b.model)
						b.model = nil
					end
					partsNow -= b.parts or 0
					table.remove(built, fi)
				end
				if blocked then
					break
				end
				local m = build(w.prop, pool)
				if m then
					m.Parent = folder
					-- (In with a short dissolve, not popping up on the sidewalk.)
					FadeIn.show(m)
					local n = 0
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							n += 1
						end
					end
					w.prop.model = m
					w.prop.parts = n
					partsNow += n
					table.insert(built, w.prop)
					made += 1
				end
			end
		end)
	end)
end

-- For the emulator.
CityProps._build = build

return CityProps

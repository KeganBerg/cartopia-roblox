--!strict
-- Rooms behind the windows of the buildings players can't walk into: the town's buildings and the
-- same web models in Velora's suburbs and roadside shops (interior mapping; shared/WindowRooms
-- has the arithmetic). Their windows are glass panes (tagged "Window", shared/Models/Grand.glaze)
-- on a solid wall block, sometimes with a thin frame plate between.
--
-- Near the camera's focus, each such wall block is hidden on this screen only
-- (LocalTransparencyModifier) and drawn again from pieces with a shallow room cut in behind each
-- pane: back wall, sides, floor, ceiling and one thing inside; frame plates get a hole the pane's
-- size; the panes turn see-through. Same size, colour and material, so from outside nothing moves;
-- the server's parts are untouched (they still collide as before). After dark a room glows when
-- client/WindowLights lights its pane.
--
-- Only the nearest few buildings are done at once (REACH, MAX; fewer on phones, client/Detail), a
-- little each frame, and each is put back as the camera moves on, the building is rebuilt or moved.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GeometryService = game:GetService("GeometryService")
-- (Studio test switches below; IsStudio may be missing in the emulator.)
local studio = (function()
	local ok, v = pcall(function()
		return RunService:IsStudio()
	end)
	return ok and v == true
end)()

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shape = require(Shared:WaitForChild("WindowRooms")) :: any
local Detail = require(script.Parent.Detail)
local BuildLand = require(script.Parent.BuildLand) :: any
local WindowLights = require(script.Parent.WindowLights)

local WindowRooms = {}

-- Panes that get rooms: town windows (shared/Models/Grand.glaze), curtain glass (office walls,
-- shared/Models/Builder: its window picture stays on, a little see-through) and see-through glass
-- (shop fronts, Grand.glazeModel).
local TAGS = { "Window", "Curtain", "SeeGlass" }
local function isPane(p: Instance): boolean
	return p:HasTag("Window") or p:HasTag("Curtain") or p:HasTag("SeeGlass")
end
-- How see-through a curtain pane's window picture turns while its room is built.
local CURTAIN_SEE = 0.65
-- Buildings within REACH studs of the camera's focus get rooms, kept until OUT; at most MAX.
local REACH, OUT, MAX = 70, 85, 12
local REACH_LOW, OUT_LOW, MAX_LOW = 45, 55, 5
local EVERY = 0.4 -- seconds between looks round
local BUDGET = 0.0015 -- of each frame spent building
local FOCUS_FAR = 150
-- How see-through a pane turns while its room is built.
local SEE = 0.65
-- A wall block must be at least this thick to take rooms; a frame plate at most this thin.
local THICK, THIN = 2.5, 1

type Found = { body: BasePart, plates: { BasePart }, twins: { BasePart }, axis: string, sign: number, u0: number, u1: number, v0: number, v1: number, tight: boolean, kind: string, id: string?, street: boolean }
type Built = {
	body: BasePart,
	cf: CFrame,
	model: Model,
	hidden: { BasePart },
	panes: { [BasePart]: number }, -- each pane's transparency before
	pictures: { [Texture]: number }, -- curtain glass pictures' transparency before
	reflect: { [BasePart]: number }, -- each pane's shine before (dimmed while the room shows)
	shown: boolean, -- the rooms are up (the block hidden, the panes see-through)
	lights: { { part: BasePart, pane: BasePart, day: Color3, mat: Enum.Material, glow: Color3, lit: boolean } },
	conns: { RBXScriptConnection },
	spots: { any }, -- the rooms someone can be seen in (shared/WindowRooms.spots)
	faces: { BasePart }, -- its panes, as the spots number them
}

-- A number for each pane and wall block, kept on it as a (local) attribute: the tables below are
-- keyed by it, so they also work in the emulator, whose instances aren't the same table key twice.
local ids = 0
local function idOf(p: Instance): number
	local k = p:GetAttribute("RoomsId")
	if type(k) ~= "number" then
		ids += 1
		k = ids
		p:SetAttribute("RoomsId", k)
	end
	return k :: number
end

-- Each pane's wall block and frame plates, worked out once (a number: none found then, at that
-- os.clock(); looked for again after RETRY seconds, as the rest of its building may still have been
-- streaming in).
local found: { [number]: Found | number } = {}
local RETRY = 10
local built: { [number]: Built } = {}

local function isBlock(p: Instance): boolean
	return p:IsA("Part") and (p :: Part).Shape == Enum.PartType.Block
end

-- Anything drawn on a block (pictures, signs) would vanish with it: such blocks are left alone.
local function plain(p: BasePart): boolean
	for _, c in p:GetChildren() do
		if c:IsA("Texture") or c:IsA("Decal") or c:IsA("SurfaceGui") or c:IsA("SurfaceAppearance") then
			return false
		end
	end
	return p.Transparency == 0
end

local function inside(p: BasePart, at: Vector3, margin: number): boolean
	local q = p.CFrame:PointToObjectSpace(at)
	local s = p.Size
	return math.abs(q.X) <= s.X / 2 + margin and math.abs(q.Y) <= s.Y / 2 + margin and math.abs(q.Z) <= s.Z / 2 + margin
end

-- A vector's axis in a block's frame ("X", "Y" or "Z") and sign, if it lines up with one.
local function axisOf(body: BasePart, v: Vector3): (string?, number)
	local q = body.CFrame:VectorToObjectSpace(v)
	for _, a in { "X", "Y", "Z" } do
		local c = (q :: any)[a] :: number
		if math.abs(c) > 0.995 then
			return a, if c > 0 then 1 else -1
		end
	end
	return nil, 0
end

local function find(pane: BasePart): Found | false
	local model = pane:FindFirstAncestorOfClass("Model")
	if not model then
		return false
	end
	-- The pane's thinnest axis is its normal; try both ways in.
	local s = pane.Size
	local local_ = if s.X <= s.Y and s.X <= s.Z then Vector3.xAxis elseif s.Y <= s.Z then Vector3.yAxis else Vector3.zAxis
	local normal = pane.CFrame:VectorToWorldSpace(local_)
	local parts = {}
	-- (A farm or a street of shops is one big model: only what's within reach of the pane counts.)
	local all = model:GetDescendants()
	local big = #all > 400
	for _, d in all do
		-- Invisible parts (a town building's tap box covering the whole lot) aren't drawn, so they
		-- are passed over, never moved: tapping still selects the building.
		if d:IsA("BasePart") and d ~= pane and not isPane(d) and d.Transparency < 0.99 and (not big or inside(d, pane.Position, 8)) then
			table.insert(parts, d)
		end
	end
	for _, dir in { -normal, normal } do
		local plates: { BasePart } = {}
		local body: BasePart? = nil
		local t = 0
		while t <= 1.2 and not body do
			local at = pane.Position + dir * t
			for _, p in parts do
				if inside(p, at, 0.01) then
					local a, _ = axisOf(p, normal)
					local thick = if a then (p.Size :: any)[a] :: number else 0
					if not a or not isBlock(p) or not plain(p) then
						plates = {}
						t = 99
						break
					elseif thick >= THICK then
						-- (A thick slab across the pane, a floor band say, isn't its wall: the wall
						-- is the block whose face takes the whole pane.)
						local q = p.CFrame:ToObjectSpace(pane.CFrame)
						local ps = p.Size
						local covers = true
						for _, sx in { -0.5, 0.5 } do
							for _, sy in { -0.5, 0.5 } do
								for _, sz in { -0.5, 0.5 } do
									local c = q:PointToWorldSpace(Vector3.new(s.X * sx, s.Y * sy, s.Z * sz))
									local w = (if a == "X" then Vector3.new(0, c.Y, c.Z) elseif a == "Y" then Vector3.new(c.X, 0, c.Z) else Vector3.new(c.X, c.Y, 0))
									if math.abs(w.X) > ps.X / 2 + 0.6 or math.abs(w.Y) > ps.Y / 2 + 0.6 or math.abs(w.Z) > ps.Z / 2 + 0.6 then
										covers = false
									end
								end
							end
						end
						if covers then
							body = p
							break
						end
					elseif thick <= THIN and not table.find(plates, p) then
						table.insert(plates, p)
					end
				end
			end
			t += 0.05
		end
		if body then
			local a, sign = axisOf(body, -dir)
			if a == "X" or a == "Z" then
				-- The pane's rectangle on that face (u along it, v up), in the block's frame.
				local cf = body.CFrame:ToObjectSpace(pane.CFrame)
				local ext = Vector3.new(
					math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
					math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
					math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z
				) / 2
				local c = cf.Position
				local u, eu = if a == "X" then c.Z else c.X, if a == "X" then ext.Z else ext.X
				-- (Frame plates must take the pane whole, or a hole in them would show the block.)
				for _, pl in plates do
					local pa = axisOf(pl, normal)
					if not pa then
						return false
					end
				end
				-- A second block the same as this one inside it (a model's wall drawn twice, as a
				-- shell round a core): hidden with it, or it would fill the rooms.
				local twins: { BasePart } = {}
				local slabs: { BasePart } = {}
				local bs = body.Size
				for _, p in parts do
					if p ~= body and not table.find(plates, p) and isBlock(p) and plain(p) and axisOf(p, normal) then
						local ps = p.Size
						-- (Or a floor band through it, no wider than it: it shows through the rooms
						-- as their floor line.)
						local slab = ps.Y <= 0.7
						if slab or ps.X * ps.Y * ps.Z >= 0.5 * bs.X * bs.Y * bs.Z then
							local ok = true
							for _, sx in { -0.5, 0.5 } do
								for _, sy in { -0.5, 0.5 } do
									for _, sz in { -0.5, 0.5 } do
										local c = body.CFrame:PointToObjectSpace(p.CFrame:PointToWorldSpace(Vector3.new(ps.X * sx, ps.Y * sy, ps.Z * sz)))
										-- (Up to 0.3 above or below it, where a roof or the ground hides it; no
										-- wider than it, or hiding it would show.)
										if math.abs(c.X) > bs.X / 2 + 0.05 or math.abs(c.Z) > bs.Z / 2 + 0.05 or math.abs(c.Y) > bs.Y / 2 + 0.35 then
											ok = false
										end
									end
								end
							end
							if ok and slab then
								table.insert(slabs, p)
							elseif ok then
								table.insert(twins, p)
							end
						end
					end
				end
				-- The room's space must be the block's alone: another part of the model in it (a
				-- second wall block overlapping this one, a bay) would show through the hole. If
				-- only the space round the window (where the room reaches past it) is taken, the
				-- room stays the window's size ("tight").
				local across = pane.CFrame:VectorToWorldSpace(if local_ == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis)
				local upw = Vector3.yAxis
				local back = pane.Position + dir * (t + 0.05)
				local thick = (bs :: any)[a] :: number
				local deep = math.max(0.5, math.min(Shape.DEPTH, (thick - Shape.CORE) / 2) - 0.1)
				local wide = math.max(s.X, s.Z)
				local function taken(at: Vector3): boolean
					for _, p in parts do
						if p ~= body and not table.find(plates, p) and not table.find(twins, p) and not table.find(slabs, p) and inside(p, at, -0.01) then
							return true
						end
					end
					return false
				end
				for _, depth in { 0.3, deep * 0.5, deep } do
					for _, o in { Vector2.zero, Vector2.new(0.35, 0.35), Vector2.new(-0.35, 0.35), Vector2.new(0.35, -0.35), Vector2.new(-0.35, -0.35) } do
						if taken(back + dir * depth + across * o.X * wide + upw * o.Y * s.Y) then
							return false
						end
					end
				end
				local tight = false
				for _, depth in { 0.3, deep } do
					for _, o in { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(1, -1), Vector2.new(-1, -1) } do
						local at = back + dir * depth + across * o.X * (wide / 2 + 0.6) + upw * (if o.Y < 0 then -(s.Y / 2 + 1.0) elseif o.Y > 0 then s.Y / 2 + 0.4 else 0)
						if inside(body, at, -0.05) and taken(at) then
							tight = true
						end
					end
				end
				-- What the building is (its model id), for what's in the rooms.
				local own = pane:GetAttribute("RoomKind")
				local id: string? = nil
				local street = false
				local m: Instance? = pane.Parent
				while not own and m and m ~= workspace and not id do
					local def = m:GetAttribute("Def")
					if type(def) == "string" then
						id = def
						-- (Its sill within reach of someone walking by: shared/ShopWindows.)
						local hit = if m:IsA("Model") then m.PrimaryPart else nil
						if hit then
							street = pane.CFrame.Y - pane.Size.Y / 2 - (hit.CFrame.Y - hit.Size.Y / 2) < 4.2
						end
					elseif m:IsA("Model") and string.find(m.Name, "@", 1, true) then
						id = m.Name
					end
					m = m.Parent
				end
				-- (Glass wrapping a whole block, as on the offices' annex, runs past its corners: its
				-- room is the part of it on the face.)
				local hu = (if a == "X" then bs.Z else bs.X) / 2 - 0.2
				local hv = bs.Y / 2 - 0.2
				local u0, u1 = math.max(u - eu, -hu), math.min(u + eu, hu)
				local v0, v1 = math.max(c.Y - ext.Y, -hv), math.min(c.Y + ext.Y, hv)
				if u1 - u0 < 0.5 or v1 - v0 < 0.5 then
					return false
				end
				return { body = body, plates = plates, twins = twins, axis = a :: string, sign = sign, u0 = u0, u1 = u1, v0 = v0, v1 = v1, tight = tight, kind = if type(own) == "string" then own else Shape.kindOf(id), id = id, street = street }
			end
			return false
		end
	end
	return false
end

local function resolve(pane: BasePart): Found | false
	if not isBlock(pane) then
		return false -- (An arched top or a round window: a square room would show outside it.)
	end
	if BuildLand.moving(pane) then
		return false -- (On its way down: client/BuildLand.)
	end
	local k = idOf(pane)
	local f = found[k]
	if f == nil or (type(f) == "number" and os.clock() - f > RETRY) then
		local got = find(pane)
		f = if got then got else os.clock()
		found[k] = f
		WindowLights.noRoom(pane, not got)
	end
	return if type(f) == "table" then f else false
end

-- ---- Building ---------------------------------------------------------------------------------

local folder: Folder? = nil

local template = Instance.new("Part")
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth
template.Material = Enum.Material.SmoothPlastic

local MATERIALS: { [string]: Enum.Material } = { Wood = Enum.Material.Wood, Fabric = Enum.Material.Fabric, Grass = Enum.Material.Grass, Metal = Enum.Material.Metal }

-- Materials with no pattern to break: their walls are drawn as pieces (no CSG wait).
-- (By name: EnumItems aren't the same table key twice in the emulator.)
local SMOOTH: { [string]: boolean } = { SmoothPlastic = true, Plastic = true, Neon = true, Glass = true, ForceField = true }
local CSG = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise, SplitApart = false }
-- Wall blocks CSG couldn't cut: left as they are.
local failed: { [number]: boolean } = {}

local function piece(model: Model, cf: CFrame, size: Vector3, like: BasePart?): Part
	local p = template:Clone()
	p.Size = size
	p.CFrame = cf
	if like then
		p.Color = like.Color
		p.Material = like.Material
		p.MaterialVariant = like.MaterialVariant
		p.Reflectance = like.Reflectance
		p.CastShadow = like.CastShadow
	end
	p.Parent = model
	return p
end

-- A built pane's see-through-ness: clearer while lit at night (a glowing pane over its room
-- would veil it in a white haze); see-through glass never less than it was.
local LIT_SEE = 0.88
local function clear(pane: BasePart, was: number?)
	local t = if pane.Material == Enum.Material.Neon then LIT_SEE else SEE
	pane.Transparency = math.max(was or 0, t)
end

local function lightOne(l: any)
	local on = l.pane.Material == Enum.Material.Neon
	if on == l.lit then
		return
	end
	l.lit = on
	if on then
		l.part.Color = l.glow
		if l.neon then
			-- The Neon town theme (shared/NeonTown): the whole back wall glows softly in the window's own
			-- colour, dim enough not to wash out.
			l.part.Color = l.pane.Color:Lerp(Color3.new(), 0.35)
			l.part.Material = Enum.Material.Neon
			return
		end
		-- (Only small things glow: a lamp, a screen. A lit wall just turns warm, or a room
		-- of Neon washes out to a white blob.)
		local sz = l.part.Size
		if math.max(sz.X, sz.Y, sz.Z) < 2 then
			l.part.Material = Enum.Material.Neon
		end
	else
		l.part.Color = l.day
		l.part.Material = l.mat
	end
end

local function drop(body: BasePart)
	local b = built[idOf(body)]
	if not b then
		return
	end
	built[idOf(body)] = nil
	for _, c in b.conns do
		c:Disconnect()
	end
	for _, p in b.hidden do
		p.LocalTransparencyModifier = 0
	end
	if b.shown then
		for pane, t in b.panes do
			if pane.Parent then
				pane.Transparency = t
				pane.Reflectance = b.reflect[pane] or pane.Reflectance
			end
		end
		for tex, t in b.pictures do
			if tex.Parent then
				tex.Transparency = t
			end
		end
	end
	b.model:Destroy()
end

local function build(body: BasePart, panes: { BasePart })
	local list = {}
	local spans = {}
	for _, pane in panes do
		local f = resolve(pane)
		if f then
			table.insert(spans, { pane = pane, f = f })
			local pos = pane.Position
			table.insert(list, { axis = f.axis, sign = f.sign, u0 = f.u0, u1 = f.u1, v0 = f.v0, v1 = f.v1, tight = f.tight, street = f.street, seed = math.floor(pos.X * 3 + pos.Y * 7 + pos.Z * 11) })
		end
	end
	local kind = if spans[1] then spans[1].f.kind else "home"
	-- (In the Neon town theme, shared/NeonTown, the rooms go dark like the walls outside.)
	local owner = body:FindFirstAncestorOfClass("Model")
	local dark = if owner and owner:GetAttribute("Neon") then Color3.fromHex("#2c2548") else nil
	local pieces = Shape.carve(body.Size, list, kind, Detail.low(), if spans[1] then spans[1].f.id else nil)
	if #pieces == 0 then
		for _, sp in spans do
			WindowLights.noRoom(sp.pane, true)
		end
		return
	end
	-- The wall: the block with the room openings cut out by CSG, so its brick or wood pattern
	-- runs on round the windows exactly as before (separate wall pieces would each start the
	-- pattern again: seams). Smooth colours look the same either way and skip the wait.
	-- (Studio only: workspace attribute RoomsCut = "pieces" forces pieces, for comparing.)
	local cut = not SMOOTH[body.Material.Name] and not (studio and workspace:GetAttribute("RoomsCut") == "pieces")
	local use = Shape.usable(body.Size, list)
	-- (A door's small pane in front of a shop's wide window: the room is the window's.)
	for i, sp in spans do
		WindowLights.noRoom(sp.pane, not use[i])
	end
	local model = Instance.new("Model")
	model.Name = "Rooms"
	local b: Built = { body = body, cf = body.CFrame, model = model, hidden = { body }, panes = {}, pictures = {}, reflect = {}, lights = {}, conns = {}, shown = false, spots = {}, faces = {} }
	for _, sp in spans do
		for _, t in sp.f.twins do
			if not table.find(b.hidden, t) then
				table.insert(b.hidden, t)
			end
		end
	end
	if not Detail.low() and not dark and string.sub(kind, 1, 5) ~= "ruin:" and spans[1].f.id ~= "haunted" then
		b.spots = Shape.spots(body.Size, list, pieces)
		for _, sp in spans do
			table.insert(b.faces, sp.pane)
		end
	end
	for _, p in pieces do
		local cf = body.CFrame * CFrame.new(p.x, p.y, p.z)
		local size = Vector3.new(p.w, p.h, p.d)
		if p.n == "Core" or p.n == "Wall" then
			if not cut then
				piece(model, cf, size, body)
			end
		else
			local part = piece(model, cf, size)
			part.Name = p.n
			part.Color = Color3.fromHex(p.c or "#a89a88")
			if dark then
				part.Color = part.Color:Lerp(dark, 0.6)
			end
			part.Material = MATERIALS[p.m or ""] or Enum.Material.SmoothPlastic
			if p.s == "Ball" then
				part.Shape = Enum.PartType.Ball
			elseif p.s == "Cyl" then
				-- (Standing up: a cylinder's axis is its X.)
				part.Shape = Enum.PartType.Cylinder
				part.Size = Vector3.new(p.h, p.w, p.d)
				part.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
			end
			if p.lit and p.pane then
				local l = { part = part, pane = spans[p.pane].pane, day = part.Color, mat = part.Material, glow = Color3.fromHex(p.lit), lit = false, neon = dark ~= nil and p.n == "RoomBack" }
				table.insert(b.lights, l)
				lightOne(l)
			end
		end
	end
	-- Frame plates in front of the rooms: a hole each the pane's size, the plate's rim kept.
	for i, s in spans do
		if not use[i] then
			continue
		end
		for _, plate in s.f.plates do
			local a = axisOf(plate, body.CFrame:VectorToWorldSpace(if s.f.axis == "X" then Vector3.xAxis else Vector3.zAxis))
			if not a or table.find(b.hidden, plate) then
				continue
			end
			-- The plate's own face rectangle and the pane's, in the plate's frame.
			local ua = if a == "X" then "Z" else "X"
			local pcf = plate.CFrame:ToObjectSpace(s.pane.CFrame)
			local ps = s.pane.Size
			local function extent(axis: string): number
				local function c(v: Vector3): number
					return math.abs((v :: any)[axis] :: number)
				end
				return (c(pcf.XVector) * ps.X + c(pcf.YVector) * ps.Y + c(pcf.ZVector) * ps.Z) / 2
			end
			local cu, cv = (pcf.Position :: any)[ua] :: number, pcf.Position.Y
			local eu, ev = extent(ua), extent("Y")
			local hu, hv = (plate.Size :: any)[ua] / 2, plate.Size.Y / 2
			local hole = { math.max(-hu, cu - eu), math.min(hu, cu + eu), math.max(-hv, cv - ev), math.min(hv, cv + ev) }
			local thick = (plate.Size :: any)[a] :: number
			for _, r in Shape.around(-hu, hu, -hv, hv, { hole }) do
				local mu, mv = (r[1] + r[2]) / 2, (r[3] + r[4]) / 2
				local size = if a == "X" then Vector3.new(thick, r[4] - r[3], r[2] - r[1]) else Vector3.new(r[2] - r[1], r[4] - r[3], thick)
				local off = if a == "X" then Vector3.new(0, mv, mu) else Vector3.new(mu, mv, 0)
				piece(model, plate.CFrame * CFrame.new(off), size, plate)
			end
			table.insert(b.hidden, plate)
		end
		b.panes[s.pane] = s.pane.Transparency
		if s.pane:HasTag("Curtain") then
			for _, t in s.pane:GetChildren() do
				if t:IsA("Texture") then
					b.pictures[t] = t.Transparency
				end
			end
		end
	end
	built[idOf(body)] = b
	if cut then
		local holes = {}
		for _, h in Shape.holes(body.Size, list) do
			local hp = template:Clone()
			hp.Size = Vector3.new(h.w, h.h, h.d)
			hp.CFrame = body.CFrame * CFrame.new(h.x, h.y, h.z)
			table.insert(holes, hp)
		end
		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(body, holes, CSG)
		end)
		for _, hp in holes do
			hp:Destroy()
		end
		local wall = ok and type(res) == "table" and res[1]
		if built[idOf(body)] ~= b or not body.Parent or body.CFrame ~= b.cf then
			-- (Dropped or moved while the cut was made.)
			if wall then
				wall:Destroy()
			end
			model:Destroy()
			return
		end
		if not wall or not wall:IsA("BasePart") then
			-- No CSG here: leave this building as it was, and don't try it again.
			built[idOf(body)] = nil
			model:Destroy()
			failed[idOf(body)] = true
			return
		end
		wall.Name = "Wall"
		wall.Anchored = true
		wall.CanCollide = false
		wall.CanQuery = false
		wall.CanTouch = false
		wall.Parent = model
	end
	model.Parent = folder
	for _, p in b.hidden do
		p.LocalTransparencyModifier = 1
	end
	-- Panes see-through (see-through glass stays as it was, or clearer); curtain glass keeps its
	-- window picture, fainter.
	for pane, t in b.panes do
		b.reflect[pane] = pane.Reflectance
		pane.Reflectance = math.min(pane.Reflectance, 0.06)
		clear(pane, t)
	end
	for tex, t in b.pictures do
		tex.Transparency = math.max(t, CURTAIN_SEE)
	end
	b.shown = true
	-- (Rebuilt, moved or taken away: put it back.)
	table.insert(b.conns, body.AncestryChanged:Connect(function()
		drop(body)
	end))
	for pane in b.panes do
		table.insert(b.conns, pane.AncestryChanged:Connect(function()
			drop(body)
		end))
		table.insert(b.conns, pane:GetPropertyChangedSignal("Material"):Connect(function()
			local bb = built[idOf(body)]
			if bb and bb.shown then
				clear(pane, bb.panes[pane])
			end
			if bb then
				for _, l in bb.lights do
					if l.pane == pane then
						lightOne(l)
					end
				end
			end
		end))
	end
end

-- The rooms up now that someone can be seen in, for client/WindowPeople: each with its wall block, its
-- pane, and the rooms' own model (gone from the world once they're put away).
function WindowRooms.spots(): { any }
	local out = {}
	for _, b in built do
		if b.shown then
			for _, s in b.spots do
				table.insert(out, { spot = s, body = b.body, rooms = b.model, pane = b.faces[s.pane] })
			end
		end
	end
	return out
end

-- ---- Watching ---------------------------------------------------------------------------------

function WindowRooms.start()
	local f = Instance.new("Folder")
	f.Name = "WindowRooms"
	f.Parent = workspace
	folder = f
	local queue: { { body: BasePart, panes: { BasePart } } } = {}
	local wait = 0
	-- Nothing until the player's town is in, and a few seconds more (loading comes first).
	local Players = game:GetService("Players")
	local readyAt: number? = nil
	local started = os.clock()
	RunService.RenderStepped:Connect(function(dt)
		if not readyAt then
			local me = Players.LocalPlayer
			if me and me:GetAttribute("TownReady") ~= true and os.clock() - started < 60 then
				return
			end
			readyAt = os.clock() + 3
		end
		if os.clock() < readyAt then
			return
		end
		wait -= dt
		if wait <= 0 then
			wait = EVERY
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local from = cam.Focus.Position
			if (from - cam.CFrame.Position).Magnitude > FOCUS_FAR then
				from = cam.CFrame.Position
			end
			local low = Detail.low()
			local reach, out, max = if low then REACH_LOW else REACH, if low then OUT_LOW else OUT, if low then MAX_LOW else MAX
			-- Studio only: workspace attribute RoomsTest = "off" drops every room (frame-rate checks).
			if studio and workspace:GetAttribute("RoomsTest") == "off" then
				max = 0
			end
			-- Each wall block's panes near enough, and its nearest pane's distance.
			local bodies: { [number]: { body: BasePart, d: number, panes: { BasePart } } } = {}
			for _, tag in TAGS do
			for _, pane in CollectionService:GetTagged(tag) do
				if not pane:IsA("BasePart") or pane.Parent == nil then
					continue
				end
				local d = (pane.Position - from).Magnitude
				if d > out then
					continue
				end
				local fd = resolve(pane)
				if fd and not failed[idOf(fd.body)] then
					local bk = idOf(fd.body)
					local e = bodies[bk]
					if not e then
						e = { body = fd.body, d = d, panes = {} }
						bodies[bk] = e
					end
					e.d = math.min(e.d, d)
					if not table.find(e.panes, pane) then
						table.insert(e.panes, pane)
					end
				end
			end
			end
			local list = {}
			for bk, e in bodies do
				local keep = if built[bk] then e.d < out else e.d < reach
				if keep then
					table.insert(list, { body = e.body, key = bk, d = e.d, panes = e.panes })
				end
			end
			table.sort(list, function(a, b)
				return a.d < b.d
			end)
			local want: { [number]: boolean } = {}
			table.clear(queue)
			for i = 1, math.min(#list, max) do
				local w = list[i]
				want[w.key] = true
				local b = built[w.key]
				-- (Moved, say by placement: built again where it is now.)
				if b and b.cf ~= w.body.CFrame then
					drop(w.body)
					b = nil
				end
				if not b then
					table.insert(queue, { body = w.body, panes = w.panes })
				end
			end
			for bk, b in built do
				if not want[bk] then
					drop(b.body)
				end
			end
		end
		local start = os.clock()
		while #queue > 0 and os.clock() - start < BUDGET do
			local w = table.remove(queue, 1) :: any
			if not built[idOf(w.body)] and w.body.Parent then
				-- (Its own thread: a CSG cut waits for the result.)
				task.spawn(build, w.body, w.panes)
			end
		end
	end)
end

return WindowRooms

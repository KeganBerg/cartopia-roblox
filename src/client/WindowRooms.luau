--!strict
-- Rooms behind the windows of the buildings players can't walk into: the town's buildings and the
-- same web models in Meridian's suburbs and roadside shops (interior mapping; shared/WindowRooms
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

local WindowRooms = {}

local TAG = "Window"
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

type Found = { body: BasePart, plates: { BasePart }, axis: string, sign: number, u0: number, u1: number, v0: number, v1: number }
type Built = {
	body: BasePart,
	cf: CFrame,
	model: Model,
	hidden: { BasePart },
	panes: { [BasePart]: number }, -- each pane's transparency before
	lights: { { part: BasePart, pane: BasePart, day: Color3, mat: Enum.Material, glow: Color3, lit: boolean } },
	conns: { RBXScriptConnection },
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
	for _, d in model:GetDescendants() do
		-- Invisible parts (a town building's tap box covering the whole lot) aren't drawn, so they
		-- are passed over, never moved: tapping still selects the building.
		if d:IsA("BasePart") and d ~= pane and not d:HasTag(TAG) and d.Transparency < 0.99 then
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
						body = p
						break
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
				-- The room's space must be the block's alone: another part of the model in it (a
				-- second wall block overlapping this one, a bay) would show through the hole.
				local across = pane.CFrame:VectorToWorldSpace(if local_ == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis)
				local upw = Vector3.yAxis
				local back = pane.Position + dir * (t + 0.05)
				for _, depth in { 0.3, 0.8, 1.4 } do
					for _, o in { Vector2.zero, Vector2.new(0.35, 0.35), Vector2.new(-0.35, 0.35), Vector2.new(0.35, -0.35), Vector2.new(-0.35, -0.35) } do
						local at = back + dir * depth + across * o.X * math.max(s.X, s.Z) + upw * o.Y * s.Y
						for _, p in parts do
							if p ~= body and not table.find(plates, p) and inside(p, at, -0.01) then
								return false
							end
						end
					end
				end
				return { body = body, plates = plates, axis = a :: string, sign = sign, u0 = u - eu, u1 = u + eu, v0 = c.Y - ext.Y, v1 = c.Y + ext.Y }
			end
			return false
		end
	end
	return false
end

local function resolve(pane: BasePart): Found | false
	local k = idOf(pane)
	local f = found[k]
	if f == nil or (type(f) == "number" and os.clock() - f > RETRY) then
		local got = find(pane)
		f = if got then got else os.clock()
		found[k] = f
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

local MATERIALS: { [string]: Enum.Material } = { Wood = Enum.Material.Wood, Fabric = Enum.Material.Fabric, Grass = Enum.Material.Grass }

-- Materials with no pattern to break: their walls are drawn as pieces (no CSG wait).
local SMOOTH: { [Enum.Material]: boolean } = {
	[Enum.Material.SmoothPlastic] = true,
	[Enum.Material.Plastic] = true,
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
}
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

local function lightOne(l: any)
	local on = l.pane.Material == Enum.Material.Neon
	if on == l.lit then
		return
	end
	l.lit = on
	if on then
		l.part.Color = l.glow
		l.part.Material = Enum.Material.Neon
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
	for pane, t in b.panes do
		if pane.Parent then
			pane.Transparency = t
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
			table.insert(list, { axis = f.axis, sign = f.sign, u0 = f.u0, u1 = f.u1, v0 = f.v0, v1 = f.v1, seed = math.floor(pos.X * 3 + pos.Y * 7 + pos.Z * 11) })
		end
	end
	local pieces = Shape.carve(body.Size, list)
	if #pieces == 0 then
		return
	end
	-- The wall: the block with the room openings cut out by CSG, so its brick or wood pattern
	-- runs on round the windows exactly as before (separate wall pieces would each start the
	-- pattern again: seams). Smooth colours look the same either way and skip the wait.
	-- (Studio only: workspace attribute RoomsCut = "pieces" forces pieces, for comparing.)
	local cut = not SMOOTH[body.Material] and not (studio and workspace:GetAttribute("RoomsCut") == "pieces")
	local use = Shape.usable(body.Size, list)
	local model = Instance.new("Model")
	model.Name = "Rooms"
	local b: Built = { body = body, cf = body.CFrame, model = model, hidden = { body }, panes = {}, lights = {}, conns = {} }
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
			part.Material = MATERIALS[p.m or ""] or Enum.Material.SmoothPlastic
			if p.s == "Ball" then
				part.Shape = Enum.PartType.Ball
			end
			if p.lit and p.pane then
				local l = { part = part, pane = spans[p.pane].pane, day = part.Color, mat = part.Material, glow = Color3.fromHex(p.lit), lit = false }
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
		s.pane.Transparency = SEE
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

-- ---- Watching ---------------------------------------------------------------------------------

function WindowRooms.start()
	local f = Instance.new("Folder")
	f.Name = "WindowRooms"
	f.Parent = workspace
	folder = f
	local queue: { { body: BasePart, panes: { BasePart } } } = {}
	local wait = 0
	RunService.RenderStepped:Connect(function(dt)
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
			for _, pane in CollectionService:GetTagged(TAG) do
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
					table.insert(e.panes, pane)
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

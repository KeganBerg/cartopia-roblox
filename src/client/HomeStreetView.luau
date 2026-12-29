--!strict
-- The homes over shops up close (shared/HomeStreet): a flat someone in this server lives in is
-- built for real when the camera's near, so from the street you look up through its glass at the
-- lit room, its furniture and whoever's home, and from inside you look out over the street.
--
-- Its building (the shop's own, client/Farmland's "Upper" part, found by its FacadeSeed) is hidden
-- on this screen and built again round the flat: the storeys over the flat as a block wearing the
-- same windows (client/Facades), and the flat's own storeys as walls with its big window in the
-- street face, a little balcony out over the street on the first, and the room behind
-- (shared/HomeRooms.flat: the flat, its look and the duplex's and townhouse's upper storeys).
--
-- Going in: the pad by the shop's door (client/HomeRings) brings you up into the flat
-- (HomeStreetView.enter); the door to the stairs down in its back wall takes you out again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local HomeView = require(script.Parent.HomeView) :: any
local Facades = require(script.Parent.Facades)
local Detail = require(script.Parent.Detail)

local HomeStreetView = {}

local REACH, REACH_LOW = 260, 160 -- a lived-in flat's built within this of the camera
local OUT, OUT_LOW = 300, 190 -- and dropped past this
local MAX, MAX_LOW = 8, 3 -- at most this many at once (nearest first)
local EVERY = 0.4

local STOREY = HomeStreet.STOREY
local H = HomeTowers.H
local GLASS = "#a9cfe2"
local FRAME = "#37474f"

local me = Players.LocalPlayer
local folder: Folder? = nil

type Built = { e: any, model: Model, hidden: { [BasePart]: { any } }, guis: { { gui: Instance, parent: Instance } }, layout: string }
local built: { [string]: Built } = {}
local dirty: { [string]: boolean } = {}

local function frameOf(e: any): CFrame
	return CFrame.new(e.f.x, e.f.y, e.f.z) * CFrame.Angles(0, e.f.yaw, 0)
end

-- The shop's building over it: the "Upper" part(s) wearing its seed's windows, round the flat.
-- (The city can build it again while you're in the flat, a new solid part: client/Farmland.)
local function uppersOf(e: any): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder :: any }
	local at = frameOf(e) * CFrame.new(0, 6, e.flat.d / 2)
	local out = {}
	for _, part in workspace:GetPartBoundsInBox(at, Vector3.new(4, 4, 4), params) do
		if part:IsA("BasePart") and part.Name == "Upper" and part:GetAttribute("FacadeSeed") == e.seed then
			table.insert(out, part)
		end
	end
	return out
end
local function upperOf(e: any): BasePart?
	return uppersOf(e)[1]
end

local function block(m: Model, name: string, cf: CFrame, size: Vector3, colour: Color3, material: Enum.Material?, solid: boolean?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.CanCollide = solid ~= false
	p.CanQuery = solid ~= false
	p.Parent = m
	return p
end

-- The building round the flat, in the flat's frame (x across the street face, z in from the glass,
-- y up from its floor): the part's box seen from there.
local function shell(m: Model, e: any, upper: BasePart)
	local frame = frameOf(e)
	local colour = upper.Color
	local floors = e.floors
	local band = floors * STOREY
	-- The part's box in the flat's frame.
	local rel = frame:ToObjectSpace(upper.CFrame)
	local cx, cy, cz = rel.Position.X, rel.Position.Y, rel.Position.Z
	local turned = math.abs(rel.LookVector.X) > 0.7
	local sx = if turned then upper.Size.Z else upper.Size.X
	local sz = if turned then upper.Size.X else upper.Size.Z
	local x0, x1 = cx - sx / 2, cx + sx / 2
	local z0, z1 = cz - sz / 2, cz + sz / 2
	local y0, y1 = cy - upper.Size.Y / 2, cy + upper.Size.Y / 2
	local function box(name: string, ax0: number, ax1: number, ay0: number, ay1: number, az0: number, az1: number, c: Color3?, mat: Enum.Material?, solid: boolean?): BasePart?
		if ax1 - ax0 < 0.05 or ay1 - ay0 < 0.05 or az1 - az0 < 0.05 then
			return nil
		end
		return block(m, name, frame * CFrame.new((ax0 + ax1) / 2, (ay0 + ay1) / 2, (az0 + az1) / 2), Vector3.new(ax1 - ax0, ay1 - ay0, az1 - az0), c or colour, mat, solid)
	end
	-- Over the flat: the rest of the building, with its windows (client/Facades).
	local top = box("StreetTop", x0, x1, band, y1, z0, z1)
	if top then
		Facades.dress(top, (Catalog.TEXTURES or {}).tower, colour, e.seed)
	end
	-- (Under it, if the building starts lower than the flat's floor: solid.)
	box("StreetUnder", x0, x1, y0, -2, z0, z1)
	-- The flat's storeys: the outer walls all round, the street wall cut for its windows.
	local w, d = e.flat.w, e.flat.d
	local T = HomeStreet.WALL
	local face = z0 -- (the street face: the glass is T in from it)
	box("StreetWall", x0, x1, -2, band, z1 - T, z1) -- back
	box("StreetWall", x0, x0 + T, -2, band, z0, z1) -- sides
	box("StreetWall", x1 - T, x1, -2, band, z0, z1)
	-- The rooms' party walls and back (the building's other rooms are behind them).
	box("PartyWall", -w / 2 - 0.6, -w / 2, 0, band, 0, d + 0.6)
	box("PartyWall", w / 2, w / 2 + 0.6, 0, band, 0, d + 0.6)
	box("PartyWall", -w / 2, w / 2, 0, band, d, d + 0.6)
	box("FlatSlab", x0, x1, -2, 0, z0, z1)
	-- The street face: solid either side of the flat, its windows across it on every storey.
	local wx0, wx1 = -w / 2 + 1.2, w / 2 - 1.2
	box("Front", x0, wx0, -2, band, face, face + T)
	box("Front", wx1, x1, -2, band, face, face + T)
	local shape = HomeTowers.SHAPES[e.tier]
	local slide = shape.slide
	for k = 0, floors - 1 do
		local fy = k * STOREY
		box("Sill", wx0, wx1, if k == 0 then fy - 2 else fy, fy + 0.6, face, face + T)
		box("Head", wx0, wx1, fy + H - 0.6, fy + STOREY, face, face + T)
		-- Glass in frames, a mullion every few studs; the first storey's door out to the balcony.
		local n = math.max(2, math.floor((wx1 - wx0) / 4.5 + 0.5))
		local pw = (wx1 - wx0) / n
		for i = 0, n - 1 do
			local a, b = wx0 + i * pw, wx0 + (i + 1) * pw
			local mid = (a + b) / 2
			local door = k == 0 and mid > slide[1] - 0.5 and mid < slide[2] + 0.5
			if not door then
				local g = box("Glass", a, b, fy + 0.6, fy + H - 0.6, face + T / 2 - 0.1, face + T / 2 + 0.1, Color3.fromHex(GLASS), Enum.Material.Glass)
				if g then
					g.Transparency = 0.6
				end
			end
			box("Mullion", b - 0.15, b + 0.15, fy + 0.6, fy + H - 0.6, face, face + T, Color3.fromHex(FRAME), Enum.Material.Metal, false)
		end
		box("Transom", wx0, wx1, fy + H - 0.75, fy + H - 0.6, face - 0.05, face + T + 0.05, Color3.fromHex(FRAME), Enum.Material.Metal, false)
	end
	-- The balcony over the street, out from the first storey's door: a slab, glass and a rail.
	local bal = shape.balcony
	local bx0, bx1, dep = math.max(bal[1], wx0), math.min(bal[2], wx1), bal[3]
	box("Balcony", bx0, bx1, -0.6, 0, face - dep, face, Color3.fromHex("#9e9e9e"), Enum.Material.Concrete)
	box("BalconyEdge", bx0 - 0.1, bx1 + 0.1, -0.9, -0.5, face - dep - 0.1, face, Color3.fromHex("#757575"), Enum.Material.Concrete, false)
	local g = box("BalconyGlass", bx0, bx1, 0, 3.3, face - dep, face - dep + 0.15, Color3.fromHex(GLASS), Enum.Material.Glass)
	if g then
		g.Transparency = 0.55
	end
	for _, x in { bx0, bx1 } do
		local s = box("BalconyGlass", x - 0.075, x + 0.075, 0, 3.3, face - dep, face, Color3.fromHex(GLASS), Enum.Material.Glass)
		if s then
			s.Transparency = 0.55
		end
	end
	box("BalconyRail", bx0 - 0.1, bx1 + 0.1, 3.3, 3.55, face - dep - 0.05, face - dep + 0.2, Color3.fromHex(FRAME), Enum.Material.Metal)
	-- Plant pots either end.
	for _, x in { bx0 + 0.8, bx1 - 0.8 } do
		local pot = block(m, "BalconyPot", frame * CFrame.new(x, 0.6, face - dep + 0.8), Vector3.new(1.2, 1.2, 1.2), Color3.fromHex("#a1887f"), Enum.Material.SmoothPlastic, false)
		pot.Shape = Enum.PartType.Block
		local leaf = block(m, "BalconyPlant", frame * CFrame.new(x, 1.8, face - dep + 0.8), Vector3.new(1.5, 1.5, 1.5), Color3.fromHex("#4f7a3a"), Enum.Material.SmoothPlastic, false)
		leaf.Shape = Enum.PartType.Ball
	end
end

-- The flat itself, furnished by whoever lives there.
local function rooms(m: Model, e: any, layout: { any }, look: any)
	local list = HomeRooms.flat({ f = e.f }, e.flat, true)
	Homes.restyle(list, look)
	HomeView.furnish(list, e.flat, layout, { f = e.f })
	HomeView.draw(m, list, frameOf(e))
	-- The door down to the street: E to go out.
	local door = m:FindFirstChild("StreetDoor")
	if door and door:IsA("BasePart") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Go out"
		prompt.ObjectText = "Stairs down"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = door
		prompt.Triggered:Connect(function()
			HomeStreetView.leave(e)
		end)
	end
end

local function unhide(b: Built)
	for part, was in b.hidden do
		if part.Parent then
			part.CanCollide = was[1]
			part.LocalTransparencyModifier = was[2]
			part:SetAttribute("HomesOpen", nil)
			for _, d in part:GetChildren() do
				if d:IsA("Decal") then
					d.LocalTransparencyModifier = 0
				end
			end
		end
	end
	for _, g in b.guis do
		if g.parent.Parent then
			g.gui.Parent = g.parent
		end
	end
	table.clear(b.hidden)
	table.clear(b.guis)
end

-- Its building's own part hidden on this screen (as client/HomeView hides a tower's top block).
local function hide(b: Built, part: BasePart)
	if b.hidden[part] then
		return
	end
	b.hidden[part] = { part.CanCollide, part.LocalTransparencyModifier }
	part.LocalTransparencyModifier = 1
	part.CanCollide = false
	-- (client/Facades drops its windows on a part marked so.)
	part:SetAttribute("HomesOpen", true)
	for _, d in part:GetChildren() do
		if d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("SurfaceGui") then
			table.insert(b.guis, { gui = d, parent = part })
			d.Parent = nil
		end
	end
end

-- Its building's part built again since (streamed out and back, or rebuilt): hidden too, so it
-- never fills the flat you're stood in.
local function rehide(b: Built)
	for part in b.hidden do
		if not part.Parent then
			b.hidden[part] = nil
		end
	end
	for i = #b.guis, 1, -1 do
		if not b.guis[i].parent.Parent then
			table.remove(b.guis, i)
		end
	end
	for _, part in uppersOf(b.e) do
		hide(b, part)
	end
end

local function drop(id: string)
	local b = built[id]
	if not b then
		return
	end
	unhide(b)
	b.model:Destroy()
	built[id] = nil
end

local function build(e: any, r: any): Built?
	local upper = upperOf(e)
	if not upper then
		return nil -- (its building hasn't streamed in yet)
	end
	local m = Instance.new("Model")
	m.Name = `Street {e.id}`
	local ok, err = pcall(function()
		shell(m, e, upper)
		rooms(m, e, r and r.layout or {}, r and r.look)
	end)
	if not ok then
		warn("HomeStreetView:", err)
	end
	m.Parent = folder
	local b: Built = { e = e, model = m, hidden = {}, guis = {}, layout = "" }
	hide(b, upper)
	return b
end

local function signature(r: any): string
	return if r then `{r.userId}:{#r.layout}:{tostring(r.layout)}:{r.look and r.look.w or 1},{r.look and r.look.f or 1}` else ""
end

-- Into a flat (yours, or one whose door is open to you): built now, then you're stood inside.
function HomeStreetView.enter(e: any): boolean
	local r = HomeView.resident(e.id)
	if not HomeView.mayEnter(r) then
		return false
	end
	if not built[e.id] then
		local b = build(e, r)
		if not b then
			return false
		end
		b.layout = signature(r)
		built[e.id] = b
	else
		rehide(built[e.id])
	end
	local char = me.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local x, y, z = HomeStreet.inside(e)
	-- (Facing the window.)
	root.CFrame = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + frameOf(e).LookVector * -1)
	return true
end

-- Down the stairs and out by the shop's door.
function HomeStreetView.leave(e: any)
	local char = me.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local HomeRings = require(script.Parent:WaitForChild("HomeRings")) :: any
	HomeRings.disarm(e.id)
	local p = Vector3.new(e.door.x, e.door.y + 3, e.door.z)
	root.CFrame = CFrame.lookAt(p, p + frameOf(e).LookVector * -1)
end

-- Whether the camera's inside one of these flats (for anything that wants to know).
function HomeStreetView.inside(at: Vector3): any
	for _, b in built do
		local p = frameOf(b.e):PointToObjectSpace(at)
		if math.abs(p.X) <= b.e.flat.w / 2 and p.Z >= 0 and p.Z <= b.e.flat.d and p.Y >= -1 and p.Y <= b.e.floors * STOREY then
			return b.e
		end
	end
	return nil
end

function HomeStreetView.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" or not HomeView.maker() do
			task.wait(1)
		end
		local list = HomeStreet.list()
		local f = Instance.new("Folder")
		f.Name = "HomeStreetView"
		f.Parent = workspace
		folder = f
		HomeView.onChange(function(id: string)
			if HomeStreet.find(id) then
				dirty[id] = true
			end
		end)
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = EVERY
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local eye = cam.CFrame.Position
			local low = Detail.low()
			local reach, out, max = if low then REACH_LOW else REACH, if low then OUT_LOW else OUT, if low then MAX_LOW else MAX
			local residents = HomeView.residents()
			local mine = HomeView.mine()
			-- The lived-in flats near the camera, nearest first (your own always).
			local want = {}
			for id, r in residents do
				local e = HomeStreet.find(id)
				if not e then
					continue
				end
				local dist = (Vector3.new(e.f.x, e.f.y + 6, e.f.z) - eye).Magnitude
				local limit = if built[id] then out else reach
				if dist < limit or id == mine and dist < out then
					table.insert(want, { e = e, r = r, d = if id == mine then -1 else dist })
				end
			end
			table.sort(want, function(a, b)
				return a.d < b.d
			end)
			local keep: { [string]: boolean } = {}
			for i, w in want do
				if i > max then
					break
				end
				keep[w.e.id] = true
			end
			for id in built do
				if not keep[id] then
					drop(id)
				end
			end
			local made = 0
			for i, w in want do
				if i > max then
					break
				end
				local id = w.e.id
				local sig = signature(w.r)
				local b = built[id]
				if b and (dirty[id] or b.layout ~= sig) then
					drop(id)
					b = nil
				end
				dirty[id] = nil
				if b then
					rehide(b)
				end
				if not b and made < 1 then
					-- (One a beat: a flat's a few hundred parts.)
					local nb = build(w.e, w.r)
					if nb then
						nb.layout = sig
						built[id] = nb
						made += 1
					end
				end
			end
		end)
	end)
end

return HomeStreetView

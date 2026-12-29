--!strict
-- Players' home towers up close (shared/HomeTowers): near one, its top block opens up. The tower's
-- solid body there is hidden on this screen and its home storeys are built in its place: slabs,
-- glass, balconies and, behind the glass, rooms. So from the street you look up into lit flats with
-- real players in them, and from a balcony you look out over the city.
--
-- What's built for an open tower:
--   shell   every home storey from outside (shared/HomeRooms.shell), the tower's two blank sides,
--           the band under the first home storey and the roof over the penthouse;
--   full    the storeys nearest the camera (and the one you're on): corridors, lift hall, every
--           flat's room, everyone's furniture;
--   dim     every other storey: each flat a room-deep backdrop so the glass never looks through;
--   homes   the flats someone in this server lives in (ReplicatedStorage.HomesLive, server/Homes),
--           lit and furnished, out to OCC_REACH, so you see them moving about in their homes.
-- Phones and low settings (client/Detail): one tower at a time, closer, fewer.
--
-- Doors: your own flat's door stands open for you; someone else's is open if they've set it to
-- "open" (or "friends" and you're their friend), else shut.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local HomeFurniture = require(Shared:WaitForChild("HomeFurniture")) :: any
local HomeWalls = require(Shared:WaitForChild("HomeWalls")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Models = Shared:WaitForChild("Models")
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)
local Detail = require(script.Parent.Detail)
local Facades = require(script.Parent.Facades)
local HomeShowCar = require(script.Parent.HomeShowCar)
local RidePhoto = require(script.Parent.RidePhoto) :: any
local TrophyPic = require(script.Parent.TrophyPic) :: any
local TowerTrims = require(script.Parent.TowerTrims)

local HomeView = {}

local REACH, REACH_LOW = 300, 190 -- open a tower within this of its top block
local OUT, OUT_LOW = 340, 220 -- close it past this
local OPEN, OPEN_LOW = 1, 1 -- towers open at once
local FULL, FULL_LOW = 70, 45 -- storeys this close are built inside
local FULLS, FULLS_LOW = 2, 1 -- at most this many
local SHARP, SHARP_LOW = 4, 2 -- the nearest storeys' outsides in full detail (the rest plainer)
local OCC_REACH, OCC_REACH_LOW = 300, 180 -- others' homes lit and furnished out to here
local OCCS, OCCS_LOW = 14, 6
local BUDGET = 0.003 -- seconds of each frame for building
local EVERY = 0.35

local me = Players.LocalPlayer
local folder: Folder? = nil
local make: any = nil

type Unit = { model: Model?, want: boolean, kind: string, key: string, dist: number, build: () -> Model }
type Open = {
	t: any,
	hidden: { [BasePart]: { any } },
	guis: { { gui: Instance, parent: Instance } },
	units: { [string]: Unit },
	ready: boolean,
	colour: string,
	frames: { [any]: CFrame },
}

local towers: { any } = {}
local byKey: { [number]: any } = {}
local opened: { [any]: Open } = {}
local queue: { Unit } = {}
local night = false
local here: { key: number, label: string }? = nil -- the storey you rode the lift to
local focusAt: Vector3? = nil -- built as if the camera were here (furnish mode's camera is outside)

-- Furnish mode: build round this point rather than the camera (nil: the camera again).
function HomeView.focus(at: Vector3?)
	focusAt = at
end

-- ---- Who lives where (HomesLive) ----------------------------------------------------------------

type Resident = { userId: number, flat: string, tier: string, door: string, name: string, layout: { any }, look: { w: number, f: number }?, guests: { [number]: boolean } }
local residents: { [string]: Resident } = {} -- by flat id
local friends: { [number]: boolean } = {}

local function readLive(v: Instance): Resident?
	local flat = v:GetAttribute("Flat")
	if type(flat) ~= "string" then
		return nil
	end
	local ok, layout = pcall(HttpService.JSONDecode, HttpService, (v :: StringValue).Value)
	return {
		userId = tonumber(v.Name) or 0,
		flat = flat,
		tier = tostring(v:GetAttribute("Tier") or ""),
		door = tostring(v:GetAttribute("Door") or "friends"),
		name = tostring(v:GetAttribute("Name") or ""),
		layout = if ok and type(layout) == "table" then layout else {},
		look = (function()
			local w, f = string.match(tostring(v:GetAttribute("Look") or ""), "^(%d+),(%d+)$")
			return if w then { w = tonumber(w) :: number, f = tonumber(f) :: number } else nil
		end)(),
		-- (Who they let in after a knock, client/Popups/Knock.)
		guests = (function()
			local out = {}
			for id in string.gmatch(tostring(v:GetAttribute("Guests") or ""), "%d+") do
				out[tonumber(id) :: number] = true
			end
			return out
		end)(),
	}
end

-- My flat's id (nil: no home in this server yet).
function HomeView.mine(): string?
	local v = me:GetAttribute("HomeFlat")
	return if type(v) == "string" then v else nil
end

function HomeView.resident(flat: string): Resident?
	return residents[flat]
end

-- (client/Hud requires this module: looked up when first needed.)
local hudModule: any = nil
local function hud(): any
	if not hudModule then
		hudModule = require(script.Parent:WaitForChild("Hud")) :: any
	end
	return hudModule
end

local function mayEnter(r: Resident?): boolean
	if not r then
		return false
	end
	if r.userId == me.UserId or r.door == "open" or (r.guests and r.guests[me.UserId]) then
		return true
	end
	if r.door == "friends" then
		local f = friends[r.userId]
		if f == nil then
			f = false
			friends[r.userId] = false
			task.spawn(function()
				local ok, yes = pcall(me.IsFriendsWith, me, r.userId)
				friends[r.userId] = ok and yes == true
			end)
		end
		return f
	end
	return false
end

HomeView.mayEnter = mayEnter
-- (Who lives in each flat over a shop: client/HomeStreetView draws those.)
function HomeView.residents(): { [string]: Resident }
	return residents
end
-- Told of every flat whose resident or layout changed (client/HomeStreetView).
local listeners: { (string) -> () } = {}
function HomeView.onChange(fn: (string) -> ())
	table.insert(listeners, fn)
end
-- Interiors' piece maker (nil until the world's up).
function HomeView.maker(): any
	return make
end

-- ---- Towers -------------------------------------------------------------------------------------

local function frameOf(f: any): CFrame
	return CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
end

local function topSeg(t: any): { number }
	local segs = t.tower.segs
	return segs[#segs]
end

-- The tower's own top block part(s) (client/Horizon's "Tower", Farmland's city towers).
local function bodies(t: any): { BasePart }
	local s = topSeg(t)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder :: any }
	local out = {}
	local mid = (s[1] + s[2]) / 2
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(s[3], mid, s[4]), Vector3.new(6, (s[2] - s[1]) * 0.6, 6), params) do
		if not part:IsA("BasePart") or not part.Anchored or part:IsA("Terrain") then
			continue
		end
		local top = part.Position.Y + part.Size.Y / 2
		local big = math.max(part.Size.X, part.Size.Z)
		if math.abs(top - s[2]) < 4 and big > math.max(s[5], s[6]) - 6 and part.Size.Y > 20 and (Vector2.new(part.Position.X - s[3], part.Position.Z - s[4])).Magnitude < 6 then
			table.insert(out, part)
		end
	end
	return out
end

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function lightUp(m: Model)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Night") then
			p.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.Transparency = if night then 0 else 0.6
		end
	end
end

-- The home owner's trophies (server/Events sets "EventTrophies" on them) on the Trophy Case's
-- spots (shared/HomeFurniture "trophy-case"), best first, case after case, each its animated
-- picture (client/TrophyPic) on the spot's face. spots: { part, flat id, item index, spot number }.
local trophyWatch: { [number]: boolean } = {}
local function showTrophies(spots: { { any } })
	table.sort(spots, function(a, b)
		if a[2] ~= b[2] then
			return a[2] < b[2]
		elseif a[3] ~= b[3] then
			return a[3] < b[3]
		end
		return a[4] < b[4]
	end)
	local count: { [string]: number } = {}
	for _, sp in spots do
		local part, flat = sp[1] :: BasePart, sp[2] :: string
		local r = residents[flat]
		local owner = r and Players:GetPlayerByUserId(r.userId)
		if not owner then
			continue
		end
		if not trophyWatch[r.userId] then
			-- (A new trophy shows in the case as soon as it's won.)
			trophyWatch[r.userId] = true
			owner:GetAttributeChangedSignal("EventTrophies"):Connect(function()
				local now = residents[flat]
				if now and now.userId == owner.UserId then
					HomeView.refresh(now.flat)
				end
			end)
		end
		-- (A spot is a shelf: three trophies side by side.)
		local ids = string.split(tostring(owner:GetAttribute("EventTrophies") or ""), ",")
		local gui: SurfaceGui? = nil
		for k = 1, 3 do
			local n = (count[flat] or 0) + 1
			count[flat] = n
			local id = ids[n]
			if id and id ~= "" then
				if not gui then
					local g = Instance.new("SurfaceGui")
					g.Name = "Trophies"
					g.Face = Enum.NormalId.Front
					g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					g.PixelsPerStud = 100
					g.LightInfluence = 0
					g.MaxDistance = 90
					g.Parent = part
					gui = g
				end
				local size = math.floor(math.min(part.Size.X / 3, part.Size.Y) * 100)
				TrophyPic.fromId(gui :: SurfaceGui, id, size, UDim2.fromScale((k - 0.5) / 3, 0.5))
			end
		end
	end
end

-- Pieces into a model in a floor frame. Doors and plates get their flat's slot.
local function draw(m: Model, list: { any }, frame: CFrame)
	local spots: { { any } } = {}
	for _, piece in list do
		local part = make(piece, frame)
		if piece.n == "RideSpot" and piece.flat then
			local r = residents[piece.flat]
			if r then
				task.defer(RidePhoto.on, part, r.userId, r.name)
			end
		elseif piece.n == "ScoreSpot" and piece.flat then
			local r = residents[piece.flat]
			if r then
				task.defer(RidePhoto.score, part, r.userId)
			end
		end
		if piece.n == "EmberCore" then
			task.defer((require(script.Parent.EmberLamp) :: any).on, part)
		end
		if piece.flat and piece.item and string.match(piece.n, "^TrophySpot%d+$") then
			table.insert(spots, { part, piece.flat, piece.item, tonumber(string.sub(piece.n, 11)) or 0 })
		end
		part.CastShadow = false
		if piece.slot then
			part:SetAttribute("Slot", piece.slot)
		end
		if piece.night then
			part:SetAttribute("Night", true)
		end
		if piece.leaf then
			part:SetAttribute("Leaf", true)
		end
		if piece.item then
			part:SetAttribute("Item", piece.item)
			part:SetAttribute("Flat", piece.flat)
			part.CanQuery = true
		end
		part.Parent = m
	end
	HomeShowCar.dress(m)
	if #spots > 0 then
		showTrophies(spots)
	end
end

HomeView.draw = function(m: Model, list: { any }, frame: CFrame)
	draw(m, list, frame)
end

-- Doors: shut, and swung open on their hinge while someone who may go in walks up to one (you, at
-- your own; a friend or anyone at an open home), then shut again behind them. Plates show who lives
-- there. The panels, kick plate, spy hole and handle on a leaf swing with it.
type Door = { part: BasePart, shut: CFrame, hinge: CFrame, leaves: { { BasePart | CFrame } }, may: boolean, ang: number }
local swinging: { [BasePart]: Door } = {}
local DOOR_NEAR = 9 -- studs from the door it opens at
local DOOR_SPEED = 4 -- radians a second
local swingLoop: RBXScriptConnection? = nil

local function swingTo(d: Door, ang: number)
	d.ang = ang
	local turn = d.hinge * CFrame.Angles(0, ang, 0) * d.hinge:Inverse()
	d.part.CFrame = turn * d.shut
	d.part.CanCollide = ang < 0.05
	for _, l in d.leaves do
		(l[1] :: BasePart).CFrame = turn * (l[2] :: CFrame)
	end
end

local function swingStep(dt: number)
	local char = me.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = root and root.Position
	for part, d in swinging do
		if not part.Parent then
			swinging[part] = nil
			continue
		end
		local want = 0
		if d.may and at then
			local p = d.shut.Position
			local dx, dy, dz = at.X - p.X, at.Y - p.Y, at.Z - p.Z
			if math.abs(dy) < 8 and dx * dx + dz * dz < DOOR_NEAR * DOOR_NEAR then
				want = math.pi / 2
			end
		end
		if want ~= d.ang then
			local step = DOOR_SPEED * dt
			local ang = if want > d.ang then math.min(want, d.ang + step) else math.max(want, d.ang - step)
			swingTo(d, ang)
		end
	end
	if next(swinging) == nil and swingLoop then
		swingLoop:Disconnect()
		swingLoop = nil
	end
end

local function doors(m: Model, f: any, st: any)
	local bySlot: { [string]: Door } = {}
	for _, part in m:GetChildren() do
		if part.Name == "FlatDoor" and part:IsA("BasePart") then
			local d = swinging[part]
			if not d then
				local shut = part:GetAttribute("Shut") or part.CFrame
				part:SetAttribute("Shut", shut)
				d = { part = part, shut = shut, hinge = shut * CFrame.new(-part.Size.X / 2, 0, 0), leaves = {}, may = false, ang = 0 }
				swinging[part] = d
			end
			d.leaves = {}
			bySlot[part:GetAttribute("Slot") or ""] = d
		end
	end
	for _, part in m:GetChildren() do
		local slot = part:GetAttribute("Slot")
		if not slot or not part:IsA("BasePart") then
			continue
		end
		local id = `{f.towerKey}:{f.label}:{slot}`
		local r = residents[id]
		local d = bySlot[slot]
		if part.Name == "FlatDoor" and d then
			d.may = mayEnter(r)
		elseif (part:GetAttribute("Leaf") or part.Name == "DoorHandle") and d then
			if part:GetAttribute("Shut") == nil then
				part:SetAttribute("Shut", part.CFrame)
			end
			table.insert(d.leaves, { part, part:GetAttribute("Shut") :: CFrame })
		elseif part.Name == "FlatPlate" then
			local gui = part:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChildOfClass("TextLabel")
			if label then
				label.Text = if r then (if r.userId == me.UserId then "HOME" else r.name) else "FOR RENT"
			end
		end
	end
	for _, d in bySlot do
		swingTo(d, d.ang)
	end
	if not swingLoop and next(swinging) ~= nil then
		swingLoop = RunService.Heartbeat:Connect(swingStep)
	end
end

-- One flat's furniture, from a layout.
-- (st: its storey, for what hangs on its walls: shared/HomeWalls.)
local function furnish(list: { any }, flat: any, layout: { any }, st: any)
	local room: any = nil
	for index, p in layout do
		local it = Homes.item(p.i)
		if not it or type(p.x) ~= "number" or type(p.z) ~= "number" then
			continue
		end
		local px, pz = p.x, p.z
		if it.wall then
			-- Slid flat onto its wall (another flat, without that wall there: not shown).
			room = room or HomeWalls.on(HomeTowers.plan(flat, st), flat, st)
			local off = room.hang({}, it, px, pz, p.r or 0)
			if not off then
				continue
			end
			local nx, nz = HomeWalls.facing(p.r or 0)
			px, pz = px + nx * off, pz + nz * off
		end
		local oa, ob = HomeTowers.toFloor(flat, px, pz)
		local k = HomeRooms.kit(list, oa, ob, flat.yaw + (p.r or 0) * math.pi / 2, 1)
		local from = #list
		HomeFurniture.draw(k, it, if it.tint then Homes.PAINT[p.c or 1] else nil)
		-- (Which piece it is, for furnish mode to pick: client/HomeFurnish.)
		for i = from + 1, #list do
			list[i].item = index
			list[i].flat = flat.id
		end
	end
end
HomeView.furnish = furnish

-- ---- Units --------------------------------------------------------------------------------------

local function storeyFull(o: Open, f: any): Model
	local st = HomeTowers.storey(f)
	local m = newModel(`Storey {f.label}`)
	local list = HomeRooms.inside(st)
	for _, flat in st.flats do
		local r = residents[flat.id]
		local from = #list + 1
		for _, p in HomeRooms.flat(st, flat, r ~= nil or Homes.TOP[flat.tier]) do
			table.insert(list, p)
		end
		if r and Homes.TOP[flat.tier] then
			Homes.restyle(list, r.look)
		elseif r then
			Homes.restyle(list, r.look, from)
		end
		if r then
			furnish(list, flat, r.layout, st)
		end
	end
	draw(m, list, frameOf(f))
	doors(m, f, st)
	-- At every other flat's door, out in the corridor: KNOCK where someone lives who hasn't let you
	-- in (client/Popups/Knock tells them), FOR RENT where nobody does (the HOMES menu, on that very
	-- flat). (Doors you may go through just open as you walk up: doors().)
	for _, flat in st.flats do
		local r = residents[flat.id]
		local shape = HomeTowers.SHAPES[flat.tier]
		if Homes.TOP[flat.tier] or not shape or (r and mayEnter(r)) then
			continue
		end
		local a, b = HomeTowers.toFloor(flat, (shape.door[1] + shape.door[2]) / 2, flat.d + 2.5)
		local spot = Instance.new("Part")
		spot.Name = "DoorSpot"
		spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
		spot.Transparency = 1
		spot.Size = Vector3.new(1, 1, 1)
		spot.CFrame = frameOf(f) * CFrame.new(a, 4, b)
		local prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		if r then
			prompt.ActionText = "Knock"
			prompt.ObjectText = r.name
			prompt.Triggered:Connect(function()
				local folder = ReplicatedStorage:FindFirstChild("Cartopia")
				local rf = folder and folder:FindFirstChild("Homes") :: RemoteFunction?
				if not rf then
					return
				end
				local ok, res, why = pcall((rf :: RemoteFunction).InvokeServer, rf, "knock", flat.id)
				local say = if ok and res then `🚪 You knocked on {r.name}'s door` elseif ok and why then why else "Try again"
				if hud().toast then
					hud().toast(say)
				end
			end)
		else
			local t = Homes.TIERS[flat.tier]
			prompt.ActionText = "For rent"
			prompt.ObjectText = if t then t.name else "Home"
			prompt.Triggered:Connect(function()
				if hud().open then
					hud().open("homes", { tower = f.towerKey, towerFlat = flat.id })
				end
			end)
		end
		prompt.Parent = spot
		spot.Parent = m
	end
	-- In your own flat: a prompt just inside the front door to furnish it (client/HomeFurnish).
	for _, flat in st.flats do
		local r = residents[flat.id]
		if r and r.userId == me.UserId then
			local shape = HomeTowers.SHAPES[flat.tier]
			local x, z = 0, 10
			if shape and shape.door then
				x, z = (shape.door[1] + shape.door[2]) / 2, flat.d - 2.5
			end
			local a, b = HomeTowers.toFloor(flat, x, z)
			local spot = Instance.new("Part")
			spot.Name = "FurnishSpot"
			spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
			spot.Transparency = 1
			spot.Size = Vector3.new(1, 1, 1)
			spot.CFrame = frameOf(f) * CFrame.new(a, 4, b)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Furnish"
			prompt.ObjectText = "My Home"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			-- (Hidden while you furnish, also when the flat is redrawn after a change.)
			local okF, furnishing = pcall(function()
				return (require(script.Parent:WaitForChild("HomeFurnish")) :: any).active()
			end)
			prompt.Enabled = not (okF and furnishing)
			prompt.Triggered:Connect(function()
				local HomeFurnish = require(script.Parent:WaitForChild("HomeFurnish")) :: any
				HomeFurnish.go()
			end)
			prompt.Parent = spot
			spot.Parent = m
		end
	end
	return m
end

local function storeyDim(o: Open, f: any): Model
	local st = HomeTowers.storey(f)
	local m = newModel(`Dim {f.label}`)
	draw(m, HomeRooms.dim(st), frameOf(f))
	lightUp(m)
	return m
end

local function flatLit(o: Open, f: any, flat: any): Model
	local st = HomeTowers.storey(f)
	local m = newModel(`Home {flat.id}`)
	local list = HomeRooms.flat(st, flat, true)
	if Homes.TOP[flat.tier] then
		list = HomeRooms.inside(st)
		-- (Seen from outside on a phone: the main rooms only, not the big floors' extra ones.)
		if Detail.low() then
			local kept = {}
			for _, p in list do
				if not p.extra then
					table.insert(kept, p)
				end
			end
			list = kept
		end
	end
	local r = residents[flat.id]
	if r then
		Homes.restyle(list, r.look)
		furnish(list, flat, r.layout, st)
	end
	draw(m, list, frameOf(f))
	return m
end

local function shell(o: Open, f: any, lite: boolean): Model
	local st = HomeTowers.storey(f)
	local m = newModel(`Shell {f.label}`)
	draw(m, HomeRooms.shell(st, o.colour, lite), frameOf(f))
	return m
end

-- The blank sides, the band under the first home storey and the roof slab: dressed like the
-- tower's other blocks (client/Facades: the same windows up close).
local function body(o: Open): Model
	local t = o.t
	local m = newModel("Body")
	local s = topSeg(t)
	local first, last = t.homes[1], t.homes[#t.homes]
	local colour = Color3.fromHex(o.colour)
	local picture = (Catalog.TEXTURES or {}).tower
	local function block(name: string, cf: CFrame, size: Vector3, dress: boolean)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CastShadow = false
		p.Parent = m
		if dress then
			Facades.dress(p, picture, colour, t.key)
		end
	end
	local base = o.bottom or s[1]
	local slab0 = first.y - 2
	if slab0 - base > 0.3 then
		block("HomesBase", CFrame.new(s[3], (base + slab0) / 2, s[4]) * CFrame.Angles(0, t.tower.yaw, 0), Vector3.new(s[5], slab0 - base, s[6]), true)
	end
	local roof0 = last.y + HomeTowers.H
	if s[2] - roof0 > 0.2 then
		block("HomesRoof", CFrame.new(s[3], (roof0 + s[2]) / 2, s[4]) * CFrame.Angles(0, t.tower.yaw, 0), Vector3.new(s[5], s[2] - roof0, s[6]), false)
	end
	-- The sides past the rows' ends, over the loft and apartment storeys.
	local top = last.y - 2
	if not Homes.TOP[last.homes] then
		top = last.y + HomeTowers.H
	end
	if top - slab0 > 1 then
		local st = HomeTowers.storey(first)
		for _, side in HomeRooms.sides(st) do
			local frame = frameOf(first)
			local cf = frame * CFrame.new(side[1], (slab0 + top) / 2 - first.y, side[2])
			block("HomesSide", cf, Vector3.new(side[3], top - slab0, side[4]), true)
		end
	end
	return m
end

local function want(o: Open, key: string, kind: string, dist: number, build: () -> Model)
	local u = o.units[key]
	if not u then
		u = { model = nil, want = true, kind = kind, key = key, dist = dist, build = build }
		o.units[key] = u
	end
	u.want = true
	u.dist = dist
	if not u.model and not table.find(queue, u) then
		table.insert(queue, u)
	end
end

local function drop(u: Unit)
	if u.model then
		u.model:Destroy()
		u.model = nil
	end
end

-- ---- Opening and closing a tower ----------------------------------------------------------------

local function hide(o: Open)
	-- The tower's top block, and its outside trim over the home storeys (client/TowerTrims: a ledge
	-- band would cut through the flats with the body gone).
	local parts = bodies(o.t)
	local s = topSeg(o.t)
	for _, part in TowerTrims.find(CFrame.new(s[3], (s[1] + s[2]) / 2, s[4]) * CFrame.Angles(0, o.t.tower.yaw or 0, 0), Vector3.new(s[5], s[2] - s[1], s[6])) do
		table.insert(parts, part)
	end
	for _, part in parts do
		if o.hidden[part] then
			continue
		end
		o.hidden[part] = { part.CanCollide, part.LocalTransparencyModifier }
		part.LocalTransparencyModifier = 1
		part.CanCollide = false
		part:SetAttribute("HomesOpen", true)
		for _, d in part:GetChildren() do
			if d:IsA("Decal") then
				d.LocalTransparencyModifier = 1
			elseif d:IsA("SurfaceGui") then
				table.insert(o.guis, { gui = d, parent = part })
				d.Parent = nil
			end
		end
	end
end

local function unhide(o: Open)
	for part, was in o.hidden do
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
	for _, g in o.guis do
		if g.parent.Parent then
			-- (client/Facades destroys a tower's lit windows when they're switched off or out of
			-- reach, and a destroyed one's Parent is locked. The error stopped the tower from ever
			-- closing, so it came back three times a second. Facades hangs a new one itself.)
			pcall(function()
				g.gui.Parent = g.parent
			end)
		end
	end
	table.clear(o.hidden)
	table.clear(o.guis)
end

local function open(t: any): Open
	local o = opened[t]
	if o then
		return o
	end
	local parts = bodies(t)
	local colour = "#8a9bb0"
	local bottom: number? = nil
	if parts[1] then
		colour = "#" .. parts[1].Color:ToHex()
		bottom = parts[1].Position.Y - parts[1].Size.Y / 2
	end
	local n: Open = { t = t, hidden = {}, guis = {}, units = {}, ready = false, colour = colour, frames = {} };
	(n :: any).bottom = bottom
	opened[t] = n
	return n
end

local function close(o: Open)
	unhide(o)
	for _, u in o.units do
		drop(u)
		local k = table.find(queue, u)
		if k then
			table.remove(queue, k)
		end
	end
	opened[o.t] = nil
end

-- How far the eye is from a storey's box.
local function storeyDist(f: any, eye: Vector3): number
	local p = frameOf(f):PointToObjectSpace(eye)
	local dx = math.max(0, math.abs(p.X) - f.W / 2)
	local dy = math.max(0, math.abs(p.Y - 6) - 7)
	local dz = math.max(0, math.abs(p.Z) - f.D / 2)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function towerDist(t: any, eye: Vector3): number
	local s = topSeg(t)
	local cf = CFrame.new(s[3], (s[1] + s[2]) / 2, s[4]) * CFrame.Angles(0, t.tower.yaw, 0)
	local p = cf:PointToObjectSpace(eye)
	local dx = math.max(0, math.abs(p.X) - s[5] / 2)
	local dy = math.max(0, math.abs(p.Y) - (s[2] - s[1]) / 2)
	local dz = math.max(0, math.abs(p.Z) - s[6] / 2)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Works out what each open tower wants built.
local function plan(o: Open, eye: Vector3, low: boolean)
	for _, u in o.units do
		u.want = false
	end
	local t = o.t
	want(o, "body", "shell", 0, function()
		return body(o)
	end)
	local fulls = {}
	for _, f in t.homes do
		local d = storeyDist(f, eye)
		local mine = here ~= nil and here.key == t.key and here.label == f.label
		table.insert(fulls, { f = f, d = if mine then -1 else d })
	end
	table.sort(fulls, function(a, b)
		return a.d < b.d
	end)
	local sharp = if low then SHARP_LOW else SHARP
	for i, e in fulls do
		local f = e.f
		local lite = i > sharp
		-- (The other look stays up until this one's built, so the storey never shows a gap.)
		local mine = o.units["shell:" .. f.label .. (if lite then ":L" else ":S")]
		local other = o.units["shell:" .. f.label .. (if lite then ":S" else ":L")]
		if other and other.model and not (mine and mine.model) then
			other.want = true
		end
		want(o, "shell:" .. f.label .. (if lite then ":L" else ":S"), "shell", math.max(0, e.d), function()
			return shell(o, f, lite)
		end)
	end
	local full: { [any]: boolean } = {}
	local lim, most = if low then FULL_LOW else FULL, if low then FULLS_LOW else FULLS
	for i, e in fulls do
		if e.d < 0 or (i <= most and e.d < lim) then
			full[e.f] = true
		end
	end
	local occ = {}
	for _, f in t.homes do
		if full[f] then
			want(o, "full:" .. f.label, "full", 0, function()
				return storeyFull(o, f)
			end)
		else
			want(o, "dim:" .. f.label, "dim", storeyDist(f, eye), function()
				return storeyDim(o, f)
			end)
			local st = HomeTowers.storey(f)
			for _, flat in st.flats do
				if residents[flat.id] then
					table.insert(occ, { f = f, flat = flat, d = storeyDist(f, eye) })
				end
			end
		end
	end
	table.sort(occ, function(a, b)
		return a.d < b.d
	end)
	local reach, many = if low then OCC_REACH_LOW else OCC_REACH, if low then OCCS_LOW else OCCS
	for i, e in occ do
		if i > many or e.d > reach then
			break
		end
		want(o, "home:" .. e.flat.id, "home", e.d, function()
			return flatLit(o, e.f, e.flat)
		end)
	end
	for key, u in o.units do
		if not u.want then
			drop(u)
			local k = table.find(queue, u)
			if k then
				table.remove(queue, k)
			end
			o.units[key] = nil
		end
	end
end

-- Builds one unit now.
local function buildNow(u: Unit)
	if u.model then
		return
	end
	local ok, m = pcall(u.build)
	if ok and m then
		m.Parent = folder
		u.model = m
	else
		warn("HomeView:", m)
		u.model = newModel("Failed")
	end
end

-- The shell's done: hide the tower's own block (never before, so it never shows a gap).
local function settle(o: Open)
	if o.ready then
		return
	end
	for key, u in o.units do
		if u.kind == "shell" and not u.model then
			return
		end
		local _ = key
	end
	o.ready = true
	hide(o)
end

-- A flat changed (someone moved in or out, moved furniture, set their door): rebuild what shows it.
local function refresh(flatId: string)
	for _, fn in listeners do
		task.spawn(fn, flatId)
	end
	local key = tonumber(string.match(flatId, "^(%-?%d+):") or "")
	local label = string.match(flatId, "^%-?%d+:([^:]+):")
	local t = key and byKey[key]
	local o = t and opened[t]
	if not o or not label then
		return
	end
	for k, u in o.units do
		if k == "full:" .. label or k == "home:" .. flatId or k == "dim:" .. label then
			drop(u)
			if not table.find(queue, u) then
				table.insert(queue, 1, u)
			end
		end
	end
end
HomeView.refresh = refresh

-- ---- For client/Lifts and the HOMES menu ---------------------------------------------------------

-- Riding the lift to a home storey: the tower opens and that storey's built at once (before you
-- step out onto it).
function HomeView.arrive(key: number, label: string)
	local t = byKey[key]
	if not t then
		return
	end
	here = { key = key, label = label }
	local o = open(t)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	for _, f in t.homes do
		if f.label == label then
			eye = frameOf(f).Position + Vector3.new(0, 6, 0)
		end
	end
	plan(o, eye, Detail.low())
	for _, key2 in { "shell:" .. label .. ":S", "shell:" .. label .. ":L", "full:" .. label, "body" } do
		local u = o.units[key2]
		if u then
			buildNow(u)
			local k = table.find(queue, u)
			if k then
				table.remove(queue, k)
			end
		end
	end
end

-- Left the home storey (client/Lifts).
function HomeView.left()
	here = nil
end

-- Whether you may ride to a home storey: a penthouse someone lives in is theirs.
function HomeView.mayRide(key: number, label: string): (boolean, string?)
	local t = byKey[key]
	if not t then
		return true, nil
	end
	for _, f in t.homes do
		if Homes.TOP[f.homes] and (f.label == label or label == "R") then
			-- (The roof terrace and its hot tub go with the penthouse.)
			local r = residents[`{key}:{f.label}:P`]
			if r and not mayEnter(r) then
				return false, if label == "R" then `🔒 The roof is {r.name}'s penthouse terrace` else `🔒 {r.name}'s penthouse is private`
			end
		end
	end
	return true, nil
end

-- Where your home is: its tower key, storey label and a spot inside your flat (floor frame a, b).
function HomeView.where(id: string?): (number?, string?, Vector2?, Vector2?)
	local flatId = id or HomeView.mine()
	if not flatId then
		return nil, nil, nil, nil
	end
	local t, f, flat = HomeTowers.find(towers, flatId)
	if not t or not flat then
		return nil, nil, nil, nil
	end
	-- (Just inside the front door, clear of the kitchen run.)
	local shape = HomeTowers.SHAPES[flat.tier]
	local x, z = 0, flat.d - 6
	if shape and shape.door then
		x, z = (shape.door[1] + shape.door[2]) / 2, flat.d - 3
	end
	if Homes.TOP[flat.tier] then
		x, z = 0, 10
	end
	local a, b = HomeTowers.toFloor(flat, x, z)
	-- (Facing into the flat, toward its glass.)
	local la, lb = HomeTowers.toFloor(flat, x, z - 4)
	return t.key, f.label, Vector2.new(a, b), Vector2.new(la - a, lb - b)
end

-- Outside a tower flat's front door in its hallway, facing the door (a visitor who has to knock;
-- not the top floors, whose lift opens into the home).
function HomeView.doorstep(id: string): (number?, string?, Vector2?, Vector2?)
	local t, f, flat = HomeTowers.find(towers, id)
	if not t or not flat or Homes.TOP[flat.tier] then
		return nil, nil, nil, nil
	end
	local shape = HomeTowers.SHAPES[flat.tier]
	local x = if shape and shape.door then (shape.door[1] + shape.door[2]) / 2 else 0
	-- (The corridor runs past the door wall, d + 1 out: a few studs into it.)
	local a, b = HomeTowers.toFloor(flat, x, flat.d + 4)
	local la, lb = HomeTowers.toFloor(flat, x, flat.d)
	return t.key, f.label, Vector2.new(a, b), Vector2.new(la - a, lb - b)
end

-- Whether a player is your Roblox friend (asked once, then remembered; yields the first time).
local known: { [number]: boolean } = {} -- (answered; friends[] holds false while still asking)
function HomeView.friendOf(userId: number): boolean
	if known[userId] ~= nil then
		return known[userId]
	end
	local ok, yes = pcall(me.IsFriendsWith, me, userId)
	known[userId] = ok and yes == true
	friends[userId] = known[userId]
	return known[userId]
end

-- Every home tower (shared/HomeTowers.list), and one by its key.
function HomeView.towers(): { any }
	return towers
end
function HomeView.tower(key: number): any
	return byKey[key]
end

-- A tower flat id's tier ("apartment", "loft", ...), nil if there's no such flat here.
function HomeView.tierOf(id: string): string?
	local _, f = HomeTowers.find(towers, id)
	return f and f.homes or nil
end

-- The flat (and its storey) of an id.
function HomeView.flat(id: string): (any, any)
	local e = HomeStreet.find(id)
	if e then
		return e.f, e.flat
	end
	local _, f, flat = HomeTowers.find(towers, id)
	return f, flat
end

-- ---- Start --------------------------------------------------------------------------------------

function HomeView.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		make = (require(script.Parent:WaitForChild("Interiors")) :: any).make
		towers = HomeTowers.list(Metro, Downtown, Landscape)
		for _, t in towers do
			byKey[t.key] = t
		end
		local f = Instance.new("Folder")
		f.Name = "HomeView"
		f.Parent = workspace
		folder = f

		-- Who lives where.
		local live = ReplicatedStorage:WaitForChild("HomesLive", math.huge)
		local function watch(v: Instance)
			local function update()
				for id, r in residents do
					if r.userId == tonumber(v.Name) then
						residents[id] = nil
						refresh(id)
					end
				end
				if v.Parent then
					local r = readLive(v)
					if r then
						residents[r.flat] = r
						refresh(r.flat)
					end
				end
			end
			v.Changed:Connect(update)
			v.AttributeChanged:Connect(update)
			v.AncestryChanged:Connect(update)
			update()
		end
		live.ChildAdded:Connect(watch)
		for _, v in live:GetChildren() do
			watch(v)
		end

		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait <= 0 then
				wait = EVERY
				local cam = workspace.CurrentCamera
				if not cam then
					return
				end
				local eye = focusAt or cam.CFrame.Position
				local low = Detail.low()
				local nowNight = clock.nightAmount(clock.dayPhase(ClockShift.now())) > 0.5
				if nowNight ~= night then
					night = nowNight
					for _, o in opened do
						for _, u in o.units do
							if u.kind == "dim" and u.model then
								lightUp(u.model)
							end
						end
					end
				end
				-- Towers in reach open (nearest first, a few at once); those out of it close.
				local near = {}
				for _, t in towers do
					local d = towerDist(t, eye)
					local o = opened[t]
					if d < (if o then (if low then OUT_LOW else OUT) else (if low then REACH_LOW else REACH)) or (here and here.key == t.key) then
						table.insert(near, { t = t, d = if here and here.key == t.key then -1 else d })
					end
				end
				table.sort(near, function(a, b)
					return a.d < b.d
				end)
				local keep: { [any]: boolean } = {}
				for i, e in near do
					if i <= (if low then OPEN_LOW else OPEN) then
						keep[e.t] = true
					end
				end
				for t, o in opened do
					if not keep[t] then
						close(o)
					end
				end
				for t in keep do
					local o = open(t)
					plan(o, eye, low)
					if o.ready then
						-- (A block that streamed in after it opened.)
						hide(o)
					end
				end
				table.sort(queue, function(a, b)
					if (a.kind == "shell") ~= (b.kind == "shell") then
						return a.kind == "shell"
					end
					return a.dist < b.dist
				end)
				-- Doors follow who may go in (friends found, doors set).
				for t, o in opened do
					for key, u in o.units do
						if u.kind == "full" and u.model then
							local label = string.sub(key, 6)
							for _, f in t.homes do
								if f.label == label then
									doors(u.model, f, nil)
								end
							end
						end
					end
				end
			end
			local start = os.clock()
			while #queue > 0 and os.clock() - start < BUDGET do
				local u = table.remove(queue, 1) :: Unit
				if u.want then
					buildNow(u)
				end
			end
			for _, o in opened do
				settle(o)
			end
		end)
	end)
end

return HomeView

--!strict
-- Going home and furnishing it (shared/Homes, server/Homes).
--
-- GO HOME (HOMES menu, the map's HOME button): the lift takes you straight to your flat (client/
-- Lifts.ride, client/HomeView builds the storey).
--
-- FURNISH: the camera lifts out over your flat with the storeys above it hidden, like a doll's
-- house. Pick a category and a piece along the bottom (its real 3D look, its price, how many you
-- have spare); a piece you don't have yet is bought first. It follows the mouse (or your finger)
-- on the floor, green where it fits, red where it doesn't; click or PLACE to put it down. Click a
-- piece in the flat to pick it: MOVE, TURN, PAINT, STORE (back to storage) or SELL (half back).
-- DONE puts the camera back.
--
-- A crew's headquarters is decorated with the same screen (client/CrewDecor): what differs between the
-- two is the Source below.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local HomeFurniture = require(Shared:WaitForChild("HomeFurniture")) :: any
local HomeWalls = require(Shared:WaitForChild("HomeWalls")) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local Ui = require(script.Parent.Ui)
local HomeView = require(script.Parent.HomeView)
local HomePics = require(script.Parent.HomePics)
local Detail = require(script.Parent.Detail)

local HomeFurnish = {}

local me = Players.LocalPlayer

-- (While furnishing the HUD is put away: its own line under the title says it.)
local say: ((string) -> ())? = nil
local function toast(text: string)
	if say then
		say(text)
		return
	end
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if Hud.toast then
		Hud.toast(text)
	end
end

local function ask(op: string, a: any?, b: any?): (any, string?)
	local Panel = require(script.Parent:WaitForChild("Panels"):WaitForChild("Homes")) :: any
	return Panel.ask(op, a, b)
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return s
end

local function root(): BasePart?
	local c = me.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Your flat: its storey, the flat, its frame (floor frame) and whether you're standing in it.
local function mine(): (any, any, CFrame?, boolean)
	local id = HomeView.mine()
	if not id then
		return nil, nil, nil, false
	end
	local f, flat = HomeView.flat(id)
	if not f or not flat then
		return nil, nil, nil, false
	end
	local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
	local r = root()
	local inside = false
	if r then
		local p = frame:PointToObjectSpace(r.Position)
		local x, z = HomeTowers.toFlat(flat, p.X, p.Z)
		inside = math.abs(x) <= flat.w / 2 + 1 and z >= -8 and z <= flat.d + 1 and p.Y > -3 and p.Y < 14
	end
	return f, flat, frame, inside
end

-- Rides the lift to your flat. False (and says why) when you've no home here.
-- Out of the car first (the lift's for people, and the stairs up over a shop).
local function onFoot()
	local c = me.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		ask("leaveCar")
		for _ = 1, 20 do
			if not hum.SeatPart then
				break
			end
			task.wait(0.1)
		end
	end
end

local function walking()
	-- From the view over your town: on foot now, with the walking camera (as Warp's hub trip).
	local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
	if not TownCamera.isWalking() then
		TownCamera.setWalking(true, true)
	end
end

-- Into a flat over a shop (client/HomeStreetView), straight up the stairs.
local function intoStreet(street: any): boolean
	local HomeStreetView = require(script.Parent:WaitForChild("HomeStreetView")) :: any
	-- (Its building may still be streaming in round the flat.)
	local x, y, z = HomeStreet.inside(street)
	pcall(function()
		me:RequestStreamAroundAsync(Vector3.new(x, y, z), 5)
	end)
	if HomeStreetView.enter(street) then
		walking()
		return true
	end
	-- (From far off, as your town: the city only draws the shop's building round the camera,
	-- so first to the shop's door, on foot with the walking camera, then up once it's there.)
	HomeStreetView.leave(street)
	walking()
	for _ = 1, 60 do
		task.wait(0.25)
		if HomeStreetView.enter(street) then
			return true
		end
	end
	return false
end

function HomeFurnish.goHome(): boolean
	-- Over a shop: straight up into it (client/HomeStreetView).
	local street = HomeStreet.find(HomeView.mine())
	if street then
		onFoot()
		if not intoStreet(street) then
			toast("🏠 Your home isn't open yet. Try again in a moment")
			return false
		end
		return true
	end
	local key, label, at, look = HomeView.where()
	if not key then
		toast("🏠 Rent a home at any HOMES desk in a city tower's lobby")
		return false
	end
	onFoot()
	local Lifts = require(script.Parent:WaitForChild("Lifts")) :: any
	if not Lifts.ride(key, label, at, look) then
		toast("🏠 Your home isn't open yet. Try again in a moment")
		return false
	end
	walking()
	return true
end

-- To a friend's home (the HOMES menu's VISIT tab): in through the door if it's open to you, else
-- to their door to knock (a tower flat's hallway, client/HomeView's KNOCK prompt). Where there's no
-- hallway (a penthouse's lift opens into it, a flat over a shop is up its own stairs) you knock
-- from here: they can LET IN from wherever they are, then VISIT again walks in.
local waiting: { userId: number, at: number }? = nil -- (knocked from VISIT: in when let in)
local hooked = false
function HomeFurnish.visit(r: any): boolean
	if not hooked then
		hooked = true
		-- Let in (server/Homes op "letIn"): straight there, as long as it's who you knocked for.
		me:GetAttributeChangedSignal("LetIn"):Connect(function()
			local w = waiting
			local id = tonumber(string.match(tostring(me:GetAttribute("LetIn") or ""), "^(%d+)|"))
			if not w or id ~= w.userId or os.clock() - w.at > Homes.KNOCK_WAIT then
				return
			end
			waiting = nil
			task.wait(0.5) -- (the Guests list reaches HomesLive)
			for _, res in HomeView.residents() do
				if res.userId == id then
					HomeFurnish.visit(res)
					return
				end
			end
		end)
	end
	if not r or not r.flat then
		return false
	end
	local name = if r.name ~= "" then r.name else "Their"
	local may = HomeView.mayEnter(r)
	local street = HomeStreet.find(r.flat)
	local function knock(where: string)
		local ok, why = ask("knock", r.flat)
		if ok then
			waiting = { userId = r.userId, at = os.clock() }
			toast(`🚪 You knocked on {name}'s {where}: wait for them to let you in`)
		else
			toast(why or "Try again")
		end
	end
	if not may then
		-- (They hear it wherever they are: client/Popups/Knock.)
		knock(if Homes.TOP[HomeView.tierOf(r.flat) or ""] then "penthouse" else "door")
		if street or Homes.TOP[HomeView.tierOf(r.flat) or ""] then
			return false
		end
	end
	if street then
		onFoot()
		if not intoStreet(street) then
			toast(`🏠 {name}'s home isn't open yet. Try again in a moment`)
			return false
		end
		return true
	end
	local key, label, at, look
	if may then
		key, label, at, look = HomeView.where(r.flat)
	else
		key, label, at, look = HomeView.doorstep(r.flat)
	end
	if not key then
		toast(`🏠 {name}'s home isn't open yet. Try again in a moment`)
		return false
	end
	onFoot()
	local Lifts = require(script.Parent:WaitForChild("Lifts")) :: any
	if not Lifts.ride(key, label, at, look) then
		toast(`🏠 {name}'s home isn't open yet. Try again in a moment`)
		return false
	end
	walking()
	return true
end

-- ---- Furnish mode -------------------------------------------------------------------------------

-- Where it's being furnished, and with what: your home here, a crew's headquarters in client/CrewDecor.
export type Source = {
	title: string,
	first: string, -- "pick something first"
	outside: string, -- "come in first"
	ask: (op: string, a: any?, b: any?) -> (any, string?),
	-- The storey, the flat in it, its frame and whether you're standing in it (as mine() above).
	mine: () -> (any, any, CFrame?, boolean),
	plan: (f: any, flat: any) -> any,
	item: (id: any) -> any,
	items: { any },
	cats: { any },
	needs: (id: string) -> string?, -- why a piece can't go in here (nil: it can)
	lock: (it: any) -> string, -- ... short, for its card
	draw: (k: any, it: any, c: string?) -> (),
	picture: (parent: GuiObject, id: string) -> (),
	parts: (index: number) -> { BasePart }, -- a piece of furniture's parts
	index: (part: BasePart) -> number?, -- ... and which one a part belongs to
	folder: () -> Instance?, -- what a click can land on
	hide: (f: any, flat: any, frame: CFrame, one: (BasePart) -> ()) -> (), -- puts what's over the room away
	focus: (at: Vector3?) -> (),
	prompts: (on: boolean) -> (),
	purse: () -> string,
	buyFirst: (it: any) -> boolean, -- bought as you pick it (else as you put it down)
	sell: (index: number, id: string) -> (any, string?),
	rooms: boolean, -- has ROOM's walls and floors
	floors: (() -> { { id: number, name: string } })?,
	floor: ((id: number?) -> number)?,
	stopped: (() -> ())?,
}
local src: Source
local HOME: Source

local active = false
local gui: ScreenGui? = nil
local view: any = nil -- the server's homes view (layout, spare, items)
local cat = "seats"
local placing: { id: string, r: number, x: number, z: number, index: number?, c: number }? = nil
local ghost: Model? = nil
local hiddenAbove: { [BasePart]: number } = {}
local hiddenSkins: { [Decal]: number } = {} -- (the window textures on the parts hidden over the flat)
local hiddenSigns: { [BillboardGui]: boolean } = {} -- (the buy rings' floating signs)
local hiddenItem: { [BasePart]: number } = {}
local selected: number? = nil
local conns: { RBXScriptConnection } = {}
local camWas: { any }? = nil
local redraw: () -> () = function() end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	for p, t in hiddenItem do
		if p.Parent then
			p.LocalTransparencyModifier = t
		end
	end
	table.clear(hiddenItem)
end

local boxes: { SelectionBox } = {}
-- A gold outline round the piece you picked.
local function outline(index: number?)
	for _, b in boxes do
		b:Destroy()
	end
	table.clear(boxes)
	if not index then
		return
	end
	for _, part in src.parts(index) do
		local b = Instance.new("SelectionBox")
		b.Adornee = part
		b.LineThickness = 0.06
		b.Color3 = Color3.fromHex("#ffc400")
		b.SurfaceTransparency = 1
		b.Parent = part
		table.insert(boxes, b)
	end
end

local function itemParts(index: number): { BasePart }
	local id = HomeView.mine()
	local out = {}
	local folder = workspace:FindFirstChild("HomeView")
	if not folder or not id then
		return out
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Item") == index and d:GetAttribute("Flat") == id then
			table.insert(out, d)
		end
	end
	return out
end

-- The flat's plan, with its walls to hang things on (worked out once a flat).
local walls: { flat: any, plan: any }? = nil
local function planOf(f: any, flat: any): any
	return src.plan(f, flat)
end
local function homePlan(f: any, flat: any): any
	if not walls or walls.flat ~= flat then
		local st = if flat.street then { f = f } else HomeTowers.storey(f)
		walls = { flat = flat, plan = HomeWalls.on(HomeTowers.plan(flat, if flat.street then nil else st), flat, st) }
	end
	return (walls :: any).plan
end
-- What stands there besides the piece being moved.
local function others(p: any): { any }
	local list = table.clone((view and view.layout) or {})
	if p.index then
		table.remove(list, p.index)
	end
	return list
end
-- A picture goes to the nearest bare stretch of wall by itself, facing into the room.
local function snap(f: any, flat: any, p: any)
	local it = src.item(p.id)
	if it and it.wall then
		local x, z, r = planOf(f, flat).nearest(others(p), it, p.x, p.z)
		if x then
			p.x, p.z, p.r = x, z, r
		end
	end
end

-- The piece being placed (or moved), drawn as a see-through ghost at (x, z) turned r.
local function drawGhost(f: any, flat: any, frame: CFrame)
	local p = placing
	if not p then
		return
	end
	if ghost then
		ghost:Destroy()
	end
	local it = src.item(p.id)
	if not it then
		return
	end
	local list = {}
	local plan = planOf(f, flat)
	local px, pz = p.x, p.z
	if it.wall then
		local off = plan.hang(others(p), it, px, pz, p.r) or 0
		local nx, nz = HomeWalls.facing(p.r)
		px, pz = px + nx * off, pz + nz * off
	end
	local oa, ob = HomeTowers.toFloor(flat, px, pz)
	local k = HomeRooms.kit(list, oa, ob, flat.yaw + p.r * math.pi / 2, 1)
	src.draw(k, it, if it.tint then Homes.PAINT[p.c] else nil)
	local make = (require(script.Parent:WaitForChild("Interiors")) :: any).make
	local m = Instance.new("Model")
	m.Name = "FurnishGhost"
	for _, piece in list do
		local part = make(piece, frame)
		part.CanCollide = false
		part.CanQuery = false
		-- (Solid: a Highlight isn't drawn on see-through parts; its fill does the see-through.)
		part.Parent = m
	end
	local fits = Homes.fits(plan, (view and view.layout) or {}, it, p.x, p.z, p.r, p.index)
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromHex(if fits then "#69f0ae" else "#ff5252")
	h.FillTransparency = 0.55
	h.OutlineColor = Color3.fromHex(if fits then "#00c853" else "#d50000")
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- (seen through whatever stands in front)
	h.Parent = m
	m.Parent = workspace
	ghost = m
end

-- Hides everything over your flat (the storeys above, their balconies) while you furnish it.
local function hideAbove(f: any, flat: any, frame: CFrame)
	local a, b = HomeTowers.toFloor(flat, 0, flat.d / 2 - 4)
	local centre = frame * CFrame.new(a, 11.5 + 300, b) * CFrame.Angles(0, flat.yaw, 0)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { me.Character :: any }
	for _, part in workspace:GetPartBoundsInBox(centre, Vector3.new(flat.w + 30, 600, flat.d + 40), params) do
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Position.Y - part.Size.Y / 2 > f.y + 11 and not hiddenAbove[part] then
			hiddenAbove[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
			-- (A building's window pictures stay drawn on a hidden part, and its 3D and lit windows
			-- too, client/Facades: off with them, or the storeys over a flat over a shop still hang
			-- over the room as dark walls and lit windows.)
			for _, d in part:GetChildren() do
				if d:IsA("Decal") and not hiddenSkins[d] then
					hiddenSkins[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				end
			end
			if part:GetAttribute("FacadeSeed") ~= nil then
				part:SetAttribute("FurnishHidden", true)
			end
		end
	end
	-- (And the buy rings and their signs, as YOUR HOME over this very flat's window.)
	local rings = workspace:FindFirstChild("HomeRings")
	if rings then
		for _, g in rings:GetDescendants() do
			if g:IsA("BillboardGui") and g.Enabled and not hiddenSigns[g] then
				hiddenSigns[g] = true
				g.Enabled = false
			elseif g:IsA("BasePart") and not hiddenAbove[g] then
				-- (Their glowing hoops and pads too: the one at the flat's window lit the room's front.)
				hiddenAbove[g] = g.LocalTransparencyModifier
				g.LocalTransparencyModifier = 1
			end
		end
	end
	-- (And the flat's own ceiling.)
	local folder = workspace:FindFirstChild("HomeView")
	if folder then
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") and not hiddenAbove[d] then
				-- (The flat's own ceiling, and every piece of the storeys over it: their floors, lights,
				-- balconies and window frames, which a box query doesn't find.)
				local p = frame:PointToObjectSpace(d.Position)
				local ceiling = d.Name == "FlatCeiling" or d.Name == "Ceiling" or d.Name == "CorridorCeiling" or d.Name == "HallCeiling"
				-- (A flat over a shop has no storey box: its own size, shared/HomeStreet.)
				local here = math.abs(p.X) < (f.W or flat.w) / 2 + 15 and math.abs(p.Z) < (f.D or flat.d) / 2 + 15
				-- (Ceiling lights and mouldings too: they'd float over the room.)
				if here and ((ceiling and math.abs(p.Y - 11.7) < 1) or p.Y - d.Size.Y / 2 > 10.9) then
					hiddenAbove[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				end
			end
		end
	end
end

local function showAbove()
	for p, t in hiddenAbove do
		if p.Parent then
			p.LocalTransparencyModifier = t
			p:SetAttribute("FurnishHidden", nil)
		end
	end
	table.clear(hiddenAbove)
	for d, t in hiddenSkins do
		if d.Parent then
			d.LocalTransparencyModifier = t
		end
	end
	table.clear(hiddenSkins)
	for g in hiddenSigns do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenSigns)
end

-- The floor point under the mouse / a touch, in the flat's frame (x, z), snapped to half studs.
local function pointAt(screen: Vector2, frame: CFrame, flat: any): (number?, number?)
	local cam = workspace.CurrentCamera
	if not cam then
		return nil, nil
	end
	local ray = cam:ScreenPointToRay(screen.X, screen.Y)
	local o = frame:PointToObjectSpace(ray.Origin)
	local d = frame:VectorToObjectSpace(ray.Direction)
	if math.abs(d.Y) < 1e-4 then
		return nil, nil
	end
	local t = (0.1 - o.Y) / d.Y
	if t <= 0 then
		return nil, nil
	end
	local hit = o + d * t
	local x, z = HomeTowers.toFlat(flat, hit.X, hit.Z)
	return math.floor(x * 2 + 0.5) / 2, math.floor(z * 2 + 0.5) / 2
end

-- The "Furnish" prompt in your flat (client/HomeView) is hidden while you furnish.
local function prompts(on: boolean)
	local folder = workspace:FindFirstChild("HomeView")
	if not folder then
		return
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Parent and d.Parent.Name == "FurnishSpot" then
			d.Enabled = on
		end
	end
end

local function stop()
	if not active then
		return
	end
	active = false
	src.prompts(true)
	outline(nil)
	pcall(src.focus, nil)
	clearGhost()
	placing = nil
	selected = nil
	showAbove()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	if gui then
		gui:Destroy()
		gui = nil
	end
	local cam = workspace.CurrentCamera
	if cam and camWas then
		cam.CameraType = camWas[1]
		cam.FieldOfView = camWas[2]
	end
	camWas = nil
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	say = nil
	local hudGui = me:FindFirstChild("PlayerGui") and (me :: any).PlayerGui:FindFirstChild("Cartopia")
	if hudGui then
		hudGui.Enabled = true
	end
	local _ = Hud
	if src.stopped then
		src.stopped()
	end
end

local function apply(res: any, why: string?): boolean
	if res then
		view = if res.view then res.view else res
		redraw()
		return true
	end
	if why then
		toast(why)
	end
	return false
end

-- Starts furnishing (you must be in your flat).
-- (A locked piece's card names the home it needs, short enough for the card.)
local LOCK_NAME = { villa = "SKY VILLA", crown = "CROWN SUITE" }

HOME = {
	title = "FURNISH",
	first = "Click a piece in your home first",
	outside = "🏠 Step inside your home first",
	ask = ask,
	mine = mine,
	plan = homePlan,
	item = Homes.item,
	items = Homes.ITEMS,
	cats = Homes.CATS,
	needs = function(id: string): string?
		return Homes.itemNeeds(id, view and view.tier)
	end,
	lock = function(it: any): string
		return LOCK_NAME[it.home :: string] or string.upper(it.home :: string)
	end,
	draw = HomeFurniture.draw,
	picture = function(parent: GuiObject, id: string)
		HomePics.item(parent, id, nil)
	end,
	parts = itemParts,
	index = function(part: BasePart): number?
		local k = part:GetAttribute("Item")
		return if type(k) == "number" and part:GetAttribute("Flat") == HomeView.mine() then k else nil
	end,
	folder = function(): Instance?
		return workspace:FindFirstChild("HomeView")
	end,
	hide = function(f: any, flat: any, frame: CFrame)
		hideAbove(f, flat, frame)
	end,
	focus = HomeView.focus,
	prompts = prompts,
	purse = function(): string
		local s = store.useGame.getState()
		return `💰 {commas(s.coins or 0)}   💎 {commas(s.bucks or 0)}`
	end,
	buyFirst = function(): boolean
		return true
	end,
	sell = function(k: number, id: string): (any, string?)
		local res, why = ask("store", k)
		if not res then
			return nil, why
		end
		view = if res.view then res.view else res
		return ask("sell", id)
	end,
	rooms = true,
	floors = nil,
	floor = nil,
	stopped = nil,
}
src = HOME

local function begin(from: Source)
	if active then
		return
	end
	src = from
	local f, flat, frame, inside = src.mine()
	if not f or not frame then
		return
	end
	if not inside then
		toast(src.outside)
		return
	end
	src.prompts(false)
	active = true
	local known = false
	for _, c in src.cats do
		known = known or c.id == cat
	end
	if not known or src.floors then
		cat = src.cats[1].id
	end
	local res = src.ask("state")
	view = res or { layout = {}, spare = {}, items = {} }
	-- ---- The camera ------------------------------------------------------------------------------
	-- Over the flat, outside its glass, looking down in at about 50 degrees. It starts on where
	-- your furniture is (the whole flat in a small home), and pans (drag the floor, WASD / arrows)
	-- and zooms (wheel, pinch, + and -) round a big one.
	local cam = workspace.CurrentCamera
	camWas = { cam.CameraType, cam.FieldOfView }
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	local span = math.max(flat.w, flat.d)
	local cx, cz = 0, flat.d * 0.5
	local lay0 = (view and view.layout) or {}
	if span > 60 and #lay0 > 0 then
		local sx, sz = 0, 0
		for _, p in lay0 do
			sx += p.x
			sz += p.z
		end
		cx, cz = sx / #lay0, sz / #lay0
	end
	local far = span * 1.05 + 10
	local dist = math.min(far, if span > 60 then 58 else 78)
	local function away()
		local function one(part: BasePart)
			if not hiddenAbove[part] then
				hiddenAbove[part] = part.LocalTransparencyModifier
				part.LocalTransparencyModifier = 1
			end
		end
		src.hide(f, flat, frame :: CFrame, one)
	end
	local near = 26
	local DIR = Vector3.new(0, 0.76, -0.65).Unit -- (in the flat's frame: up, and back out past the glass)
	local function eyeLook(): (Vector3, Vector3)
		local la, lb = HomeTowers.toFloor(flat, cx, cz)
		local look = frame * Vector3.new(la, 0, lb)
		local da, db = HomeTowers.toFloor(flat, DIR.X, DIR.Z)
		local oa, ob = HomeTowers.toFloor(flat, 0, 0)
		local dir = frame:VectorToWorldSpace(Vector3.new(da - oa, 0, db - ob).Unit * math.sqrt(DIR.X ^ 2 + DIR.Z ^ 2) + Vector3.new(0, DIR.Y, 0))
		return look + dir * dist, look
	end
	local function pan(dx: number, dz: number)
		cx = math.clamp(cx + dx, -flat.w / 2, flat.w / 2)
		cz = math.clamp(cz + dz, 0, flat.d)
	end
	local function zoom(k: number)
		dist = math.clamp(dist * k, near, far)
	end
	local e0, l0 = eyeLook()
	cam.CFrame = CFrame.lookAt(e0, l0)
	-- (Built as if you were standing in it, wherever the camera is.)
	local fa, fb = HomeTowers.toFloor(flat, 0, flat.d / 2)
	src.focus(frame * Vector3.new(fa, 6, fb))
	away()
	-- (Storeys rebuilt over it later are hidden too.)
	task.spawn(function()
		while active do
			task.wait(0.5)
			if active then
				away()
			end
		end
	end)
	-- Respawning ends it (the camera and HUD come back).
	table.insert(conns, me.CharacterRemoving:Connect(function()
		task.defer(stop)
	end))
	-- Keep the camera there (other camera scripts let go of a Scriptable camera); keys pan it.
	local held: { [Enum.KeyCode]: boolean } = {}
	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local kx = (if held[Enum.KeyCode.D] or held[Enum.KeyCode.Right] then 1 else 0) - (if held[Enum.KeyCode.A] or held[Enum.KeyCode.Left] then 1 else 0)
		local kz = (if held[Enum.KeyCode.W] or held[Enum.KeyCode.Up] then 1 else 0) - (if held[Enum.KeyCode.S] or held[Enum.KeyCode.Down] then 1 else 0)
		if kx ~= 0 or kz ~= 0 then
			pan(kx * dist * 0.9 * dt, kz * dist * 0.9 * dt)
		end
		local e, l = eyeLook()
		cam.CFrame = CFrame.lookAt(e, l)
	end))

	-- ---- The screen ------------------------------------------------------------------------------
	local hudGui = (me :: any).PlayerGui:FindFirstChild("Cartopia")
	if hudGui then
		hudGui.Enabled = false
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "Furnish"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 20
	sg.Parent = (me :: any).PlayerGui
	gui = sg
	local phone = Detail.phone()
	-- Laid out for a 1100 x 560 screen inside one root that's scaled to fit (as the HUD's root):
	-- the top rows end at 336, the tabs and cards take the bottom 200, so nothing meets.
	local UW, UH = 1100, 560
	local rootFrame = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = sg })
	local scale = Ui.new("UIScale", { Scale = 1, Parent = rootFrame })
	local function fit()
		local vp = cam.ViewportSize
		local s = math.clamp(math.min(vp.Y / UH, vp.X / UW, 1), 0.5, 1)
		scale.Scale = s
		rootFrame.Size = UDim2.fromOffset(math.floor(vp.X / s + 0.5), math.floor(vp.Y / s + 0.5))
	end
	fit()
	table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit))
	local R = rootFrame
	-- (A headquarters' purse is longer, so its title keeps to the left.)
	local left = src.floors ~= nil
	Ui.text({ Name = "Title", Text = src.title, TextSize = if left then 40 else 44, Stroke = 3.5, Shadow = 4, TextXAlignment = if left then Enum.TextXAlignment.Left else nil, AnchorPoint = Vector2.new(if left then 0 else 0.5, 0), Position = if left then UDim2.fromOffset(18, 8) else UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(360, 52), Parent = R })
	local note = Ui.text({ Name = "Note", Text = "", TextSize = 22, Stroke = 2.5, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -224), Size = UDim2.fromOffset(620, 30), Visible = false, Parent = R })
	local noteN = 0
	say = function(text: string)
		noteN += 1
		local n = noteN
		note.Text = text
		note.Visible = true
		task.delay(3, function()
			if noteN == n then
				note.Visible = false
			end
		end)
	end
	-- Coins / gems, DONE under them; PLACE (touch) and the zoom keys down the right.
	local purse = Ui.new("Frame", { Name = "Purse", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 8), Size = UDim2.fromOffset(if left then 700 else 300, 44), Parent = R })
	local purseLabel = Ui.text({ Name = "Amount", Text = "", TextSize = 28, Stroke = 3, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromScale(1, 1), Parent = purse })
	Ui.button({ Name = "Done", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 60), Size = UDim2.fromOffset(176, 62), Parent = R }, "green", function()
		stop()
	end, { text = "DONE", textSize = 32, textStroke = 3 })
	local zoomRow = Ui.new("Frame", { Name = "Zoom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, if phone then 206 else 136), Size = UDim2.fromOffset(176, 60), Parent = R }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, z in { { "ZoomIn", "+", 0.8 }, { "ZoomOut", "−", 1.25 } } do
		Ui.button({ Name = z[1], LayoutOrder = i, Size = UDim2.fromOffset(60, 60), Parent = zoomRow }, "white", function()
			zoom(z[3])
		end, { radius = 16, drop = 3, text = z[2], textSize = 36, textColor = Ui.INK })
	end
	-- The floors of a headquarters, between the tools and DONE.
	if src.floors and src.floor then
		local floors, floor = src.floors(), src.floor
		local row2 = Ui.new("Frame", { Name = "Floors", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -208, 0, 70), Size = UDim2.fromOffset(444, 48), Parent = R })
		local function draw()
			row2:ClearAllChildren()
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row2 })
			for i, e in floors do
				local on = floor(nil) == e.id
				Ui.button({ Name = e.name, LayoutOrder = i, Size = UDim2.fromOffset(142, 44), Parent = row2 }, if on then "green" else "white", function()
					if floor(nil) == e.id then
						return
					end
					placing, selected = nil, nil
					clearGhost()
					outline(nil)
					showAbove()
					floor(e.id)
					f, flat, frame = src.mine()
					span = math.max(flat.w, flat.d)
					far = span * 1.05 + 10
					dist = math.min(dist, far)
					cx, cz = 0, flat.d * 0.5
					view = src.ask("state") or view
					away()
					draw()
					redraw()
				end, { radius = 14, drop = 3, text = e.name, textSize = 20, textColor = if on then nil else Ui.INK })
			end
		end
		if #floors > 1 then
			draw()
		end
	end
	-- The tools: a row across the top left.
	local TOOL, GAP = 80, 8
	local tools = Ui.new("Frame", { Name = "Tools", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 66), Size = UDim2.fromOffset(6 * TOOL + 5 * GAP, TOOL + 6), Parent = R }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- What's picked, under the tools.
	local pickedLabel = Ui.text({ Name = "Picked", Text = "", TextSize = 22, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 158), Size = UDim2.fromOffset(560, 28), Parent = R })
	-- The pop-up rows under the tools: PAINT's colours, ROOM's walls and floors.
	local function popup(name: string, w: number, h: number): Frame
		return Ui.new("Frame", { Name = name, Visible = false, BackgroundColor3 = Ui.WHITE, Position = UDim2.fromOffset(16, 190), Size = UDim2.fromOffset(w, h), Parent = R }, {
			Ui.corner(16),
			Ui.stroke(3, Ui.LINE),
		})
	end
	local SW = 44
	local paintRow = popup("Paint", 7 * (SW + 6) + 14, 2 * (SW + 6) + 14)
	Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(SW, SW), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = paintRow })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 10), Parent = paintRow })
	local roomRow = popup("Room", 15 * (40 + 6) + 120, 2 * 52 + 22)

	local function place()
		local p = placing
		if not p then
			return
		end
		local res2, why
		if p.index then
			res2, why = src.ask("move", p.index, { x = p.x, z = p.z, r = p.r })
		else
			res2, why = src.ask("place", p.id, { x = p.x, z = p.z, r = p.r, c = p.c })
		end
		if apply(res2, why) then
			placing = nil
			clearGhost()
			pickedLabel.Text = ""
		end
	end
	if phone then
		Ui.button({ Name = "Place", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 134), Size = UDim2.fromOffset(176, 62), Parent = R }, "garage", place, { text = "PLACE", textSize = 30, textStroke = 3 })
	end

	local function tool(order: number, name: string, icon: string, colours: string, fn: () -> ())
		local _, face = Ui.button({ Name = name, LayoutOrder = order, Size = UDim2.fromOffset(TOOL, TOOL), Parent = tools }, colours, fn, { radius = 18, drop = 4 })
		Ui.text({ Text = icon, TextSize = 34, Size = UDim2.new(1, 0, 1, -22), Parent = face })
		Ui.text({ Text = name, TextSize = 17, Stroke = 2, Position = UDim2.new(0, 0, 1, -27), Size = UDim2.new(1, 0, 0, 24), Parent = face })
	end
	local function popOnly(which: Frame?)
		paintRow.Visible = which == paintRow and not paintRow.Visible
		roomRow.Visible = which == roomRow and not roomRow.Visible
	end
	tool(1, "MOVE", "✋", "garage", function()
		popOnly(nil)
		local k = selected
		local lay = view and view.layout
		if not k or not lay or not lay[k] then
			toast(src.first)
			return
		end
		local p = lay[k]
		placing = { id = p.i, r = p.r, x = p.x, z = p.z, index = k, c = p.c }
		for _, part in src.parts(k) do
			hiddenItem[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
		drawGhost(f, flat, frame)
	end)
	tool(2, "TURN", "🔄", "edit", function()
		popOnly(nil)
		if placing then
			placing.r = (placing.r + 1) % 4
			snap(f, flat, placing)
			drawGhost(f, flat, frame)
			return
		end
		local k = selected
		local lay = view and view.layout
		if k and lay and lay[k] then
			local p = lay[k]
			local it = src.item(p.i)
			if it and it.wall then
				toast("Use MOVE to hang it on another wall")
				return
			end
			apply(src.ask("move", k, { x = p.x, z = p.z, r = (p.r + 1) % 4 }))
		else
			toast(src.first)
		end
	end)
	tool(3, "PAINT", "🎨", "friends", function()
		popOnly(paintRow)
	end)
	if src.rooms then
		tool(4, "ROOM", "🖌️", "crates", function()
			popOnly(roomRow)
		end)
	end
	tool(5, "STORE", "📦", "shop", function()
		popOnly(nil)
		local k = selected
		if not k then
			toast(src.first)
			return
		end
		selected = nil
		outline(nil)
		apply(src.ask("store", k))
	end)
	tool(6, "SELL", "💰", "red", function()
		popOnly(nil)
		local k = selected
		local lay = view and view.layout
		if not k or not lay or not lay[k] then
			toast(src.first)
			return
		end
		local id = lay[k].i
		local it = src.item(id)
		if it and it.earn then
			toast("That one's a keepsake: it can't be sold")
			return
		end
		selected = nil
		outline(nil)
		apply(src.sell(k, id))
	end)
	-- A flat swatch: a rounded button filled with one colour (no gloss over it).
	local function swatch(parent: Instance, name: string, order: number, size: number, hex: string, fn: () -> ()): TextButton
		local _, face = Ui.button({ Name = name, LayoutOrder = order, Size = UDim2.fromOffset(size, size), Parent = parent }, "white", fn, { radius = size / 2, drop = 2 })
		for _, g in face:GetChildren() do
			if g:IsA("UIGradient") then
				g:Destroy()
			end
		end
		face.BackgroundColor3 = Color3.fromHex(hex)
		return face
	end
	for i, hex in Homes.PAINT do
		swatch(paintRow, `Paint{i}`, i, SW, hex, function()
			paintRow.Visible = false
			if placing then
				placing.c = i
				drawGhost(f, flat, frame)
				return
			end
			local k = selected
			if not k then
				toast(src.first)
				return
			end
			apply(src.ask("paint", k, i))
		end)
	end
	-- ROOM: a row of wall paints and a row of floors; "As Built" first; finer ones locked till a
	-- dearer home (🔒, and tapping says which).
	local function roomLine(y: number, label: string, kind: string, list: { any })
		Ui.text({ Name = `{label}Label`, Text = label, TextSize = 20, Stroke = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(100, 46), TextColor3 = Ui.WHITE, Parent = roomRow })
		local line = Ui.new("Frame", { Name = `{label}Row`, BackgroundTransparency = 1, Position = UDim2.fromOffset(112, y + 3), Size = UDim2.fromOffset(#list * 46, 40), Parent = roomRow }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i, l in list do
			local hex = l.hex or (if kind == "w" then "#f1ebe1" else "#b8936a")
			local face = swatch(line, `{kind}{i}`, i, 40, hex, function()
				local needs = Homes.lookNeeds(l, view and view.tier)
				if needs then
					toast(`🔒 {needs}`)
					return
				end
				if apply(src.ask("look", kind, i)) then
					toast(`{if kind == "w" then "Walls" else "Floor"}: {l.name}`)
				end
			end)
			if i == 1 then
				Ui.text({ Text = "↺", TextSize = 24, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = face })
			end
			local needs = Homes.lookNeeds(l, view and view.tier)
			if needs then
				Ui.new("Frame", { Name = "Dim", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Parent = face }, { Ui.corner(20) })
				Ui.text({ Name = "Lock", Text = "🔒", TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = face })
			end
			local mine2 = view and view.look and view.look[kind] or 1
			if mine2 == i then
				local ring = face:FindFirstChildOfClass("UIStroke") or Ui.new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = face })
				ring.Color = Color3.fromHex("#ffc400")
				ring.Thickness = 4
			end
		end
	end
	local function drawRoom()
		for _, c in roomRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		roomLine(10, "WALLS", "w", Homes.WALLS)
		roomLine(62, "FLOOR", "f", Homes.FLOORS)
	end
	roomRow.BackgroundColor3 = Color3.fromHex("#2b3540")

	-- The bottom: category tabs (the row's width shared out) and the pieces.
	local bottom = Ui.new("Frame", { Name = "Bottom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -12), Size = UDim2.new(1, -32, 0, 204), Parent = R })
	local tabs = Ui.new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), Parent = bottom }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local row = Ui.new("ScrollingFrame", {
		Name = "Pieces",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 1, -50),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = bottom,
	}, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8) }),
	})

	local function startPlacing(id: string)
		local it = src.item(id)
		if not it then
			return
		end
		popOnly(nil)
		selected = nil
		clearGhost()
		placing = { id = id, r = 0, x = math.floor(cx * 2) / 2, z = math.floor(cz * 2) / 2, index = nil, c = 11 }
		snap(f, flat, placing)
		pickedLabel.Text = `PLACING: {string.upper(it.name)}`
		drawGhost(f, flat, frame)
	end

	local NCAT = #src.cats
	redraw = function()
		purseLabel.Text = src.purse()
		if src.rooms then
			drawRoom()
		end
		for _, c in tabs:GetChildren() do
			if not c:IsA("UIListLayout") then
				c:Destroy()
			end
		end
		for i, c in src.cats do
			local on = c.id == cat
			local _, face = Ui.button({ Name = c.id, LayoutOrder = i, Size = UDim2.new(1 / NCAT, -8 * (NCAT - 1) / NCAT, 0, 42), Parent = tabs }, if on then "green" else "white", function()
				cat = c.id
				redraw()
			end, { radius = 14, drop = 3 })
			Ui.text({ Text = `{c.icon} {c.name}`, TextSize = 19, Stroke = if on then 2 else nil, TextColor3 = if on then Ui.WHITE else Ui.INK, Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(4, 0), Parent = face })
		end
		for _, c in row:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local order = 0
		for _, it in src.items do
			-- (What's only earned shows once it's theirs.)
			if it.cat ~= cat or (it.earn and ((view and view.items and view.items[it.id]) or 0) < 1) then
				continue
			end
			order += 1
			local spare = (view and view.spare and view.spare[it.id]) or ((view and view.items and view.items[it.id]) or 0)
			local needs = src.needs(it.id)
			-- (Pieces this home can't take yet sort after the rest; what you earned comes first.)
			local _, face = Ui.button({ Name = it.id, LayoutOrder = order + (if needs then 1000 elseif it.earn then -1000 else 0), Size = UDim2.fromOffset(150, 140), Parent = row }, "white", function()
				if needs then
					toast(`🔒 {needs}`)
					return
				end
				if spare > 0 then
					startPlacing(it.id)
					return
				elseif it.earn then
					toast("It's already on your wall")
					return
				end
				if not src.buyFirst(it) then
					startPlacing(it.id)
					return
				end
				local res2, why = src.ask("buyItem", it.id)
				if apply(res2, why) then
					startPlacing(it.id)
				end
			end, { radius = 16, drop = 4 })
			local picHolder = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 84), Parent = face })
			src.picture(picHolder, it.id)
			Ui.text({ Name = "Name", Text = it.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, Position = UDim2.fromOffset(4, 88), Size = UDim2.new(1, -8, 0, 20), TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
			Ui.text({ Name = "Price", Text = if needs then `🔒 {src.lock(it)}` elseif spare > 0 then (if it.wall then "HANG" else "PLACE") elseif it.earn then "ON SHOW" elseif it.gems then `💎 {it.gems}` else `💰 {commas(it.coins or 0)}`, TextSize = if needs then 17 else 22, Stroke = 2.5, Position = UDim2.fromOffset(4, 108), Size = UDim2.new(1, -8, 0, 28), Parent = face })
			if needs then
				face.BackgroundTransparency = 0.25
			end
			if spare > 0 then
				local badge = Ui.new("Frame", { Name = "Have", BackgroundColor3 = Color3.fromHex("#2e7d32"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(46, 28), Parent = face }, { Ui.corner(12), Ui.stroke(2, Ui.WHITE) })
				Ui.text({ Text = `x{spare}`, TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = badge })
			end
		end
		if selected and view and view.layout and view.layout[selected] then
			local it = src.item(view.layout[selected].i)
			pickedLabel.Text = if it then `PICKED: {string.upper(it.name)}` else ""
		elseif not placing then
			pickedLabel.Text = ""
		end
	end
	redraw()

	-- ---- Mouse / touch on the flat -----------------------------------------------------------
	local function hover(screen: Vector2)
		local p = placing
		if not p then
			return
		end
		local x, z = pointAt(screen, frame, flat)
		if x and z and (x ~= p.x or z ~= p.z) then
			local ox, oz, r = p.x, p.z, p.r
			p.x, p.z = x, z
			snap(f, flat, p)
			if p.x ~= ox or p.z ~= oz or p.r ~= r then
				drawGhost(f, flat, frame)
			end
		end
	end
	local function click(screen: Vector2)
		if placing then
			hover(screen)
			if not phone then
				place()
			end
			return
		end
		-- Pick a piece of your furniture.
		local cam2 = workspace.CurrentCamera
		local ray = cam2:ScreenPointToRay(screen.X, screen.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local folder = src.folder()
		if not folder then
			return
		end
		params.FilterDescendantsInstances = { folder }
		-- (Through what's hidden while you furnish: the storey over you, its slab and glass.)
		local from, dir = ray.Origin, ray.Direction.Unit
		local hit: RaycastResult? = nil
		for _ = 1, 16 do
			local h = workspace:Raycast(from, dir * 600, params)
			if not h then
				break
			end
			-- (Only a piece of furniture stops it: window glass, frames and walls in the way don't.)
			local inst = h.Instance :: BasePart
			if inst.LocalTransparencyModifier < 1 and inst.Transparency < 1 and inst:GetAttribute("Item") ~= nil then
				hit = h
				break
			end
			from = h.Position + dir * 0.05
		end
		local part = hit and hit.Instance
		local index = part and src.index(part)
		if index then
			selected = index
			outline(index)
			redraw()
		end
	end
	-- A press on the floor: a tap picks / places; a drag (with nothing being placed) pans the
	-- camera, by as many studs as the floor moved under the finger.
	local down: Vector2? = nil
	local last: Vector2? = nil
	local dragged = false
	local function studsPerPixel(): number
		return 2 * dist * math.tan(math.rad(cam.FieldOfView / 2)) / math.max(cam.ViewportSize.Y, 1)
	end
	local function dragTo(pos: Vector2)
		if not down or not last then
			return
		end
		if not dragged and (pos - down).Magnitude > 10 then
			dragged = true
		end
		if dragged and not placing then
			local d = pos - last
			local k = studsPerPixel()
			pan(-d.X * k, d.Y * k * 1.3)
		end
		last = pos
	end
	table.insert(conns, UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if not processed then
				zoom(if input.Position.Z > 0 then 0.88 else 1.14)
			end
			return
		end
		if processed then
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			hover(pos)
			dragTo(pos)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			if placing then
				hover(pos)
			end
			dragTo(pos)
		end
	end))
	-- (A pinch's scale counts from where it began.)
	local pinch0 = dist
	table.insert(conns, UserInputService.TouchPinch:Connect(function(_, k, _, state, processed)
		if processed then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinch0 = dist
		elseif state == Enum.UserInputState.Change and k > 0 then
			dist = math.clamp(pinch0 / k, near, far)
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			held[input.KeyCode] = true
		end
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			down = Vector2.new(input.Position.X, input.Position.Y)
			last = down
			dragged = false
		elseif input.KeyCode == Enum.KeyCode.R and placing then
			placing.r = (placing.r + 1) % 4
			snap(f, flat, placing)
			drawGhost(f, flat, frame)
		elseif input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Q then
			if placing then
				placing = nil
				clearGhost()
				redraw()
			end
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			held[input.KeyCode] = nil
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local at = down
			down = nil
			if at and not dragged then
				click(Vector2.new(input.Position.X, input.Position.Y))
			end
			dragged = false
		end
	end))
	table.insert(conns, me.AncestryChanged:Connect(function()
		stop()
	end))
end

-- FURNISH: home first if you aren't there, then furnish.
function HomeFurnish.go()
	if active then
		return
	end
	local _, _, _, inside = mine()
	if inside then
		begin(HOME)
		return
	end
	if not HomeFurnish.goHome() then
		return
	end
	task.spawn(function()
		for _ = 1, 40 do
			task.wait(0.25)
			local _, _, _, now = mine()
			if now then
				task.wait(0.6)
				begin(HOME)
				return
			end
		end
	end)
end

-- Whether you're standing in your own home now (the HUD's EDIT furnishes it there).
function HomeFurnish.inside(): boolean
	local _, _, _, inside = mine()
	return inside
end

-- Furnishes somewhere else with the same screen (client/CrewDecor).
function HomeFurnish.at(from: Source)
	begin(from)
end

function HomeFurnish.active(): boolean
	return active
end

return HomeFurnish

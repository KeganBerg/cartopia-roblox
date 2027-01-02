--!strict
-- Crew Row on this player's screen (shared/CrewRow is its plan and its pieces; server/CrewRow says which
-- crew has which warehouse, in ReplicatedStorage.CrewRow). Built on this client only:
--
--   - the block itself by distance, as the Hideout's is (client/Reserve);
--   - each crew's front in its colour; close by, its rooms, a few hundred parts a frame, its drivers'
--     faces, their show cars, places to sit. A change (a car parked, a war point) swaps only the parts
--     that differ;
--   - the roll-up doors: up as you come near, once there's something behind them. A crew that keeps its
--     headquarters to itself has its door down to everyone else, and says so on it;
--   - the HANGING OUT pill while you're in there with your crewmates.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Row = require(Shared:WaitForChild("CrewRow")) :: any
local Rules = require(Shared:WaitForChild("CrewHQ")) :: any
local Decor = require(Shared:WaitForChild("CrewDecor")) :: any
local RealCar = require(Shared:WaitForChild("RealCar")) :: any
local CrewPhoto = require(script.Parent.CrewPhoto) :: any
local Detail = require(script.Parent.Detail) :: any
local Farmland = require(script.Parent.Farmland) :: any
local Icons = require(script.Parent.Icons) :: any
local InsidePeople = require(script.Parent.InsidePeople) :: any
local ModelShelf = require(script.Parent.ModelShelf) :: any
local Motion = require(script.Parent.Motion) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Remote = require(script.Parent.Remote) :: any
local Reserve = require(script.Parent.Reserve) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Thumb = require(script.Parent.Thumb) :: any
local Ui = require(script.Parent.Ui) :: any

local CrewRow = {}

local BUDGET, BUDGET_LOW = 120, 60 -- parts made a frame
-- How near a warehouse its front shows, and its rooms (from its walls, in studs); let go a bit further out.
local FRONT = 700
local ROOMS, ROOMS_LOW = 170, 110
local KEEP = 50
local OPEN = 75 -- the door goes up this near it
local CARS, CARS_LOW = 260, 75 -- a show car this near the camera
local ROLL = 1.3 -- seconds to roll up
local LONGEST = 20.5 -- a car longer than its space is drawn smaller

local player = Players.LocalPlayer

type Made = { [string]: { Instance } }
type Slat = { part: BasePart, at: CFrame, y: number }
type Car = { key: string, model: Model?, busy: boolean }
type House = {
	u: any,
	text: string, -- the look as it came
	look: any?, -- ... and read
	root: Model,
	front: Made?,
	frontText: string?,
	rooms: Made?,
	roomsText: string?,
	ready: boolean, -- its rooms are all there
	busy: boolean,
	decorText: string, -- its furniture as it came
	decor: { any }, -- ... and read: { i, f, x, z, r, c }
	furniture: Made?,
	furnitureText: string?, -- what's drawn of it
	photoText: string, -- its crew photo as it came
	photoUp: string?, -- ... and the one on the wall
	takeDown: (() -> ())?,
	seats: Model?,
	seatsAt: number,
	cars: { [string]: Car },
	slats: { Slat }?,
	up: number,
}

-- The floor being decorated (client/CrewDecor): always drawn while it is.
CrewRow.showing = nil :: number?
local houses: { House } = {}

-- Your own crew's headquarters here: its warehouse, its look, its furniture, the frame it stands in
-- (x across, z in from its front, y from the street) and the model it's all in. Nil when it has none
-- on this server, or its rooms aren't built yet.
function CrewRow.mine(): any?
	for _, h in houses do
		for _, d in (h.look and h.look.drivers or {}) :: { any } do
			if d.id == player.UserId then
				if not h.ready then
					return nil
				end
				local ox, oz = Row.toWorld(0, 0)
				local frame = CFrame.new(ox, Row.STREET_Y, oz) * CFrame.Angles(0, Row.YAW, 0) * CFrame.new(h.u.a, 0, h.u.l) * CFrame.Angles(0, h.u.turn, 0)
				return { u = h.u, look = h.look, decor = h.decor, frame = frame, root = h.root, role = d.role }
			end
		end
	end
	return nil
end

local function readDecor(text: string): { any }
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	local out = {}
	for i, p in if ok and type(list) == "table" then list else {} do
		out[i] = { i = p[1], f = p[2], x = p[3], z = p[4], r = p[5], c = p[6] }
	end
	return out
end

-- Its look as shared/CrewRow draws it (the cars there are only names).
local function drawn(look: any): any
	local names = {}
	for i, c in look.cars or {} do
		names[i] = c.name
	end
	local out = table.clone(look)
	out.cars = names
	return out
end

local function read(text: string): any?
	if text == "" then
		return nil
	end
	local ok, look = pcall(HttpService.JSONDecode, HttpService, text)
	return if ok and type(look) == "table" then look else nil
end

-- Whether a crew's door opens for this player.
local function welcome(look: any): boolean
	if look.door ~= "crew" then
		return true
	end
	for _, d in look.drivers or {} do
		if d.id == player.UserId then
			return true
		end
	end
	return false
end

-- A driver's picture on the crew wall, on the side that looks into the room.
local function face(part: BasePart, userId: number)
	if userId <= 0 then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Driver"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 38
	gui.MaxDistance = 140
	local pic = Instance.new("ImageLabel")
	pic.BackgroundTransparency = 1
	pic.Size = UDim2.fromScale(1, 1)
	pic.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
	pic.Parent = gui
	gui.Parent = part
end

-- One show car as its owner has it, at the size it stands on the floor, once its shapes have arrived (yields);
-- nil when still() says it isn't wanted any more.
function CrewRow.model(look: any, still: () -> boolean): (Model?, Vector3)
	local job = { color = look.color, finish = look.finish, stripe = look.stripe }
	local model: Model? = nil
	while still() and not model do
		local src = ModelShelf.find("Cars", look.model)
		model = if src then src:Clone() else nil
		if not model then
			task.wait(2)
		end
	end
	if not model then
		return nil, Vector3.zero
	elseif not still() then
		model:Destroy()
		return nil, Vector3.zero
	end
	pcall(Thumb.dress, model, look.model, job :: any, look.hat, look.mods, look.panels, look.trim, look.skin, look.modSkin)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	model:PivotTo(CFrame.identity)
	model:ScaleTo(RealCar.SCALE)
	local _, size = model:GetBoundingBox()
	if size.Z > LONGEST then
		model:ScaleTo(RealCar.SCALE * LONGEST / size.Z)
		_, size = model:GetBoundingBox()
	end
	return model, size
end

function CrewRow.start()
	Reserve.landmark(Row, "CrewRow")
	CrewRow.pill()
	CrewRow.guestPill()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local values = ReplicatedStorage:WaitForChild("CrewRow", math.huge) :: Instance
		local low = Detail.low()
		local budget = if low then BUDGET_LOW else BUDGET
		local ox, oz = Row.toWorld(0, 0)
		local frame = CFrame.new(ox, Row.STREET_Y, oz) * CFrame.Angles(0, Row.YAW, 0)
		local top = Instance.new("Model")
		top.Name = "CrewRowHQs"
		top.Parent = workspace

		-- A warehouse's own frame: x across it, z in from its front, y over the street.
		local function frameOf(u: any): CFrame
			return frame * CFrame.new(u.a, 0, u.l) * CFrame.Angles(0, u.turn, 0)
		end

		local function make(p: any, into: Instance): Instance
			local part = Farmland.make(p, frame) :: BasePart
			if p.face then
				face(part, p.face)
			end
			if p.light and low then
				local l = part:FindFirstChildOfClass("PointLight")
				if l then
					l:Destroy()
				end
			end
			part.Parent = into
			return part
		end

		-- Brings what's drawn to a list of pieces: parts that haven't changed stay. Yields while it
		-- builds; still() says whether to go on. Returns whether it got to the end.
		local function draw(made: Made, list: { any }, into: Instance, still: () -> boolean): boolean
			local want: { [string]: { any } } = {}
			local keys: { [any]: string }, items: { [any]: number } = {}, {}
			for i, p in list do
				if low and p.tier == "fine" then
					continue
				end
				-- (Which piece of furniture it's of isn't part of how it looks.)
				items[p], p.item = p.item, nil
				local key = HttpService:JSONEncode(p)
				keys[p] = key
				want[key] = want[key] or {}
				table.insert(want[key], p)
				if i % 400 == 0 then
					task.wait()
					if not still() then
						return false
					end
				end
			end
			for key, parts in made do
				local n = if want[key] then #want[key] else 0
				while #parts > n do
					(table.remove(parts) :: Instance):Destroy()
				end
				if n == 0 then
					made[key] = nil
				end
			end
			local count = 0
			for _, p in list do
				if low and p.tier == "fine" then
					continue
				end
				local key = keys[p]
				local parts = made[key]
				if not parts then
					parts = {}
					made[key] = parts
				end
				if #parts < #want[key] then
					table.insert(parts, make(p, into))
					count += 1
					if count % budget == 0 then
						task.wait()
						if not still() then
							return false
						end
					end
				end
				if items[p] then
					for _, part in parts do
						part:SetAttribute("Item", items[p])
					end
				end
			end
			return true
		end
		local function clear(made: Made?)
			for _, parts in (made or {}) :: Made do
				for _, part in parts do
					part:Destroy()
				end
			end
		end

		for n, u in Row.UNITS do
			local root = Instance.new("Model")
			root.Name = `HQ{n}`
			root.Parent = top
			houses[n] = { u = u, text = "", decorText = "", decor = {}, photoText = "", root = root, ready = false, busy = false, seatsAt = 0, cars = {}, up = 0 }
		end

		-- ---- The door ---------------------------------------------------------------------------

		local function slats(h: House)
			if h.slats then
				return
			end
			local list = {}
			for _, p in Row.shutter(h.u, 0) do
				local part = make(p, h.root) :: BasePart
				table.insert(list, { part = part, at = part.CFrame, y = p.y })
			end
			h.slats = list
			h.up = 0
		end
		local function roll(h: House, up: number)
			h.up = up
			local eased = up * up * (3 - 2 * up)
			local rise = eased * Row.DOOR.h
			for _, s in (h.slats or {}) :: { Slat } do
				local y = s.y + rise
				-- (Over the opening it's round the drum, out of sight.)
				local gone = y > Row.G + Row.DOOR.h + 0.3
				s.part.Transparency = if gone then 1 else 0
				s.part.CanCollide = not gone
				s.part.CanQuery = not gone
				s.part.CFrame = s.at + Vector3.new(0, rise, 0)
			end
		end

		-- ---- Show cars --------------------------------------------------------------------------

		local function dropCar(h: House, id: string)
			local c = h.cars[id]
			h.cars[id] = nil
			if c and c.model then
				c.model:Destroy()
			end
		end
		-- One car at `at` (the ground under its middle, nose along +Z), once its shapes have arrived.
		local function park(h: House, id: string, look: any, at: CFrame)
			local key = HttpService:JSONEncode(look)
			local was = h.cars[id]
			if was and was.key == key then
				return
			end
			dropCar(h, id)
			local c: Car = { key = key, model = nil, busy = true }
			h.cars[id] = c
			task.spawn(function()
				local model, size = CrewRow.model(look, function()
					return h.cars[id] == c
				end)
				if not model then
					return
				end
				local box = model:GetBoundingBox()
				-- Its middle over the spot, its tyres on the floor.
				local mid = CFrame.new(box.Position)
				model:PivotTo(at * CFrame.new(0, size.Y / 2, 0) * mid:Inverse())
				-- (One plain box to bump into.)
				local solid = Instance.new("Part")
				solid.Name = "Solid"
				solid.Size = size * Vector3.new(0.92, 0.8, 0.96)
				solid.CFrame = at * CFrame.new(0, size.Y * 0.4, 0)
				solid.Transparency = 1
				solid.Anchored = true
				solid.CanTouch = false
				solid.CanQuery = false
				solid.CastShadow = false
				solid.Parent = model
				model.Name = "ShowCar"
				model.Parent = h.root
				c.model = model
				c.busy = false
			end)
		end
		local function cars(h: House, eye: Vector3)
			local look = h.look
			local far = if low then CARS_LOW else CARS
			local want: { [string]: boolean } = {}
			if look and h.ready then
				local base = frameOf(h.u)
				for n, c in look.cars or {} do
					local s = Row.space(n)
					local at = base * CFrame.new(s.x, Row.G + 0.05, s.z) * CFrame.Angles(0, -s.side * math.pi / 2, 0)
					local id = tostring(n)
					if type(c.car) == "table" and (at.Position - eye).Magnitude < far + (if h.cars[id] then 20 else 0) then
						want[id] = true
						park(h, id, c.car, at)
					end
				end
				if type(look.lift) == "table" and look.level >= 2 then
					want.lift = true
					park(h, "lift", look.lift, base * CFrame.new(Row.LIFT.x, Row.LIFT.y, Row.LIFT.z) * CFrame.Angles(0, math.pi, 0))
				end
			end
			for id in table.clone(h.cars) do
				if not want[id] then
					dropCar(h, id)
				end
			end
		end

		-- ---- Its front and its rooms --------------------------------------------------------------

		local function dropRooms(h: House)
			if not h.rooms then
				return
			end
			clear(h.rooms)
			clear(h.furniture)
			h.rooms, h.roomsText, h.ready = nil, nil, false
			h.furniture, h.furnitureText = nil, nil
			if h.takeDown then
				h.takeDown()
			end
			h.takeDown, h.photoUp = nil, nil
			if h.seats then
				h.seats:Destroy()
				h.seats = nil
			end
			for id in table.clone(h.cars) do
				dropCar(h, id)
			end
			roll(h, 0)
		end
		local function seats(h: House)
			local level = h.look and h.look.level or 0
			if h.seats and h.seatsAt == level then
				return
			end
			if h.seats then
				h.seats:Destroy()
			end
			local m = Instance.new("Model")
			m.Name = "Seats"
			for _, s in Row.seats(level) do
				InsidePeople.seat(m, frameOf(h.u) * CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.turn, 0), 6)
			end
			m.Parent = h.root
			h.seats, h.seatsAt = m, level
		end

		-- How far a world point is from a warehouse's walls (0 inside), and from its door.
		local function away(u: any, at: Vector3): (number, number)
			local a, l = Row.fromWorld(at.X, at.Z)
			local x, z = Row.toUnit(u, a, l)
			local dx = math.max(0, math.abs(x) - Row.W / 2)
			local dz = math.max(0, -z, z - Row.D)
			return math.sqrt(dx * dx + dz * dz), math.sqrt(x * x + z * z)
		end

		-- Its furniture. On a phone only what's on the floors the camera could see: up on the roof, or
		-- under it.
		local function furnish(h: House, n: number, look: any)
			local cam = workspace.CurrentCamera
			local up = cam ~= nil and cam.CFrame.Position.Y > Row.STREET_Y + Row.EAVE - 4
			local floors: { [number]: boolean }? = nil
			if low then
				floors = if CrewRow.showing then { [CrewRow.showing] = true } elseif up then { [3] = true } else { [1] = true, [2] = true }
			end
			local text = `{h.decorText}|{look.color}|{look.emblem}|{look.name}|{if floors then (if floors[3] then "r" elseif floors[1] and floors[2] then "b" else tostring(CrewRow.showing)) else ""}`
			if h.furnitureText == text then
				return
			end
			h.busy = true
			task.spawn(function()
				local ok, err = pcall(function()
					local made = h.furniture or {}
					h.furniture = made
					local from = h.decorText
					local list = Decor.pieces(h.u, { name = look.name, emblem = look.emblem, color = look.color, decor = h.decor }, floors)
					if draw(made, list, h.root, function()
						return h.decorText == from
					end) then
						h.furnitureText = text
					end
				end)
				h.busy = false
				if not ok then
					h.furnitureText = text
					warn(`[Cartopia] crew row furniture {n}: {err}`)
				end
			end)
		end

		local function update(h: House, n: number, near: boolean, rooms: boolean)
			if not near then
				if h.front and not h.busy then
					dropRooms(h)
					clear(h.front)
					h.front, h.frontText = nil, nil
					for _, s in (h.slats or {}) :: { Slat } do
						s.part:Destroy()
					end
					h.slats = nil
				end
				return
			end
			if h.busy then
				return
			end
			slats(h)
			local look = h.look
			local open = look ~= nil and welcome(look)
			if h.frontText ~= h.text then
				local text = h.text
				h.busy = true
				task.spawn(function()
					local ok, err = pcall(function()
						local front = h.front or {}
						h.front = front
						local list
						if look then
							list = Row.front(h.u, drawn(look))
							if not open then
								table.move(Row.notice(h.u, "CREW ONLY", nil, nil), 1, 99, #list + 1, list)
							end
						else
							-- (Its shutter is h.slats: only what else an empty one has.)
							list = Row.notice(h.u, "YOUR CREW HERE", "CREW MENU: HEADQUARTERS", nil)
							for _, p in Row.empty(h.u) do
								if p.n ~= "Slat" then
									table.insert(list, p)
								end
							end
						end
						if draw(front, list, h.root, function()
							return true
						end) then
							h.frontText = text
						end
					end)
					h.busy = false
					if not ok then
						h.frontText = text
						warn(`[Cartopia] crew row front {n}: {err}`)
					end
				end)
				return
			end
			if not (rooms and open) then
				dropRooms(h)
			elseif h.roomsText ~= h.text then
				local text = h.text
				h.busy = true
				task.spawn(function()
					local ok, err = pcall(function()
						local made = h.rooms or {}
						h.rooms = made
						if draw(made, Row.inside(h.u, drawn(look)), h.root, function()
							return h.text == text
						end) then
							h.roomsText = text
							h.ready = true
							seats(h)
						end
					end)
					h.busy = false
					if not ok then
						h.roomsText = text
						warn(`[Cartopia] crew row {n}: {err}`)
					end
				end)
			elseif h.ready then
				furnish(h, n, look)
				local text = `{h.photoText}|{look.color}`
				if h.photoUp ~= text then
					if h.takeDown then
						h.takeDown()
						h.takeDown = nil
					end
					h.photoUp = text
					local board = h.root:FindFirstChild("CrewPhoto") :: BasePart?
					local photo = read(h.photoText)
					if board and photo then
						h.takeDown = CrewPhoto.hang(board, photo, look, CrewRow.model)
					end
				end
			end
		end

		for n, h in houses do
			local v = values:WaitForChild(tostring(n), 60)
			if v and v:IsA("StringValue") then
				local function take()
					h.text, h.look = v.Value, read(v.Value)
				end
				v.Changed:Connect(take)
				take()
				local d = v:WaitForChild("Decor", 60)
				if d and d:IsA("StringValue") then
					local function furniture()
						h.decorText, h.decor = d.Value, if d.Value == "" then {} else readDecor(d.Value)
					end
					d.Changed:Connect(furniture)
					furniture()
				end
				local pv = v:WaitForChild("Photo", 60)
				if pv and pv:IsA("StringValue") then
					local function photo()
						h.photoText = pv.Value
					end
					pv.Changed:Connect(photo)
					photo()
				end
				v:GetAttributeChangedSignal("Snap"):Connect(function()
					local at = v:GetAttribute("Snap")
					if type(at) ~= "number" then
						return
					end
					task.spawn(CrewPhoto.count, at, function(): boolean?
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if not root or away(h.u, root.Position) > 0 or root.Position.Y > Row.STREET_Y + Row.EAVE then
							return nil
						end
						-- (Only the crew's own are in it.)
						local mine = false
						for _, d in (h.look and h.look.drivers or {}) :: { any } do
							mine = mine or d.id == player.UserId
						end
						if not mine then
							return nil
						end
						local x, z = Row.toUnit(h.u, Row.fromWorld(root.Position.X, root.Position.Z))
						return (x - Row.PHOTO.x) ^ 2 + (z - Row.PHOTO.z) ^ 2 <= Row.PHOTO.r ^ 2
					end)
				end)
			end
		end

		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			-- The doors roll every frame; the rest looks round twice a second.
			for _, h in houses do
				if h.slats then
					local goal = 0
					if h.ready and h.look and welcome(h.look) then
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root then
							local off, door = away(h.u, root.Position)
							goal = if off <= 0 or door < OPEN + (if h.up > 0 then 15 else 0) then 1 else 0
						end
					end
					if goal ~= h.up then
						roll(h, if goal > h.up then math.min(goal, h.up + dt / ROLL) else math.max(goal, h.up - dt / ROLL))
					end
				end
			end
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.5
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local eye = cam.CFrame.Position
			-- The rooms of the nearest one, or two where there's the room for it.
			local order = {}
			for n, h in houses do
				local off = away(h.u, eye)
				-- (From high over the town it's the roof you'd see.)
				off = math.sqrt(off ^ 2 + math.max(0, eye.Y - Row.STREET_Y - Row.EAVE - 30) ^ 2)
				-- (The one that's built keeps its place until another's clearly nearer.)
				off = math.max(0, off - (if h.rooms then 15 else 0))
				local reach = (if low then ROOMS_LOW else ROOMS) + (if h.rooms then KEEP else 0)
				table.insert(order, { n = n, off = off, rooms = off < reach and h.look ~= nil })
			end
			table.sort(order, function(a, b)
				return if a.off ~= b.off then a.off < b.off else a.n < b.n
			end)
			local left = if low then 1 else 2
			for _, o in order do
				local h = houses[o.n]
				local rooms = o.rooms and left > 0
				if rooms then
					left -= 1
				end
				update(h, o.n, o.off < FRONT + (if h.front then KEEP else 0), rooms)
				cars(h, eye)
			end
		end)
	end)
end

-- ---- Hanging out ------------------------------------------------------------------------------------

-- What the pill says for the server's count ("<seconds>|<crewmates in>"): who's missing, or the time
-- left till the prize.
function CrewRow.pillWords(text: string): string?
	local secs, mates = string.match(text, "^(%d+)|(%d+)$")
	local s, m = tonumber(secs), tonumber(mates)
	if not s or not m then
		return nil
	end
	local H = Rules.HANG
	if m < H.mates then
		return `{m}/{H.mates} CREWMATES HERE`
	end
	local left = math.max(0, H.secs - s)
	return string.format("HANG OUT %d:%02d", math.floor(left / 60), math.floor(left % 60))
end

-- The pill in the stack at the top: what's left to do, and both things it pays.
function CrewRow.pill()
	local holder: Frame? = nil
	local label: TextLabel? = nil
	local width = 0
	local function show()
		local text = player:GetAttribute("HQHang")
		local words = if type(text) == "string" then CrewRow.pillWords(text) else nil
		if not words then
			if holder then
				holder:Destroy()
				holder, label = nil, nil
				RacewayHud.layout()
			end
			return
		end
		local pg = player:FindFirstChild("PlayerGui")
		local hud = pg and pg:FindFirstChild("Cartopia")
		local root = hud and hud:FindFirstChild("Root")
		if not root then
			return
		end
		local wide = math.ceil(Ui.textWidth(words, 20)) + 4
		if holder and holder.Parent == root and label and math.abs(wide - width) < 8 and wide <= width then
			Ui.setText(label, words)
			return
		end
		local fresh = holder == nil
		if holder then
			holder:Destroy()
		end
		width = wide + 4
		local coins, gems = Ui.commas(Rules.HANG.coins), tostring(Rules.HANG.gems)
		local cw, gw = math.ceil(Ui.textWidth(coins, 20)) + 2, math.ceil(Ui.textWidth(gems, 20)) + 2
		local x = 16
		local pill, body = Ui.pill({ Name = "CrewHangPill", ZIndex = 38, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(16 + width + 14 + 28 + 5 + cw + 12 + 28 + 5 + gw + 14, 44), Parent = root }, 22)
		local function put(name: string, t: string, w: number): TextLabel
			local l = Ui.text({ Name = name, Text = t, TextSize = 20, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, w, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = body })
			x += w
			return l
		end
		label = put("Words", words, width)
		x += 14
		for _, it in { { kind = "coin", n = coins, w = cw }, { kind = "bucks", n = gems, w = gw } } do
			local pic = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(28, 28), Parent = body })
			Icons.picture(it.kind, pic, 28)
			x += 33
			put(it.kind, it.n, it.w)
			x += 12
		end
		holder = pill
		RacewayHud.layout()
		if fresh then
			pcall(Motion.pop, pill)
		end
	end
	player:GetAttributeChangedSignal("HQHang"):Connect(show)
	task.defer(show)
end

-- In another crew's headquarters: whose it is, its likes this week, and LIKE (server/TopHQs: once a
-- week each). HQGuest is "<likes>|<1: liked>|<name>".
function CrewRow.guestPill()
	local holder: Frame? = nil
	local function show()
		local text = player:GetAttribute("HQGuest")
		local likes, liked, name = string.match(if type(text) == "string" then text else "", "^(%d+)|(%d)|(.+)$")
		local fresh = holder == nil
		if holder then
			holder:Destroy()
			holder = nil
		end
		local pg = player:FindFirstChild("PlayerGui")
		local hud = pg and pg:FindFirstChild("Cartopia")
		local root = hud and hud:FindFirstChild("Root")
		if not name or not root then
			RacewayHud.layout()
			return
		end
		local title = `{name} HQ`
		local size = Ui.fitSize(title, 22, 260, 16)
		local nw = math.ceil(Ui.textWidth(title, size)) + 4
		local count = `❤️ {Ui.commas(tonumber(likes) or 0)}`
		local cw = math.ceil(Ui.textWidth(count, 20)) + 8
		local word = if liked == "1" then "✔ LIKED" else "❤️ LIKE"
		local bw = 124
		local pill, body = Ui.pill({ Name = "CrewGuestPill", ZIndex = 38, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(20 + nw + 14 + cw + 14 + bw + 8, 60), Parent = root }, 30)
		Ui.text({ Name = "Whose", Text = title, TextSize = size, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(0, nw, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = body }):SetAttribute("NoI18n", true)
		Ui.text({ Name = "Likes", Text = count, TextSize = 20, Position = UDim2.fromOffset(20 + nw + 14, 0), Size = UDim2.new(0, cw, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = body })
		if liked == "1" then
			Ui.text({ Name = "Liked", Text = word, TextSize = 20, TextColor3 = Color3.fromHex("#8ff07a"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, bw, 1, 0), Stroke = 2, Parent = body })
		else
			Ui.button({ Name = "Like", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, -1), Size = UDim2.fromOffset(bw, 42), Parent = body }, word, "green", function()
				local ok = Remote.social("hqLike")
				if ok then
					Sfx.reward()
				end
			end, 20)
		end
		holder = pill
		RacewayHud.layout()
		if fresh then
			pcall(Motion.pop, pill)
		end
	end
	player:GetAttributeChangedSignal("HQGuest"):Connect(show)
	task.defer(show)
end

return CrewRow

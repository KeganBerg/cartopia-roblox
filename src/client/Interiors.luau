--!strict
-- The insides of Velora City's and Downtown Highvale's shops (shared/Metro.units, furnished by shared/Interiors), built
-- on this player's client only while they're right by one: walk or drive up to a shop's door and
-- its counter, shelves, tables and stock appear; move on and they go again. Only the few nearest
-- shops are ever furnished at once, so the city's thousands of shops cost nothing until you're
-- at the door.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Interiors = require(Shared:WaitForChild("Interiors")) :: any
local ShopSigns = require(Shared:WaitForChild("ShopSigns")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local Desert = require(Shared:WaitForChild("Desert")) :: any
local IslandTown = require(Shared:WaitForChild("IslandTown")) :: any
local DesertTown = require(Shared:WaitForChild("DesertTown")) :: any
local Snowcrest = require(Shared:WaitForChild("Snowcrest")) :: any
local SnowTown = require(Shared:WaitForChild("SnowTown")) :: any
local SnowPlaces = require(Shared:WaitForChild("SnowPlaces")) :: any
local SnowSlopes = require(Shared:WaitForChild("SnowSlopes")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local PastTown = require(Shared:WaitForChild("PastTown")) :: any
local AnimalMeshes = require(script.Parent:WaitForChild("AnimalMeshes")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local InsidePeople = require(script.Parent:WaitForChild("InsidePeople"))
local FadeIn = require(script.Parent:WaitForChild("FadeIn"))
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)

local InteriorsClient = {}
-- Each furnished shop's OPEN sign that turns to CLOSED late: told the hour by client/SignLife.
InteriorsClient.hours = {} :: { [Instance]: (late: boolean) -> () }

local OPEN = 100 -- studs from a shop's middle: furnished (the whole frontage you can see down the street, not just the door you stand at)
local CLOSE = 125 -- ... and cleared again past this
local MOST = 12 -- shops furnished at once, nearest first
local MOST_LOW = 4 -- ... on phones and low graphics settings (client/Detail)
local OPEN_LOW = 70 -- ... where they're furnished this close (the shops either side of you and across the street)
local CELL = 100 -- the lookup grid
-- A room's light: straight down from its whole ceiling, reaching the floor (a shop is 15.6 to the
-- ceiling, a tower floor 12) and only a little way out of the shop window onto the sidewalk.
local LIGHT_ANGLE = 120
local LIGHT_REACH = 19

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

-- The signs inside a city shop, in raised letters like the ones outside (shared/ShopSigns.panel);
-- false for a board that stays as text.
local make: (p: any, frame: CFrame, small: boolean?) -> BasePart
local write: (part: BasePart, p: any, marks: { any }, into: Instance) -> ()
local function lettered(p: any, frame: CFrame, seed: number, into: Instance, shuts: boolean): boolean
	local board, marks = ShopSigns.panel(p, seed)
	if not (board and marks) then
		return false
	end
	local part = make(board, frame)
	part.Parent = into
	if p.n == "OpenSign" and shuts then
		-- (Its words change in the small hours: client/SignLife asks for them.)
		local words = Instance.new("Model")
		words.Name = "OpenWords"
		words.Parent = into
		local was: boolean? = nil
		InteriorsClient.hours[words] = function(late: boolean)
			if late ~= was then
				was = late
				words:ClearAllChildren()
				local _, now = ShopSigns.panel(p, seed, late)
				write(part, p, now or marks, words)
			end
		end
		words.Destroying:Once(function()
			InteriorsClient.hours[words] = nil
		end)
		InteriorsClient.hours[words](ShopSigns.late(clock.dayPhase(ClockShift.now())))
		return true
	end
	write(part, p, marks, into)
	return true
end
-- Puts a board's raised letters on its face (on both, for one read from both sides).
function write(part: BasePart, p: any, marks: { any }, into: Instance)
	for _, back in (if p.both then { 0, math.pi } else { 0 }) do
		local face = part.CFrame * CFrame.Angles(0, back, 0) * CFrame.new(0, 0, -p.d / 2)
		for _, q in marks do
			local at = face * CFrame.new(-q.x, q.y, -q.out)
			local mark: BasePart
			if q.mesh then
				mark = AnimalMeshes.make(q, at)
			else
				mark = make({ n = q.n, u = 0, y = 0, v = 0, w = q.w, h = q.h, d = q.d, c = q.c, m = q.m }, at)
			end
			mark.Parent = into
		end
	end
end

-- small: a city shop's small print (its menus), sharp enough to read up close.
function make(p: any, frame: CFrame, small: boolean?): BasePart
	local part: BasePart
	local q = Instance.new("Part")
	if p.s == "Cylinder" then
		q.Shape = Enum.PartType.Cylinder
	elseif p.s == "Ball" then
		if math.abs(p.w - p.h) > 0.01 or math.abs(p.w - p.d) > 0.01 then
			-- (A Ball part is always round, as wide as its smallest side: a stretched one is a
			-- sphere mesh on a block, so it keeps the size it was given.)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		else
			q.Shape = Enum.PartType.Ball
		end
	end
	part = q
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	part.CFrame = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0) * CFrame.Angles(p.rx or 0, 0, 0)
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanQuery = p.solid == true
	part.CanTouch = false
	part.CastShadow = false
	if p.t then
		part.Transparency = p.t
	end
	if p.text then
		-- (A shop's name board takes its sign's font, shared/Storefront.sign, and shows on both faces.)
		local font = Font.fromEnum(Enum.Font.LuckiestGuy)
		if small then
			font = Font.fromEnum(Enum.Font.JosefinSans)
			font.Bold = true
		elseif p.font then
			local ok, f = pcall(function()
				return Font.fromEnum((Enum.Font :: any)[p.font])
			end)
			if ok and f then
				font = f
			end
		end
		for _, face in (if p.both then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front }) do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = if small then 60 else 24
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Text = p.text
			label.TextScaled = true
			label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
			label.FontFace = font
			if p.both or p.pad then
				local pad = Instance.new("UIPadding")
				local up = p.pad or 0.14
				pad.PaddingTop, pad.PaddingBottom = UDim.new(up, 0), UDim.new(up, 0)
				local side = if p.pad then 0.07 else 0.04
				pad.PaddingLeft, pad.PaddingRight = UDim.new(side, 0), UDim.new(side, 0)
				pad.Parent = label
			end
			if not p.tc and not small then
				local stroke = Instance.new("UIStroke")
				stroke.Thickness = 3
				stroke.Color = Color3.fromHex("#0d1b2a")
				stroke.Parent = label
			end
			if p.centre then
				-- (A sign's word in the middle of its board, up and down too: shared/SignText.)
				local SignText = require(Shared:WaitForChild("SignText")) :: any
				SignText.mark(label, p.font or "LuckiestGuy")
			end
			label.Parent = gui
			gui.Parent = part
		end
	end
	if p.light then
		-- The room's light shines down from its ceiling. (A PointLight here shone up through the
		-- ceiling too, as Roblox lights without shadows pass through walls, and lit the roof over the
		-- shop as a bright slab at night, and the tower's face above it; and it reached out across
		-- the street in blocky patches.)
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = LIGHT_ANGLE
		l.Range = math.min(p.light.range, LIGHT_REACH)
		l.Brightness = p.light.brightness
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
		-- The window's lamps (shared/Interiors.unit): they light the shop's front, glass, sign and the
		-- sidewalk, and reach no higher than the street floor's roof.
		local front = p.light.front
		if front then
			for _, a in front.a do
				local at = Instance.new("Attachment")
				at.Name = "WindowLamp"
				at.Position = part.CFrame:PointToObjectSpace((frame * CFrame.new(a, front.y, front.b)).Position)
				local pl = Instance.new("PointLight")
				pl.Range = front.range
				pl.Brightness = front.brightness
				pl.Color = Color3.fromHex(p.light.colour)
				pl.Shadows = false
				pl.Parent = at
				at.Parent = part
			end
		end
	end
	return part
end

-- (The tower floors over the lobbies are built from the same pieces, client/Lifts.)
InteriorsClient.make = make

type Shop = { unit: any, at: Vector3, frame: CFrame, model: Model?, lit: Model?, shuts: boolean? }

-- A resort chalet's windows while it isn't furnished (shared/SnowTown: unit.lit): a dim room behind
-- each, warm at night like the windows upstairs, with a shelf of things dark against it. Without it
-- the ground floors across the plaza stood black and empty.
local LIT = 420 -- studs from a shop's middle
local function litWindows(u: any, frame: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "WindowGlow"
	local g0, g1 = 4, (u.w + 2) / 2 - 1.7
	local gw = g1 - g0
	local function put(p: any): BasePart
		local q = make(p, frame)
		q.Parent = m
		return q
	end
	for _, sx in { -1, 1 } do
		local ga = sx * (g0 + g1) / 2
		local back = put({ n = "GlowBack", s = "Block", u = ga, y = 7.55, v = 0.75, w = gw + 0.3, h = 9.6, d = 0.1, c = "#33505e" })
		back:SetAttribute("Night", "#ffcf8a")
		back:AddTag("Lantern")
		put({ n = "GlowShelf", s = "Block", u = ga, y = 5.2, v = 0.5, w = gw, h = 0.3, d = 0.35, c = "#4a3222", m = "Wood" })
		local n = math.max(2, math.floor(gw / 2.2))
		for k = 0, n - 1 do
			local h = 0.9 + ((u.seed + k * 7 + sx) % 5) * 0.32
			put({ n = "GlowGoods", s = "Block", u = ga - gw / 2 + (k + 0.5) * gw / n, y = 5.35 + h / 2, v = 0.5, w = 0.8 + (k * 3 % 4) * 0.18, h = h, d = 0.3, c = ({ "#5a3a2a", "#6b2f2a", "#33443a", "#3a3f55" })[(u.seed + k) % 4 + 1] })
		end
	end
	return m
end

-- The shops furnished now, by where they stand (client/StreetGlow.key): the others down the street only
-- look lit.
InteriorsClient.open = {} :: { [string]: boolean }
local function shopKey(s: Shop): string
	return `{math.round(s.unit.x)},{math.round(s.unit.z)}`
end

InteriorsClient._litWindows = litWindows -- (for tools/emulate)

-- The shop you're standing in, if any (its unit), and the door's ring as you step in.
local inShop: any = nil
function InteriorsClient.inside(): any
	return inShop
end

function InteriorsClient.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "ShopInsides"
		folder.Parent = workspace
		local grid: { [number]: { Shop } } = {}
		local function key(ix: number, iz: number): number
			return (ix + 1000) * 4096 + (iz + 1000)
		end
		-- Velora City's shops and Downtown Highvale's.
		local all = Metro.units()
		for _, u in Downtown.units(Landscape) do
			table.insert(all, u)
		end
		-- (And both cities' corner shops.)
		for _, list in { Metro.corners(), Downtown.corners(Landscape) } do
			for _, u in list do
				table.insert(all, u)
			end
		end
		local city = #all -- (only the two cities' shops shut late)
		-- (Port Sol's on Mango Key, shared/IslandTown.)
		for _, u in IslandTown.units() do
			table.insert(all, u)
		end
		-- (Cactus Junction's in the Sundown Badlands, shared/DesertTown.)
		for _, u in DesertTown.units() do
			table.insert(all, u)
		end
		-- (Alpenglow Village's in Snowcrest Peaks, shared/SnowTown.)
		for _, u in SnowTown.units() do
			table.insert(all, u)
		end
		-- (Hollowmere Lodge, the bathhouse and the huts, shared/SnowPlaces.)
		for _, u in SnowPlaces.units() do
			table.insert(all, u)
		end
		-- (Halfway Station and the Summit Cafe up the lifts, shared/SnowSlopes.)
		for _, u in SnowSlopes.units() do
			table.insert(all, u)
		end
		-- (The shops of Velora in 1955, shared/PastTown.)
		for _, u in if Past.OPEN then PastTown.units() else {} do
			table.insert(all, u)
		end
		-- (And its diner in today's Old Town, for whoever's had it opened again: shared/OldTown.)
		for _, u in (require(Shared:WaitForChild("OldTown")) :: any).units() do
			table.insert(all, u)
		end
		for n, u in all do
			local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
			-- (Its middle: half its depth in from the glass.)
			local at = (frame * CFrame.new(0, 0, Interiors.DEPTH / 2)).Position
			local k = key(math.floor(at.X / CELL), math.floor(at.Z / CELL))
			grid[k] = grid[k] or {}
			table.insert(grid[k], { unit = u, at = at, frame = frame, shuts = n <= city and ShopSigns.shuts(u.kind, u.seed) })
		end
		local glows: { Shop } = {}
		for _, list in grid do
			for _, s in list do
				if s.unit.lit then
					table.insert(glows, s)
				end
			end
		end
		local open: { Shop } = {}
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.3
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			-- Close the ones left behind.
			for i = #open, 1, -1 do
				local s = open[i]
				if (s.at - p).Magnitude > CLOSE then
					if s.model then
						FadeIn.out(s.model)
						s.model = nil
						InteriorsClient.open[shopKey(s)] = nil
					end
					table.remove(open, i)
				end
			end
			for _, s in glows do
				local want = s.model == nil and (s.at - p).Magnitude < LIT
				if want and not s.lit then
					local m = litWindows(s.unit, s.frame)
					m.Parent = folder
					s.lit = m
				elseif not want and s.lit then
					FadeIn.out(s.lit)
					s.lit = nil
				end
			end
			-- Which open shop you're in: between its glass and back wall, across its width.
			local now: any = nil
			for _, s in open do
				local q = s.frame:PointToObjectSpace(p)
				if q.Z > 0.5 and q.Z < Interiors.DEPTH and math.abs(q.X) < s.unit.w / 2 and q.Y > -2 and q.Y < 20 then
					now = s
					break
				end
			end
			if now and (inShop == nil or now.unit ~= inShop) then
				local door = (now.frame * CFrame.new(0, 5, 0)).Position
				pcall(function()
					local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
					PlaceSounds.door(door)
				end)
			end
			inShop = if now then now.unit else nil
			if not Metro.inside(p.X, p.Z, 60) and not Downtown.inside(Landscape, p.X, p.Z, 60) and not Island.near(p.X, p.Z) and not Desert.near(p.X, p.Z, 0) and not Snowcrest.near(p.X, p.Z, 0) and not Past.near(p.X, p.Z) then
				return
			end
			-- Open the nearest within reach.
			local within = if Detail.low() then OPEN_LOW else OPEN
			local near: { { shop: Shop, d: number } } = {}
			local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
			for ix = cx - 1, cx + 1 do
				for iz = cz - 1, cz + 1 do
					for _, s in grid[key(ix, iz)] or {} do
						local d = (s.at - p).Magnitude
						if d < within and not s.model and (s.unit.shown == nil or s.unit.shown()) then
							table.insert(near, { shop = s, d = d })
						end
					end
				end
			end
			table.sort(near, function(a, b)
				return a.d < b.d
			end)
			local most = if Detail.low() then MOST_LOW else MOST
			-- (A couple a tick, nearest first, so walking up to a long frontage doesn't stall a frame.)
			local made = 0
			for _, n in near do
				if made >= 2 then
					break
				end
				if #open >= most then
					-- Make room by closing the furthest open one, if this is nearer.
					local far, fi = -1, 0
					for i, s in open do
						local d = (s.at - p).Magnitude
						if d > far then
							far, fi = d, i
						end
					end
					if far <= n.d then
						break
					end
					local s = open[fi]
					if s.model then
						FadeIn.out(s.model)
						s.model = nil
						InteriorsClient.open[shopKey(s)] = nil
					end
					table.remove(open, fi)
				end
				local s = n.shop
				local m = Instance.new("Model")
				m.Name = s.unit.kind
				-- (Which shop: a lobby's lifts find their tower by it, client/Lifts.)
				m:SetAttribute("Seed", s.unit.seed)
				local pieces, spots = Interiors.unit(s.unit.kind, s.unit.w, s.unit.seed, s.unit.sign)
				local city = s.unit.city == true
				for _, piece in pieces do
					if not (city and piece.text and lettered(piece, s.frame, s.unit.seed, m, s.shuts)) then
						make(piece, s.frame, city).Parent = m
					end
				end
				m.Parent = folder
				-- Who's in: staff, shoppers, diners (client/InsidePeople).
				-- (Nobody once it's shut for the night.)
				if not (s.shuts and ShopSigns.late(clock.dayPhase(ClockShift.now()))) then
					InsidePeople.fill(m, s.frame, spots, s.unit.seed)
				end
				-- (In with a short dissolve, its light coming up from dark.)
				FadeIn.show(m)
				s.model = m
				InteriorsClient.open[shopKey(s)] = true
				table.insert(open, s)
				made += 1
			end
		end)
	end)
end

return InteriorsClient

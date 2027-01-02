--!strict
-- Run your own business on the screen (rules shared/Business, where each stands shared/BizSpots,
-- the server server/Business, the menu client/Panels/Business). Started by client/Popups/Business.
--
--   • Every Hot Dog Cart pitch has its cart in the park: one nobody has leased says FOR LEASE on
--     its board, with a doormat and a sandwich board in front (E or step on: the BUSINESSES menu on that business).
--     A player's cart carries their business's name in their sign's colours.
--   • Every Corner Cafe on the list nobody has leased has them on the sidewalk by its door. A
--     player's cafe has their own sign up outside in place of the shop's (client/Farmland tags the
--     shop's own "BizSign"; shared/ShopSigns draws theirs).
--   • A business that's open has its queue: up to four customers, the front one with a bubble
--     over their head showing their order. Everyone sees them (the "BizSpots" folder).
--   • Your own: OPEN SHIFT (E) at the counter. On shift the panel at the screen's foot shows the
--     order, the item tiles (1 to 4 on a keyboard) and SERVE (Space); the town's buttons step aside
--     (client/Exploring, attribute "BizShift").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Business")) :: any
local BizSpots = require(Shared:WaitForChild("BizSpots")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Vendors = require(Shared:WaitForChild("Vendors")) :: any
local Interiors = require(Shared:WaitForChild("Interiors")) :: any
local Storefront = require(Shared:WaitForChild("Storefront")) :: any

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Detail = require(script.Parent.Detail)
local TownLife = require(script.Parent.TownLife) :: any
local PeopleMotion = require(script.Parent.PeopleMotion) :: any
local InsidePeople = require(script.Parent.InsidePeople) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local BizWash = require(script.Parent.BizWash) :: any
local BizGarage = require(script.Parent.BizGarage) :: any
local BizDealer = require(script.Parent.BizDealer) :: any
local DoorBoard = require(script.Parent.DoorBoard) :: any

local Business = {}

local player = Players.LocalPlayer

local function myId(): number
	local ok, id = pcall(function()
		return player.UserId
	end)
	return if ok then id else 0
end

-- The kinds with places in the world so far, and those in city shops (their signs repainted).
Business.KINDS_BUILT = { "cart", "cafe", "wash", "diner", "garage", "dealer" }
Business.SHOP_KINDS = { "cafe", "diner" }
Business.ATTR = "BizShift" -- set while you're on shift (client/Exploring: the town's buttons step aside)
Business.OPEN_PROMPT = "BizOpenPrompt"
Business.LEASE_PROMPT = "BizLeasePrompt"
Business.HELP_PROMPT = "BizHelpPrompt" -- someone else's open business: join their shift
Business.TREAT_PROMPT = "BizTreatPrompt" -- ... or buy a treat there

local NEAR, NEAR_LOW = 260, 170 -- carts, boards and queues are built this close to the camera
local POSE_NEAR = 110 -- queues posed this close
local GOLD = Color3.fromHex("#ffd54f")

-- ---- Talking to the server ---------------------------------------------------------------------

local remote: RemoteFunction? = nil
function Business.ask(op: string, a: any?, b: any?, c: any?): any
	if not remote then
		local folder = ReplicatedStorage:FindFirstChild("Cartopia")
		remote = folder and folder:FindFirstChild("Biz") :: RemoteFunction?
	end
	if not remote then
		return { ok = false, why = "busy" }
	end
	local ok, res = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(op, a, b, c)
	end)
	return if ok and type(res) == "table" then res else { ok = false, why = "busy" }
end

-- Your own businesses, as the server last said (server/Business.view): { owned = { [kind] = {
-- name, color, named, kitchen, menu, decor, manager, till, stars, served, taken, spot } }, shift? }.
Business._view = nil :: any -- (the emulator's previews: a record to show instead)
function Business.mine(): any
	if Business._view then
		return Business._view
	end
	local raw = player:GetAttribute("Biz")
	if type(raw) == "string" then
		local ok, v = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(v) == "table" then
			v.owned = v.owned or {}
			return v
		end
	end
	return { owned = {} }
end

-- A spot's state from its attribute (server/Business.spotInfo): nil for FOR LEASE.
export type Info = { userId: number, color: number, open: boolean, waiting: number, order: { string }, stars: number, design: string?, symbol: string?, name: string }
function Business.info(kind: string, i: number): Info?
	local folder = ReplicatedStorage:FindFirstChild("BizSpots")
	local raw = folder and folder:GetAttribute(`{kind}_{i}`)
	if type(raw) ~= "string" then
		return nil
	end
	local uid, col, open, waiting, order, stars, design, symbol, name = string.match(raw, "^(%d+)|(%d+)|(%d)|(%d+)|([^|]*)|(%d)|(%w*),(%w*)|(.*)$")
	if not uid then
		return nil
	end
	local items = {}
	for id in string.gmatch(order :: string, "[^,]+") do
		table.insert(items, id)
	end
	return { userId = tonumber(uid) :: number, color = tonumber(col) :: number, open = open == "1", waiting = tonumber(waiting) :: number, order = items, stars = tonumber(stars) :: number, design = if design ~= "" then design else nil, symbol = if symbol ~= "" then symbol else nil, name = name :: string }
end

-- The first FOR LEASE spot of a kind in this server (for the menu's FIND button).
function Business.freeSpot(kind: string): number?
	for i = 1, #BizSpots.list(kind) do
		if not Business.info(kind, i) then
			return i
		end
	end
	return nil
end

local onShift: string? = nil

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			return s
		end
	end
end
Business.commas = commas

local function itemOf(kind: any, id: string): any
	for _, it in kind.items do
		if it.id == id then
			return it
		end
	end
	return nil
end

-- An item's picture on a tile or slot: its drawn icon (the garage's parts, client/GarageKit's) or
-- its emoji. props as for a label (Name, Size, Position, AnchorPoint, Transparency for a faint one).
local function itemIcon(it: any, parent: Instance, size: number, props: { [string]: any })
	if it and it.art then
		local GarageKit = require(script.Parent.GarageKit) :: any
		local faint = props.TextTransparency
		local g = GarageKit.icon(it.art, parent, size, { Name = props.Name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		if g:IsA("ImageLabel") then
			if faint then
				(g :: ImageLabel).ImageTransparency = faint
			end
			-- (Gold Rims: the drawn rims in gold.)
			if it.tint then
				(g :: ImageLabel).ImageColor3 = Color3.fromHex(it.tint)
			end
		end
		return
	end
	local p = table.clone(props)
	p.Text = if it then it.icon else "❔"
	p.Parent = parent
	Ui.emojiIcon(p)
end

-- The words on a sign for a business's name, in the case the sign had (all capitals, all small,
-- or as typed).
local function cased(original: string, name: string): string
	if string.upper(original) == original then
		return string.upper(name)
	elseif string.lower(original) == original then
		return string.lower(name)
	end
	return name
end

-- ---- Parts -------------------------------------------------------------------------------------

local function glow(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, t: number, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = colour
	p.Transparency = t
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local folder: Folder? = nil

local function groundAt(x: number, z: number, near: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	if folder then
		table.insert(skip, folder)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local ok, hit = pcall(function()
		return workspace:Raycast(Vector3.new(x, near + 12, z), Vector3.new(0, -30, 0), params)
	end)
	return if ok and hit then hit.Position.Y else nil
end

-- FOR LEASE: a doormat and a painted sandwich board (client/DoorBoard, as the homes' doors have)
-- under a floating sign, with E to open the menu on that business.
local function leaseBoard(parent: Instance, cf: CFrame, kind: any, signY: number?)
	DoorBoard.stand(parent, cf, { "FOR LEASE", string.upper(kind.name), "" })
	local anchor = glow(parent, "SignAnchor", Vector3.new(0.2, 0.2, 0.2), cf * CFrame.new(0, signY or 9.2, 0), GOLD, 1)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ForLease"
	gui.Size = UDim2.fromScale(10, 3.4)
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	if kind.id ~= "cart" then
		-- (A cafe's board stands under its shopfront's awning: drawn over it, and only near.)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 90
	end
	gui.Parent = anchor
	local function line(text: string, y: number, h: number, colour: Color3, font: Font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.FontFace = font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = colour
		l.TextStrokeColor3 = Color3.fromHex("#0d1b2a")
		l.TextStrokeTransparency = 0
		l.Parent = gui
		if font == Ui.TITLE then
			SignText.centre(l, "LuckiestGuy")
		end
	end
	line("FOR LEASE", 0, 0.58, GOLD, Ui.TITLE)
	line(`{kind.icon} {string.upper(kind.name)}`, 0.6, 0.4, Color3.new(1, 1, 1), Ui.BODY)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Business.LEASE_PROMPT
	prompt.ActionText = "Lease"
	prompt.ObjectText = kind.name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Kind", kind.id)
	local pad = glow(parent, "PromptAnchor", Vector3.new(0.2, 0.2, 0.2), cf * CFrame.new(0, 3, 0), GOLD, 1)
	prompt.Parent = pad
end

-- ---- The spots ---------------------------------------------------------------------------------

type Fig = { fig: any, phase: number, shown: boolean }
type Place = {
	kind: any,
	spot: any,
	frame: CFrame?, -- on the ground, once found (a cart's: x along it, +z its customers' side)
	model: Model?,
	said: string?, -- what it was built for (rebuilt when it changes)
	people: { Fig },
	bubble: BillboardGui?,
	inside: { a: number, b: number, sa: number, sb: number, st: number }?, -- a cafe's counter spots
	spa: any?, -- the car wash's spa (client/BizWash)
	garage: any?, -- the tuning garage's lift and customer car (client/BizGarage)
	dealer: any?, -- the dealership's floor cars and prompts (client/BizDealer)
}

local places: { Place } = {}

-- A cafe's counter: where its staff stand and where the queue's front customer waits.
local function counterOf(pl: Place): any
	if pl.inside then
		return pl.inside
	end
	local shop = pl.spot.shop
	local ok, _, spots = pcall(Interiors.unit, shop.kind, shop.w, pl.spot.seed, nil)
	local staff, front = nil, nil
	if ok and spots then
		for _, sp in spots do
			if sp.role == "staff" then
				staff = sp
				break
			end
		end
		if staff then
			for _, sp in spots do
				if sp.role ~= "staff" and not sp.seat and math.abs(sp.b - (staff.b - 5)) < 0.05 and math.abs(sp.a - staff.a) < 0.7 then
					front = sp
					break
				end
			end
		end
	end
	local sa, sb, st = if staff then staff.a else 0, if staff then staff.b else 20, if staff then staff.turn else math.pi
	pl.inside = { a = if front then front.a else sa, b = if front then front.b else sb - 5, sa = sa, sb = sb, st = st }
	return pl.inside
end

-- Where the queue's k-th customer stands (in the place's frame) and their turn.
local function queueSpot(pl: Place, k: number): (number, number, number)
	local row = BizSpots.ROW[pl.kind.id]
	if pl.kind.id == "dealer" then
		-- (The buyer at the sales desk facing it; anyone after them waiting in a row beside.)
		local b = BizSpots.DEALER_BUYER
		if k == 1 then
			return b[1], b[2], math.pi
		end
		return b[1] + 2.6 * (k - 1), b[2] + 2.4, math.pi
	end
	if row then
		-- (The car paying at the wash's kiosk, or up on the garage's lift.)
		return row.car[1], row.car[2], 0
	end
	if pl.kind.id == "cart" then
		-- The front one at the counter facing the cart; the rest in a line along the path behind
		-- them, each facing the front.
		local f = BizSpots.CART_FRONT
		if k == 1 then
			return f[1], f[2], math.pi
		end
		local st = BizSpots.CART_QUEUE_STEP
		return f[1] + st[1] * (k - 1), f[2] + 0.7 + st[2] * (k - 1), math.pi / 2
	end
	local c = counterOf(pl)
	-- In a line from the counter back toward the door, turning along the glass if it reaches it.
	local b = c.b - 2.6 * (k - 1)
	local a = c.a
	if b < 3 then
		a += 2.4 * (if c.a > 0 then -1 else 1)
		b = 3
	end
	return a, b, 0
end

-- Where the owner stands to serve (in the place's frame) and which way (a CFrame turn).
local function sellerSpot(pl: Place): (number, number, number)
	local row = BizSpots.ROW[pl.kind.id]
	if row then
		-- (By the wash's kiosk on its street side, facing the car at it; by the garage's lift.)
		return row.stand[1], row.stand[2], math.pi
	end
	if pl.kind.id == "cart" then
		return BizSpots.CART_SELLER[1], BizSpots.CART_SELLER[2], math.pi
	end
	local c = counterOf(pl)
	return c.sa, c.sb, c.st
end

local function shopFrame(pl: Place): CFrame
	local s = pl.spot
	return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
end

-- The cart's pieces as parts (shared/Vendors' cart with this business's sign).
local function buildCart(pl: Place, info: Info?)
	local Farmland = require(script.Parent.Farmland) :: any
	local m = Instance.new("Model")
	m.Name = "BizCart"
	local own
	if info then
		local c = Rules.COLORS[info.color] or Rules.COLORS[1]
		own = { text = string.upper(info.name), bg = c.bg, tc = c.tc, ts = c.ts }
	else
		own = { text = "FOR LEASE", bg = "#c62828", tc = "#ffd54f", ts = "#5a0f0f" }
	end
	local pieces = {}
	local winter = false
	pcall(function()
		winter = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON == "winter"
	end)
	Vendors.cart(pieces, "hotdog", 0, 0, 0, 0, winter, nil, own)
	for _, p in pieces do
		if p.w > 0 then
			local ok, part = pcall(Farmland.make, p, pl.frame :: CFrame)
			if ok and part then
				part.Parent = m
			end
		end
	end
	m.Parent = folder
	pl.model = m
end

local function dropPeople(pl: Place)
	for _, f in pl.people do
		pcall(function()
			f.fig.model:Destroy()
		end)
	end
	pl.people = {}
	if pl.bubble then
		pl.bubble.Parent:Destroy()
		pl.bubble = nil
	end
end

local function unbuild(pl: Place)
	pl.spa = nil
	pl.garage = nil
	pl.dealer = nil
	if pl.model then
		pl.model:Destroy()
		pl.model = nil
	end
	pl.said = nil
	dropPeople(pl)
end

-- The front customer's bubble: what they're ordering.
local function bubbleFor(pl: Place, items: { string })
	if #items == 0 then
		if pl.bubble then
			pl.bubble.Parent:Destroy()
			pl.bubble = nil
		end
		return
	end
	local a, b = queueSpot(pl, 1)
	-- (The garage's: under the door header, in front of the car on the lift, clear of its beam.)
	local at = if pl.kind.id == "garage" then (pl.frame :: CFrame) * CFrame.new(a, 9.4, b + 7.5) else (pl.frame :: CFrame) * CFrame.new(a, if pl.kind.id == "wash" then 9.5 else 7.2, b)
	local gui = pl.bubble
	if not gui then
		local anchor = glow(folder :: Folder, "OrderAnchor", Vector3.new(0.2, 0.2, 0.2), at, GOLD, 1)
		local g = Instance.new("BillboardGui")
		g.Name = "Order"
		g.LightInfluence = 0
		g.MaxDistance = 90
		-- (Inside a building: drawn over its beams and glass.)
		g.AlwaysOnTop = BizSpots.ROW[pl.kind.id] ~= nil and pl.kind.id ~= "wash"
		g.Parent = anchor
		local card = Instance.new("Frame")
		card.Name = "Card"
		card.Size = UDim2.fromScale(1, 1)
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		card.Parent = g
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = card
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.fromHex("#14213d")
		st.Parent = card
		local l = Instance.new("TextLabel") -- signtext: a picture, no letters
		l.Name = "Items"
		l.Text = "" -- (the order's icons, set below)
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.TextScaled = true
		l.Font = Enum.Font.BuilderSansBold
		l.Parent = card
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = l
		pl.bubble = g
		gui = g
	end
	local g = gui :: BillboardGui
	local icons = {}
	local art: string? = nil
	for _, id in items do
		local it = itemOf(pl.kind, id)
		table.insert(icons, if it then it.icon else "❔")
		art = art or (it and it.art)
	end
	g.Size = UDim2.fromScale(1.3 * #items + 0.7, 1.7)
	local l = g:FindFirstChild("Items", true) :: TextLabel
	-- (A garage part: its drawn picture, not the emoji.)
	l.Text = if art then "" else table.concat(icons, " ")
	local card = l.Parent :: Frame
	local pic = card:FindFirstChild("Art")
	if pic then
		pic:Destroy()
	end
	if art then
		local GarageKit = require(script.Parent.GarageKit) :: any
		local img = GarageKit.icon(art, card, 64, { Name = "Art", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		img.Size = UDim2.fromScale(0.62, 0.62)
		local tinted = nil
		for _, id in items do
			local it = itemOf(pl.kind, id)
			tinted = tinted or (it and it.tint)
		end
		if tinted and img:IsA("ImageLabel") then
			(img :: ImageLabel).ImageColor3 = Color3.fromHex(tinted)
		end
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.Parent = img
	end
	;(g.Parent :: BasePart).CFrame = at
end

-- The queue's customers: as many figures as are waiting (drawn as the townspeople).
local function fillQueue(pl: Place, waiting: number)
	waiting = math.clamp(waiting, 0, Rules.QUEUE)
	while #pl.people > waiting do
		local f = table.remove(pl.people, 1) :: Fig
		pcall(function()
			f.fig.model:Destroy()
		end)
	end
	while #pl.people < waiting do
		local n = #pl.people + 1
		local p = TownLife.person(`biz:{pl.kind.id}:{pl.spot.i}:{os.clock()}:{n}`, "", { 0, 0 })
		if p.type == "dog" or p.type == "jogger" then
			p.type = "walker"
		end
		local fig = TownLife.figure(p, pl.model or folder)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide = false
				x.CanTouch = false
				x.CanQuery = false
				x.CastShadow = false
			end
		end
		table.insert(pl.people, { fig = fig, phase = math.random() * 20, shown = true })
	end
end

-- Builds, refreshes or drops one spot's things for where the camera is.
local function refresh(pl: Place, eye: Vector3, reach: number)
	local s = pl.spot
	local near = (Vector3.new(s.x, eye.Y, s.z) - eye).Magnitude < reach
	if not near then
		if pl.model then
			unbuild(pl)
		end
		return
	end
	local info = Business.info(pl.kind.id, s.i)
	if not pl.frame then
		-- (On the ground under it, once the city is built there.)
		if pl.kind.id == "cart" then
			local y = groundAt(s.x, s.z, s.y + 6)
			if not y then
				return
			end
			pl.frame = CFrame.new(s.x, y, s.z) * CFrame.Angles(0, s.yaw, 0)
		else
			pl.frame = shopFrame(pl)
		end
	end
	local said = if info then `{info.userId}|{info.color}|{info.name}` else "lease"
	if said ~= pl.said then
		unbuild(pl)
		pl.said = said
		if pl.kind.id == "cart" then
			buildCart(pl, info)
		elseif pl.kind.id == "wash" then
			local m = Instance.new("Model")
			m.Name = "BizWash"
			m.Parent = folder
			pl.model = m
			BizWash.build(pl, info, m, Detail.low())
		elseif pl.kind.id == "garage" then
			local m = Instance.new("Model")
			m.Name = "BizGarage"
			m.Parent = folder
			pl.model = m
			BizGarage.build(pl, info, m, Detail.low())
		elseif pl.kind.id == "dealer" then
			local m = Instance.new("Model")
			m.Name = "BizDealer"
			m.Parent = folder
			pl.model = m
			BizDealer.build(pl, info, m, Detail.low())
		else
			local m = Instance.new("Model")
			m.Name = "BizCafe"
			m.Parent = folder
			pl.model = m
		end
		if not info and pl.model then
			-- FOR LEASE: the mat and board where the first customer would stand (a cart's) or by the door.
			local rx, rz = s.ring.x, s.ring.z
			if pl.kind.id == "cart" then
				local p = (pl.frame :: CFrame) * CFrame.new(BizSpots.CART_FRONT[1], 0, BizSpots.CART_FRONT[2] + 1.6)
				rx, rz = p.X, p.Z
			end
			local y = groundAt(rx, rz, (pl.frame :: CFrame).Position.Y + 2) or (pl.frame :: CFrame).Position.Y
			local at = CFrame.new(rx, y, rz) * CFrame.Angles(0, s.ring.yaw, 0)
			-- (A cart's sign over its umbrella.)
			leaseBoard(pl.model :: Model, at, pl.kind, if pl.kind.id == "cart" then 11.6 else nil)
		end
		if info and info.userId == myId() and pl.model then
			-- Your own: OPEN SHIFT at the counter.
			local a, b = sellerSpot(pl)
			local anchor = glow(pl.model :: Model, "OpenAnchor", Vector3.new(0.2, 0.2, 0.2), (pl.frame :: CFrame) * CFrame.new(a, 3, b), GOLD, 1)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = Business.OPEN_PROMPT
			prompt.ActionText = "Open shift"
			prompt.ObjectText = info.name
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = if pl.kind.id == "cart" then 9 else 12
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("Kind", pl.kind.id)
			prompt.Parent = anchor
		elseif info and pl.model then
			-- Someone else's: while it's open, help out on their shift (E) or buy a treat (F).
			local a, b = sellerSpot(pl)
			local anchor = glow(pl.model :: Model, "VisitAnchor", Vector3.new(0.2, 0.2, 0.2), (pl.frame :: CFrame) * CFrame.new(a, 3, b), GOLD, 1)
			local t = Rules.TREATS[pl.kind.id]
			local reach = if pl.kind.id == "cart" then 9 else 12
			local function add(name: string, action: string, object: string, key: Enum.KeyCode, pad: Enum.KeyCode, order: number)
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = name
				prompt.ActionText = action
				prompt.ObjectText = object
				prompt.KeyboardKeyCode = key
				prompt.GamepadKeyCode = pad
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = reach
				prompt.RequiresLineOfSight = false
				prompt.UIOffset = Vector2.new(0, order * 72)
				prompt.Enabled = false
				prompt:SetAttribute("Kind", pl.kind.id)
				prompt:SetAttribute("Spot", s.i)
				prompt:SetAttribute("Owner", info.userId)
				prompt.Parent = anchor
			end
			add(Business.HELP_PROMPT, "Help out", info.name, Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0)
			if t then
				add(Business.TREAT_PROMPT, `Buy {t.icon} {t.name}`, `💰 {commas(Rules.TREAT)}`, Enum.KeyCode.F, Enum.KeyCode.ButtonY, 1)
			end
		end
	end
	-- The queue and the order over it.
	local open = info ~= nil and info.open
	-- (The car wash's customers are cars, at its kiosk: client/BizWash.)
	-- (The garage's too, on its lift; the dealership's buyers are people at its desk.)
	fillQueue(pl, if open and info and (not BizSpots.ROW[pl.kind.id] or pl.kind.id == "dealer") then info.waiting else 0)
	if pl.kind.id == "wash" then
		BizWash.update(pl, info)
	elseif pl.kind.id == "garage" then
		BizGarage.update(pl, info)
	elseif pl.kind.id == "dealer" then
		local v = Business.mine()
		BizDealer.update(pl, info, info ~= nil and info.userId == myId(), v.drive)
	end
	bubbleFor(pl, if open and info then info.order else {})
	local prompt = pl.model and pl.model:FindFirstChild(Business.OPEN_PROMPT, true) :: ProximityPrompt?
	if prompt then
		prompt.Enabled = not open
	end
	-- (Visitors' prompts only while it's open, and not while you're on a shift yourself.)
	local visit = pl.model and pl.model:FindFirstChild("VisitAnchor")
	if visit then
		for _, p in visit:GetChildren() do
			if p:IsA("ProximityPrompt") then
				p.Enabled = open and not onShift
			end
		end
	end
end

-- ---- Signs on shops ----------------------------------------------------------------------------

-- Which cafes are someone's (by seed): their name and colour.
local owners: { [number]: { name: string, color: number, open: boolean, design: string?, symbol: string? } } = {}

local function paintSign(part: Instance)
	local seed = part:GetAttribute("Biz")
	if type(seed) ~= "number" then
		return
	end
	local o = owners[seed]
	for _, l in part:GetDescendants() do
		if l:IsA("TextLabel") then
			local orig = l:GetAttribute("BizText")
			if o then
				if orig == nil then
					l:SetAttribute("BizText", l.Text)
					l:SetAttribute("BizTc", l.TextColor3:ToHex())
					orig = l.Text
				end
				local c = Rules.COLORS[o.color] or Rules.COLORS[1]
				local name = cased(orig :: string, o.name)
				if part:GetAttribute("BizTall") then
					local letters = {}
					for ch in string.gmatch(string.gsub(string.upper(o.name), "[^%w]", ""), ".") do
						table.insert(letters, ch)
					end
					name = table.concat(letters, "\n")
				end
				l.Text = name
				l.TextColor3 = Color3.fromHex(c.tc)
				local st = l:FindFirstChildOfClass("UIStroke")
				if st then
					st.Color = Color3.fromHex(c.ts)
				end
			elseif orig ~= nil then
				l.Text = orig :: string
				local tc = l:GetAttribute("BizTc")
				if type(tc) == "string" then
					l.TextColor3 = Color3.fromHex(tc)
				end
				l:SetAttribute("BizText", nil)
				l:SetAttribute("BizTc", nil)
			end
		end
	end
end

-- A city shop's sign is solid pieces (shared/ShopSigns, tagged "BizSign" as they're built). While
-- someone owns the shop those are put by, out of sight, and a sign in the owner's name stands in
-- the same model, so it comes and goes with the shop's front.
local PUT_BY = Instance.new("Folder")
PUT_BY.Name = "ShopSignsPutBy"
PUT_BY.Parent = ReplicatedStorage
local putBy: { [BasePart]: Instance } = {} -- a piece put by: the model it belongs in
local clearing: { [Instance]: boolean } = {}
local ownSigns: { [number]: Model } = {}

local function spotOf(seed: number): any
	for _, id in Business.SHOP_KINDS do
		for _, s in BizSpots.list(id) do
			if s.seed == seed then
				return s
			end
		end
	end
	return nil
end

-- The shop your business stands in (its first spot, if it has none here yet), as shared/Storefront
-- takes one: at the origin, its front facing -z.
function Business.shopUnit(kind: string, spot: number?): any
	local list = BizSpots.list(kind)
	local s = list[spot or 1] or list[1]
	return { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = s.shop.w, seed = s.seed, kind = s.shop.kind, district = s.shop.district, nth = s.shop.nth }
end

local function shopSign(seed: number)
	local o = owners[seed]
	local was = ownSigns[seed]
	if was then
		was:Destroy()
		ownSigns[seed] = nil
	end
	if not o then
		for part, home in putBy do
			if part:GetAttribute("Biz") == seed then
				putBy[part] = nil
				part.Parent = home
			end
		end
		return
	end
	local host: Instance? = nil
	for _, part in CollectionService:GetTagged("BizSign") do
		if part:GetAttribute("Biz") == seed and not part:FindFirstChildOfClass("SurfaceGui") then
			local home = putBy[part] or part.Parent
			if not putBy[part] and home then
				putBy[part] = home
				part.Parent = PUT_BY
				if not clearing[home] then
					-- (The front goes when you leave: what was put by for it goes too.)
					clearing[home] = true
					home.Destroying:Once(function()
						clearing[home] = nil
						for p, h in putBy do
							if h == home then
								putBy[p] = nil
								p:Destroy()
							end
						end
					end)
				end
			end
			-- (In the model with the name's letters, not the one of fine detail, which comes and goes sooner.)
			if home and (not host or part.Name == "Letter" and home.Name == "Near") then
				host = home
			end
		end
	end
	local s = spotOf(seed)
	if not (host and s and s.shop) then
		return
	end
	local Farmland = require(script.Parent.Farmland) :: any
	local c = Rules.COLORS[o.color] or Rules.COLORS[1]
	local m = Instance.new("Model")
	m.Name = "OwnSign"
	local at = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
	for _, p in Storefront.ownSign({ kind = s.shop.kind, seed = seed, w = s.shop.w, district = s.shop.district, nth = s.shop.nth }, { name = o.name, tc = c.tc, bg = c.bg, design = o.design, symbol = o.symbol }) do
		p.sign = nil
		local part = Farmland.make(p, at)
		part.Parent = m
	end
	m.Parent = host
	ownSigns[seed] = m
end

-- (A front's pieces come one by one: its sign is changed once they're in.)
local due: { [number]: boolean } = {}
local function shopSignSoon(seed: number)
	if not due[seed] then
		due[seed] = true
		task.delay(0.2, function()
			due[seed] = nil
			shopSign(seed)
		end)
	end
end

-- A shop's insides (client/Interiors, "ShopInsides"): its staff stepping out while its owner serves.
local function paintInside(m: Instance)
	local seed = m:GetAttribute("Seed")
	if type(seed) ~= "number" then
		return
	end
	local o = owners[seed]
	InsidePeople.away[m] = if o and o.open then true else nil
end

local function repaint()
	local fresh: { [number]: any } = {}
	for _, id in Business.SHOP_KINDS do
		for i, s in BizSpots.list(id) do
			local info = Business.info(id, i)
			if info then
				fresh[s.seed] = { name = info.name, color = info.color, open = info.open, design = info.design, symbol = info.symbol }
			end
		end
	end
	local changed: { [number]: boolean } = {}
	for seed, o in fresh do
		local was = owners[seed]
		if not was or was.name ~= o.name or was.color ~= o.color or was.design ~= o.design or was.symbol ~= o.symbol or was.open ~= o.open then
			changed[seed] = true
		end
	end
	for seed in owners do
		if not fresh[seed] then
			changed[seed] = true
		end
	end
	owners = fresh
	if next(changed) == nil then
		return
	end
	for _, part in CollectionService:GetTagged("BizSign") do
		if changed[part:GetAttribute("Biz") :: any] then
			paintSign(part)
		end
	end
	for seed in changed do
		shopSign(seed)
	end
	local insides = workspace:FindFirstChild("ShopInsides")
	if insides then
		for _, m in insides:GetChildren() do
			if changed[m:GetAttribute("Seed") :: any] then
				paintInside(m)
			end
		end
	end
end

-- ---- Your shift --------------------------------------------------------------------------------

type Ui = { frame: Frame, order: Frame, tiles: { [string]: GuiObject }, status: TextLabel, earned: TextLabel, serve: TextButton, card: Frame?, buttons: Frame? }
local ui: Ui? = nil
local ctxRef: any = nil
local picks: { [number]: string } = {} -- what's in each slot of the order (by slot)

local function count(t: { [number]: string }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function pickList(): { string }
	local out = {}
	for _, id in picks do
		table.insert(out, id)
	end
	return out
end
local orderKey = ""
local serving = false
-- The diner's grill (shared/Business.GRILL_*): the patty's bar running since t0, then whether it
-- came off the green (sent with SERVE: off the green, no tip).
local grill: { t0: number, id: string, kind: any, order: { string } }? = nil
local grillOk: boolean? = nil
-- The tuning garage's bolts (shared/Business.BOLT_*): the part picked, its gauge running since t0,
-- the taps so far and how many were in the green. (Its result rides in grillOk: done or not.)
local bolt: { t0: number, id: string, kind: any, order: { string }, taps: number, tight: { boolean } }? = nil

local function placeOf(kind: string, i: number?): Place?
	for _, pl in places do
		if pl.kind.id == kind and pl.spot.i == i then
			return pl
		end
	end
	return nil
end


local drawRestock: (kind: any, own: any) -> ()
local serve: () -> ()
local driveTick: () -> ()

-- The shop the shift is at: your own, or (helping a friend) theirs, as the server sends it.
local function shopOf(v: any, kindId: string): any
	local sh = v.shift
	if sh and sh.helping then
		return { stock = sh.stock, kitchen = sh.kitchen or 0, spot = sh.spot, name = sh.owner, helping = true }
	end
	return v.owned[kindId]
end

-- Where a business's load comes from (shared/BizSpots.depot): food from Market Street, Auto Row's
-- from the Seaport.
local function depotName(kind: string): string
	return if BizSpots.usesParts(kind) then "Seaport Supply" else "Market St Supply"
end

-- The order's slots: each item asked for, filled in as you tap tiles.
local function drawOrder(kind: any, order: { string }?)
	if not ui then
		return
	end
	local box = ui.order
	for _, c in box:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if kind.id == "wash" and ui.card and ui.buttons then
		if order and #order > 0 then
			-- A car to wash: its job on the card (served once it's clean and dry).
			local v = Business.mine()
			local own = shopOf(v, kind.id)
			local mine = own and placeOf(kind.id, own.spot)
			BizWash.start(ui.card, ui.buttons, mine and BizWash.car(mine), own and own.kitchen or 0, function()
				picks = { "wash" }
				serve()
			end)
			return
		end
		BizWash.idle(ui.card, ui.buttons)
	end
	if kind.id == "dealer" and order and #order > 0 then
		-- The buyer's three clues to the car they want, and what to do now.
		local it = itemOf(kind, order[1])
		local clues = it and it.clues or {}
		local CW, gap = 168, 10
		local x0 = -(#clues * CW + (#clues - 1) * gap) / 2
		for k, clue in clues do
			Ui.text({ Name = `Clue{k}`, Text = clue, TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, x0 + (k - 1) * (CW + gap), 0, 4), Size = UDim2.fromOffset(CW, 36), Parent = box })
		end
		local d = Business.mine().drive
		local line = if not d then (if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Walk to the car they want and tap it" else "Walk to the car they want and press E")
			elseif d.done then "Selling…"
			elseif d.leg == 1 then "🏁 Drive to the flag down the street!"
			else "Bring it back to the TEST DRIVE bay!"
		Ui.text({ Name = "Do", Text = line, TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, TextColor3 = Color3.fromHex("#ffe27a"), Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 32), Parent = box })
		return
	end
	if not order or #order == 0 then
		local v = Business.mine()
		local own = shopOf(v, kind.id)
		-- (Restocking is the owner's: a friend helping just waits.)
		if own and not own.helping and (own.stock or kind.stock) < kind.stock * Rules.LOW then
			drawRestock(kind, own)
		else
			Ui.text({ Name = "Wait", Text = "Waiting for customers…", TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = box })
		end
		return
	end
	local n = #order
	local W = 70
	local gap = 10
	local x0 = -(n * W + (n - 1) * gap) / 2
	-- (The garage's job ticket: the part's name beside its slot, the pair centred.)
	local named = if kind.id == "garage" and n == 1 then itemOf(kind, order[1]) else nil
	if named then
		local NW = 190
		x0 = -(W + 14 + NW) / 2
		Ui.text({ Name = "PartName", Text = named.name, TextSize = 28, Stroke = 2.5, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, x0 + W + 14, 0.5, 0), Size = UDim2.fromOffset(NW, 40), Parent = box })
	end
	-- What they asked for (small, over each slot) and what you've put in it.
	for k, id in order do
		local it = itemOf(kind, id)
		local slot = Ui.new("TextButton", {
			Name = `Slot{k}`,
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0.5, x0 + (k - 1) * (W + gap), 0.5, 0),
			Size = UDim2.fromOffset(W, W),
			BackgroundColor3 = Ui.WHITE,
			Parent = box,
		}, { Ui.corner(18), Ui.stroke(3, Ui.LINE) })
		local got = picks[k]
		if got and got == id then
			-- Right: the item in its slot, on green.
			slot.BackgroundColor3 = Color3.fromHex("#d4f5c4")
			itemIcon(it, slot, 52, { Name = "Got", TextSize = 44, Size = UDim2.fromScale(1, 1) })
		elseif got then
			-- Wrong: what you put in, on red (tap it to take it out).
			local g = itemOf(kind, got)
			slot.BackgroundColor3 = Color3.fromHex("#ffd3d3")
			itemIcon(g, slot, 52, { Name = "Got", TextSize = 44, Size = UDim2.fromScale(1, 1) })
		else
			-- Still wanted: faint.
			itemIcon(it, slot, 48, { Name = "Want", TextSize = 40, Size = UDim2.fromScale(1, 1), TextTransparency = 0.5 })
		end
		Ui.onTap(slot, function()
			if picks[k] then
				picks[k] = nil
				pcall(Sfx.click)
				drawOrder(kind, order)
			end
		end)
	end
end

local function floatText(text: string, colour: string)
	if not ui then
		return
	end
	local l = Ui.text({ Name = "Float", Text = text, TextSize = 34, Stroke = 3, StrokeColor = Ui.LINE, TextColor3 = Color3.fromHex(colour), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(360, 44), Parent = ui.frame })
	task.spawn(function()
		for f = 1, 30 do
			l.Position = UDim2.new(0.5, 0, 0, -6 - f * 1.6)
			l.TextTransparency = math.max(0, (f - 18) / 12)
			local st = l:FindFirstChildOfClass("UIStroke")
			if st then
				st.Transparency = l.TextTransparency
			end
			task.wait(1 / 30)
		end
		l:Destroy()
	end)
end

local drawGrill: (kind: any) -> ()
local function stopGrill()
	local g = grill
	if not g then
		return
	end
	grill = nil
	local held = os.clock() - g.t0
	local ok = Rules.grillDone(held)
	local early = held / Rules.GRILL_TIME < Rules.GRILL_GREEN[1]
	grillOk = ok
	-- Into its slot, done or not (off the green it still goes out, without the tip).
	for k, want in g.order do
		if not picks[k] and want == g.id then
			picks[k] = g.id
			break
		end
	end
	pcall(if ok then Sfx.click else Sfx.error)
	if ui then
		floatText(if ok then "Perfect patty!" elseif early then "Undercooked!" else "Overcooked!", if ok then "#9cff8a" else "#ffb26b")
	end
	drawOrder(g.kind, g.order)
end

local drawBolt: () -> ()
-- One tap on the bolts' gauge: a bolt tightened (in the green or not); the last one puts the part on.
local function tighten()
	local b = bolt
	if not b then
		return
	end
	local ok = Rules.boltTight(os.clock() - b.t0)
	b.taps += 1
	table.insert(b.tight, ok)
	pcall(if ok then Sfx.click else Sfx.error)
	if b.taps < Rules.BOLTS then
		drawBolt()
		return
	end
	bolt = nil
	local all = true
	for _, t in b.tight do
		all = all and t
	end
	grillOk = all
	for k, want in b.order do
		if not picks[k] and want == b.id then
			picks[k] = b.id
			break
		end
	end
	if ui then
		floatText(if all then "Perfect fit!" else "A bolt's loose!", if all then "#9cff8a" else "#ffb26b")
	end
	drawOrder(b.kind, b.order)
end

local function tap(kind: any, id: string, order: { string }?)
	if not order or #order == 0 or serving then
		return
	end
	if grill then
		-- (While the patty's on, any tile or SERVE takes it off.)
		stopGrill()
		return
	end
	if bolt then
		-- (While the bolts are going on, any tile or SERVE tightens the next one.)
		tighten()
		return
	end
	local it = itemOf(kind, id)
	if it and it.bolt and table.find(order, id) and not table.find(picks, id) then
		bolt = { t0 = os.clock(), id = id, kind = kind, order = order, taps = 0, tight = {} }
		pcall(Sfx.click)
		drawBolt()
		return
	end
	if it and it.grill and table.find(order, id) and not table.find(picks, id) then
		grill = { t0 = os.clock(), id = id, kind = kind, order = order }
		pcall(Sfx.click)
		drawGrill(kind)
		return
	end
	if count(picks) >= #order then
		return
	end
	-- Into the first empty slot that wants it, else the first empty one (a wrong item).
	local into: number? = nil
	for k, want in order do
		if not picks[k] and want == id then
			into = k
			break
		end
	end
	if not into then
		for k = 1, #order do
			if not picks[k] then
				into = k
				break
			end
		end
	end
	if not into then
		return
	end
	picks[into] = id
	pcall(if order[into] == id then Sfx.click else Sfx.error)
	drawOrder(kind, order)
end

-- The grill's bar over the order: fills left to right; take the patty off in the green.
drawGrill = function(kind: any)
	if not ui then
		return
	end
	local box = ui.order
	for _, c in box:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local it = nil
	for _, x in kind.items do
		if x.grill then
			it = x
		end
	end
	Ui.text({ Name = "GrillTip", Text = `{if it then it.icon else ""}  Tap again when it's green!`, TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 30), Parent = box })
	local W = 380
	local bar = Ui.new("Frame", { Name = "Grill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.fromOffset(W, 30), BackgroundColor3 = Color3.fromHex("#2b1d14"), Parent = box }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
	local g0, g1 = Rules.GRILL_GREEN[1], Rules.GRILL_GREEN[2]
	Ui.new("Frame", { Name = "Green", Position = UDim2.new(g0, 0, 0, 3), Size = UDim2.new(g1 - g0, 0, 1, -6), BackgroundColor3 = Color3.fromHex("#5fd35a"), Parent = bar }, { Ui.round() })
	local fill = Ui.new("Frame", { Name = "Heat", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(0, 0, 1, -6), BackgroundColor3 = Color3.fromHex("#ff9a3c"), BackgroundTransparency = 0.35, Parent = bar }, { Ui.round() })
	local mark = Ui.new("Frame", { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 40), BackgroundColor3 = Ui.WHITE, Parent = bar }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
	local me = grill
	task.spawn(function()
		while grill and grill == me and mark.Parent ~= nil do
			local f = (os.clock() - (me :: any).t0) / Rules.GRILL_TIME
			if f >= 1.15 then
				-- Left on too long: off it comes, burnt.
				stopGrill()
				break
			end
			local k = math.clamp(f, 0, 1)
			mark.Position = UDim2.fromScale(k, 0.5)
			fill.Size = UDim2.new(k, -6 * k, 1, -6)
			task.wait()
		end
	end)
end

-- The bolts' gauge over the order: the part, a mark sweeping to and fro, the green middle, and the
-- four bolts (filled as they're tightened: green in the green, orange off it).
drawBolt = function()
	if not ui or not bolt then
		return
	end
	local b = bolt :: any
	local box = ui.order
	for _, c in box:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local it = itemOf(b.kind, b.id)
	Ui.text({ Name = "BoltTip", Text = "Tap in the green to tighten!", TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 30), Parent = box })
	-- The part, the gauge, then the bolts, in one row under the words.
	local PW, W, BW = 40, 196, 4 * 26 + 3 * 5
	local x0 = -(PW + 10 + W + 12 + BW) / 2
	local pic = Ui.new("Frame", { Name = "Part", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, x0, 0, 58), Size = UDim2.fromOffset(PW, PW), BackgroundTransparency = 1, Parent = box })
	itemIcon(it, pic, PW, { Name = "Icon", TextSize = 32, Size = UDim2.fromScale(1, 1) })
	local bar = Ui.new("Frame", { Name = "Gauge", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, x0 + PW + 10, 0, 58), Size = UDim2.fromOffset(W, 30), BackgroundColor3 = Color3.fromHex("#263238"), Parent = box }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
	local g0, g1 = Rules.BOLT_GREEN[1], Rules.BOLT_GREEN[2]
	Ui.new("Frame", { Name = "Green", Position = UDim2.new(g0, 0, 0, 3), Size = UDim2.new(g1 - g0, 0, 1, -6), BackgroundColor3 = Color3.fromHex("#5fd35a"), Parent = bar }, { Ui.round() })
	local mark = Ui.new("Frame", { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 40), BackgroundColor3 = Ui.WHITE, Parent = bar }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
	for k = 1, Rules.BOLTS do
		local done = b.tight[k]
		Ui.new("Frame", {
			Name = `Bolt{k}`,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0.5, x0 + PW + 10 + W + 12 + (k - 1) * 31, 0, 58),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = if done == nil then Color3.fromHex("#cfd8dc") elseif done then Color3.fromHex("#5fd35a") else Color3.fromHex("#ffa94d"),
			Parent = box,
		}, { Ui.round(), Ui.stroke(3, Ui.LINE) })
	end
	local me = bolt
	task.spawn(function()
		while bolt and bolt == me and mark.Parent ~= nil do
			mark.Position = UDim2.fromScale(Rules.boltAt(os.clock() - (me :: any).t0), 0.5)
			task.wait()
		end
	end)
end

-- Out of stock: a supply run (free) or a delivery, over the order; or the delivery's countdown.
drawRestock = function(kind: any, own: any)
	if not ui then
		return
	end
	local box = ui.order
	local v = Business.mine()
	if own.due then
		Ui.text({ Name = "Due", Text = `🚚  Delivery on its way!`, TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = box })
		return
	end
	if v.run and v.run.kind == kind.id then
		Ui.text({ Name = "Run", Text = if v.run.loaded then "📦  Drive the stock back!" else `🚚  Drive to {depotName(kind.id)}!`, TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = box })
		return
	end
	-- (The two buttons share the row left of the close button, clear of it by the tiles' gap.)
	local TW, gap = 84, 10
	local n = #kind.items
	local half = (n * TW + (n - 1) * gap + gap + 150) / 2
	local spanL, spanR = -half, half - 56 - gap
	-- (The car wash: across its car's card, the pair in its middle.)
	local top = 0
	if kind.id == "wash" then
		spanL, spanR, top = -186, 186, 44
	end
	local bw = math.min(210, (spanR - spanL - 12) / 2)
	local mid = (spanL + spanR) / 2
	local ts = if bw < 186 then 19 elseif bw < 200 then 20 else 22
	Ui.text({ Name = "Out", Text = if (own.stock or 0) <= 0 then "Out of stock!" else "Running low on stock!", TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, TextColor3 = Color3.fromHex("#ff8a80"), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, mid, 0, top), Size = UDim2.new(0, spanR - spanL, 0, 30), Parent = box })
	local runS = Ui.button({ Name = "SupplyRun", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, mid - 6, 0, top + 38), Size = UDim2.fromOffset(bw, 48), Parent = box }, "green", function()
		task.spawn(Business.restock, kind.id, "run")
	end, { radius = 16, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#1d6b22"), text = "🚚 SUPPLY RUN", textSize = ts, textStroke = 2.5, textStrokeColor = Color3.fromHex("#0f2a12") })
	local delS = Ui.button({ Name = "Deliver", AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, mid + 6, 0, top + 38), Size = UDim2.fromOffset(bw, 48), Parent = box }, "menu", function()
		task.spawn(Business.restock, kind.id, "deliver")
	end, { radius = 16, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00"), text = `DELIVER 💰 {commas(Rules.deliverCost(kind))}`, textSize = ts, textStroke = 2.5, textStrokeColor = Color3.fromHex("#5a3300") })
	local _ = runS
	local _d = delS
end

-- The shift's line (customers, stock and stars, then the takings) centred over the panel as one
-- group, or as far left of that as it takes to stay clear of an X at the line's end (xRight: that
-- X's left edge from the middle).
local function centreLine(status: TextLabel, earned: TextLabel, xRight: number?)
	local GAP = 20
	local a, b = Ui.textWidth(status.Text, 26), Ui.textWidth(earned.Text, 26)
	local mid = (a - b) / 2
	if xRight then
		mid = math.min(mid, xRight - 12 - b - GAP / 2)
	end
	mid = math.floor(mid + 0.5)
	status.Size = UDim2.new(0.5, mid - GAP / 2, 0, 32)
	earned.Position = UDim2.new(0.5, mid + GAP / 2, 0, 0)
end

local function buildUi(kind: any)
	local root = ctxRef.gui
	local W = 600
	local frame = Ui.new("Frame", { Name = "BizPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(W, 222), BackgroundTransparency = 1, Parent = root })
	-- Waiting customers and the shift's coins, over the order.
	local status = Ui.text({ Name = "Status", Text = "", TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0.5, -10, 0, 32), TextXAlignment = Enum.TextXAlignment.Right, Parent = frame })
	local earned = Ui.text({ Name = "Earned", Text = "", TextSize = 26, Stroke = 2.5, StrokeColor = Ui.LINE, TextColor3 = Color3.fromHex("#ffe27a"), Position = UDim2.new(0.5, 10, 0, 0), Size = UDim2.new(0.5, -10, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	if kind.id == "wash" then
		-- The car wash: the car's card (its job, client/BizWash), RINSE and DRY beside it, the X up
		-- by the takings.
		local CW, BW, G = 400, 150, 10
		local x0 = -(CW + G + BW) / 2
		-- (The card and buttons sit under the X with room: it overlapped RINSE's top. UI audit.)
		frame.Size = UDim2.fromOffset(W, 238)
		local card, buttons = BizWash.panel(frame, x0, 52, CW, 178, x0 + CW + G, BW)
		local exitS, exitF = Ui.button({ Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -x0, 0, 18), Size = UDim2.fromOffset(42, 42) }, "red", function()
			pcall(Sfx.click)
			task.spawn(Business.close)
		end, { radius = 21, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#8a1020") })
		exitS.Parent = frame
		Icons.draw("close", exitF, 18, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		ui = { frame = frame, order = card:FindFirstChild("Order") :: Frame, tiles = {}, status = status, earned = earned, serve = exitF :: any, card = card, buttons = buttons }
		return
	end
	local order = Ui.new("Frame", { Name = "Order", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 84), BackgroundTransparency = 1, Parent = frame })
	if kind.id == "dealer" then
		-- The dealership: no tiles (the cars are on the showroom floor), the X by the takings.
		frame.Size = UDim2.fromOffset(W, 138)
		order.Position = UDim2.fromOffset(0, 50) -- (clear of the X above its end)
		local exitS, exitF = Ui.button({ Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, 16), Size = UDim2.fromOffset(46, 46) }, "red", function()
			pcall(Sfx.click)
			task.spawn(Business.close)
		end, { radius = 23, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#8a1020") })
		exitS.Parent = frame
		Icons.draw("close", exitF, 20, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		ui = { frame = frame, order = order, tiles = {}, status = status, earned = earned, serve = exitF :: any }
		return
	end
	-- The tiles (1 to 4), SERVE and CLOSE along the foot.
	local tiles: { [string]: GuiObject } = {}
	local TW, gap = 84, 10
	local n = #kind.items
	local rowW = n * TW + (n - 1) * gap
	local left = -(rowW + gap + 150) / 2
	for k, it in kind.items do
		local sh, face = Ui.button({ Name = `Tile{k}`, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, left + (k - 1) * (TW + gap), 1, 0), Size = UDim2.fromOffset(TW, TW + 4), Parent = frame }, "menu", nil, { radius = 20, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00") })
		itemIcon(it, face, 58, { Name = "Icon", TextSize = 48, Size = UDim2.fromScale(1, 1) })
		Ui.text({ Name = "Key", Text = tostring(k), TextSize = 16, Stroke = 2, StrokeColor = Color3.fromHex("#5a3300"), Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(18, 18), Visible = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled, Parent = face })
		Ui.onTap(face :: any, function()
			local v = Business.mine()
			tap(kind, it.id, v.shift and v.shift.order)
		end)
		tiles[it.id] = sh
	end
	local serveS, serveF = Ui.button({ Name = "Serve", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, left + rowW + gap, 1, 0), Size = UDim2.fromOffset(150, TW + 4), Parent = frame }, "green", function()
		serve()
	end, { radius = 22, stroke = 3, drop = 5, strokeColor = Color3.fromHex("#1d6b22"), text = "SERVE", textSize = 30, textStroke = 3, textStrokeColor = Color3.fromHex("#0f2a12") })
	-- Close the shift.
	-- (Its right edge on SERVE's, its middle on the order row's.)
	local exitS, exitF = Ui.button({ Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, (rowW + gap + 150) / 2, 0, 36 + 42), Size = UDim2.fromOffset(56, 56) }, "red", function()
		pcall(Sfx.click)
		task.spawn(Business.close)
	end, { radius = 28, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#8a1020") })
	exitS.Parent = frame
	Icons.draw("close", exitF, 24, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	ui = { frame = frame, order = order, tiles = tiles, status = status, earned = earned, serve = serveF :: any }
	local _ = serveS
end

local function dropUi()
	grill = nil
	bolt = nil
	BizWash.stop()
	if ui then
		ui.frame:Destroy()
		ui = nil
	end
end

local function stars(n: number): string
	return string.rep("⭐", math.clamp(n, 1, 5))
end
Business.stars = stars

-- The panel's words and slots for the shift as it is now.
local lastShift: any = nil -- (the shift as last painted: its tally for the "Shift over!" toast)
local treatN: number? = nil -- (the visitors' treats seen so far this shift, so each new one is told)
local function paintShift()
	local v = Business.mine()
	local sh = v.shift
	if not sh then
		if onShift then
			-- However it ended (the X, or walking away), say what it made.
			local last = lastShift
			lastShift = nil
			if last and last.helping and (last.earned or 0) > 0 and ctxRef then
				ctxRef.toast(`Thanks for helping! 💰 {commas(last.earned)}`)
			elseif last and not last.helping and (last.served or 0) > 0 and ctxRef then
				ctxRef.toast(`Shift over! {last.served} served, 💰 {commas(last.earned or 0)}`)
			end
			treatN = nil
			onShift = nil
			picks = {}
			orderKey = ""
			dropUi()
			player:SetAttribute(Business.ATTR, nil)
		end
		return
	end
	local kind = Rules.kind(sh.kind)
	if not kind then
		return
	end
	lastShift = { served = sh.served, earned = sh.earned, helping = sh.helping ~= nil }
	-- (A visitor bought a treat here: who, and the owner's pay for it.)
	local tr = sh.treat
	if tr and treatN and tr.n ~= treatN and ctxRef then
		pcall(Sfx.coin)
		ctxRef.toast(if tr.paid then `{tr.who} bought a treat! +💰 {commas(Rules.TREAT)}` else `{tr.who} bought a treat!`)
	end
	treatN = if tr then tr.n else 0
	if onShift ~= sh.kind then
		dropUi()
		onShift = sh.kind
		picks = {}
		orderKey = "-" -- (never a real key: the first paint always draws the order row)
		buildUi(kind)
		player:SetAttribute(Business.ATTR, true)
	end
	if not ui then
		return
	end
	local own = shopOf(v, sh.kind)
	local stock = own and own.stock or kind.stock
	-- (Helping: whose shop it is, in place of its stars. Friends on yours: how many of you.)
	local tail = if sh.helping then `🤝 {sh.owner or ""}` else stars(own and own.stars or 3) .. (if (sh.crew or 0) > 0 then `   👥 {sh.crew + 1}` else "")
	Ui.setText(ui.status, if sh.away then "Come back to serve!" else `🧍 {sh.waiting}   📦 {stock}   {tail}`)
	ui.status.TextColor3 = if stock < kind.stock * Rules.LOW then Color3.fromHex("#ff8a80") else Ui.WHITE
	Ui.setText(ui.earned, `💰 {commas(sh.earned or 0)}`)
	centreLine(ui.status, ui.earned, if sh.kind == "wash" then 280 - 42 elseif sh.kind == "dealer" then 300 - 46 else nil)
	local dv = v.drive
	local dk = if dv then `:{dv.leg}{if dv.done then "d" else ""}` else ""
	local key = if sh.order then table.concat(sh.order, ",") .. `:{sh.served}` .. dk else `none:{stock}:{own and own.due and 1 or 0}:{if v.run then (if v.run.loaded then 2 else 1) else 0}`
	if key ~= orderKey then
		orderKey = key
		picks = {}
		grill, grillOk, bolt = nil, nil, nil
		drawOrder(kind, sh.order)
	end
end

serve = function()
	local v = Business.mine()
	local sh = v.shift
	if serving or not sh or not sh.order then
		return
	end
	if grill then
		stopGrill()
		return
	end
	if bolt then
		tighten()
		return
	end
	if count(picks) < #sh.order then
		pcall(Sfx.error)
		return
	end
	serving = true
	task.spawn(function()
		local done = grillOk == true
		local res = Business.ask("serve", pickList(), done)
		if not res.ok and res.why == "quick" then
			task.wait(0.4)
			res = Business.ask("serve", pickList(), done)
		end
		grillOk = nil
		serving = false
		if res.ok and type(res.data) == "table" then
			local r = res.data
			if r.right then
				pcall(Sfx.coin)
				floatText(if r.share >= 0.7 then `+{commas(r.coins)} 💰  BIG TIP!` elseif r.share > 0 then `+{commas(r.coins)} 💰  TIP!` elseif r.fresh then `+{commas(r.coins)} 💰  FRESH!` else `+{commas(r.coins)} 💰`, "#ffe27a")
			else
				pcall(Sfx.error)
				floatText(`Wrong order!  +{commas(r.coins)} 💰`, "#ff8a80")
			end
			picks = {}
		end
		paintShift()
	end)
end

-- Opens the shift at your business: you step behind the counter.
function Business.open(kind: string)
	local v = Business.mine()
	local own = v.owned[kind]
	local pl = own and placeOf(kind, own.spot)
	local res = Business.ask("open", kind)
	if not res.ok then
		if ctxRef then
			ctxRef.toast(if res.why == "far" then "Stand at your counter to open" elseif res.why == "full" then "No free spot in this server" else "Try again")
		end
		return
	end
	if pl and pl.frame then
		local a, b, turn = sellerSpot(pl)
		local c = player.Character
		if c then
			local at = (pl.frame :: CFrame) * CFrame.new(a, 3.2, b) * CFrame.Angles(0, turn + (if kind == "cart" then 0 else math.pi), 0)
			c:PivotTo(at)
		end
	end
	pcall(Sfx.equip)
end

-- Joins a friend's open shift at their counter: their customers, your pay.
local HELP_WHY = { far = "Walk up to the counter", ["crew full"] = "Their crew is full", closed = "They just closed", none = "Try again", busy = "Try again" }
function Business.help(ownerId: any)
	local res = Business.ask("help", ownerId)
	if not res.ok then
		if ctxRef then
			ctxRef.toast(HELP_WHY[res.why or "busy"] or "Try again")
		end
		pcall(Sfx.error)
		return
	end
	pcall(Sfx.equip)
end

-- Buys a treat at someone else's open business (the owner is paid the same by the game).
local TREAT_WHY = { far = "Walk up to the counter", closed = "They just closed", coins = "", none = "Try again", busy = "Try again" }
function Business.treat(kind: string, i: any)
	local res = Business.ask("treat", kind, i)
	local t = Rules.TREATS[kind]
	if not ctxRef or not t then
		return
	end
	if not res.ok then
		-- (Short of coins: the game's own "need more coins" card has said so.)
		local why = TREAT_WHY[res.why or "busy"] or "Try again"
		if why ~= "" then
			ctxRef.toast(why)
		end
		pcall(Sfx.error)
		return
	end
	pcall(Sfx.coin)
	ctxRef.toast(`{t.icon} {t.name}! {t.line}`)
end

-- The dealership's test drive in floor car `carId` (its "Test drive" prompt).
local DRIVE_WHY = { far = "Walk back to your showroom", none = "No buyer yet", driving = "Already on a test drive", done = "Already on a test drive", busy = "Try again", closed = "Open your shift first" }
function Business.drive(carId: any)
	local res = Business.ask("drive", carId)
	if not ctxRef then
		return
	end
	if not res.ok then
		ctxRef.toast(DRIVE_WHY[res.why or "busy"] or "Try again")
		pcall(Sfx.error)
		return
	end
	pcall(Sfx.click)
	paintShift()
end

function Business.close()
	local res = Business.ask("close")
	if res.ok and type(res.data) == "table" and lastShift then
		lastShift = { served = res.data.served, earned = res.data.earned }
	end
	paintShift()
end

-- ---- Restocking (part 2) ------------------------------------------------------------------------
-- A delivery (paid, lands in DELIVER_TIME) or a supply run: the GPS line to Market St Supply, stop
-- the car at its kerb to load (crates on your roof), then the line back to your business's kerb.
local RESTOCK_WHY = {
	full = "Already fully stocked",
	coming = "A delivery's already on its way",
	coins = "Not enough coins",
	running = "You're on a supply run",
	far = "Stop your car at the glowing spot",
	quick = "Drive the stock back first",
	empty = "Load up at the supply depot first",
	none = "Try again",
	busy = "Try again",
}

function Business.restock(kind: string, how: string)
	local res = if how == "deliver" then Business.ask("deliver", kind) else Business.ask("supply", kind, "start")
	if not ctxRef then
		return
	end
	if not res.ok then
		ctxRef.toast(RESTOCK_WHY[res.why or "busy"] or "Try again")
		pcall(Sfx.error)
		return
	end
	-- (No toast: the panel's order row says it at once, where a toast would cover the bubbles.)
	pcall(Sfx.equip)
end

type Run = { key: string, card: Frame?, text: TextLabel?, crates: Model?, held: number?, asking: boolean }
local run: Run = { key = "", asking = false }

local function lazy(name: string): any
	local ok, m = pcall(function()
		return require(script.Parent:WaitForChild(name, 5)) :: any
	end)
	return if ok then m else nil
end

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- The run's card in the top-centre stack: where to drive, and a cross to call it off.
local function runCard(text: string)
	local Hud = lazy("RacewayHud")
	if run.card and run.text then
		Ui.setText(run.text, text)
		return
	end
	local root = hudRoot()
	if not root then
		return
	end
	local shadow, face = Ui.shadowed({ Name = "SupplyCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(420, 64), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	Ui.emojiIcon({ Name = "Icon", Text = "🚚", TextSize = 34, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(48, 64), ZIndex = 21, Parent = face })
	local label = Ui.text({ Name = "Where", Text = text, TextSize = 22, Stroke = 2.5, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(64, 0), Size = UDim2.new(1, -124, 1, 0), ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 14, Parent = label })
	label.TextScaled = true
	local xS, xF = Ui.button({ Name = "Cancel", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(40, 40), ZIndex = 22, Parent = face }, "red", function()
		pcall(Sfx.click)
		local v = Business.mine()
		if v.run then
			task.spawn(Business.ask, "supply", v.run.kind, "cancel")
		end
	end, { radius = 20, stroke = 2.5, drop = 3, strokeColor = Color3.fromHex("#8a1020") })
	Icons.draw("close", xF, 18, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local _ = xS
	run.card, run.text = shadow, label
	if Hud then
		pcall(Hud.layout)
	end
end

local function dropCard()
	if run.card then
		run.card:Destroy()
		run.card, run.text = nil, nil
		local Hud = lazy("RacewayHud")
		if Hud then
			pcall(Hud.layout)
		end
	end
end

-- Food crates strapped to your car's roof while it carries the load (only you see them).
local CRATE = { Color3.fromHex("#a8743f"), Color3.fromHex("#93622f") }
local PRODUCE = { "#e74c3c", "#f39c12", "#7bc043", "#f1c40f" }
-- The car the player drives and a part of it to measure from. Cars ride inside the character
-- (character.Car, "Driving" attribute), so Humanoid.SeatPart is nil while driving.
local function drivenCar(): (Model?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local car = character:FindFirstChild("Car")
	if car and car:IsA("Model") then
		local body = car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart", true)
		if body then
			return car, body
		end
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat then
		return seat:FindFirstAncestorOfClass("Model"), seat
	end
	if player:GetAttribute("Driving") == true then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return nil, root
		end
	end
	return nil, nil
end

local function strapCrates(car: Model)
	if run.crates then
		return
	end
	local cf, size = car:GetBoundingBox()
	local m = Instance.new("Model")
	m.Name = "SupplyCrates"
	-- (Along the car: its bounding box's longer side.)
	local turn = if size.X > size.Z then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
	local base = cf * CFrame.new(0, size.Y / 2 + 0.05, 0) * turn
	local anchor: BasePart? = nil
	local _, body = drivenCar()
	local root = body and body.AssemblyRootPart
	local function piece(name: string, sz: Vector3, at: CFrame, colour: Color3, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.CFrame = base * at
		p.Color = colour
		p.Material = mat or Enum.Material.WoodPlanks
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		p.Anchored = false
		p.Parent = m
		if root then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, p
			w.Parent = p
		end
		anchor = anchor or p
		return p
	end
	-- Two rails, three crates with their slats, fruit showing over the tops, two straps.
	for _, x in { -1.6, 1.6 } do
		piece("Rail", Vector3.new(0.25, 0.25, 4.2), CFrame.new(x, 0.12, 0), Color3.fromHex("#2b2f36"), Enum.Material.Metal)
	end
	for k, z in { -1.3, 1.3 } do
		piece("Crate", Vector3.new(2.6, 1.3, 2.2), CFrame.new(0, 0.9, z), CRATE[k])
		for _, y in { 0.55, 1.2 } do
			piece("Slat", Vector3.new(2.7, 0.18, 2.3), CFrame.new(0, y, z), CRATE[3 - k])
		end
		for f = 0, 3 do
			local ball = piece("Fruit", Vector3.new(0.6, 0.6, 0.6), CFrame.new(-0.8 + f * 0.55, 1.62, z + (f % 2) * 0.5 - 0.25), Color3.fromHex(PRODUCE[(f + k) % #PRODUCE + 1]), Enum.Material.SmoothPlastic)
			ball.Shape = Enum.PartType.Ball
		end
	end
	piece("Crate", Vector3.new(2.2, 1.1, 2.0), CFrame.new(0, 2.15, 0), CRATE[1])
	for _, z in { -1.3, 1.3 } do
		piece("Strap", Vector3.new(2.8, 0.12, 0.3), CFrame.new(0, 2.25, z * 0.6), Color3.fromHex("#e8572e"), Enum.Material.Fabric)
	end
	if anchor then
		m.PrimaryPart = anchor
	end
	m.Parent = car
	run.crates = m
end

local function unstrap()
	if run.crates then
		run.crates:Destroy()
		run.crates = nil
		-- (The car you see is client/CarDrive's copy, workspace.DrivenCar, which picks up parts
		-- added to the car but not ones taken off: the copied crates go too.)
		local shown = workspace:FindFirstChild("DrivenCar")
		local copied = shown and shown:FindFirstChild("SupplyCrates", true)
		if copied then
			copied:Destroy()
		end
	end
end

-- Market St Supply on its sidewalk (shared/BizSpots.depot): a pallet of produce crates, a sack
-- trolley, stacked crates by the kerb and a framed board facing the street. Built near the camera.
BizSpots.DEPOT_PROPS = { pallet = { 7.5, 0.6 }, stack = { 11, 0.4 }, board = { -7.5, 1.2 }, top = { -16, 3 } }
-- (Seaport Supply's board by the kerb's middle: dock posts stand where Market Street's would.)
BizSpots.DEPOT_PROPS_PARTS = { pallet = { 7.5, 0.6 }, stack = { 11, 0.4 }, board = { 1, 1.2 } }
-- (sort "parts": Seaport Supply, Auto Row's: wash soap, wax and parts in the crates, a navy board.)
local depotModels: { [string]: Model } = {}
local topBoard: SurfaceGui? = nil -- the TOP BUSINESS board's words, while it's built
local lastBoard: string? = nil
local function buildDepot(st: any, sort: string?): Model
	local parts = sort == "parts"
	local frame = CFrame.new(st.x, st.y, st.z) * CFrame.Angles(0, st.yaw, 0)
	local m = Instance.new("Model")
	m.Name = if parts then "SeaportSupply" else "MarketStSupply"
	local function piece(name: string, sz: Vector3, at: CFrame, hex: string, mat: Enum.Material?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.CFrame = at
		p.Color = Color3.fromHex(hex)
		p.Material = mat or Enum.Material.WoodPlanks
		p.Anchored = true
		p.CanCollide = name == "Pallet" or name == "Crate"
		p.CanQuery, p.CanTouch = false, false
		p.Parent = m
		return p
	end
	-- A crate: slatted sides, corner posts, produce heaped on top.
	local fruitSets = { { "#e74c3c", "#c0392b" }, { "#f39c12", "#e67e22" }, { "#7bc043", "#5a9e2f" }, { "#f1c40f", "#e1b12c" } }
	local function crate(at: CFrame, k: number, full: boolean)
		piece("Crate", Vector3.new(2.4, 1.5, 1.8), at * CFrame.new(0, 0.75, 0), "#b07a45")
		for _, y in { 0.35, 0.8, 1.25 } do
			piece("Slat", Vector3.new(2.5, 0.2, 1.9), at * CFrame.new(0, y, 0), "#946234")
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				piece("Post", Vector3.new(0.22, 1.56, 0.22), at * CFrame.new(sx * 1.16, 0.78, sz * 0.86), "#7a4f27")
			end
		end
		if full and parts then
			-- Jugs of wash soap and wax, capped, in rows.
			local jugs = { "#29b6f6", "#ec407a", "#ffca28", "#66bb6a" }
			for f = 0, 5 do
				local c = jugs[(k + f) % #jugs + 1]
				local jat = at * CFrame.new(-0.75 + (f % 3) * 0.75, 1.55, -0.35 + math.floor(f / 3) * 0.7)
				piece("Jug", Vector3.new(0.55, 0.8, 0.45), jat * CFrame.new(0, 0.1, 0), c, Enum.Material.SmoothPlastic)
				piece("JugCap", Vector3.new(0.22, 0.16, 0.22), jat * CFrame.new(0.1, 0.58, 0), "#f5f5f5", Enum.Material.SmoothPlastic)
			end
		elseif full then
			local set = fruitSets[(k - 1) % #fruitSets + 1]
			for f = 0, 5 do
				local b = piece("Fruit", Vector3.new(0.62, 0.62, 0.62), at * CFrame.new(-0.75 + (f % 3) * 0.75, 1.6 + (if f >= 3 then 0.12 else 0), -0.35 + math.floor(f / 3) * 0.7), set[f % 2 + 1], Enum.Material.SmoothPlastic)
				b.Shape = Enum.PartType.Ball
			end
		end
	end
	-- The pallet: three bearers, the deck boards, four crates on it.
	local P = if sort == "parts" then BizSpots.DEPOT_PROPS_PARTS else BizSpots.DEPOT_PROPS
	local pal = frame * CFrame.new(P.pallet[1], 0, P.pallet[2])
	for _, x in { -1.6, 0, 1.6 } do
		piece("Bearer", Vector3.new(0.5, 0.4, 3.4), pal * CFrame.new(x, 0.2, 0), "#8c6239")
	end
	for z = -1.4, 1.41, 0.7 do
		piece("Pallet", Vector3.new(3.8, 0.14, 0.55), pal * CFrame.new(0, 0.47, z), "#c49a6c")
	end
	crate(pal * CFrame.new(-0.9, 0.54, -0.65), 1, true)
	crate(pal * CFrame.new(-0.9, 0.54, 0.65) * CFrame.Angles(0, math.pi, 0), 2, true)
	crate(pal * CFrame.new(0.95, 0.54, 0) * CFrame.Angles(0, math.pi / 2, 0), 3, false)
	crate(pal * CFrame.new(0.95, 2.1, 0) * CFrame.Angles(0, math.pi / 2, 0), 4, true)
	-- A stack of empties by the kerb, and the sack trolley leaning on it.
	local stk = frame * CFrame.new(P.stack[1], 0, P.stack[2]) * CFrame.Angles(0, 0.2, 0)
	crate(stk, 1, false)
	crate(stk * CFrame.new(0, 1.56, 0) * CFrame.Angles(0, 0.15, 0), 2, true)
	local tr = stk * CFrame.new(1.9, 0, 0.2) * CFrame.Angles(0, -0.3, 0)
	for _, sx in { -1, 1 } do
		piece("TrolleyRail", Vector3.new(0.14, 3.4, 0.14), tr * CFrame.new(sx * 0.6, 1.75, 0.35) * CFrame.Angles(-0.18, 0, 0), "#d83a2e", Enum.Material.Metal)
		local w = piece("Wheel", Vector3.new(0.3, 0.9, 0.9), tr * CFrame.new(sx * 0.75, 0.45, 0.05), "#1b1b1b", Enum.Material.Rubber)
		w.Shape = Enum.PartType.Cylinder
	end
	piece("TrolleyToe", Vector3.new(1.4, 0.1, 0.7), tr * CFrame.new(0, 0.12, -0.25), "#9aa0a6", Enum.Material.Metal)
	piece("TrolleyBar", Vector3.new(1.3, 0.14, 0.14), tr * CFrame.new(0, 3.3, 0.95), "#d83a2e", Enum.Material.Metal)
	-- The board: on two posts, framed, its words facing the street (a part's front is its -Z).
	local bd = frame * CFrame.new(P.board[1], 0, P.board[2]) * CFrame.Angles(0, math.pi, 0)
	local W, H, LIFT = 6.2, 3.4, 2.2
	for _, sx in { -1, 1 } do
		piece("BoardFoot", Vector3.new(1, 0.25, 1), bd * CFrame.new(sx * (W / 2 + 0.2), 0.125, 0), "#9a9890", Enum.Material.Concrete)
		piece("BoardPost", Vector3.new(0.3, LIFT + H + 0.2, 0.3), bd * CFrame.new(sx * (W / 2 + 0.2), 0.25 + (LIFT + H + 0.2) / 2, 0), "#2f3a33", Enum.Material.Metal)
		piece("BoardCap", Vector3.new(0.44, 0.16, 0.44), bd * CFrame.new(sx * (W / 2 + 0.2), 0.25 + LIFT + H + 0.28, 0), "#1c2420", Enum.Material.Metal)
	end
	local mid = 0.25 + LIFT + H / 2
	piece("BoardFrame", Vector3.new(W + 0.3, H + 0.3, 0.3), bd * CFrame.new(0, mid, 0.06), if parts then "#102347" else "#1f4d2e", Enum.Material.Metal)
	local face = piece("Board", Vector3.new(W - 0.2, H - 0.2, 0.06), bd * CFrame.new(0, mid, -0.12), if parts then "#1d4f8f" else "#2e7d47", Enum.Material.SmoothPlastic)
	face.CastShadow = false
	piece("Awning", Vector3.new(W + 0.7, 0.18, 0.9), bd * CFrame.new(0, mid + H / 2 + 0.3, -0.2) * CFrame.Angles(0.25, 0, 0), "#f2f2ea", Enum.Material.Fabric)
	local g = Instance.new("SurfaceGui")
	g.Name = "Words"
	g.Face = Enum.NormalId.Front
	g.CanvasSize = Vector2.new(560, 300)
	g.LightInfluence = 0.2
	g.MaxDistance = 220
	g.Parent = face
	local function words(text: string, y: number, h: number, size: number, hex: string)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(16, y)
		l.Size = UDim2.new(1, -32, 0, h)
		l.Text = text
		l.TextScaled = true
		l.FontFace = Ui.TITLE
		l.TextColor3 = Color3.fromHex(hex)
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = size
		c.Parent = l
		-- (A real outline, as the game's other boards, and Luckiest Guy's high capitals centred.)
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromHex(if parts then "#0b1a33" else "#0d2414")
		st.Thickness = SignText.outline(h, 6)
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
		l.Parent = g
		if not string.find(text, "[\128-\255]") then
			SignText.centre(l, "LuckiestGuy")
		end
	end
	words(if parts then "SEAPORT" else "MARKET ST", 24, 110, 104, "#ffffff")
	words("SUPPLY", 132, 110, 104, "#ffe27a")
	words(if parts then "🧽 🧴 ⚙️ 🔧" else "🍎 🥕 🍋 🥬", 238, 50, 44, "#ffffff")
	if not parts and P.top then
		-- The TOP BUSINESS board (bragging, no prize): this week's coins taken, the top six, on a
		-- tall framed board on two posts beside the supply board, facing the street.
		local tb = frame * CFrame.new(P.top[1], 0, P.top[2]) * CFrame.Angles(0, math.pi, 0)
		local TW, TH, TL = 7.6, 7.2, 1.6
		for _, sx in { -1, 1 } do
			piece("TopFoot", Vector3.new(1.1, 0.25, 1.1), tb * CFrame.new(sx * (TW / 2 + 0.25), 0.125, 0), "#9a9890", Enum.Material.Concrete)
			piece("TopPost", Vector3.new(0.34, TL + TH + 0.3, 0.34), tb * CFrame.new(sx * (TW / 2 + 0.25), 0.25 + (TL + TH + 0.3) / 2, 0), "#1a2a44", Enum.Material.Metal)
			piece("TopCap", Vector3.new(0.5, 0.18, 0.5), tb * CFrame.new(sx * (TW / 2 + 0.25), 0.25 + TL + TH + 0.39, 0), "#0f1a2c", Enum.Material.Metal)
		end
		local tmid = 0.25 + TL + TH / 2
		piece("TopFrame", Vector3.new(TW + 0.4, TH + 0.4, 0.34), tb * CFrame.new(0, tmid, 0.06), "#b8860b", Enum.Material.Metal)
		piece("TopBack", Vector3.new(TW + 0.2, TH + 0.2, 0.2), tb * CFrame.new(0, tmid, 0.3), "#1a2a44", Enum.Material.Metal)
		local tface = piece("TopBoard", Vector3.new(TW - 0.2, TH - 0.2, 0.06), tb * CFrame.new(0, tmid, -0.14), "#14284a", Enum.Material.SmoothPlastic)
		tface.CastShadow = false
		-- (The crest on top carries a trophy, both sides.)
		local crest = piece("TopCrest", Vector3.new(2.4, 1.3, 0.3), tb * CFrame.new(0, tmid + TH / 2 + 0.75, 0.06), "#b8860b", Enum.Material.Metal)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local cg = Instance.new("SurfaceGui")
			cg.Face = face
			cg.CanvasSize = Vector2.new(240, 130)
			cg.LightInfluence = 0.2
			cg.MaxDistance = 220
			local t = Instance.new("TextLabel") -- signtext: a picture, no letters
			t.Name = "Trophy"
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Text = "🏆"
			t.TextScaled = true
			t.Parent = cg
			cg.Parent = crest
		end
		local tg = Instance.new("SurfaceGui")
		tg.Name = "TopRows"
		tg.Face = Enum.NormalId.Front
		tg.CanvasSize = Vector2.new(560, 540)
		tg.LightInfluence = 0.2
		tg.MaxDistance = 220
		tg.Parent = tface
		local function cell(parent: Instance, text: string, x: number, y: number, w: number, h: number, size: number, hex: string, align: Enum.TextXAlignment?): TextLabel
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromOffset(x, y)
			l.Size = UDim2.fromOffset(w, h)
			l.Text = text
			l.TextScaled = true
			l.FontFace = Ui.TITLE
			l.TextColor3 = Color3.fromHex(hex)
			l.TextXAlignment = align or Enum.TextXAlignment.Center
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = size
			c.Parent = l
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromHex("#081326")
			st.Thickness = SignText.outline(h, 5)
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.Parent = l
			SignText.centre(l, "LuckiestGuy")
			l.Parent = parent
			return l
		end
		cell(tg, "TOP BUSINESS", 16, 14, 528, 78, 72, "#ffd23f")
		cell(tg, "THIS WEEK", 16, 92, 528, 40, 36, "#ffffff")
		local medals = { "#ffd23f", "#d7dee6", "#e39a5a" }
		for i = 1, Rules.BOARD_TOP do
			local row = Instance.new("Frame")
			row.Name = `Row{i}`
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.BackgroundTransparency = if i % 2 == 1 then 0.9 else 1
			row.BorderSizePixel = 0
			row.Position = UDim2.fromOffset(16, 142 + (i - 1) * 64)
			row.Size = UDim2.fromOffset(528, 60)
			row.Visible = false
			row.Parent = tg
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(0, 14)
			rc.Parent = row
			cell(row, tostring(i), 6, 8, 50, 44, 40, medals[i] or "#9fb2c8").Name = "Rank"
			cell(row, "", 66, 10, 270, 40, 34, "#ffffff", Enum.TextXAlignment.Left).Name = "Who"
			cell(row, "", 340, 10, 176, 40, 34, "#7fe0a8", Enum.TextXAlignment.Right).Name = "Coins"
		end
		local none = cell(tg, "Serve customers at your business to get on the board!", 40, 250, 480, 120, 34, "#cfe0f0")
		none.Name = "Empty"
		none.TextWrapped = true
		topBoard = tg
		lastBoard = nil
	end
	m.Parent = folder
	return m
end

-- This week's TOP BUSINESS rows (server/Business puts them on the remotes folder as JSON).
local function writeTopBoard()
	local g = topBoard
	if not g or not g.Parent then
		return
	end
	local rem = ReplicatedStorage:FindFirstChild("Cartopia")
	local raw = rem and rem:GetAttribute(Rules.BOARD_ATTR)
	local text = if type(raw) == "string" then raw else "[]"
	if text == lastBoard then
		return
	end
	lastBoard = text
	local ok, list = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if not ok or type(list) ~= "table" then
		list = {}
	end
	for i = 1, Rules.BOARD_TOP do
		local row = g:FindFirstChild(`Row{i}`) :: Frame?
		local e = list[i]
		if row then
			row.Visible = type(e) == "table"
			if type(e) == "table" then
				(row :: any).Who.Text = tostring(e.n or "Player");
				(row :: any).Coins.Text = `💰 {Ui.compact(tonumber(e.c) or 0)}`
			end
		end
	end
	local none = g:FindFirstChild("Empty") :: TextLabel?
	if none then
		none.Visible = #list == 0
	end
end
Business._writeTopBoard = writeTopBoard

-- Every third of a second: the line, the card, the crates, and a stop at the kerb.
local function runTick()
	local cam = workspace.CurrentCamera
	for _, d in BizSpots.depots() do
		local depot = d.stop
		if cam then
			local e = cam.CFrame.Position
			local near = (e.X - depot.x) ^ 2 + (e.Z - depot.z) ^ 2 < (if Detail.low() then NEAR_LOW else NEAR) ^ 2
			local have = depotModels[d.sort]
			if near and not have then
				depotModels[d.sort] = buildDepot(depot, d.sort)
			elseif not near and have then
				have:Destroy()
				depotModels[d.sort] = nil
			end
		end
	end
	writeTopBoard()
	local v = Business.mine()
	local CityGps = lazy("CityGps")
	local r = v.run
	if not r then
		if run.key ~= "" then
			run.key = ""
			if CityGps then
				pcall(CityGps.setWay, nil)
			end
			dropCard()
			unstrap()
		end
		return
	end
	local Jobs = require(Shared:WaitForChild("Jobs")) :: any
	local stopKey = if r.loaded then r.drop else r.depot
	-- (The drop is the shop's own kerb, made by BizSpots when the taxi stops have none.)
	local st = if r.loaded then (r.spot and BizSpots.drop(r.kind, r.spot)) else (stopKey and Jobs.stop(stopKey))
	if not st then
		return
	end
	local own = v.owned[r.kind]
	local name = if r.loaded then (if own then own.name else "your business") else depotName(r.kind)
	local key = `{r.kind}:{stopKey}`
	if key ~= run.key then
		run.key = key
		run.held = nil
		if CityGps then
			pcall(CityGps.setWay, {
				id = "biz:" .. key,
				name = name,
				icon = if r.loaded then (Rules.kind(r.kind) or {}).icon or "📦" else "📦",
				kind = "business",
				x = st.cx,
				y = st.cy,
				z = st.cz,
				way = function(px: number, pz: number): { { number } }
					if not BizSpots.usesParts(r.kind) then
						return Jobs.way(px, pz, st)
					end
					-- (Auto Row is out past the city's front wall: through the gate street by it.)
					local gate, leg = BizSpots.rowLeg(r.kind)
					local inCity = Jobs.cityAt(px, pz) == "meridian"
					if r.loaded then
						local out = if inCity and gate then Jobs.way(px, pz, gate) else { { px, (leg[1] or { 0, 0, 0 })[2], pz } }
						for _, p in leg do
							table.insert(out, p)
						end
						return out
					end
					if inCity or not gate then
						return Jobs.way(px, pz, st)
					end
					local out = { { px, leg[#leg][2], pz } }
					for k = #leg - 1, 1, -1 do
						table.insert(out, leg[k])
					end
					for _, p in Jobs.way(gate.cx, gate.cz, st) do
						table.insert(out, p)
					end
					return out
				end,
				near = function(at: Vector3): boolean
					return Jobs.cityAt(at.X, at.Z) ~= nil or BizSpots.usesParts(r.kind)
				end,
			})
		end
	end
	-- (At the counter the shift panel already says where to go, and the card would sit over the
	-- customers' order bubbles: it shows once the panel's away.)
	if ui and ui.frame.Visible then
		dropCard()
	else
		runCard(if r.loaded then `Drive back to {name}` else `Drive to {name}`)
	end
	-- Stopped at the kerb in a car: load or unload.
	local car, seat = drivenCar()
	if r.loaded and car then
		strapCrates(car)
	elseif not r.loaded then
		unstrap()
	end
	if not seat or run.asking then
		run.held = nil
		return
	end
	local p = (seat :: BasePart).Position
	local slow = (seat :: BasePart).AssemblyLinearVelocity.Magnitude < Jobs.SLOW
	if math.sqrt((p.X - st.cx) ^ 2 + (p.Z - st.cz) ^ 2) <= BizSpots.LOAD_REACH and slow then
		run.held = run.held or os.clock()
		if os.clock() - (run.held :: number) >= Jobs.HOLD then
			run.asking = true
			run.held = nil
			task.spawn(function()
				local res = Business.ask("supply", r.kind, if r.loaded then "unload" else "load")
				run.asking = false
				if not ctxRef then
					return
				end
				if res.ok and type(res.data) == "table" then
					if res.data.step == "done" then
						pcall(Sfx.coin)
						ctxRef.toast(`📦 FRESH STOCK! +{res.data.xp or Rules.SUPPLY_XP} XP, +10% pay on the next {Rules.FRESH} orders`)
					elseif res.data.step == "drop" then
						pcall(Sfx.equip)
						ctxRef.toast("📦 Loaded! Drive it back")
					end
				elseif res.why == "quick" or res.why == "far" then
					-- (Not yet: try again on the next stop.)
					run.held = nil
				end
			end)
		end
	else
		run.held = nil
	end
end

-- Travels to your business (on foot, by the counter) or the first FOR LEASE one of a kind.
-- The dealership's test drive, while one's under way: the flag or the bay on the GPS, the marker,
-- the knock check; once it's back, the sale (a car that came back without a knock earns the tip).
local driveKey = ""
local sold: any = nil
local driveCard = false
driveTick = function()
	local v = Business.mine()
	local d = v.drive
	local CityGps = lazy("CityGps")
	local _, body = drivenCar()
	BizDealer.track(d, body)
	local key = if d and not d.done then `{d.car}:{d.leg}` else ""
	if key ~= driveKey then
		driveKey = key
		local at = d and not d.done and (if d.leg == 1 then d.far else d.back)
		if CityGps then
			if at then
				local tx, tz = at[1], at[2]
				pcall(CityGps.setWay, {
					id = "biz:drive:" .. key,
					name = if d.leg == 1 then "Test drive flag" else "Back to the showroom",
					icon = "🏁",
					kind = "business",
					x = tx,
					y = 0,
					z = tz,
					way = function(px: number, pz: number): { { number } }
						return { { px, 0, pz }, { tx, 0, tz } }
					end,
					near = function(): boolean
						return true
					end,
				})
			else
				pcall(CityGps.setWay, nil)
			end
		end
		if d and not d.done and d.leg == 2 and ctxRef then
			pcall(Sfx.click)
		end
		paintShift()
	end
	-- (Out on the road the panel steps aside: the drive's card says where to go instead.)
	if d and not d.done then
		if ui and ui.frame.Visible then
			dropCard()
		else
			runCard(if d.leg == 1 then "🏁 Drive to the flag down the street" else "Bring it back to the TEST DRIVE bay")
		end
		driveCard = true
	elseif driveCard then
		driveCard = false
		if not v.run then
			dropCard()
		end
	end
	-- Back on the forecourt: sell it (once).
	if d and d.done and v.shift and v.shift.order and sold ~= d then
		sold = d
		picks = { d.car }
		grillOk = BizDealer.clean()
		serve()
	elseif not d then
		sold = nil
	end
end

function Business.go(kind: string, i: number?): boolean
	local Remote = require(script.Parent.Remote) :: any
	local ok = Remote.social("business", { kind = kind, i = i })
	if ok == true then
		if ctxRef and ctxRef.setVisit then
			pcall(ctxRef.setVisit, nil)
		end
		local TownCamera = require(script.Parent.TownCamera) :: any
		if not TownCamera.isWalking() then
			TownCamera.setWalking(true, true)
		end
	end
	return ok == true
end

-- The hoops turning and the queues standing about (every frame, near the camera).
local lastT: number? = nil
local function animate(eye: Vector3, t: number)
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	local dt = math.clamp(t - (lastT or t), 0, 0.1)
	lastT = t
	for _, pl in places do
		if pl.spa and pl.frame and ((pl.frame :: CFrame).Position - eye).Magnitude < NEAR then
			BizWash.step(pl, t, dt, eye, list, cfs)
		end
		if pl.garage and pl.frame and ((pl.frame :: CFrame).Position - eye).Magnitude < NEAR then
			BizGarage.step(pl, t, dt)
		end
		if pl.dealer and pl.frame and ((pl.frame :: CFrame).Position - eye).Magnitude < NEAR then
			BizDealer.step(pl, t, dt)
		end
		if #pl.people > 0 and pl.frame then
			local near = ((pl.frame :: CFrame).Position - eye).Magnitude < POSE_NEAR
			for k, w in pl.people do
				if near then
					local a, b, turn = queueSpot(pl, k)
					local base = (pl.frame :: CFrame) * CFrame.new(a, 0, b) * CFrame.Angles(0, turn, 0)
					TownLife.pose(w.fig, base, PeopleMotion.pose(w.fig, "stand", t + w.phase), eye, list, cfs)
					w.shown = true
				elseif w.shown then
					TownLife.hideFigure(w.fig, list, cfs)
					w.shown = false
				end
			end
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- (The emulator's previews: one spot built at a frame, its queue posed, for a camera at eye.)
function Business._scene(parent: Instance, kindId: string, i: number, frame: CFrame, eye: Vector3)
	folder = parent :: any
	local kind = Rules.kind(kindId)
	local pl: Place = { kind = kind, spot = BizSpots.get(kindId, i), people = {}, frame = frame }
	places = { pl }
	refresh(pl, eye, 1e9)
	animate(eye, 1.3)
	return pl
end

-- (The emulator's previews: the shift panel for a record, without the world.)
function Business._preview(ctx: any, view: any, chosen: { string }?)
	ctxRef = ctx
	Business._view = view
	ui, onShift, orderKey, picks = nil, nil, "", {}
	grill, grillOk, bolt = nil, nil, nil
	paintShift()
	if chosen then
		local kind = Rules.kind(view.shift.kind)
		for _, id in chosen do
			tap(kind, id, view.shift.order)
		end
	end
	return ui
end

-- (The emulator's previews: the spot _scene built; the garage's bolts part way, as tapped.)
Business._place = function(_kindId: string, _i: number): any
	return places[1]
end
Business._bolt = function(id: string, tight: { boolean })
	local v = Business._view
	local kind = Rules.kind(v.shift.kind)
	bolt = { t0 = os.clock(), id = id, kind = kind, order = v.shift.order, taps = 0, tight = {} }
	for _, t in tight do
		local b = bolt :: any
		if b.taps + 1 >= Rules.BOLTS then
			-- (The last tap: as tighten() ends it.)
			bolt = nil
			grillOk = t
			picks[1] = id
			drawOrder(kind, v.shift.order)
			return
		end
		b.taps += 1
		table.insert(b.tight, t)
	end
	drawBolt()
end

Business._depot = function(parent: Instance, sort: string?): Model
	local m = buildDepot({ x = 0, y = 0, z = 0, yaw = 0 }, sort)
	m.Parent = parent
	return m
end

Business._runCard = function(text: string)
	run.card, run.text = nil, nil
	runCard(text)
	return run.card
end

-- ---- Start -------------------------------------------------------------------------------------

-- ---- Visitors' treats: a car wash's Shine ------------------------------------------------------
-- Soft sparkles round the car of anyone whose "Shine" attribute (its end, server time) is still to
-- come. They go on the car each player drives (character.Car: client/CarDrive copies them onto your
-- own drawn car, but not their removal, so that copy's are taken off too).
local SHINE = "ShineFx"
local shining: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function shineOn(car: Model)
	if shining[car] then
		return
	end
	local body = car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart", true)
	if not body then
		return
	end
	shining[car] = true
	local box, size = car:GetBoundingBox()
	local rel = body.CFrame:ToObjectSpace(box)
	-- (Six along the roof's edges, locked to the car so they ride with it.)
	for k, c in { { -1, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 1, 1 } } do
		local a = Instance.new("Attachment")
		a.Name = SHINE
		a.CFrame = rel * CFrame.new(c[1] * size.X * 0.4, size.Y * 0.3, c[2] * size.Z * 0.38)
		local e = Instance.new("ParticleEmitter")
		e.Name = `Sparkle{k}`
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#fffbe8"), Color3.fromHex("#bfe9ff"))
		e.LightEmission = 0.8
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.35, 1.3), NumberSequenceKeypoint.new(1, 0.3) })
		e.Lifetime = NumberRange.new(0.9, 1.5)
		e.Rate = 6
		e.Speed = NumberRange.new(0.6, 1.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Drag = 1.5
		e.LockedToPart = true
		e.Parent = a
		a.Parent = body
	end
end
local function shineOff(car: Instance?)
	if not car then
		return
	end
	for _, d in car:GetDescendants() do
		if d.Name == SHINE and d:IsA("Attachment") then
			d:Destroy()
		end
	end
end
local function shineTick()
	local now = workspace:GetServerTimeNow()
	for _, p in Players:GetPlayers() do
		local car = p.Character and p.Character:FindFirstChild("Car")
		local t = p:GetAttribute("Shine")
		local on = type(t) == "number" and t > now
		if car and car:IsA("Model") then
			if on then
				shineOn(car)
			elseif shining[car] then
				shining[car] = nil
				shineOff(car)
				if p == player then
					shineOff(workspace:FindFirstChild("DrivenCar"))
				end
			end
		end
	end
end

function Business.start(ctx: any, on: { menu: (kind: string?) -> () })
	ctxRef = ctx
	local f = Instance.new("Folder")
	f.Name = "Businesses"
	f.Parent = workspace
	folder = f
	for _, id in Business.KINDS_BUILT do
		local kind = Rules.kind(id)
		for _, s in BizSpots.list(id) do
			table.insert(places, { kind = kind, spot = s, people = {} })
		end
	end
	-- Everyone's spots, as they change.
	local board = ReplicatedStorage:WaitForChild("BizSpots", math.huge)
	local dirty = true
	board.AttributeChanged:Connect(function()
		dirty = true
	end)
	player:GetAttributeChangedSignal("Biz"):Connect(paintShift)
	-- Shop signs and insides as they're built.
	CollectionService:GetInstanceAddedSignal("BizSign"):Connect(function(part: Instance)
		local seed = part:GetAttribute("Biz") :: any
		if owners[seed] then
			paintSign(part)
			shopSignSoon(seed)
		end
	end)
	task.spawn(function()
		local insides = workspace:WaitForChild("ShopInsides", math.huge)
		insides.ChildAdded:Connect(function(m: Instance)
			task.defer(paintInside, m)
		end)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		local kind = p:GetAttribute("Kind")
		if type(kind) ~= "string" then
			return
		end
		if p.Name == Business.LEASE_PROMPT then
			on.menu(kind)
		elseif p.Name == Business.OPEN_PROMPT then
			task.spawn(Business.open, kind)
		elseif p.Name == Business.HELP_PROMPT then
			task.spawn(Business.help, p:GetAttribute("Owner"))
		elseif p.Name == Business.TREAT_PROMPT then
			task.spawn(Business.treat, kind, p:GetAttribute("Spot"))
		elseif p.Name == BizDealer.DRIVE_PROMPT then
			task.spawn(Business.drive, p:GetAttribute("Car"))
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not onShift then
			return
		end
		local kind = Rules.kind(onShift)
		local v = Business.mine()
		local n = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 } :: any)[input.KeyCode]
		if n and kind and kind.items[n] then
			tap(kind, kind.items[n].id, v.shift and v.shift.order)
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
			serve()
		end
	end)
	player.CharacterRemoving:Connect(function()
		if onShift then
			task.spawn(Business.close)
		end
	end)
	-- Near the camera: build what's close, every third of a second.
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.33 then
			return
		end
		last = now
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if dirty then
			dirty = false
			repaint()
		end
		local eye = cam.CFrame.Position
		local reach = if Detail.low() then NEAR_LOW else NEAR
		for _, pl in places do
			local ok, err = pcall(refresh, pl, eye, reach)
			if not ok then
				warn("[Business] " .. tostring(err))
			end
		end
		pcall(shineTick)
		-- (Driving off mid-shift: the panel steps aside so it doesn't cover the road.)
		if ui then
			ui.frame.Visible = player:GetAttribute("Driving") ~= true
		end
		local ok, err = pcall(runTick)
		if not ok then
			warn("[Business] " .. tostring(err))
		end
		local okD, errD = pcall(driveTick)
		if not okD then
			warn("[Business] " .. tostring(errD))
		end
	end)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			animate(cam.CFrame.Position, os.clock())
		end
	end)
	paintShift()
end

return Business

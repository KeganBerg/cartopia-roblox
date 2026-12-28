--!strict
-- Canary Deep on this player's client (shared/Mine has the rules, server/Mine the word on what's done):
-- the boarded mouth at the Old Granite Quarry and the cart that breaks it, the Lamp Room, and the four
-- galleries, each built as you ride in behind a fade and cleared once you've left. The ride itself is
-- client/MineCart's; the Deep Line, the workshop and the ride out are client/MineDeep's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mine = require(Shared:WaitForChild("Mine")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Client = {}

local player = Players.LocalPlayer
local DARK = "#0b0806"
local NEAR, FAR = 330, 400 -- studs from the camp its own things are up within, and gone past

local Kit: any, Track: any, Rooms: any, Gate: any, Cart: any, Deep: any, Cards: any, Air: any, Rush: any = nil, nil, nil, nil, nil, nil, nil, nil, nil
local function load()
	if not Kit then
		Kit = require(Shared:WaitForChild("MineKit"))
		Track = require(Shared:WaitForChild("MineTrack"))
		Rooms = require(Shared:WaitForChild("MineRooms"))
		Gate = require(Shared:WaitForChild("MineGate"))
		Cart = require(script.Parent.MineCart)
		Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("MineCards"))
		Air = require(script.Parent.MineAir)
		Deep = require(script.Parent.MineDeep)
		Deep.wire(Client)
		Rush = require(script.Parent.GemRush)
		Rush.wire(Client)
	end
end

function Client.state(): any
	return Mine.decode(player:GetAttribute("CanaryDeep") :: string?)
end
function Client.ask(_action: string, _arg: string?) end
local banner: any = nil
local said: { [string]: boolean } = {}

for id, l in Mine.LOOKS do
	Mine.LOOKS[id] = if typeof(l.ambient) == "Color3" then l else {
		ambient = Color3.fromHex(l.ambient),
		brightness = 0,
		exposure = 0.05,
		bloom = 0.3,
		threshold = 1.4,
		saturation = 0.04,
		contrast = 0.08,
		fog = Color3.fromHex(l.fog),
		fogStart = 160,
		fogEnd = 620,
	}
end

-- ---- The room that's up --------------------------------------------------------------------------------------------

local room: string? = nil
local model: Model? = nil
local frame = CFrame.identity
local gone = 0 -- how long they've been out of the room it's built for
local tags: { [string]: { any } } = {}
local ride: any = nil
type Hammer = { q: any, list: { any }, at: CFrame, up: number, safe: boolean?, id: string }
local hammers: { Hammer } = {}
local arrows: { [string]: { list: { any }, at: CFrame, turn: number, split: any? } } = {}
local wheel: { list: { any }, at: CFrame, q: any, safe: boolean? }? = nil
local dark = 0 -- seconds the bats have the lamp out for
local lampFull = 0

function Client.room(): string?
	return room
end
function Client.frame(): CFrame
	return frame
end
function Client.ride(): any
	return ride
end
function Client.model(): Model?
	return model
end
-- (A list to add to as well.)
function Client.tags(tag: string): { any }
	local t = tags[tag] or {}
	tags[tag] = t
	return t
end
-- Forgets the tagged pieces that have gone.
function Client.prune()
	for tag, list in tags do
		for i = #list, 1, -1 do
			if not list[i].part.Parent then
				table.remove(list, i)
			end
		end
		if #list == 0 then
			tags[tag] = nil
		end
	end
end
function Client.setRide(r: any)
	ride = r
end

function Client.drop()
	if Cart then
		Cart.stop()
		Client.pill(nil)
	end
	if Deep then
		Deep.drop()
	end
	if Air then
		Air.stop()
	end
	if ride and Rush then
		Rush.stop()
	end
	if model then
		model:Destroy()
	end
	model, room, ride, wheel, gone, dark = nil, nil, nil, nil, 0, 0
	tags, hammers, arrows = {}, {}, {}
	Client.carts(true)
end
-- A piece list placed in the room, its tags kept.
function Client.add(list: { any }, at: CFrame, every: number?): { any }
	local m = model
	if not m then
		return {}
	end
	local built = SandKit.parts(list, at, m, every)
	for _, b in built do
		if b.tag then
			local t = tags[b.tag] or {}
			tags[b.tag] = t
			table.insert(t, b)
		end
	end
	return built
end
function Client.hammer(q: any, id: string, at: CFrame)
	-- (There already, its stretch of tunnel drawn anew: its lamps lit again.)
	for _, h in hammers do
		if h.id == id then
			h.safe = nil
			return
		end
	end
	local list = Client.add(Kit.hammer(), at)
	Cart.whole(list)
	table.insert(hammers, { q = q, list = list, at = at, up = 0, safe = nil, id = id })
end
-- split: a fork of the ride out's, in place of a switch at a line's end.
function Client.arrow(name: string, at: CFrame, split: any?)
	local list = Client.add(Kit.arrow(), at)
	Cart.whole(list)
	arrows[name] = { list = list, at = at, turn = 0, split = split }
end
local function place(e: any, s: number, up: number): CFrame
	local u, y, v, yaw = Track.at(e, s)
	return frame * CFrame.new(u, y + up, v) * CFrame.Angles(0, yaw, 0)
end
Client.place = place

function Client.build(id: string)
	Client.drop()
	load()
	local R = Mine.ROOMS[id]
	frame = CFrame.new(R.x, R.y, R.z)
	room = id
	local m = Instance.new("Model")
	m.Name = "CanaryDeep"
	m.Parent = workspace
	model = m
	Client.add(Rooms.pieces(id), frame, 260)
	Air.start(id, frame, tags)
	local g = Track.GALLERIES[id]
	if g and room == id then
		for _, name in g.order do
			local e = g.edges[name]
			for k, q in e.things do
				if q.k == "hammer" then
					Client.hammer(q, `{name}{k}`, place(e, q.s, 1.2))
				end
			end
			if e.L then
				Client.arrow(name, place(e, e.len - 5, 14))
			end
		end
		if id == "sump" then
			local W = Rooms.WHEEL
			local at = frame * CFrame.new(W.u, W.y, W.v) * CFrame.Angles(0, W.yaw, 0)
			wheel = { list = Client.add(Rooms.wheel(), at), at = at, q = W.thing, safe = nil }
		end
	end
end

local function spot(name: string, q: any, up: number, action: string, object: string, reach: number?, hold: number?): ProximityPrompt
	local p = (frame * CFrame.new(q.u, q.y + up, q.v)).Position
	return SandKit.prompt(SandKit.anchor(model :: Model, name, p.X, p.Y, p.Z), action, object, reach or 10, hold)
end
Client.spot = spot

-- A room's name, big, as you come into it.
function Client.announce(id: string)
	local R = Mine.ROOMS[id]
	if banner and type(banner.show) == "function" and not said[id] then
		said[id] = true
		local asked = os.clock()
		pcall(banner.show, R.name, R.sub, R.icon, false, function(): boolean
			-- (Not halfway down a ride, if something else had the screen first.)
			return room == id and (Track.GALLERIES[id] == nil or os.clock() - asked < 3)
		end)
	end
end

-- Into a room to ride through it: no floor to be put down on, so a fade of our own. `after` starts the
-- cart once it's built, still behind the fade. f: a fade that's already up.
function Client.into(id: string, after: () -> (), f: Frame?): boolean
	local character, root = SandKit.body()
	if SandKit.moving or not character or not root then
		SandKit.unflash(f)
		return false
	end
	SandKit.moving = true
	task.spawn(function()
		local fade = f or SandKit.flash(DARK, 0.35)
		if not f then
			task.wait(0.4)
		end
		local ok, err = pcall(function()
			root.Anchored = true
			local R = Mine.ROOMS[id]
			character:PivotTo(CFrame.new(R.x, R.y + 12, R.z))
			Client.build(id)
		end)
		if root.Parent then
			root.Anchored = false
		end
		if ok then
			ok, err = pcall(after)
		end
		SandKit.moving = false
		if not ok then
			warn("Mine:", err)
			Client.home()
		end
		task.wait(0.15)
		SandKit.unflash(fade)
		if ok then
			Client.announce(id)
		end
	end)
	return true
end

-- ---- What it says at the top -----------------------------------------------------------------------------------------

local pill: any = nil
export type Pill = { name: string, gems: { boolean }?, hue: string?, page: boolean?, bar: number?, right: string? }
-- A dark plate at the top while riding: the room, and what's found in it (or how far there is to go).
function Client.pill(o: Pill?)
	if not o then
		if pill then
			pill.f:Destroy()
			pill = nil
		end
		return
	end
	local root = SandKit.hud()
	if not root then
		return
	end
	local many = if o.gems then #o.gems else 0
	local key = `{o.name}|{many}|{o.page ~= nil}|{o.bar ~= nil}`
	if not pill or pill.key ~= key or not pill.f.Parent then
		if pill then
			pill.f:Destroy()
		end
		local wide = Ui.textWidth(Ui.translate(o.name), 25)
		local extra = (if many > 0 then many * 28 + 12 else 0) + (if o.page ~= nil then 34 else 0) + (if o.right then 104 else 0)
		local W = math.max(170, 24 + wide + 14 + extra + 10)
		local f = Ui.new("Frame", { Name = "MinePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(W, if o.bar then 60 else 46), BackgroundColor3 = Color3.fromHex("#2a1f18"), BackgroundTransparency = 0.08, ZIndex = 20, Parent = root }, { Ui.corner(16), Ui.stroke(2.5, Color3.fromHex("#e0a63e")) })
		Ui.text({ Name = "Room", Text = o.name, TextSize = 25, TextXAlignment = if extra > 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, Position = UDim2.fromOffset(if extra > 0 then 20 else 0, 0), Size = UDim2.new(1, if extra > 0 then -20 else 0, 0, 46), ZIndex = 21, Parent = f })
		pill = { f = f, key = key, w = W, extra = extra, page = nil, gems = "" }
		if o.right then
			pill.right = Ui.text({ Name = "Right", Text = o.right, TextSize = 25, TextColor3 = Color3.fromHex("#ffd35c"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(100, 46), ZIndex = 21, Parent = f })
		end
		if o.bar then
			local track = Ui.new("Frame", { Name = "Way", Position = UDim2.new(0, 18, 1, -18), Size = UDim2.new(1, -36, 0, 9), BackgroundColor3 = Color3.fromHex("#120c08"), ZIndex = 21, Parent = f }, { Ui.corner(5) })
			pill.bar = Ui.new("Frame", { Name = "Done", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#ffc62e"), ZIndex = 22, Parent = track }, { Ui.corner(5) })
		end
	end
	local p = pill
	local x = p.w - (if o.right then 118 else 14)
	local now = (if o.gems then table.concat((function()
		local t = {}
		for i, g in o.gems do
			t[i] = if g then "1" else "0"
		end
		return t
	end)()) else "") .. (if o.page then "p" else "")
	if now ~= p.gems and (many > 0 or o.page ~= nil) then
		p.gems = now
		for _, c in p.f:GetChildren() do
			if c.Name == "Gem" or c.Name == "Leaf" then
				c:Destroy()
			end
		end
		if o.page ~= nil then
			Cards.leaf(p.f, x - 12, 23, 26, o.page).ZIndex = 21
			x -= 34
		end
		for i = many, 1, -1 do
			Cards.gem(p.f, x - 12, 23, 16, if (o.gems :: { boolean })[i] then o.hue else nil).ZIndex = 21
			x -= 28
		end
		for _, c in p.f:GetDescendants() do
			if c:IsA("GuiObject") and c.ZIndex < 21 then
				c.ZIndex = 22
			end
		end
	end
	if p.right and o.right and p.right.Text ~= o.right then
		p.right.Text = o.right
	end
	if p.bar and o.bar then
		p.bar.Size = UDim2.fromScale(math.clamp(o.bar, 0, 1), 1)
	end
end

-- ---- A friend in the cart -------------------------------------------------------------------------------------------------

local stream: RemoteEvent? = nil
local mate: { driver: number, net: any?, age: number }? = nil -- we're in somebody's back seat
local sent = 0
function Client.riding(): number? -- the driver, when that isn't us
	return if mate then mate.driver else nil
end
-- What the driver's cart last said, `age` seconds ago.
function Client.net(): (any?, number)
	if mate then
		return mate.net, mate.age
	end
	return nil, 0
end
function Client.tell(edge: string, s: number, v: number, h: number, t: number, pick: string, mode: string)
	if stream and player:GetAttribute("MineMate") ~= nil and os.clock() - sent > 0.09 then
		sent = os.clock()
		stream:FireServer(edge, s, v, h, t, pick, mode)
	end
end
-- Somebody else's body, kept in its seat in our cart.
local function seatOther()
	local id = if mate then mate.driver else player:GetAttribute("MineMate") :: number?
	local at = Cart and Cart.at()
	local other = if id and at then Players:GetPlayerByUserId(id) else nil
	local c = other and other.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = c and c:FindFirstChildOfClass("Humanoid")
	if root and humanoid and at then
		root.CFrame = Cart.stand(at, if mate then 1 else 2, root, humanoid)
	end
end
-- Anyone else riding here on their own gets a cart drawn under them (the car, on the ride out).
local others: { [number]: { list: { any }?, car: Model? } } = {}
local hidden: { [number]: boolean } = {}
function Client.carts(clear: boolean?)
	local ours: number? = if mate then mate.driver else player:GetAttribute("MineMate") :: number?
	local rides = room ~= nil and room ~= "lamp" and room ~= "car" and not clear
	for id, o in others do
		local p = Players:GetPlayerByUserId(id)
		local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not rides or id == ours or not root or (p :: Player):GetAttribute("MineRoom") ~= room then
			for _, b in (o.list or {}) :: { any } do
				b.part:Destroy()
			end
			if o.car then
				o.car:Destroy()
			end
			others[id] = nil
		end
	end
	-- (Someone in another room, the ride out most of all, can pass through this one's rock: not seen.)
	for _, p in Players:GetPlayers() do
		local c = p ~= player and p.Character
		local at = p:GetAttribute("MineRoom")
		if c and (hidden[p.UserId] or at) then
			local hide = not clear and room ~= nil and at ~= nil and at ~= room
			hidden[p.UserId] = if hide then true else nil
			for _, d in c:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = if hide then 1 else 0
				end
			end
		end
	end
	if not rides or not model then
		return
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		if p ~= player and p.UserId ~= ours and root and humanoid and p:GetAttribute("MineRoom") == room then
			local at = root.CFrame * CFrame.new(0, -(1.75 + humanoid.HipHeight + root.Size.Y / 2), 1.1)
			local o: any = others[p.UserId]
			if not o then
				o = {}
				others[p.UserId] = o
				if room == "climb" then
					o.car = Deep.car(CFrame.identity)
					if o.car then
						o.car.Parent = model
					end
				else
					o.list = (Cart.build(model, at, false))
				end
			end
			if o.list then
				SandKit.shift(o.list, at)
			elseif o.car then
				o.car:PivotTo(root.CFrame * CFrame.new(0, -1.95, 0))
			end
		end
	end
end

-- ---- Riding a gallery ----------------------------------------------------------------------------------------------------------

local WHY = {
	gap = "The rails were gone! HOP over",
	hammer = "Flattened! Wait for the green lamp",
	wheel = "Splash! Go when the lamp is green",
	bend = "Too fast! Brake for the bends",
	fall = "The track ran out! Listen to her",
}
Client.WHY = WHY
local waiting: { what: string, at: number, tries: number, fade: Frame? }? = nil -- on the server's word at a room's end
local runAt: number? = nil -- a ride of the whole line, against the clock

local function gems(id: string): ({ boolean }, boolean)
	local s = Client.state()
	local out = {}
	for _, q in Mine.VEINS do
		if q.gallery == id then
			table.insert(out, s.veins[q.id] == true or (ride ~= nil and ride.got[q.id] == true))
		end
	end
	return out, s.pages[id] == true
end
function Client.clock(): string?
	return if runAt then Ui.clock(os.clock() - runAt) else nil
end

local function dust(at: Vector3, colour: string, many: number, size: number)
	local a = SandKit.anchor(workspace, "MineDust", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex(colour))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(size * 0.4, size)
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Rate = 0
	e.Speed = NumberRange.new(size * 0.8, size * 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = a
	e:Emit(many)
	task.delay(1.8, function()
		a:Destroy()
	end)
end
Client.dust = dust

-- The gems of a vein, dug: they jump out of the rock and into the cart.
local function dug(id: string, now: boolean?)
	for _, b in Client.tags(`gem:{id}`) do
		if now or Motion.reduced() then
			b.part:Destroy()
		else
			local part = b.part
			local from = part.CFrame
			local wait = math.random() * 0.25
			task.spawn(function()
				task.wait(wait)
				local t = 0
				while t < 1 and part.Parent do
					t = math.min(1, t + RunService.Heartbeat:Wait() / 0.55)
					local to = Cart.at()
					if not to then
						break
					end
					local p = from.Position:Lerp((to * CFrame.new(0, 3, 0)).Position, t * t) + Vector3.new(0, 9 * t * (1 - t), 0)
					part.CFrame = CFrame.new(p) * from.Rotation * CFrame.Angles(t * 4, t * 3, 0)
					part.Transparency = b.t + (1 - b.t) * math.max(0, t * 4 - 3)
				end
				part:Destroy()
			end)
		end
	end
	tags[`gem:{id}`] = nil
end

-- A flock out of the dark, straight at you, and the lamp blown out for a moment.
local function bats()
	dark = 2.6
	SandKit.play("mine-bats", 1, 0.3)
	local at = Cart.at()
	local m = model
	if not at or not m or Motion.reduced() then
		return
	end
	local list = {}
	for i = 1, 16 do
		local bat = {}
		for _, a in { -1, 1 } do
			local p = Instance.new("Part")
			p.Name = "BatWing"
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Size = Vector3.new(1.5, 0.12, 0.9)
			p.Color = Color3.fromHex("#17131f")
			p.Material = Enum.Material.SmoothPlastic
			p.Parent = m
			table.insert(bat, { p = p, a = a })
		end
		list[i] = { bat = bat, x = (math.random() - 0.5) * 18, y = 5 + math.random() * 8, z = -70 - math.random() * 26, r = math.random() * 6 }
	end
	task.spawn(function()
		local t = 0
		while t < 2 and m.Parent do
			local dt = RunService.Heartbeat:Wait()
			t += dt
			local base = at :: CFrame
			for _, b in list do
				local flap = math.sin(t * 26 + b.r) * 0.8
				local body = base * CFrame.new(b.x + math.sin(t * 5 + b.r) * 2, b.y + math.sin(t * 7 + b.r) + t * 2, b.z + t * 62)
				for _, w in b.bat do
					w.p.CFrame = body * CFrame.Angles(0, 0, w.a * flap) * CFrame.new(w.a * 0.75, 0, 0)
				end
			end
		end
		for _, b in list do
			for _, w in b.bat do
				w.p:Destroy()
			end
		end
	end)
end

-- Off the rails: black, and back at the last lantern.
-- after: how long it's looked at before the dark (rocks still coming down).
function Client.crash(why: string, words: string?, after: number?)
	local r = ride
	if not r then
		return
	end
	Cart.shake(1)
	SandKit.play("mine-crash", 1, 0.45)
	local at = Cart.at()
	if at then
		dust((at * CFrame.new(0, 3, -4)).Position, if why == "wheel" then "#bfeeea" else "#9c8672", 14, 7)
	end
	task.delay(after or 0, function()
		local f = SandKit.flash(DARK, 0.3)
		task.wait(0.55)
		if ride == r then
			Track.back(r)
			Cart.cut()
			dark = 0
			Cart.say(words or WHY[why] or "Back to the last lantern", "#ffb08a", 2.6)
		end
		task.wait(0.12)
		SandKit.unflash(f)
	end)
end

local function finish(id: string)
	-- (Black till the server's said it's done, then straight on.)
	waiting = { what = id, at = os.clock(), tries = 1, fade = SandKit.flash(DARK, 0.4) }
	Client.ask("done", id)
end
local function onward(id: string, f: Frame?)
	local nextOne = Mine.LINE[(table.find(Mine.LINE, id) :: number) + 1]
	if nextOne == "deep" then
		local lacking = Mine.missing(Client.state())
		if lacking then
			Client.home(`The Deep Line needs all four logbook pages. One is still down a dead end in {Mine.ROOMS[lacking].name}`, f)
			return
		end
	end
	Client.go(nextOne, f)
end

local function leave()
	if SandKit.moving or waiting then
		return
	end
	Client.ask("leave")
	runAt = nil
	if Rush.active() then
		Client.toBoard()
		return
	end
	Client.home()
end
Client.leave = leave

local function event(kind: string, arg: string?)
	local r = ride
	local id = room
	if not r or not id then
		return
	end
	if kind == "side" then
		if Cart.switching(r) then
			SandKit.play("mine-switch", 0.95 + math.random() * 0.1, 0.4)
		end
	elseif kind == "vein" then
		Client.ask("vein", arg)
		dug(arg :: string)
		SandKit.play("mine-gems", 1, 0.4)
	elseif kind == "lamp" then
		SandKit.play("mine-lantern", 1, 0.25)
		-- (Not the one you set off from: it came up across the gallery's own name.)
		if r.t > 4 then
			Cart.say("Checkpoint", "#ffd35c", 1)
		end
	elseif kind == "hop" then
		SandKit.play("mine-hop", 1, 0.35)
	elseif kind == "hot" then
		SandKit.play("mine-hiss", 1, 0.3)
	elseif kind == "bats" then
		bats()
	elseif kind == "crash" then
		Client.crash(arg or "")
	elseif kind == "page" and Rush.active() then
		-- (A Gem Rush: straight back out for the rest.)
		task.delay(0.35, function()
			if ride == r and r.mode == "stop" then
				Track.winch(r)
				SandKit.play("mine-winch", 1, 0.3)
			end
		end)
	elseif kind == "done" and Rush.active() then
		-- (Its last track's gems go off next frame, and the answer's the whole run's: "gems".)
		waiting = { what = "rush", at = os.clock(), tries = 1, fade = SandKit.flash(DARK, 0.4) }
	elseif kind == "page" then
		Client.ask("page", id)
		SandKit.sfx("sparkle")
		for _, b in Client.tags("page") do
			b.part.Transparency = 1
		end
		task.delay(0.35, function()
			if ride == r then
				Cards.page(id, player.UserId, function()
					if ride == r and r.mode == "stop" then
						if not Client.state().pages[id] then
							Client.ask("page", id)
						end
						Track.winch(r)
						SandKit.play("mine-winch", 1, 0.3)
					end
				end)
			end
		end)
	elseif kind == "done" then
		finish(id)
	end
end

local function gallery(id: string, f: Frame?)
	Client.into(id, function()
		local r = Track.ride(Track.GALLERIES[id])
		ride = r
		if Rush.active() then
			Rush.lay(r, place)
		end
		local s = Client.state()
		for _, q in Mine.VEINS do
			if q.gallery == id and s.veins[q.id] then
				r.got[q.id] = true
				dug(q.id, true)
			end
		end
		local m = mate
		Cart.start({
			parent = model :: Model,
			frame = frame,
			ride = r,
			seat = if m then 2 else 1,
			event = if m then function() end else event,
			leave = leave,
			follow = if m then function(dt: number)
				local net = m.net
				m.age += dt
				if net and r.g.edges[net.edge] then
					local e = r.g.edges[net.edge]
					local s1 = math.clamp(net.s + (if net.mode == "winch" then -1 else 1) * net.v * math.min(m.age, 0.4), 0, e.len)
					r.s = if net.edge == r.edge and math.abs(s1 - r.s) < 40 then r.s + (s1 - r.s) * (1 - math.exp(-12 * dt)) else s1
					r.edge, r.v, r.h, r.pick, r.mode = net.edge, net.v, net.h, net.pick, net.mode
					r.t = net.t + m.age
				end
			end else nil,
		})
	end, f)
end

-- Off to a room: down its rails, or on foot in the workshop.
function Client.go(id: string, f: Frame?)
	load()
	waiting = nil
	if id == "violet" and not mate then
		runAt = if Client.state().out then os.clock() else nil
	end
	if Track.GALLERIES[id] then
		if not mate then
			Client.ask("ride", id)
		end
		gallery(id, f)
	elseif id == "deep" then
		if not mate then
			Client.ask("deep")
		end
		Deep.line(f)
	else
		if f then
			SandKit.unflash(f)
		end
		Deep.workshop()
	end
end

-- ---- The Lamp Room --------------------------------------------------------------------------------------------------------------

local lampCart: { cart: { any }, cage: { any }, bird: { any } } = { cart = {}, cage = {}, bird = {} }
local function cageAt(wound: boolean): CFrame
	local L = Rooms.LAMP
	if wound then
		local K = Kit.CAGE_AT
		return frame * CFrame.new(L.cart.u, 0.97, L.cart.v) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(K[1], K[2], K[3])
	end
	return frame * CFrame.new(L.cage.u, L.cage.y, L.cage.v)
end
local function putCage()
	local at = cageAt(Client.state().bird)
	SandKit.shift(lampCart.cage, at)
	SandKit.shift(lampCart.bird, at)
end
local function lampRoom()
	Client.build("lamp")
	local L = Rooms.LAMP
	local at = frame * CFrame.new(L.cart.u, 0.97, L.cart.v) * CFrame.Angles(0, math.pi / 2, 0)
	local cart, cage, bird = Cart.build(model :: Model, at, true)
	for _, b in cart do
		b.part.CanCollide = b.part.Size.Magnitude > 3
	end
	lampCart = { cart = cart, cage = cage, bird = bird }
	putCage()
	local s = Client.state()
	for _, id in Mine.LINE do
		for _, b in Client.tags(`map:{id}`) do
			if s.rooms[id] then
				b.part.Material = Enum.Material.Neon
				b.part.Color = Color3.fromHex("#ffd35c")
			end
		end
	end
	for _, b in Client.tags("best") do
		local label = b.part:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel?
		if label and s.best > 0 then
			label.Text = Ui.clock(s.best / 1000)
		end
	end
	if not s.bird then
		local p = spot("BenchSpot", L.bench, 3.4, "Wind her up", "Brass Canary", 11, 0.7)
		p.Triggered:Connect(function()
			Client.ask("bird")
			SandKit.play("mine-winch", 1.5, 0.25)
		end)
	end
	local function setOff()
		local now = Client.state()
		if not now.bird then
			SandKit.sfx("error")
			SandKit.toast("You'll need the brass canary first. She's on the workbench")
		elseif Mine.count(now.rooms) == 0 then
			Client.go("violet")
		else
			Cards.map(now, Client.go)
		end
	end
	spot("CartSpot", { u = L.cart.u, y = 0, v = L.cart.v }, 4, "Climb in", "Ore Cart", 11).Triggered:Connect(setOff)
	spot("MapSpot", { u = L.map.u, y = 0, v = L.map.v - 3 }, 4.5, "Look", "Map of the Mine", 10).Triggered:Connect(function()
		local now = Client.state()
		if now.bird then
			Cards.map(now, Client.go)
		else
			SandKit.toast("Violet Cut, Stamp Mill, the Sump, Blackdamp, then the Deep Line at the bottom")
		end
	end)
	spot("OutSpot", L.out, 4, "Climb out", "Way Out", 11).Triggered:Connect(function()
		Client.surface()
	end)
	-- (Two at the cart: one drives, the other can ride along behind.)
	local seat = spot("SeatSpot", { u = L.cart.u + 7, y = 0, v = L.cart.v }, 3, "Ride along", "Back Seat", 8)
	seat.Name = "SeatPrompt"
	seat.Enabled = false
	seat.Triggered:Connect(function()
		Client.ask("seat", if player:GetAttribute("MineSeat") == true then "" else "1")
	end)
end

-- Into the Lamp Room (from outside, or back from a ride).
function Client.home(words: string?, f: Frame?)
	load()
	if Rush.active() then
		Client.toBoard(words, f)
		return
	end
	waiting, mate = nil, nil
	if SandKit.moving then
		SandKit.unflash(f)
		return
	end
	local L = Rooms.LAMP
	local at = Mine.at("lamp", L.enter.u, 0.2, L.enter.v)
	local fromRide = Cart.active()
	SandKit.move({ x = at.x, y = at.y, z = at.z, yaw = L.enter.yaw }, {
		face = true,
		colour = DARK,
		words = words,
		ensure = function()
			if room ~= "lamp" then
				lampRoom()
			end
		end,
		after = function()
			SandKit.unflash(f)
			Client.announce("lamp")
			if not Client.state().bird and not fromRide then
				task.delay(4, function()
					if room == "lamp" and not Client.state().bird then
						SandKit.toast("Something on the workbench glints. Is that the singing?")
					end
				end)
			end
		end,
	})
end
-- Off on this week's Gem Rush, from its board.
local function rush(week: number)
	load()
	waiting = nil
	runAt = nil
	Rush.begin(week, mate ~= nil)
	gallery(Rush.gallery(), nil)
end
-- And back to the board after it.
function Client.toBoard(words: string?, f: Frame?, after: (() -> ())?)
	waiting, mate = nil, nil
	local going = SandKit.move(Rush.stand(), { face = true, colour = DARK, words = words, ensure = function()
		-- (Off the cart first, or it takes you back with it.)
		Client.drop()
		Rush.stop()
	end, after = function()
		SandKit.unflash(f)
		if after then
			after()
		end
	end })
	if not going then
		SandKit.unflash(f)
	end
end
-- And back up, in front of the mouth.
function Client.surface(words: string?)
	local x, y, z = Mine.camp(0, 0.4, 46)
	Client.ask("leave")
	SandKit.move({ x = x, y = y, z = z, yaw = -math.pi / 2 }, { face = true, colour = DARK, words = words, after = Client.drop })
end

-- ---- The quarry: the boards, the cart, the stones --------------------------------------------------------------------------

local camp: any = nil
local CAMP = CFrame.new(Mine.CAMP.x, Mine.CAMP.y, Mine.CAMP.z) * CFrame.Angles(0, -math.pi / 2, 0)
Client.CAMP = CAMP

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function cartAt(c: any): CFrame
	local T = Gate.TIPPED
	local k = ease(c.up)
	local lying = CAMP * CFrame.new(T.u, T.y, T.v) * CFrame.Angles(0, T.yaw, 0) * CFrame.Angles(0, 0, T.roll)
	return lying:Lerp(CAMP * CFrame.new(0, Gate.RAIL + math.sin(k * math.pi) * 1.4, c.v) * CFrame.Angles(0, math.pi, 0), k)
end
local function moveCart(c: any)
	local at = cartAt(c)
	SandKit.shift(c.cart, at)
	for i, list in c.stones do
		local x, y, z = Gate.stoneAt(i)
		SandKit.shift(list, at * CFrame.new(x, y, z))
	end
end
local function campSpot(name: string, u: number, y: number, v: number, action: string, object: string, reach: number, hold: number?): ProximityPrompt
	local p = (CAMP * CFrame.new(u, y, v)).Position
	return SandKit.prompt(SandKit.anchor(camp.model, name, p.X, p.Y, p.Z), action, object, reach, hold)
end
local function clearCamp()
	if camp then
		camp.model:Destroy()
		if camp.held then
			for _, b in camp.held do
				b.part:Destroy()
			end
		end
		camp = nil
	end
end

local function smash()
	SandKit.play("mine-crash", 0.9, 0.55)
	dust((CAMP * CFrame.new(0, 6, 54)).Position, "#b99a72", 26, 12)
	local c = camp
	task.spawn(function()
		local t = 0
		while t < 1.5 and camp == c do
			t += RunService.Heartbeat:Wait()
			for i, list in c.boards do
				local B = Gate.BOARDS[i]
				local side = if i % 2 == 0 then 1 else -1
				SandKit.shift(list, CAMP * CFrame.new(B.u + side * t * (6 + i), math.max(0.4, B.y + (9 + i) * t - 26 * t * t), B.v - t * (12 + i * 2)) * CFrame.Angles(t * 3, side * t * 2, B.turn + side * t * 4))
			end
		end
		if camp == c then
			clearCamp() -- (drawn again next step, open)
		end
	end)
end
local function push()
	local c = camp
	if c.rolling then
		return
	end
	c.rolling = true
	c.push.Enabled = false
	SandKit.play("cart-roll", 1, 0.3)
	task.spawn(function()
		local C = Mine.CART
		local far = C.boards - 5
		local t = 0
		while t < 1 and camp == c do
			t = math.min(1, t + RunService.Heartbeat:Wait() / 1.5)
			c.v = C.from + (far - C.from) * t * t
			moveCart(c)
		end
		if camp ~= c then
			return
		end
		if c.n >= Mine.STONES then
			Client.ask("push")
			smash()
			return
		end
		SandKit.play("mine-stamp", 1.3, 0.4)
		dust((CAMP * CFrame.new(0, 4, 54.5)).Position, "#b99a72", 6 + c.n * 2, 5)
		t = 0
		while t < 1 and camp == c do
			t = math.min(1, t + RunService.Heartbeat:Wait() / 1.7)
			c.v = far + (C.from - far) * ease(t)
			-- (The boards shiver.)
			for i, list in c.boards do
				local B = Gate.BOARDS[i]
				SandKit.shift(list, CAMP * CFrame.new(B.u, B.y, B.v + math.sin(t * 40 + i) * 0.25 * math.max(0, 1 - t * 3)) * CFrame.Angles(0, 0, B.turn))
			end
			moveCart(c)
		end
		if camp ~= c then
			return
		end
		c.rolling = false
		SandKit.toast(if c.n == 0 then "It bounced right off. The cart needs some weight in it" else "The boards creaked! A bit more weight will do it")
	end)
end

local function buildCamp()
	load()
	local s = Client.state()
	local m = Instance.new("Model")
	m.Name = "CanaryDeepGate"
	m.Parent = workspace
	local c: any = { model = m, open = s.door, out = s.out, boards = {}, stones = {}, cart = {}, up = 0, v = Mine.CART.from, n = 0, held = nil, rolling = false }
	camp = c
	SandKit.parts(Gate.pieces(s.door, s.out), CAMP, m)
	if s.out then
		Rush.camp(m, CAMP)
	end
	if s.door then
		campSpot("InSpot", 0, 5, 58, "Go in", "Canary Deep", 13).Triggered:Connect(function()
			if SandKit.afoot() then
				SandKit.sfx("whoosh")
				Client.home()
			end
		end)
		return
	end
	for i, B in Gate.BOARDS do
		c.boards[i] = SandKit.parts(Gate.board(i), CAMP * CFrame.new(B.u, B.y, B.v) * CFrame.Angles(0, 0, B.turn), m)
	end
	c.cart = SandKit.parts(Kit.cart(), cartAt(c), m)
	campSpot("ListenSpot", 0, 6, 53, "Listen", "Boarded Mine", 9).Triggered:Connect(function()
		SandKit.play("canary-song", 0.85, 0.22)
		SandKit.toast("Something is singing in there! The boards are too thick to pull off. Something heavy could break them")
	end)
	local T = Gate.TIPPED
	local stand = campSpot("StandSpot", T.u, 4, T.v, "Stand it up", "Ore Cart", 11, 0.8)
	c.push = campSpot("PushSpot", 3, 3.5, Mine.CART.from - 5, "Push", "Ore Cart", 9, 0.4)
	c.load = campSpot("LoadSpot", 3, 6, Mine.CART.from + 1, "Load it in", "Cut Stone", 13)
	c.take = campSpot("StoneSpot", Gate.PILE.u, 4, Gate.PILE.v, "Pick up", "Cut Stone", 11, 0.3)
	c.push.Enabled, c.load.Enabled, c.take.Enabled = false, false, false
	stand.Triggered:Connect(function()
		if not SandKit.afoot() then
			return
		end
		stand.Enabled = false
		SandKit.play("mine-winch", 1, 0.3)
		task.spawn(function()
			while c.up < 1 and camp == c do
				c.up = math.min(1, c.up + RunService.Heartbeat:Wait() / 0.9)
				moveCart(c)
			end
			c.ready = true
		end)
	end)
	c.push.Triggered:Connect(function()
		if SandKit.afoot() then
			push()
		end
	end)
	c.take.Triggered:Connect(function()
		if SandKit.afoot() and not c.held then
			SandKit.play("mine-stamp", 1.7, 0.2)
			c.held = SandKit.parts(Gate.stone(c.n + 1), CAMP, workspace)
			for _, b in c.held do
				b.part.CanCollide, b.part.CanQuery = false, false
			end
		end
	end)
	c.load.Triggered:Connect(function()
		if c.held and not c.rolling then
			for _, b in c.held do
				b.part.Parent = m
			end
			c.n += 1
			c.stones[c.n] = c.held
			c.held = nil
			moveCart(c)
			SandKit.play("mine-stamp", 1.4, 0.35)
			SandKit.toast(if c.n < Mine.STONES then `{c.n} of {Mine.STONES} stones in the cart` else "That's heavy enough. Give it a push!")
		end
	end)
end
local function stepCamp(root: BasePart)
	local c = camp
	if not c or c.open then
		return
	end
	if c.held then
		SandKit.shift(c.held, root.CFrame * CFrame.new(0, 0.4, -2.1))
	end
	if c.ready then
		c.push.Enabled = not c.rolling and not c.held
		c.load.Enabled = not c.rolling and c.held ~= nil and c.n < Mine.STONES
		c.take.Enabled = not c.rolling and c.held == nil and c.n < Mine.STONES
	end
end

-- ---- All of it, every frame ------------------------------------------------------------------------------------------------

local function light(id: string, green: boolean)
	for _, k in { "red", "green" } do
		local lit = (k == "green") == green
		for _, b in Client.tags(`{k}:{id}`) do
			b.part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			b.part.Color = Color3.fromHex(if k == "red" then (if lit then "#ff4a3a" else "#4a1d18") elseif lit then "#46e07a" else "#174a28")
			local l = b.part:FindFirstChildOfClass("PointLight")
			if l then
				l.Enabled = lit
			end
		end
	end
end
local function stepRoom(dt: number)
	local r = ride
	if not r then
		return
	end
	local at = Cart.at()
	local here = if at then at.Position else frame.Position
	for _, h in hammers do
		local up, safe = Track.stamp(h.q, r.t)
		local far = (h.at.Position - here).Magnitude
		if h.up ~= up and far < 260 and h.list[1] and h.list[1].part.Parent then
			if up < 0.02 and h.up >= 0.02 and far < 150 then
				SandKit.play("mine-stamp", 0.95 + math.random() * 0.1, 0.42 * (1 - far / 150) ^ 1.5)
				if far < 34 then
					Cart.shake(0.35)
				end
			end
			h.up = up
			SandKit.shift(h.list, h.at * CFrame.new(0, up * Kit.STAMP_UP, 0))
		end
		if h.safe ~= safe then
			h.safe = safe
			light(h.id, safe)
		end
	end
	if wheel then
		local w = wheel
		SandKit.shift(w.list, w.at * CFrame.Angles(0, 0, (r.t / w.q.T + w.q.ph) * math.pi / 2))
		local _, safe = Track.stamp(w.q, r.t)
		if w.safe ~= safe then
			w.safe = safe
			light("wheel", safe)
		end
	end
	for name, a in arrows do
		local e = r.g.edges[name]
		local pick = if e and r.edge == name then r.pick elseif e then (e.def or "L") else r.pick
		local want = if pick == "R" then math.pi else 0
		a.turn += (want - a.turn) * (1 - math.exp(-14 * dt))
		if (a.at.Position - here).Magnitude < 260 and (a.split == nil or a.split.s > r.s) then
			-- (A fork's goes up into the roof once the rails part: the camera would go through it.)
			local gone = if a.split then math.clamp((r.s - a.split.s - Track.FORK.from) / 14, 0, 1) else 0
			SandKit.shift(a.list, a.at * CFrame.new(0, math.sin(r.t * 3) * 0.4 + gone * gone * 26, 0) * CFrame.Angles(0, a.turn, 0))
		end
	end
	dark = math.max(0, dark - dt)
	local lens = Cart.lens()
	if lens then
		if lampFull == 0 then
			lampFull = lens.Brightness
		end
		lens.Brightness = if dark > 0.5 then 0 elseif dark > 0 then lampFull * (if math.random() < 0.5 then 0.2 else 1) else lampFull
	end
	if Rush.active() then
		Rush.step(r)
		Rush.shine(dt)
		Client.pill(Rush.pill())
	elseif Track.GALLERIES[room or ""] then
		local g, page = gems(room :: string)
		Client.pill({ name = Mine.ROOMS[room :: string].name, gems = g, hue = Cards.HUE[room :: string], page = page, right = Client.clock() })
	end
	if not mate then
		Client.tell(r.edge, r.s, r.v, r.h, r.t, r.pick, r.mode)
	end
end

local function answer(action: string, arg: string, result: string)
	if action == "mate" then
		if result == "over" then
			local was = mate ~= nil
			mate = nil
			if was and room and room ~= "lamp" then
				Client.home(if Rush.active() then "End of the ride! Take the front seat for a score of your own" else "Your friend's ride is over. Set off yourself, or ride along again")
			end
		else
			load()
			local id = tonumber(string.match(result, "^go|(%d+)"))
			if id then
				Cards.close()
				mate = { driver = id, net = nil, age = 0 }
				if arg == "rush" then
					rush(tonumber(string.match(result, "|(%d+)$")) or Rush.week())
					return
				end
				Client.go(arg)
				if arg == "deep" then
					Deep.answer("deep", "", (string.gsub(result, "^go|%d+|", "")))
				end
			end
		end
	elseif action == "rush" then
		local week = tonumber(string.match(result, "^go|(%d+)$"))
		if week and not ride then
			rush(week)
		end
	elseif action == "gems" then
		load()
		if not Rush.active() then
			return
		end
		local fade = if waiting then waiting.fade else nil
		local r = Rush.read(result)
		Client.toBoard(if r then nil else "That ride couldn't be counted. Have another go", fade, function()
			if r then
				Cards.rushed(r, function()
					Client.ask("rush")
				end)
				if r.beat and r.place == 1 then
					SandKit.toast(`Top of the board! You're this week's {Rush.TITLE}`)
				end
			end
		end)
	elseif action == "push" then
		SandKit.sfx("win") -- (the quest's own card says what's next)
	elseif action == "bird" then
		putCage()
		SandKit.play("canary-song", 1, 0.35)
		SandKit.toast("She's singing again! She'll go quiet if the air ahead is bad. Climb in the cart")
		local m = model
		local a = m and m:FindFirstChild("BenchSpot")
		if a then
			a:Destroy()
		end
	elseif action == "seat" then
		SandKit.toast(if result == "on" then "You're in the back seat. You'll go when your friend climbs in" else "You'll stay here this time")
	elseif action == "vein" then
		if mate then
			dug(arg)
		end
		Cart.say(`+{Ui.commas(Mine.VEIN_PAY)} coins`, "#ffe05a", 2)
		SandKit.sfx("coin")
		if result == "all" then
			Cards.prize()
		end
	elseif action == "page" and mate then
		Cards.page(arg, mate.driver)
	elseif action == "done" then
		local w = waiting
		if w and w.what == arg then
			waiting = nil
			task.delay(0.1, onward, arg, w.fade)
		end
	elseif Deep then
		Deep.answer(action, arg, result)
	end
end

function Client.start()
	if not Mine.OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local remote = remotes:WaitForChild("Mine", 60) :: RemoteEvent?
		stream = remotes:WaitForChild("MineRide", 60) :: RemoteEvent?
		if not remote or not stream then
			return
		end
		Client.ask = function(action: string, arg: string?)
			remote:FireServer(action, arg or "")
		end
		pcall(function()
			banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
		end)
		pcall(function()
			local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
			PlaceSounds.place("canarydeep", function()
				return if player:GetAttribute("InMine") == true then 1 else 0
			end)
		end)
		remote.OnClientEvent:Connect(function(action: string, arg: string, result: string)
			local ok, err = pcall(answer, action, arg, result)
			if not ok then
				warn("Mine:", err)
			end
		end)
		stream.OnClientEvent:Connect(function(edge: string, s: number, v: number, h: number, t: number, pick: string, mode: string)
			if mate then
				mate.net, mate.age = { edge = edge, s = s, v = v, h = h, t = t, pick = pick, mode = mode }, 0
			end
		end)
		local acc, indoors = 1, nil :: any
		RunService.Heartbeat:Connect(function(dt)
			local _, root = SandKit.body()
			if not root then
				return
			end
			local ok, err = pcall(function()
				if Cart then
					Cart.step(dt)
					stepRoom(dt)
					Deep.step(dt)
					if Cart.active() then
						seatOther()
					end
					if room then
						Client.carts()
					end
				end
				stepCamp(root)
			end)
			if not ok then
				warn("Mine:", err)
			end
			acc += dt
			if acc < 0.25 then
				return
			end
			acc = 0
			local p = root.Position
			local loaded = player:GetAttribute("CanaryDeep") ~= nil
			local far = math.sqrt((p.X - Mine.CAMP.x) ^ 2 + (p.Z - Mine.CAMP.z) ^ 2)
			if not camp and loaded and far < NEAR and p.Y > -10 then
				buildCamp()
			elseif camp and not camp.rolling and (far > FAR or p.Y < -10 or camp.out ~= Client.state().out or (camp.open ~= Client.state().door)) then
				clearCamp()
			end
			if room then
				-- (Carried off, or reset: the room's let go.)
				if not Mine.inside(room, p.X, p.Y, p.Z) and not SandKit.moving and not waiting then
					gone += 0.25
					if gone > 1.5 then
						Client.ask("leave")
						mate, runAt = nil, nil
						Client.drop()
					end
				else
					gone = 0
				end
				local w = waiting
				if w and os.clock() - w.at > 2.5 then
					w.at = os.clock()
					w.tries += 1
					if w.what == "rush" and w.tries < 5 then
						-- (Its answer's on the way.)
						return
					elseif w.tries > 3 then
						waiting = nil
						Client.home("The cart jammed. Try that ride again", w.fade)
					else
						Client.ask("done", w.what)
					end
				end
			end
			if room == "lamp" and model then
				local a = model:FindFirstChild("SeatSpot")
				local seat = a and a:FindFirstChild("SeatPrompt") :: ProximityPrompt?
				if seat then
					local company = false
					for _, q in Players:GetPlayers() do
						local r = q ~= player and q.Character and q.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if r and Mine.where(r.Position.X, r.Position.Y, r.Position.Z) == "lamp" then
							company = true
						end
					end
					seat.Enabled = company
					seat.ActionText = if player:GetAttribute("MineSeat") == true then "Get out" else "Ride along"
				end
			end
			local look = if room and not Deep.outside() then Mine.LOOKS[room] else nil
			if look ~= indoors then
				indoors = look
				DayNight.setIndoor(look)
				player:SetAttribute("InMine", if look then true else nil)
			end
		end)
		player.CharacterAdded:Connect(function()
			if room then
				Client.ask("leave")
			end
			waiting, mate, runAt = nil, nil, nil
			Client.drop()
		end)
	end)
end

return Client

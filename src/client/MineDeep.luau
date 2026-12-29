--!strict
-- The bottom of Canary Deep on this player's client (shared/MineDeep draws it, client/Mine runs the
-- rooms): the Deep Line, where every fork's signs are read from the cart before it's let go; Birdie's
-- workshop, its beams lifted off her car one by one; and the ride out in it, up through the whole mine
-- with the roof coming down behind, out of the air shaft and over the camp.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mine = require(Shared:WaitForChild("Mine")) :: any
local Kit = require(Shared:WaitForChild("MineKit")) :: any
local Track = require(Shared:WaitForChild("MineTrack")) :: any
local Rooms = require(Shared:WaitForChild("MineDeep")) :: any
local Cart = require(script.Parent.MineCart) :: any
local Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("MineCards")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Deep = {}
local player = Players.LocalPlayer
local DARK = "#0b0806"
local api: any = nil
local wasOut = false -- they'd already been out before this ride
function Deep.wire(a: any)
	api = a
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- Birdie's car, set down at a frame (its nose the way the frame looks). Nil while its model isn't in.
function Deep.car(at: CFrame): Model?
	return (require(script.Parent.DesertHQ) :: any).build(at, Mine.CAR)
end

-- ---- The Deep Line --------------------------------------------------------------------------------------------------------------

type Line = {
	n: number, seed: number, fork: any, aim: number, phase: string, -- "in" | "wait" | "go" | "end"
	edge: string, s: number, v: number, t: number, asked: number, tries: number, list: { any }, arrow: { any }, ax: number, word: string?, pages: any,
}
local line: Line? = nil
local WAY = { "1", "2", "3" }

local function dress(l: Line)
	for _, b in l.list do
		b.part:Destroy()
	end
	l.fork = Mine.fork(api.riding() or player.UserId, l.seed, l.n)
	l.list = api.add(Rooms.fork(l.fork), api.frame())
	l.edge, l.s, l.v, l.phase, l.word = "stem", 3, 16, "in", nil
	l.aim = 2
	api.pill({ name = Mine.ROOMS.deep.name, right = `{l.n} of {Mine.FORKS}` })
end
-- The roof coming in on the wrong track, over the mouth behind the cart (where the camera sees it); on
-- the ride out, in front of the car.
local function rockfall(at: CFrame, live: () -> boolean, ahead: number?)
	local list = {}
	for i = 1, 11 do
		local part = SandKit.parts(Rooms.stone(i), at, api.model())
		local a = i * 2.4
		list[i] = { list = part, x = (i - 6) * 1.5 + math.cos(a), z = 6.5 - (ahead or 0) + math.sin(a) * 2, y = 0.6 + (5 - math.abs(i - 6)) * 1.1 + i % 2 * 1.2, wait = i % 5 * 0.05 }
	end
	task.spawn(function()
		local t = 0
		while t < (if ahead then 1.5 else 1.1) and live() do
			t += RunService.Heartbeat:Wait()
			for i, q in list do
				local k = math.clamp((t - q.wait) / 0.42, 0, 1)
				SandKit.shift(q.list, at * CFrame.new(q.x, q.y + 26 * (1 - k * k), q.z) * CFrame.Angles(i + k * 2, i * 1.7, 0))
			end
		end
		for _, q in list do
			for _, b in q.list do
				b.part:Destroy()
			end
		end
	end)
end
local function again(l: Line, words: string?, colour: string?, after: number?)
	if after then
		task.wait(after)
		if line ~= l then
			return
		end
	end
	local f = SandKit.flash(DARK, 0.3)
	task.delay(0.4, function()
		if line == l then
			dress(l)
			Cart.cut()
			if words then
				Cart.say(words, colour, 3)
			end
		end
		task.wait(0.1)
		SandKit.unflash(f)
	end)
end
-- At the end of the way they took: on to the next fork, the roof coming in, or the workshop.
local function arrive(l: Line)
	l.phase = "end"
	local word = l.word
	if word == "good" then
		l.n += 1
		SandKit.play("mine-lantern", 1, 0.3)
		again(l, if l.n == Mine.HALF + 1 then "Halfway! Birdie left a lantern here" else "Good air. Keep going", "#a8ffb0")
	elseif word == "open" or word == "again" then
		line = nil
		if api.riding() then
			return -- (the driver's away: client/Mine takes us back)
		end
		Deep.workshop(if word == "open" then "The end of the line! What's that under the beams?" else nil)
	elseif word then
		local _, seed, n = string.match(word, "^(%a+)|(%d+)|(%d+)$")
		l.seed, l.n = tonumber(seed) or l.seed, tonumber(n) or 1
		Cart.shake(1)
		SandKit.play("mine-crash", 1, 0.45)
		local at = Cart.at()
		if at then
			rockfall(at, function()
				return line ~= nil
			end)
			api.dust((at * CFrame.new(0, 6, -6)).Position, "#9c8672", 18, 9)
		end
		-- (Seen, before it goes dark.)
		task.spawn(again, l, if l.n > 1 then "Dead end! Back to the lantern" else "Dead end! Back to the first fork", "#ffb08a", 0.75)
	end
end
local function go(l: Line)
	l.phase, l.asked = "go", os.clock()
	SandKit.play("mine-switch", 1, 0.45)
	api.ask("fork", `{l.n}|{l.aim}`)
end

-- Where the cart is, each frame: in to the switch, waiting there, then down the way that's picked.
local function pose(dt: number, input: any): (number, number, number, number, number, number)
	local l = line :: Line
	l.t += dt
	local stem = Track.DEEP.stem
	local net, age = api.net()
	if api.riding() then
		-- (In the back seat: wherever the driver's got to.)
		if net and l.phase ~= "end" then
			l.aim = tonumber(net.pick) or l.aim
			if net.edge == "stem" and l.edge ~= "stem" then
				l.edge, l.s = "stem", net.s
			elseif net.edge ~= l.edge and Track.DEEP[tonumber(net.edge) or 0] then
				l.edge, l.s = net.edge, net.s
			end
			local want = net.s + net.v * math.min(age, 0.4)
			l.s += (want - l.s) * (1 - math.exp(-10 * dt))
			l.v = net.v
			l.phase = net.mode
		end
	elseif l.phase == "in" then
		-- (Rolling to a stop at the switch.)
		local left = Rooms.STOP - l.s
		l.v = math.min(16, 1.5 + left * 1.6)
		l.s += l.v * dt
		if left < 0.12 then
			l.s, l.v, l.phase = Rooms.STOP, 0, "wait"
		end
	elseif l.phase == "wait" then
		if input.side and not Cards.showing() then
			local to = math.clamp(l.aim + (if input.side == "L" then -1 else 1), 1, 3)
			if to ~= l.aim then
				l.aim = to
				SandKit.play("mine-switch", 1.1, 0.3)
			end
		end
		if input.hop and l.t > 1.8 and not Cards.showing() then
			l.t = 0
			go(l)
		end
	elseif l.phase == "go" then
		l.v = math.min(44, l.v + 24 * dt)
		l.s += l.v * dt
		if l.edge == "stem" and l.s >= stem.len then
			l.edge, l.s = WAY[l.aim], l.s - stem.len
		end
		local e = if l.edge == "stem" then stem else Track.DEEP[l.aim]
		if l.edge ~= "stem" and l.s > e.len then
			if l.word then
				arrive(l)
			else
				l.s, l.v = e.len, 0
				if os.clock() - l.asked > 5 then
					-- (No word: begun again.)
					l.asked, l.tries = os.clock(), l.tries + 1
					if l.tries > 2 then
						line = nil
						api.home("The cart jammed. Try that ride again")
					else
						api.ask("deep")
					end
				end
			end
		end
	end
	if line == l and not api.riding() then
		api.tell(l.edge, l.s, l.v, 0, l.t, tostring(l.aim), l.phase)
	end
	local e = if l.edge == "stem" then stem else Track.DEEP[tonumber(l.edge) :: number]
	local u, y, v, yaw, climb = Track.at(e, math.min(l.s, e.len + 20))
	return u, y, v, yaw, climb, 0
end
-- From behind and above, all three ways in sight; it stays there while the cart rolls in.
local function view(at: CFrame): (CFrame, number?)
	local f = api.frame()
	local l = line
	local eye = f * CFrame.new(0, 15, 43)
	local look = f * Vector3.new(0, 6, -24)
	if l and l.edge ~= "stem" then
		local k = ease(l.s / 40)
		look = look:Lerp(at.Position + Vector3.new(0, 4, 0), k * 0.7)
		eye = eye:Lerp(f * CFrame.new(0, 12, 14), k * 0.6)
	end
	return CFrame.lookAt(eye.Position, look), 66
end
-- Whether she sings at the way they're aiming: nothing either way when her sign isn't out at this fork.
local function sings(): boolean?
	local l = line
	if not l or l.phase ~= "wait" or not l.fork.shown.bird then
		return nil
	end
	return l.fork.tracks[l.aim].bird == true
end

local keys: RBXScriptConnection? = nil
local function openPages()
	if line and not Cards.showing() then
		Cards.book(api.state().pages, api.riding() or player.UserId)
	end
end
local function pagesButton()
	local root = SandKit.hud()
	local hud = root and root:FindFirstChild("MineHud")
	if not hud then
		return
	end
	local touch = UserInputService.TouchEnabled
	local b = Ui.new("TextButton", { Name = "Pages", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 68), Size = UDim2.fromOffset(104, 46), BackgroundColor3 = Color3.fromHex("#e0a63e"), ZIndex = 20, Parent = hud }, { Ui.corner(14), Ui.stroke(2.5, Color3.fromHex("#1b1f24")) })
	Ui.text({ Text = if touch then "PAGES" else "PAGES  Q", TextSize = 21, Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = b })
	b.Activated:Connect(function()
		SandKit.sfx("click")
		openPages()
	end)
	keys = UserInputService.InputBegan:Connect(function(input: InputObject)
		if (input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY) and not UserInputService:GetFocusedTextBox() then
			openPages()
		end
	end)
end

local queued: string? = nil -- the server's word, come before the room was up
function Deep.line(f: Frame?)
	line, queued = nil, nil
	api.into("deep", function()
		local l: Line = { n = 1, seed = 1, fork = nil, aim = 2, phase = "in", edge = "stem", s = 3, v = 0, t = 0, asked = 0, tries = 0, list = {}, arrow = {}, ax = 0, word = nil, pages = nil }
		-- (The server says which forks; they come with its answer.)
		local t0 = os.clock()
		while not queued and os.clock() - t0 < 6 do
			task.wait(0.05)
		end
		local seed, n = string.match(queued or "", "^go|(%d+)|(%d+)$")
		if not seed then
			error("no word on the Deep Line")
		end
		l.seed, l.n = tonumber(seed) :: number, tonumber(n) :: number
		line = l
		l.arrow = api.add(Kit.arrow(), api.frame())
		Cart.whole(l.arrow)
		dress(l)
		local back = api.riding() ~= nil
		Cart.start({ parent = api.model(), frame = api.frame(), ride = nil, pose = pose, view = view, seat = if back then 2 else 1, go = "GO", still = true, sides = not back, sings = sings, event = function() end, leave = api.leave })
		pagesButton()
		if l.n > 1 then
			Cart.say("Birdie's lantern still burns here", "#ffd35c", 2.6)
		else
			Cart.say("Pick a track the logbook trusts", "#ffd35c", 3.2)
		end
	end, f)
end
local function stepLine(dt: number)
	local l = line
	if not l or #l.arrow == 0 then
		return
	end
	-- The arrow, down over the mouth they're aiming at.
	local e = Track.DEEP[l.aim]
	local u, _, v = Track.at(e, e.len)
	l.ax += (u - l.ax) * (1 - math.exp(-12 * dt))
	local up = 27 + math.sin(l.t * 4) * 0.7
	SandKit.shift(l.arrow, api.frame() * CFrame.new(l.ax, up, v + 9) * CFrame.Angles(0, 0, math.pi / 2))
	for _, b in l.arrow do
		b.part.Transparency = if l.phase == "wait" then 0 else 1
	end
	if l.phase == "wait" and not api.riding() then
		Cart.want("hop")
	end
end

-- ---- Birdie's workshop ------------------------------------------------------------------------------------------------------------

type Beam = { list: { any }, at: CFrame, up: number, gone: boolean, i: number }
local beams: { Beam } = {}
local pile: { order: { number }, level: { number }, gone: { [number]: boolean } } = { order = {}, level = {}, gone = {} }
local busy = false
local splitting: { [string]: string }? = nil

local function beamAt(i: number): CFrame
	local u, y, v, turn = Rooms.beamAt(i, pile.level[i])
	return api.frame() * CFrame.new(u, y, v) * CFrame.Angles(0, turn, 0)
end
local rests: { any } = {}
local function carReady()
	-- (The rocks the beams lay on roll away with the last of them, so there's a way in.)
	for i, b in rests do
		b.part.CanCollide = false
		task.spawn(function()
			local from, t = b.part.CFrame, 0
			local out = from.Position - (api.frame() * CFrame.new(Rooms.CAR.u, 0, Rooms.CAR.v)).Position
			local way = if out.Magnitude > 1 then Vector3.new(out.X, 0, out.Z).Unit else Vector3.xAxis
			while t < 1 and b.part.Parent do
				t = math.min(1, t + RunService.Heartbeat:Wait() / (1 + i % 3 * 0.15))
				b.part.CFrame = CFrame.new(from.Position + way * 9 * t - Vector3.new(0, 9 * t * t, 0)) * from.Rotation * CFrame.Angles(t * 2, 0, t)
			end
			if b.part.Parent then
				b.part:Destroy()
			end
		end)
	end
	rests = {}
	local C = Rooms.CAR
	api.spot("CarSpot", { u = C.u - 1, y = 0, v = C.v + 5.5 }, 3, "Climb in", Mine.CAR_NAME, 12, 0.3).Triggered:Connect(function()
		if not SandKit.moving then
			api.ask("climb")
		end
	end)
end
local function lift(b: Beam)
	b.gone = true
	SandKit.play("mine-winch", 0.8, 0.35)
	local side = if b.i % 2 == 0 then 1 else -1
	for _, q in b.list do
		q.part.CanCollide, q.part.CanQuery = false, false
	end
	task.spawn(function()
		while b.gone and b.up < 1 and api.room() == "car" do
			b.up = math.min(1, b.up + RunService.Heartbeat:Wait() / 1.1)
			local k = ease(b.up)
			SandKit.shift(b.list, b.at * CFrame.new(0, 16 * k, 0) * CFrame.Angles(side * k * 0.5, side * k * 0.4, 0))
			for _, q in b.list do
				q.part.Transparency = q.t + (1 - q.t) * math.clamp(b.up * 3 - 2, 0, 1)
			end
		end
	end)
end
local function slide()
	-- (They all come down again.)
	pile.gone = {}
	Cart.shake(0.6)
	SandKit.play("mine-crash", 1.1, 0.4)
	local C = Rooms.CAR
	api.dust((api.frame() * CFrame.new(C.u, 7, C.v)).Position, "#c49ab4", 20, 9)
	for _, b in beams do
		b.gone, b.up = false, 0
		SandKit.shift(b.list, b.at)
		for _, q in b.list do
			q.part.Transparency, q.part.CanCollide, q.part.CanQuery = q.t, q.solid, true
		end
	end
	SandKit.toast("The pile slid back down! Only lift a beam that has nothing resting on it")
end

function Deep.workshop(words: string?)
	local at = Rooms.STEP_OUT
	local to = Mine.at("car", at.u, at.y + 0.2, at.v)
	Cart.stop()
	api.pill(nil)
	SandKit.move({ x = to.x, y = to.y, z = to.z, yaw = at.yaw }, {
		face = true,
		colour = DARK,
		words = words,
		ensure = function()
			if api.room() == "car" then
				return
			end
			api.build("car")
			beams, busy = {}, false
			local f = api.frame()
			local C = Rooms.CAR
			local car = Deep.car(f * CFrame.new(C.u, C.y, C.v) * CFrame.Angles(0, C.yaw, 0))
			if car then
				car.Parent = api.model()
			end
			-- (Your own old cart, where it stopped.)
			Cart.build(api.model(), f * CFrame.new(Rooms.CART.u, 0.97, Rooms.CART.v) * CFrame.Angles(0, -math.pi / 2, 0), true)
			api.spot("BackSpot", { u = Rooms.CART.u, y = 0, v = Rooms.CART.v }, 4, "Ride back", "Lamp Room", 10).Triggered:Connect(api.leave)
			if api.state().rooms.car then
				carReady()
				return
			end
			pile.order, pile.level = Mine.pile(player.UserId)
			pile.gone = {}
			rests = api.add(Rooms.rests(pile.order, pile.level), f)
			local glow = Instance.new("Highlight")
			glow.FillColor, glow.FillTransparency, glow.OutlineColor = Color3.fromHex("#ffd35c"), 0.72, Color3.fromHex("#ffe9a8")
			glow.Enabled = false
			glow.Parent = api.model()
			for i = 1, #Mine.BEAMS do
				local place = beamAt(i)
				local holder = Instance.new("Model")
				holder.Name = "Beam"
				holder.Parent = api.model()
				local b: Beam = { list = SandKit.parts(Rooms.beam(i), place, holder), at = place, up = 0, gone = false, i = i }
				beams[i] = b
				local click = Instance.new("ClickDetector")
				click.MaxActivationDistance = 70
				click.Parent = holder
				for _, q in b.list do
					q.part.CanQuery = true
				end
				click.MouseHoverEnter:Connect(function()
					if not b.gone then
						glow.Adornee, glow.Enabled = holder, true
					end
				end)
				click.MouseHoverLeave:Connect(function()
					if glow.Adornee == holder then
						glow.Enabled = false
					end
				end)
				click.MouseClick:Connect(function()
					if b.gone or busy or SandKit.moving then
						return
					end
					busy = true
					task.delay(1.5, function()
						busy = false
					end)
					glow.Enabled = false
					api.ask("lift", tostring(i))
				end)
			end
		end,
		after = function()
			api.announce("car")
			if not api.state().rooms.car then
				task.delay(4.5, function()
					if api.room() == "car" and not api.state().rooms.car then
						SandKit.toast(if UserInputService.TouchEnabled then "Tap a beam to lift it off. Start with one that has nothing resting on it" else "Click a beam to lift it off. Start with one that has nothing resting on it")
					end
				end)
			end
		end,
	})
end

-- ---- The ride out --------------------------------------------------------------------------------------------------------------------

local C = Track.CLIMB.edges.up
local chunks: { [number]: Model } = {}
local wall: { any } = {}
local climbing = false
local ended = 0 -- since it reached the top, waiting for the server's word
local white: Frame? = nil
local whiteAt = 0

local function chunk(k: number)
	local m = Instance.new("Model")
	m.Name = `Chunk{k}`
	m.Parent = api.model()
	chunks[k] = m
	local function put(list: { any })
		for _, b in SandKit.parts(list, api.frame(), m) do
			if b.tag then
				table.insert(api.tags(b.tag), b)
			end
		end
	end
	put(Rooms.chunk(k))
	for i, q in C.things do
		if q.s >= (k - 1) * Rooms.CHUNK and q.s < k * Rooms.CHUNK then
			if q.k == "split" then
				SandKit.parts(Rooms.split(q, (splitting :: any)[q.id]), api.frame(), m)
			elseif q.k == "hammer" then
				api.hammer(q, `up{i}`, api.place(C, q.s, 1.2))
			end
		end
	end
end
-- The tunnel round the car: as far on as can be seen, let go once the roof's down behind.
local function stream(s: number, all: boolean?)
	local k0, k1 = math.max(1, math.floor((s - 66) / Rooms.CHUNK) + 1), math.min(Rooms.CHUNKS, math.floor((s + 250) / Rooms.CHUNK) + 1)
	for k, m in chunks do
		if k < k0 - 1 or k > k1 + 1 then
			m:Destroy()
			chunks[k] = nil
			api.prune()
		end
	end
	for k = k0, k1 do
		if not chunks[k] then
			chunk(k)
			if not all then
				return
			end
		end
	end
end

local WHY = {
	fall = "Cracked props! Take the side with the notches",
	caught = "Buried! Stay off the brake",
	gap = "The rails were gone! HOP over",
	hammer = "Flattened! Wait for the green lamp",
}
-- The daylight ahead takes over the screen, from just before the boards.
local function whiten()
	if not white then
		white, whiteAt = SandKit.flash("#fff6d8", 0.42), os.clock()
	end
end
local function finish()
	ended = os.clock()
	whiten()
	player:SetAttribute("Leaping", true)
	wasOut = api.state().out == true
	api.ask("out")
end
local function climbEvent(kind: string, arg: string?)
	if kind == "side" then
		if Cart.switching(api.ride()) then
			SandKit.play("mine-switch", 1, 0.4)
		end
	elseif kind == "crash" then
		SandKit.unflash(white)
		white = nil
		local at = Cart.at()
		if arg == "fall" and at then
			rockfall(at, function()
				return climbing
			end, 16)
		end
		api.crash(arg, WHY[arg or ""], if arg == "fall" then 0.75 else nil)
	elseif kind == "lamp" then
		SandKit.play("mine-lantern", 1, 0.25)
		Cart.say("Checkpoint", "#ffd35c", 1)
	elseif kind == "hop" then
		SandKit.play("mine-hop", 0.9, 0.35)
	elseif kind == "hot" then
		SandKit.play("mine-hiss", 1, 0.3)
	elseif kind == "done" then
		finish()
	end
end
local function climb(seed: number)
	api.into("climb", function()
		splitting = Mine.splits(seed)
		local r = Track.ride(Track.CLIMB, splitting)
		api.setRide(r)
		chunks, climbing, ended = {}, true, 0
		stream(r.s, true)
		for _, q in C.things do
			if q.k == "split" then
				api.arrow(`split{q.id}`, api.place(C, q.s, 15), q)
			end
		end
		wall = api.add(Rooms.fall(), api.place(C, 0, -200))
		api.add(Rooms.behind(), api.frame())
		Cart.start({
			parent = api.model(),
			frame = api.frame(),
			ride = r,
			car = function()
				local car = Deep.car(CFrame.identity)
				if car then
					car.Parent = api.model()
				end
				return car
			end,
			event = climbEvent,
			leave = api.leave,
		})
		Cart.say("The roof's coming down! GO!", "#ffd35c", 2.6)
		SandKit.play("mine-crash", 0.8, 0.5)
	end)
end
local rumble = 0
local aired = 0
local function stepClimb(dt: number)
	local r = api.ride()
	if not climbing or not r then
		return
	end
	stream(r.s)
	if r.mode == "ride" and r.s > C.len - 22 then
		whiten()
	end
	-- (The sky they come out under: it can have changed since they went in.)
	if os.clock() - aired > 2 then
		aired = os.clock()
		DayNight.airing()
	end
	local gap = r.s - r.chase
	SandKit.shift(wall, if r.chase > 0 then api.place(C, math.min(r.chase, C.len), 0) else api.place(C, 0, -200))
	rumble -= dt
	if rumble <= 0 and r.mode == "ride" then
		rumble = 1.1 + math.random() * 0.8
		SandKit.play("mine-rumble", 0.9 + math.random() * 0.2, 0.12 + 0.3 * math.clamp(1 - gap / 190, 0, 1))
		if gap < 90 then
			Cart.shake(0.6 * (1 - gap / 120))
		end
		-- (Grit shaken loose ahead.)
		local at = Cart.at()
		if at and not Motion.reduced() then
			api.dust((at * CFrame.new((math.random() - 0.5) * 14, 15, -30)).Position, "#a08a78", 5, 4)
		end
	end
	if gap < 45 and r.mode == "ride" then
		Cart.say("It's right behind you!", "#ff9a6a", 0.3)
	end
	api.pill({ name = Mine.ROOMS.climb.name, bar = r.s / C.len, right = api.clock() })
	if ended > 0 and os.clock() - ended > 5 then
		-- (No word: from the last lantern again.)
		ended = 0
		player:SetAttribute("Leaping", nil)
		SandKit.unflash(white)
		white = nil
		Track.back(r)
		Cart.cut()
	end
end

-- Out through the boards of the air shaft and over the whole camp.
local flying = false
function Deep.outside(): boolean
	return flying
end
local function hush()
	-- (The prize card goes first: "landed" lets it up, and a moment later the notices.)
	if player:GetAttribute("Leaping") == true then
		player:SetAttribute("Leaping", "landed")
		task.delay(0.6, function()
			if player:GetAttribute("Leaping") == "landed" then
				player:SetAttribute("Leaping", nil)
			end
		end)
	end
end
local function burst()
	local L = Mine.LAUNCH
	local at = CFrame.new(L.x, L.y + 5, L.z) * CFrame.Angles(0, L.yaw, 0)
	api.dust(at.Position, "#cdbba6", 26, 14)
	for i = 1, 12 do
		local p = Instance.new("Part")
		p.Name = "ThrownBoard"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Size = if i % 3 == 0 then Vector3.new(2.6, 2.2, 2) else Vector3.new(6 + i % 4 * 1.6, 1.5, 0.4)
		p.Color = Color3.fromHex(if i % 3 == 0 then "#7a7672" elseif i % 2 == 0 then "#8d6748" else "#a1764a")
		p.Material = if i % 3 == 0 then Enum.Material.Slate else Enum.Material.WoodPlanks
		p.Parent = workspace
		task.spawn(function()
			local v, spin, t = Vector3.new((i - 6.5) * 4.6, 14 + i % 4 * 6, -46 - i % 3 * 12), (i % 3 - 1) * 5 + 1.5, 0
			while t < 1.3 do
				t += RunService.Heartbeat:Wait()
				p.CFrame = at * CFrame.new(v * t + Vector3.new(0, -48 * t * t, 0)) * CFrame.Angles(spin * t, spin * 0.7 * t, 0)
				p.Transparency = math.clamp((t - 0.9) / 0.4, 0, 1)
			end
			p:Destroy()
		end)
	end
end
local function leap(result: string)
	local fade = white
	white, ended = nil, 0
	local L, B = Mine.LAUNCH, Mine.LANDING
	local character, root, humanoid = SandKit.body()
	if not character or not root or not humanoid then
		SandKit.unflash(fade)
		hush()
		return
	end
	SandKit.moving = true
	-- (All white first: the ride's end is let go behind it.)
	task.wait(math.max(0, 0.5 - (os.clock() - whiteAt)))
	flying = true
	player:SetAttribute("MineLeap", true)
	-- (The quarry's own title waits until they're down: it came up across the car.)
	;(require(script.Parent.PlaceBanner) :: any).yieldFor(0.7 + Mine.LEAP.time + 1.5)
	Cart.stop()
	player:SetAttribute("FullScreenUi", true)
	api.drop()
	pcall(function()
		root.Anchored = true
		root.CFrame = CFrame.new(L.x, L.y + 3, L.z)
		player:RequestStreamAroundAsync(Vector3.new(L.x, L.y, L.z), 2)
	end)
	task.wait(0.7)
	local car = Deep.car(CFrame.identity)
	if car then
		car.Parent = workspace
	end
	local pivot = if car then car:GetPivot() else CFrame.identity
	if car then
		Cart.hide(character, true)
	end
	burst()
	SandKit.unflash(fade)
	SandKit.play("mine-crash", 1, 0.5)
	SandKit.play("boost", 0.8, 0.3)
	player:SetAttribute("FullScreenUi", true)
	local cam = workspace.CurrentCamera
	local still = Motion.reduced()
	local function put(k: number, roll: number): CFrame
		local x, y, z, pitch = Mine.leapAt(k)
		local at = CFrame.new(x, y, z) * CFrame.Angles(0, L.yaw, 0) * CFrame.new(0, 0, -roll) * CFrame.Angles(pitch * 0.8 * math.clamp((1 - k) / 0.12, 0, 1), 0, 0)
		if car then
			car:PivotTo(at * CFrame.Angles(0, math.pi, 0) * pivot)
		end
		root.CFrame = at * CFrame.new(0, 2.2, 0)
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local side = 1 - ease((k - 0.6) / 0.35)
			if still then
				side = 0
			end
			local flat = CFrame.new(at.Position) * CFrame.Angles(0, L.yaw, 0)
			local eye = (flat * Vector3.new(0, 8, 24)):Lerp(flat * Vector3.new(34 - 8 * k, 6, -26 + 20 * k), side)
			cam.CFrame = CFrame.lookAt(eye, at.Position + Vector3.new(0, 1.5, 0))
			cam.FieldOfView = 70
		end
		return at
	end
	local t = 0
	local down = false
	while t < Mine.LEAP.time + 1.2 and character.Parent and humanoid.Health > 0 do
		local dt = math.min(RunService.Heartbeat:Wait(), 0.1)
		t += dt
		local k = math.min(1, t / Mine.LEAP.time)
		local after = math.max(0, t - Mine.LEAP.time)
		-- (Then it rolls to a stop.)
		put(k, 16 * (1 - (1 - math.min(1, after / 1.2)) ^ 2))
		if k >= 1 and not down then
			down = true
			api.dust(Vector3.new(B.x, B.y + 1, B.z), "#b9a57a", 22, 10)
			SandKit.play("step", 0.6, 0.5)
			SandKit.sfx("win")
		end
	end
	local at = put(1, 16)
	Cart.hide(nil, false, 1.2)
	if root.Parent then
		-- (On the track behind her.)
		root.CFrame = at * CFrame.new(0, 3.2, 12)
		root.Anchored = false
	end
	Cart.free()
	player:SetAttribute("FullScreenUi", nil)
	if cam then
		cam.CameraType = Enum.CameraType.Custom;
		(require(script.Parent.TownCamera) :: any).follow()
	end
	flying, SandKit.moving = false, false
	player:SetAttribute("MineLeap", nil)
	hush()
	local ms = tonumber(string.match(result, "|(%d+)$"))
	if ms then
		SandKit.toast(`The whole mine in {Ui.clock(ms / 1000)}!{if string.sub(result, 1, 4) == "best" then " Your best run yet" else ""}`)
	elseif wasOut then
		SandKit.toast("Out through the air shaft again! 💥")
	end
	-- The camera at the shaft caught it (after the prizes, the first time out).
	task.delay(2.6, Cards.photo, function()
		-- (The first time out: there's more to do.)
		if player:GetAttribute("RushBest") == nil or player:GetAttribute("RushBest") == 0 then
			SandKit.toast("Gem Rush is open! Its board is by the rails at the quarry")
		end
	end)
	-- (It stays a while, then goes: theirs is in the garage.)
	if car then
		task.delay(14, function()
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
				end
			end
			task.wait(1.1)
			car:Destroy()
		end)
	end
end

-- ---- What the server says, and every frame ------------------------------------------------------------------------------------

function Deep.answer(action: string, arg: string, result: string)
	if action == "deep" then
		queued = result
		local l = line
		if l and l.phase == "go" then
			l.word = `bad{string.sub(result, 3)}` -- (begun again)
		end
	elseif action == "fork" then
		local l = line
		if l then
			l.word = result
			if api.riding() then
				-- (The driver's cart is down there already.)
				task.delay(0.9, function()
					if line == l and l.word then
						arrive(l)
					end
				end)
			end
		end
	elseif action == "lift" then
		busy = false
		if result == "drop" then
			slide()
			return
		end
		local b = beams[tonumber(arg) or 0]
		if b then
			pile.gone[b.i] = true
			lift(b)
		end
		if result == "open" then
			SandKit.sfx("win")
			SandKit.toast("She's free! Birdie's record car, right where she hid it")
			carReady()
		end
	elseif action == "climb" then
		local seed = tonumber(string.match(result, "^go|(%d+)$"))
		if seed then
			climb(seed)
		end
	elseif action == "out" then
		if ended > 0 then
			ended = 0
			task.spawn(function()
				local ok, err = pcall(leap, result)
				if not ok then
					warn("Mine: leap:", err)
					flying, SandKit.moving = false, false
					player:SetAttribute("FullScreenUi", nil)
					player:SetAttribute("MineLeap", nil)
					local _, root = SandKit.body()
					if root then
						root.Anchored = false
					end
					hush()
				end
			end)
		end
	end
end

function Deep.drop()
	if keys then
		keys:Disconnect()
		keys = nil
	end
	line, climbing, splitting = nil, false, nil
	beams, chunks, wall = {}, {}, {}
	SandKit.unflash(white)
	white = nil
	if ended > 0 then
		ended = 0
		player:SetAttribute("Leaping", nil)
	end
end

function Deep.step(dt: number)
	stepLine(dt)
	stepClimb(dt)
end

return Deep

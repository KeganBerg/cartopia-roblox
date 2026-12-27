--!strict
-- The two drives of the 1955 mystery on this player's client (shared/PastRun has the ways and the
-- rules): the ice truck they follow from Steele's gates to the cannery, its driver looking round at
-- three stops; the cannery's doors, and the Tomorrow wherever she stands (in the shed, on the
-- show's stage, on Main Street to go home); and the race to the square, two black sedans going
-- wherever the player went. Only this player sees any of it, so friends can each be at their own
-- step. client/PastCase builds this with the rest of the mystery and steps it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cannery = require(Shared:WaitForChild("PastCannery")) :: any
local Case = require(Shared:WaitForChild("PastCase")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Places = require(Shared:WaitForChild("PastPlaces")) :: any
local Rules = require(Shared:WaitForChild("PastRun")) :: any
local Trip = require(Shared:WaitForChild("PastTrip")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local PastLife = require(script.Parent:WaitForChild("PastLife")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local Run = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local DARK = "#0d0f16"
local SLIDE = 1.4 -- seconds the doors take to open
local CRUMB = 3 -- studs between the places the player's car is remembered at
local LEFT = 2.5 -- seconds out of the car before the race is off

type Car = { model: Model, detail: any }

local folder: Instance? = nil
local send: (action: string, a: any?) -> () = function() end
local step: string? = nil
local prompts: { [string]: ProximityPrompt } = {}
local label: TextLabel? = nil
local said = ""

local truck: Car? = nil
local trail: any = nil -- shared/PastRun's Trail
local truckAt = HIDDEN
local truckIgnores = 0 -- how long he still drives on whatever's in his way, having waited too long
local truckWaited = 0
local footTold = false

local doors: { any } = {}
local doorFrame = CFrame.identity
local doorOpen = 0
local unlocked = false
local tomorrow: Car? = nil
local tomorrowAt = ""

type Chaser = { car: Car?, s: number, v: number }
type Race = {
	began: number,
	gate: number,
	crumbs: { { x: number, z: number, s: number } },
	gone: number,
	chasers: { Chaser },
	held: number,
	out: number,
	done: boolean,
}
local race: Race? = nil
local block: Model? = nil

local function town(a: number, b: number, y: number, yaw: number): CFrame
	local x, z = Past.toWorld(a, b)
	return CFrame.new(x, Past.Y + y, z) * CFrame.Angles(0, yaw, 0)
end
local function makeCar(id: string, color: string?, parent: Instance, lit: boolean?): Car?
	-- (nil until the model's been through its first publish.)
	local m, detail = WorldLife.trafficCar(id, color)
	if not m then
		return nil
	end
	if lit then
		for _, l in PastLife.headlights(m) do
			l.Enabled = true
		end
	end
	m:PivotTo(HIDDEN)
	m.Parent = parent
	return { model = m, detail = detail }
end
local function put(c: Car?, at: CFrame, dt: number)
	if not c then
		return
	end
	c.model:PivotTo(at)
	local cam = workspace.CurrentCamera
	if cam then
		CarDetail.lod(c.detail, (at.Position - cam.CFrame.Position).Magnitude)
	end
	if dt > 0 then
		CarDetail.wheels(c.detail, at, dt)
	end
end

-- A word of warning over the road, one at a time.
local function say(text: string, colour: string?)
	if text == said then
		return
	end
	said = text
	if label then
		label:Destroy()
		label = nil
	end
	local root = if text ~= "" then SandKit.hud() else nil
	if root then
		label = Ui.text({
			Name = "RunWarning",
			Text = text,
			TextSize = 40,
			TextColor3 = Color3.fromHex(colour or "#ff7a5a"),
			-- (Read over anything: the drive-in's lit screen comes up right behind it.)
			Stroke = 4,
			Shadow = 3,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.34),
			Size = UDim2.fromOffset(460, 56),
			Parent = root,
		})
	end
end

-- The player's own place, and whether they're at the wheel.
local function me(): (BasePart?, boolean)
	local _, root = SandKit.body()
	return root, player:GetAttribute("Driving") == true
end

-- ---- Following the truck --------------------------------------------------------------------------

local function truckAhead(at: CFrame, dt: number): number
	truckIgnores = math.max(0, truckIgnores - dt)
	local room = if truckIgnores > 0 then 1 else PastLife.room(at)
	truckWaited = if room < 0.2 then truckWaited + dt else 0
	if truckWaited > 4 then
		truckWaited, truckIgnores = 0, 3
	end
	return room
end

local function backTo(words: string)
	SandKit.sfx("error")
	local f = SandKit.flash(DARK, 0.25)
	task.delay(0.45, function()
		SandKit.unflash(f)
		SandKit.toast(words)
	end)
end

local function follow(dt: number)
	local root, driving = me()
	local st = trail
	if not st then
		st = Rules.trail()
		trail = st
	end
	local away: number? = nil
	if root then
		local d = Vector2.new(root.CFrame.Position.X - truckAt.X, root.CFrame.Position.Z - truckAt.Z).Magnitude
		if driving then
			away = d
		elseif st.waiting and d < 70 and truckAt ~= HIDDEN and not footTold then
			footTold = true
			SandKit.toast("You'll never keep up on foot. Borrow a car by the barn 🚗")
		end
	end
	local what = Rules.follow(st, dt, away, truckAhead(truckAt, dt))
	local a, b, yaw = Rules.point(Rules.TRAIL, st.s)
	truckAt = town(a, b, 0, yaw)
	put(truck, truckAt, dt)
	PastLife.extra.truck = { x = truckAt.X, z = truckAt.Z, r = 7 }
	if what == "off" then
		if st.from == 0 then
			send("trail")
			SandKit.toast("There he goes. Stay well back, and stop when he stops 🚚")
		end
	elseif what == "seen" then
		backTo("He spotted you! Back off a little, then follow him again")
	elseif what == "lost" then
		backTo("You lost him. He's stopped where the light is")
	elseif what == "there" then
		send("trailed")
	end
	if st.waiting or what then
		say("")
	elseif st.wonder > 0.15 then
		say("Too close! Drop back")
	elseif st.look > 0 then
		say("He's looking back!", "#ffd23f")
	elseif st.far > 0.8 then
		say("You're losing him!", "#ffd23f")
	else
		say("")
	end
end

-- ---- The race -------------------------------------------------------------------------------------

local function clearRace()
	local r = race
	race = nil
	if r then
		for _, c in r.chasers do
			if c.car then
				c.car.model:Destroy()
			end
		end
	end
	if block then
		block:Destroy()
		block = nil
	end
	PastLife.cleared = nil
	player:SetAttribute("PastClock", nil :: any)
	say("")
end

-- Two more of his cars across the end of Main Street.
local function barricade(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "Barricade"
	for i, b in { -9.5, 9.5 } do
		local at = town(Rules.BLOCK, b, 0, 0.12 * (i * 2 - 3))
		put(makeCar("svc:sedan55", "#1d1f24", m), at, 0)
		local p = Instance.new("Part")
		p.Name = "BarricadeBlock"
		p.Size = Vector3.new(7, 6, 18)
		p.CFrame = at * CFrame.new(0, 3, 0)
		p.Transparency = 1
		p.Anchored = true
		p.CastShadow = false
		p.Parent = m
	end
	m.Parent = parent
	block = m
end

local function begin()
	local f = folder
	if not f then
		return
	end
	clearRace()
	local crumbs = {}
	local gone = -Rules.LEAD_IN.length
	for s = 0, Rules.LEAD_IN.length, CRUMB do
		local a, b = Rules.point(Rules.LEAD_IN, s)
		local x, z = Past.toWorld(a, b)
		table.insert(crumbs, { x = x, z = z, s = gone + s })
	end
	local chasers: { Chaser } = {}
	for i, back in Rules.HEAD_START do
		chasers[i] = { car = makeCar("svc:sedan55", "#1d1f24", f, true), s = -back, v = 0 }
	end
	race = { began = workspace:GetServerTimeNow(), gate = 1, crumbs = crumbs, gone = 0, chasers = chasers, held = 0, out = 0, done = false }
	PastLife.cleared = "main"
	barricade(f)
	SandKit.sfx("rescue.rumble")
	SandKit.toast("Steele's men have Main Street blocked. Take the ring road to the square! 🏁")
end

-- The server's said yes: off once they're at her wheel.
local function setOff()
	task.spawn(function()
		local from = os.clock()
		while os.clock() - from < 8 do
			if player:GetAttribute("Driving") == true and player:GetAttribute("Rental") == Trip.TOMORROW.id then
				begin()
				return
			end
			task.wait(0.1)
		end
	end)
end

local function again(words: string)
	clearRace()
	backTo(words)
	task.delay(0.3, function()
		send("run")
	end)
end

-- Where the player's car was at `s` along its own trail.
local function crumbAt(r: Race, s: number): (CFrame?)
	local list = r.crumbs
	for i = #list - 1, 1, -1 do
		local p, q = list[i], list[i + 1]
		if p.s <= s then
			local k = math.clamp((s - p.s) / math.max(0.1, q.s - p.s), 0, 1)
			local dx, dz = q.x - p.x, q.z - p.z
			return CFrame.new(p.x + dx * k, Past.Y, p.z + dz * k) * CFrame.Angles(0, math.atan2(dx, dz), 0)
		end
	end
	return nil
end

local function racing(r: Race, dt: number)
	local root, driving = me()
	local left = Rules.TIME - (workspace:GetServerTimeNow() - r.began)
	if not root or not driving or player:GetAttribute("Rental") ~= Trip.TOMORROW.id then
		r.out += dt
		if r.out > LEFT then
			clearRace()
			SandKit.toast("The Tomorrow's back in the cannery whenever you're ready 🏭")
		end
		return
	end
	r.out = 0
	if r.done then
		return
	end
	-- Where they've been.
	local last = r.crumbs[#r.crumbs]
	local d = Vector2.new(root.CFrame.Position.X - last.x, root.CFrame.Position.Z - last.z).Magnitude
	if d >= CRUMB then
		r.gone += d
		table.insert(r.crumbs, { x = root.CFrame.Position.X, z = root.CFrame.Position.Z, s = r.gone })
		if #r.crumbs > 140 then
			table.remove(r.crumbs, 1)
		end
	end
	local speed = CarDrive.speed()
	local close = false
	local ahead: Chaser? = nil
	for i, c in r.chasers do
		if Rules.TIME - left > Rules.WAIT then
			local want = Rules.chaser(r.gone - c.s, speed, i)
			c.v += math.clamp(want - c.v, -60 * dt, 34 * dt)
			c.s = math.min(c.s + c.v * dt, r.gone - 7)
			if ahead then
				c.s = math.min(c.s, ahead.s - 17)
			end
		end
		ahead = c
		local at = crumbAt(r, c.s)
		if at then
			put(c.car, at, dt)
			close = close or Vector2.new(at.X - root.CFrame.Position.X, at.Z - root.CFrame.Position.Z).Magnitude < Rules.GRAB
		end
	end
	r.held = if close and math.abs(speed) < Rules.SLOW then r.held + dt else math.max(0, r.held - dt)
	-- Through the next gate?
	local a, b = Past.toTown(root.CFrame.Position.X, root.CFrame.Position.Z)
	local ga, gb = Rules.point(Rules.RACE, Rules.GATES[r.gate])
	if (a - ga) ^ 2 + (b - gb) ^ 2 < Rules.GATE ^ 2 then
		SandKit.sfx("sparkle")
		if r.gate == #Rules.GATES then
			r.done = true
			say("")
			send("raced")
			return
		end
		r.gate += 1
	end
	player:SetAttribute("PastClock", string.format("0:%02d", math.max(0, math.ceil(left))))
	if left <= 0 then
		again("Midnight, and the show's over! Try the race again")
	elseif r.held > Rules.HOLD then
		again("They boxed you in! Try the race again")
	elseif r.held > 0.3 then
		say("They've got you! Drive!")
	elseif left < 10 then
		say(`{math.ceil(left)}`, "#ffd23f")
	else
		say("")
	end
end

-- ---- The doors and the car ------------------------------------------------------------------------

local function slide(dt: number)
	local open = unlocked or (step ~= nil and Case.after(step, "free")) or step == nil
	local want = if open then 1 else 0
	if doorOpen == want or #doors == 0 then
		return
	end
	-- (Already open when they get there, if it's been done before.)
	doorOpen = if unlocked then math.min(1, doorOpen + dt / SLIDE) else want
	local k = 1 - (1 - doorOpen) ^ 3
	local shift = Cannery.DOOR.w / 2 * k
	for _, side in { "left", "right" } do
		local list = {}
		for _, p in doors do
			if p.tag == side then
				table.insert(list, p)
			end
		end
		SandKit.shift(list, doorFrame * CFrame.new(if side == "left" then -shift else shift, 0, 0))
	end
	for _, p in doors do
		if p.tag == "lock" then
			p.part.Transparency = if want == 1 then 1 else p.t
		end
	end
end

-- Where the Tomorrow's standing just now: "" nowhere to be seen.
local function whereabouts(): string
	if player:GetAttribute("Rental") == Trip.TOMORROW.id and player:GetAttribute("Driving") == true then
		return ""
	elseif step == "free" or step == "race" then
		return if race then "" else "tomorrow"
	elseif step == "home" then
		return "start"
	elseif step == "stage" or step == nil then
		return "stage"
	end
	return ""
end
local function stand()
	local where = whereabouts()
	if where == tomorrowAt or not tomorrow then
		return
	end
	tomorrowAt = where
	if where == "" then
		tomorrow.model:PivotTo(HIDDEN)
		return
	end
	local a, b, y = Places.clue(where)
	local at = if where == "stage" then town(0, 0, Rules.STAGE_TOP, 0.6) elseif where == "start" then town(a, b, 0, math.pi / 2) else town(a, b, y, math.pi)
	put(tomorrow, at, 0)
end

-- ---- With the rest of the mystery -------------------------------------------------------------------

export type Api = {
	send: (action: string, a: any?) -> (),
	open: (show: (any, any) -> ()) -> boolean,
	event: RemoteEvent?,
}

function Run.build(f: Instance, api: Api)
	folder = f
	send = api.send
	truck = makeCar(Case.TRUCKS[Case.RIGHT_TRUCK].model, Case.TRUCKS[Case.RIGHT_TRUCK].color, f, true)
	tomorrow = makeCar(Trip.TOMORROW.model, nil, f)
	local C = Places.CANNERY
	doorFrame = town(C.a, C.b, C.y, C.yaw)
	doors = SandKit.parts(Cannery.door(), doorFrame, f)
	local function add(id: string, what: string, up: number, action: string, object: string, reach: number, go: () -> ())
		local a, b, y = Places.clue(what)
		local at = town(a, b, y + up, 0)
		local p = SandKit.prompt(SandKit.anchor(f, "RunSpot", at.X, at.Y, at.Z), action, object, reach)
		p.Enabled = false
		p.Triggered:Connect(go)
		prompts[id] = p
	end
	add("unlock", "gate", 5, "Unlock the doors", "Brass key", 12, function()
		unlocked = true
		SandKit.sfx("unlock")
		SandKit.toast("There she is. The Tomorrow! ✨")
	end)
	add("wake", "tomorrow", 4, "Wake her up", "The Tomorrow", 14, function()
		if SandKit.afoot() then
			api.open(function(c, ctx)
				c.wakeCard(ctx, api.event)
			end)
		end
	end)
	add("run", "tomorrow", 4, "Race to the square", "The Tomorrow", 14, function()
		send("run")
	end)
	add("accuse", "stage", 4, "Name the thief", "Show stage", 12, function()
		api.open(function(c, ctx)
			c.stageCard(ctx, api.event, player.UserId)
		end)
	end)
	add("ride", "start", 4, "Drive her home", "The Tomorrow", 14, function()
		send("ride")
	end)
end

function Run.clear()
	clearRace()
	folder = nil
	truck, tomorrow = nil, nil
	table.clear(doors)
	table.clear(prompts)
	trail = nil
	truckAt = HIDDEN
	footTold = false
	unlocked = false
	doorOpen = 0
	tomorrowAt = ""
	step = nil
	PastLife.extra.truck = nil
	PastLife.hidden[Case.RIGHT_TRUCK] = nil
	player:SetAttribute("PastLate", nil :: any)
	PastLife.crowd, PastLife.watch = false, nil
end

-- The server's answers (server/PastCase).
function Run.told(action: string, result: string)
	if action == "wake" or action == "run" then
		if result == "right" or result == "ok" then
			setOff()
		end
	elseif action == "raced" then
		if result == "right" then
			clearRace()
		else
			again("Midnight, and the show's over! Try the race again")
		end
	elseif action == "ride" and result == "ok" then
		SandKit.toast("Hold the boost all the way: 155 MPH before the BACK TO TODAY sign 🏁")
	elseif action == "accuse" and result == "wrong" then
		-- The evening starts over: back at the barn, at the edge of town.
		task.delay(1.4, function()
			local A = Trip.ARRIVE
			local at = town(A.a, A.b, A.y, 0)
			SandKit.move({ x = at.X, y = at.Y, z = at.Z, yaw = A.yaw + math.pi }, { colour = "#fff3d6", fade = 0.8, words = "The evening starts over. Think about what points to him and nobody else 🕖" })
		end)
	end
end

-- Which clue they're on now (nil: all done).
function Run.at(now: string?)
	step = now
end

-- Where the glowing column stands for these steps (nil: none), and whether it's this module's to say.
function Run.column(): (boolean, Vector3?)
	local function over(a: number, b: number): Vector3
		return town(a, b, 0, 0).Position
	end
	if step == "tail" then
		return true, if trail and trail.waiting then truckAt.Position else nil
	elseif step == "free" or step == "race" then
		local r = race
		if r then
			local a, b = Rules.point(Rules.RACE, Rules.GATES[r.gate])
			return true, over(a, b)
		end
		local a, b = Places.clue(if step == "free" and not unlocked then "gate" else "tomorrow")
		return true, over(a, b)
	elseif step == "stage" then
		local a, b = Places.clue("stage")
		return true, over(a, b)
	elseif step == "home" then
		if whereabouts() == "" then
			return true, over(Trip.GATE.a, 0)
		end
		local a, b = Places.clue("start")
		return true, over(a, b)
	end
	return false, nil
end

-- The crowd along Main Street, all eyes on the Tomorrow: a cheer goes up as she pulls away and again
-- halfway down.
local cheered = 0
local function cheer()
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if whereabouts() == "start" then
		cheered = 0
		PastLife.watch = if tomorrow then tomorrow.model:GetPivot().Position else nil
		return
	end
	if not root then
		return
	end
	PastLife.watch = root.Position
	local a = Past.toTown(root.Position.X, root.Position.Z)
	local due = if a > 200 then 2 elseif a > 100 then 1 else 0
	if due > cheered then
		cheered = due
		pcall(function()
			(require(script.Parent:WaitForChild("PlaceSounds")) :: any).call("cheer", nil, 0.7)
		end)
	end
end

function Run.step(dt: number)
	if not folder then
		return
	end
	-- (The parked ice truck's gone from its lot once he's been sent for.)
	local moved = step == nil or not Case.before(step, "tail")
	PastLife.hidden[Case.RIGHT_TRUCK] = if moved then true else nil
	if step == "tail" then
		follow(dt)
	else
		if step == "free" and truckAt == HIDDEN then
			local a, b, yaw = Rules.point(Rules.TRAIL, Rules.TRAIL.length)
			truckAt = town(a, b, 0, yaw)
			put(truck, truckAt, 0)
		elseif step ~= "free" and truckAt ~= HIDDEN then
			truckAt = HIDDEN
			put(truck, HIDDEN, 0)
		end
		if trail then
			trail = nil
			PastLife.extra.truck = nil
			say("")
		end
	end
	slide(dt)
	if race then
		racing(race, dt)
	elseif step == "home" then
		-- (They've cleared the street for her.)
		PastLife.cleared = "all"
		cheer()
	elseif PastLife.cleared then
		PastLife.cleared = nil
	end
	PastLife.crowd = step == "home"
	stand()
	-- (Near midnight for them, whatever the evening's clock says.)
	local late = race ~= nil or step == "stage" or step == "home"
	if (player:GetAttribute("PastLate") == true) ~= late then
		player:SetAttribute("PastLate", if late then true else nil :: any)
	end
	local free = player:GetAttribute("Driving") ~= true
	prompts.unlock.Enabled = step == "free" and not unlocked
	prompts.wake.Enabled = step == "free" and unlocked
	prompts.run.Enabled = step == "race" and race == nil and free
	prompts.accuse.Enabled = step == "stage" and free
	prompts.ride.Enabled = step == "home" and free
end

-- For the previews.
Run._begin = begin
function Run._all(): any
	return { truck = truck, tomorrow = tomorrow, trail = trail, race = race }
end

return Run

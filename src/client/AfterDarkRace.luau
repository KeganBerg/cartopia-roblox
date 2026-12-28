--!strict
-- After Dark's rival races on this player's screen (shared/AfterDarkRace lays them out; server/
-- AfterDark runs them on server/StoryRace's clock):
--   - While the meet's on, the rival who's up (a Night Owl, then Nova) waits in their car beside
--     tonight's drift box, in their glow. Stopped in the box, R (or the prompt on their car) starts
--     the countdown.
--   - The race: client/Trials draws the countdown, rings, arrows and timer (fed in here); the rival
--     drives the route on the server's clock (shared/StoryRace.at); then the result card: both
--     times and what you won. Beating Nova brings her prize card (client/Popups/AfterDark).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local ADR = require(Shared:WaitForChild("AfterDarkRace")) :: any
local SR = require(Shared:WaitForChild("StoryRace")) :: any
local RivalDriver = require(Shared:WaitForChild("RivalDriver"))
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels"))
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Race = {}

local NEAR = 420 -- the waiting car within this of the box (the drift box's own reach)
local SIDE = 5.5 -- the rival races a lane left of the line (CityRoute.LANE)
local CYAN = Color3.fromHex(AD.CYAN)

local player = Players.LocalPlayer

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

local function format(ms: number): string
	local s = ms / 1000
	return string.format("%d:%05.2f", math.floor(s / 60), s % 60)
end

-- The game's car models face +z: turned round from lookAt's -z (as client/StoryRace's).
local function carCf(x: number, y: number, z: number, dx: number, dz: number, slope: number?, body: any?): CFrame
	local p = Vector3.new(x, y, z)
	local lean = if body then CFrame.Angles(body.pitch, 0, body.roll) else CFrame.identity
	return CFrame.lookAt(p, p + Vector3.new(dx, slope or 0, dz)) * lean * CFrame.Angles(0, math.pi, 0)
end

local folder: Folder? = nil
local function holder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "AfterDarkRace"
		f.Parent = workspace
		folder = f
	end
	return folder :: Folder
end

local function trials(e: { [string]: any })
	local ok, err = pcall(function()
		local T = require(script.Parent.Trials) :: any
		T._event(e)
	end)
	if not ok then
		warn("AfterDarkRace: the race guide:", err)
	end
end

-- ---- The rival's car ------------------------------------------------------------------------------

local remote: RemoteEvent? = nil
local rival: { model: Model, id: string, prompt: ProximityPrompt? }? = nil

local function hideRival()
	if rival then
		rival.model:Destroy()
		rival = nil
	end
end

-- The rival's car for race `id` (the meet's show car: their model, paint and glow, client/
-- AfterDark.showCar), built once; nil while its meshes load.
local function getRival(id: string): Model?
	if rival and rival.id == id and rival.model.Parent then
		return rival.model
	end
	hideRival()
	local r = ADR.byId[id]
	local ix = ADR.rivalOf(id)
	if not r or not ix then
		return nil
	end
	local rv = ADR.RIVALS[ix]
	local c = r.carAt
	local Meet = require(script.Parent.AfterDark) :: any
	local m = Meet.showCar({ 0, 0, 0, rv.car, rv.paint, rv.glow }, carCf(c.x, c.y, c.z, c.dx, c.dz), holder(), true)
	if not m then
		return nil
	end
	-- (Drive through it, not into it: the race sets off beside it, and it races beside you.)
	local hit = m:FindFirstChild("Hit") :: BasePart?
	if hit then
		hit.CanCollide = false
	end
	rival = { model = m, id = id }
	return m
end

local function setPrompt(on: boolean)
	local rv = rival
	if not rv then
		return
	end
	if not on then
		if rv.prompt then
			rv.prompt:Destroy()
			rv.prompt = nil
		end
		return
	end
	if rv.prompt then
		return
	end
	local hit = rv.model:FindFirstChild("Hit") :: BasePart?
	if not hit then
		return
	end
	local ix = ADR.rivalOf(rv.id) or 1
	local p = Instance.new("ProximityPrompt")
	p.Name = "RacePrompt"
	p.ActionText = "Race"
	p.ObjectText = ADR.RIVALS[ix].name
	p.KeyboardKeyCode = Enum.KeyCode.R
	p.GamepadKeyCode = Enum.KeyCode.ButtonY
	p.HoldDuration = 0
	p.MaxActivationDistance = 34
	p.RequiresLineOfSight = false
	p.Triggered:Connect(function()
		if remote then
			remote:FireServer("race")
		end
	end)
	p.Parent = hit
	rv.prompt = p
end

-- ---- The race -------------------------------------------------------------------------------------

local race: { id: string, goAt: number, went: boolean, ended: number?, body: any?, flow: ((number, number) -> number)? }? = nil
local card: Frame? = nil

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- The result: you and the rival, both times; a win's coins, XP and Rep.
local function showCard(e: any)
	closeCard()
	local parent = hudRoot()
	local ix = tonumber(e.ix) or ADR.rivalOf(tostring(e.id or "")) or 1
	local rv = ADR.RIVALS[ix]
	local r = ADR.byId[tostring(e.id or "")]
	if not parent or not rv then
		return
	end
	local won = e.op == "won"
	local paid = won and ((tonumber(e.coins) or 0) > 0 or (tonumber(e.rep) or 0) > 0)
	local shadow, face = Ui.shadowed({ Name = "AfterDarkRaceResult", ZIndex = 50, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, 290), Parent = parent }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#1a2a4a", "#0b0f1c").Parent = face
	local StoryTalk = require(script.Parent.StoryTalk) :: any
	StoryTalk.portrait(rv.id, face, 44, UDim2.fromOffset(16, 10), 52)
	Ui.text({ Text = if ix == ADR.NOVA_IX then "NOVA'S RACE" else "NIGHT OWLS RACE", TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = CYAN, Stroke = 1.5, Parent = face })
	local head = Ui.text({ Text = if won then "YOU WIN!" else `{string.upper(rv.name)} WINS`, TextSize = 46, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 52), TextColor3 = if won then Color3.fromHex("#7CFC6A") else Ui.WHITE, Stroke = 3, Shadow = 5, Parent = face })
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(30, 104), Size = UDim2.new(1, -60, 0, 64), BackgroundTransparency = 1, Parent = face })
	local function time(x: number, label: string, t: string, c: Color3)
		Ui.text({ Text = label, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(0.5, 0, 0, 20), TextColor3 = Color3.fromHex("#cfe0f0"), Parent = row })
		Ui.text({ Text = t, TextSize = 34, Position = UDim2.new(x, 0, 0, 22), Size = UDim2.new(0.5, 0, 0, 40), TextColor3 = c, Stroke = 2, Parent = row })
	end
	local ms, rivalMs = tonumber(e.ms), tonumber(e.rival) or 0
	time(0, "YOU", if ms then format(ms) else "DNF", if won then Color3.fromHex("#7CFC6A") else Ui.WHITE)
	time(0.5, string.upper(rv.name), format(rivalMs), Color3.fromHex(rv.glow))
	if paid then
		-- What it paid, centred: coins, XP, Rep (Nova's: her prize card follows).
		local line = Ui.new("Frame", { Position = UDim2.fromOffset(20, 180), Size = UDim2.new(1, -40, 0, 34), BackgroundTransparency = 1, Parent = face })
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 22), Parent = line })
		local items = {}
		if (tonumber(e.coins) or 0) > 0 then
			table.insert(items, { `💰 {Ui.commas(e.coins)}`, "#ffd23f" })
			table.insert(items, { `+{e.xp} XP`, "#9ff0ff" })
		end
		if e.nova then
			table.insert(items, { `🏆 {string.upper(ADR.CAR_NAME)}`, AD.AMBER })
		end
		table.insert(items, { `+{e.rep} REP`, AD.AMBER })
		for _, it in items do
			local t = Ui.text({ Text = it[1], TextSize = 28, Size = UDim2.fromOffset(0, 34), TextColor3 = Color3.fromHex(it[2]), Stroke = 2, Parent = line })
			t.Size = UDim2.fromOffset(Ui.textWidth(it[1], 28) + 6, 34)
		end
	else
		local words
		if won then
			words = "Paid once a night each. Race on for fun!"
		else
			-- (Too slow a car for this rival: say which PI wins, as the story's races.)
			local car = player.Character and player.Character:FindFirstChild("Car")
			local pi = car and tonumber(car:GetAttribute("PI")) or 0
			words = if r and r.need and pi < r.need then `Bring a PI {r.need}+ car and race again!` else "Stop in the box and race again!"
		end
		Ui.text({ Text = words, TextSize = 17, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 184), Size = UDim2.new(1, -40, 0, 24), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 42), Parent = face }, "OK", "green", closeCard)
	card = shadow
	Motion.pop(shadow)
	;(require(script.Parent.WinScreen) :: any).reveal(face, { head = { head } })
	-- (A win's card stays until OK, as the drift battle's: its XP can level you up. A loss's goes.)
	if not won then
		local mine = shadow
		task.delay(10, function()
			if card == mine then
				closeCard()
			end
		end)
	end
end

local WHY_NO = {
	box = "Stop your car in the cyan box first",
	car = "Get in your car to race",
	closed = "🌙 The Night Owls only race at night",
	busy = "Finish your drift battle first!",
}
local WHY_CANCEL = {
	["false"] = "You left the box before GO! Stop in it and race again",
	car = "Race off: you left your car",
	lost = "Race off: go through the gates",
	warp = "Race off",
	quit = "You left the race",
}

-- (Driven through checkpoint i, as this device saw it: server/RacePasses.)
local function pass(i: number, at: number)
	if remote then
		remote:FireServer("pass", i, at)
	end
end

local function quit()
	if remote then
		remote:FireServer("quit")
	end
end

local function endRace()
	if race then
		race.ended = workspace:GetServerTimeNow()
	end
	trials({ op = "stop" })
end

-- A won race's news for client/Popups/AfterDark (Nova's prize card).
Race.onNova = nil :: (() -> ())?

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "count" then
		local r = ADR.byId[tostring(e.id)]
		local ix = ADR.rivalOf(tostring(e.id))
		if not r or not ix then
			return
		end
		closeCard()
		race = { id = e.id, goAt = e.goAt, went = false }
		-- (Onto the line at the box's middle, facing the way the race goes, camera behind.)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local b = r.box
			local at = Vector3.new(b.x, root.Position.Y, b.z)
			pcall(function()
				(require(script.Parent.CarDrive) :: any).place(CFrame.lookAt(at, at + Vector3.new(b.dx, 0, b.dz)))
			end)
		end
		local rv = ADR.RIVALS[ix]
		trials({ op = "count", route = `afterdark:{e.id}`, info = { name = `vs {rv.name}`, color = rv.glow, quit = quit, radius = SR.RADIUS, pass = pass }, points = r.cps, goAt = e.goAt })
		sfx("unlock")
	elseif e.op == "cp" then
		trials({ op = "cp", i = e.i })
	elseif e.op == "won" then
		endRace()
		showCard(e)
		pcall(function()
			Sfx.win()
		end)
		if e.nova and Race.onNova then
			pcall(Race.onNova :: any)
		end
	elseif e.op == "lost" then
		endRace()
		showCard(e)
		sfx("lose")
	elseif e.op == "cancel" then
		race = nil
		trials({ op = "stop" })
		toast(WHY_CANCEL[e.why] or "Race off")
		if e.why == "false" then
			sfx("error")
		end
	elseif e.op == "no" then
		toast(WHY_NO[e.why] or "Not now")
		sfx("error")
	end
end

-- Whether a race is on (the AFTER DARK card and the drift box's waiting car stay away).
function Race.active(): boolean
	return race ~= nil
end

function Race.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local rem = remotes:WaitForChild("AfterDarkRace", 60) :: RemoteEvent?
		if not rem then
			return
		end
		remote = rem
		rem.OnClientEvent:Connect(function(e: any)
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("AfterDark race:", err)
			end
		end)
	end)

	local look = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		-- The result card steps out of the way while another pop-up is up (Level Up), as the
		-- drift battle's.
		if card and card.Parent then
			card.Visible = card.Parent:FindFirstChild("Popup") == nil
		end
		local rc = race
		if rc then
			local r = ADR.byId[rc.id]
			if not rc.went and now >= rc.goAt then
				rc.went = true
				trials({ op = "go", startAt = rc.goAt })
			end
			local t = now - rc.goAt
			if rc.ended and now - rc.ended > 2.5 then
				race = nil
			elseif r then
				local car = getRival(rc.id)
				if car then
					setPrompt(false)
					local flow = rc.flow or RivalDriver.clock()
					rc.flow = flow
					local x, y, z, dx, dz, slope, speed, pull = SR.at(r, flow(t, dt))
					rc.body = rc.body or { pitch = 0, roll = 0 }
					RivalDriver.lean(rc.body, math.atan2(dz, dx), speed, pull, dt)
					-- (A lane beside the line, on the side they waited, so they never sit in your
					-- camera: shared/StoryRace.at brings them out from where they waited onto the
					-- line; this eases them over beside it in the first 3 s.)
					local k = math.clamp(t / 3, 0, 1)
					local off = SIDE * (if (r.carSide or 1) < 0 then -1 else 1) * k * k * (3 - 2 * k)
					car:PivotTo(carCf(x + dz * off, y, z - dx * off, dx, dz, slope, rc.body))
					-- (The body leans over its wheels: they stay flat on the road.)
					Wheels.roll(car, car:GetAttribute("WheelsOf") :: string?, carCf(x + dz * off, y, z - dx * off, dx, dz, slope), dt)
				end
			end
			return
		end
		look -= dt
		if look > 0 then
			return
		end
		look = 0.5
		local ok, err = pcall(function()
			local open, spot = (require(script.Parent.AfterDark) :: any).state()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local near = open and root ~= nil and (root.Position.X - spot.box.x) ^ 2 + (root.Position.Z - spot.box.z) ^ 2 < NEAR * NEAR
			local up = player:GetAttribute("AfterDarkUp")
			if not near or type(up) ~= "number" or not ADR.RIVALS[up] then
				hideRival()
				return
			end
			local id = ADR.id(spot, up)
			local car = getRival(id)
			if car then
				-- (Back where they wait: after a race they're parked at its finish.)
				local c = ADR.byId[id].carAt
				car:PivotTo(carCf(c.x, c.y, c.z, c.dx, c.dz))
				setPrompt(true)
			end
		end)
		if not ok then
			warn("AfterDark race car:", err)
		end
	end)
end

-- (tools/emulate puts things where a preview wants them.)
Race._card = showCard
Race._car = function(id: string): Model?
	local m = getRival(id)
	setPrompt(true)
	return m
end

return Race

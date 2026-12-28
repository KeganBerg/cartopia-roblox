--!strict
-- Night at the Velora Motor Museum on this player's screen (shared/MotorNight has the story and the
-- rules, server/MotorNight the word on what's done). This is what's up when: closing time, the shut
-- front doors and Marge's side door, everybody's eyes and what they say, the four halls' goes, choosing
-- the fake, the Sunrise Run, and the real car on plinth 17 for good. The stops themselves are
-- client/MotorClosing, MotorLights, MotorEngine, MotorCrash, MotorChase and MotorSunrise; the notebook is
-- Popups/MotorBook. By day the museum is client/MotorMuseum's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local DesertHQ = require(script.Parent.DesertHQ) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local PlaceSounds = require(script.Parent.PlaceSounds) :: any
local SandKit = require(script.Parent.SandKit) :: any
local StoryTalk = require(script.Parent.StoryTalk) :: any
local Ui = require(script.Parent.Ui) :: any

local ClientNight = {}

local player = Players.LocalPlayer
local SOON = 45 -- seconds before dusk Marge asks everyone to leave
local LAMPS = 0.4 -- how bright the museum's lamps stay at night
local NEAR = 420 -- the shut doors and the car on plinth 17 are up this near

local LOOK = {
	ambient = Color3.fromHex("#a296d2"),
	brightness = 0,
	exposure = 0.05,
	bloom = 0.25,
	threshold = 1.6,
	saturation = 0.08,
	contrast = 0.1,
	fog = Color3.fromHex("#1c1238"),
	fogStart = 180,
	fogEnd = 700,
}
local DAWN = {
	ambient = Color3.fromHex("#c9a9a4"),
	brightness = 0,
	exposure = 0.08,
	bloom = 0.5,
	threshold = 1.2,
	saturation = 0.1,
	contrast = 0.06,
	fog = Color3.fromHex("#6b4660"),
	fogStart = 220,
	fogEnd = 800,
}
ClientNight.LOOK, ClientNight.DAWN = LOOK, DAWN

-- What the talk card calls each hall's (shared/MotorMuseum.CAST).
local WHO = { "duchess", "bigsix", "bumps", "pip" }
local HELLO = { "Evening, darling! ", "RUMBLE! Hello! ", "Hi! Hi! Hi! ", "Beep! Catch me! " }
local ASK_ALL = "Four of us each know one thing about the fake. Come and see us all!"

type Set = any

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = string.gsub(string.reverse(s), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

function ClientNight.start()
	if not M.NIGHT_OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("MotorNight", 60) :: RemoteEvent?
		if not event then
			return
		end
		local MotorKit = require(script.Parent.MotorKit) :: any
		local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
		local Closing = require(script.Parent.MotorClosing) :: any
		local Sunrise = require(script.Parent.MotorSunrise) :: any
		local GO = {
			lights = require(script.Parent.MotorLights) :: any,
			engine = require(script.Parent.MotorEngine) :: any,
			crash = require(script.Parent.MotorCrash) :: any,
			chase = require(script.Parent.MotorChase) :: any,
		} :: { [string]: any }
		local ACTION = { lights = "lights", engine = "engine", fuse = "crash", catch = "chase" } :: { [string]: string }

		local function ask(action: string, arg: string?)
			event:FireServer(action, arg or "")
		end
		local function state(): any
			return Night.decode(player:GetAttribute("MotorNight") :: string?)
		end

		local up = false -- the night's things are built
		local eyes: Set = nil
		local doors: Set = nil
		local doorway: Set = nil
		local talk: { ProximityPrompt } = {}
		local picks: { ProximityPrompt } = {}
		local wheel: ProximityPrompt? = nil
		local frozen = 0 -- until when they're all asleep
		local fails: { [string]: number } = {}
		local began: { [string]: number } = {}
		local blink: { number } = {}
		local asked = 0
		local warned = false
		local greeted = false

		local function popup(): any
			local folder = script.Parent:FindFirstChild("Popups")
			local card = folder and folder:FindFirstChild("MotorBook")
			return if card then require(card :: any) :: any else nil
		end
		local function busy(): boolean
			for _, m in GO do
				if m.busy() then
					return true
				end
			end
			return Sunrise.on()
		end
		local function openBook()
			local book = popup()
			if up and book and not busy() and not StoryTalk.showing() then
				local _, root = SandKit.body()
				local at = if root then MotorKit.at(root.Position) else Vector3.zero
				book.show(state(), at.X, at.Z)
			end
		end

		local api = {
			ask = ask,
			state = state,
			user = player.UserId,
			-- Whether a go at this hall can begin now: not won yet, or a rematch.
			may = function(id: string): boolean
				local s = state()
				return up and not busy() and (s.out or not s.done[Night.INDEX[id]])
			end,
			eyes = function(tag: string): any
				return if eyes then eyes.tags[tag] else nil
			end,
			fail = function() end,
		}
		local function failed(id: string)
			fails[id] = (fails[id] or 0) + 1
			if fails[id] == Night.HINT_AFTER then
				local i = Night.INDEX[id]
				task.delay(1.6, function()
					if up then
						MotorKit.say(WHO[i], Night.HALLS[i].stuck)
					end
				end)
			end
		end
		api.fail = function()
			for id, m in GO do
				if m.busy() then
					failed(id)
				end
			end
		end

		-- The notebook's button, in the middle at the top (N, or Y on a gamepad).
		local pill: any = nil
		local function button(on: boolean)
			if not on then
				if pill then
					pill:Destroy()
					pill = nil
				end
				return
			end
			local s = state()
			local n = 0
			for _, d in s.done do
				n += if d then 1 else 0
			end
			local text = `Notebook {n}/{#Night.HALLS}`
			if pill and pill.Parent then
				local label = pill:FindFirstChild("Says") :: TextLabel
				if label.Text ~= text then
					Ui.setText(label, text)
				end
				return
			end
			local hud = SandKit.hud()
			if not hud then
				return
			end
			local b = Ui.new("TextButton", { Name = "MotorBook", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(214, 48), BackgroundColor3 = Color3.fromHex("#4a2a72"), ZIndex = 20, Parent = hud }, { Ui.corner(16), Ui.stroke(3, Color3.fromHex("#1a1024")) })
			Ui.text({ Name = "Says", Text = text, TextSize = 25, TextColor3 = Color3.fromHex("#ffd97a"), Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = b })
			b.Activated:Connect(openBook)
			pill = b
		end
		UserInputService.InputBegan:Connect(function(input: InputObject, typing: boolean)
			if up and not typing and (input.KeyCode == Enum.KeyCode.N or input.KeyCode == Enum.KeyCode.ButtonY) then
				local book = popup()
				if book and book.up() then
					book.shut()
				else
					openBook()
				end
			end
		end)

		-- The real car on plinth 17, from the moment its disguise is off (but not while it's being driven
		-- out), for good; and its name on the plaque there.
		do
			local q = Pieces.PLINTH
			local x, z = M.toWorld(q.a, q.l)
			DesertHQ.show(Night.PRIZE.car, Vector3.new(x, M.worldY(q.y) + 0.06, z), M.YAW + math.pi + 0.6, function(): boolean
				local on = MotorMuseum.root ~= nil and state().fake and not Sunrise.on()
				for _, t in MotorMuseum.tagged["inside/plinth17"] or {} do
					local label = t.part:FindFirstChildWhichIsA("TextLabel", true)
					local text = if state().fake then "THE MASQUERADE" else t.p.text
					if label and label.Text ~= text then
						label.Text = text
					end
				end
				return on
			end)
		end

		-- What one of the four says when you come to them.
		local function meet(i: number)
			local h, s = Night.HALLS[i], state()
			if StoryTalk.showing() or busy() or SandKit.moving then
				return
			elseif s.done[i] and not s.out then
				MotorKit.say(WHO[i], Night.says(i, s.facts[i] == true))
				return
			elseif not SandKit.afoot() then
				return
			end
			local line = if s.out
				then `Again? Beat {Night.GOLD[h.id]} seconds{if s.gold[i] then "!" else ` for {commas(Night.GOLD_PAY)} coins!`}`
				else HELLO[i] .. h.hint
			MotorKit.say(WHO[i], line, function()
				if up and not busy() then
					ask("start", h.id)
				end
			end)
		end

		-- The museum's own lamps, turned down for the night (once more a moment later: some of it may
		-- still have been going up).
		local lamps: { [Light]: number } = {}
		local function dim(on: boolean)
			if on then
				for _, x in (MotorMuseum.root :: Model):GetDescendants() do
					if x:IsA("PointLight") and not lamps[x] and not (eyes and x:IsDescendantOf(eyes.model)) then
						lamps[x] = x.Brightness
						x.Brightness *= LAMPS
					end
				end
			else
				for x, b in lamps do
					x.Brightness = b
				end
				lamps = {}
			end
		end

		local function build()
			up = true
			dim(true)
			task.delay(3, function()
				if up then
					dim(true)
				end
			end)
			greeted = false
			local day = M.today(DateTime.now().UnixTimestampMillis / 1000)
			eyes = MotorKit.build("NightEyes", Pieces.eyes(day))
			for slot = 1, #M.SLOTS do
				blink[slot] = os.clock() + 1 + math.random() * 5
				MotorKit.paint(eyes.tags[`lid{slot}`], nil, 1)
			end
			for _, m in GO do
				m.build(api)
			end
			for i, h in Night.HALLS do
				local q = Night.MEET[h.id]
				local p = MotorKit.prompt(eyes, `Meet{i}`, q.a, 4, q.l, "Talk", h.who, math.min(q.r, 13))
				p.Triggered:Connect(function()
					meet(i)
				end)
				talk[i] = p
			end
			for slot, car in M.arrangement(day) do
				local s = M.SLOTS[slot]
				local far = M.PLINTH_R + 3
				local len = math.sqrt(s.da * s.da + s.dl * s.dl)
				local p = MotorKit.prompt(eyes, `Pick{slot}`, s.a + s.da / len * far, 4, s.l + s.dl / len * far, "This is the fake!", M.EXHIBITS[car].name, 9, 0.6)
				p.Enabled = false
				p.Triggered:Connect(function()
					if os.clock() - asked > 1 then
						asked = os.clock()
						ask("pick", tostring(car))
					end
				end)
				picks[slot] = p
			end
			local q = M.PLINTH17
			local w = MotorKit.prompt(eyes, "Plinth17", q.a, 5, q.l + 4, "Take the wheel", "The Masquerade", 18)
			w.Enabled = false
			w.Triggered:Connect(function()
				if SandKit.afoot() and os.clock() - asked > 1 then
					asked = os.clock()
					ask("sunrise")
				end
			end)
			wheel = w
			for _, tag in { "inside/bigsix:shut", "inside/pipstand" } do
				MotorKit.hide(tag, true)
			end
		end
		local function drop()
			if not up then
				return
			end
			up = false
			dim(false)
			for _, m in GO do
				m.clear()
			end
			Sunrise.clear()
			eyes.model:Destroy()
			eyes, talk, picks, wheel = nil, {}, {}, nil
			button(false)
			MotorKit.word(nil)
			for _, tag in { "inside/bigsix:shut", "inside/pipstand" } do
				MotorKit.hide(tag, false)
			end
			-- (Whatever the night moved, back where it stands by day.)
			for tag, list in MotorMuseum.tagged do
				if string.match(tag, "^inside/bump") or string.match(tag, "^inside/fuse") then
					MotorKit.hide(tag, false)
				end
				if not string.match(tag, "hand$") then
					MotorKit.put(list, CFrame.identity)
				end
			end
			for i = 1, 3 do
				MotorKit.paint(MotorMuseum.tagged[`inside/fuselamp{i}`], Color3.fromHex(Pieces.GREEN))
			end
			MotorKit.flush()
		end

		-- The dark falls, and they open their eyes.
		local function wake()
			local s = state()
			SandKit.play("rescue-clunk", 0.5, 0.4)
			task.delay(1.4, function()
				if not up or greeted then
					return
				end
				greeted = true
				if s.out then
					MotorKit.say(WHO[1 + math.random(0, 3)], `Look, it's {player.DisplayName}! Come to play again?`)
				elseif s.fake then
					MotorKit.say("duchess", "The real one is on plinth 17, darling. Drive it out before sunrise!")
				elseif Night.allDone(s) then
					MotorKit.say("duchess", "You know all four clues, darling. Which one of us is the fake?")
				else
					StoryTalk.play({
						{ who = "duchess", line = "Psst! Marge has gone home. We can move now!" },
						{ who = "duchess", line = "One of us is a fake. It's the best car ever made, hidden since 1974." },
						{ who = "duchess", line = ASK_ALL },
					}, openBook)
				end
			end)
		end

		event.OnClientEvent:Connect(function(action: string, arg: string, result: string, more: any)
			local ok, err = pcall(function()
				if action == "closing" and result == "open" then
					Closing.clear()
					MotorKit.word(nil)
					SandKit.sfx("sparkle")
				elseif action == "door" and result == "open" then
					local at = MotorKit.at((SandKit.body() :: any).PrimaryPart.Position)
					if not M.hallAt(at.X, at.Z) then
						local q = Night.DOOR_IN
						SandKit.move(MotorKit.spot(q.a, M.P - M.F, q.l, 1, 0), { colour = "#0d0818" })
					end
				elseif action == "leave" and result == "left" then
					local _, root = SandKit.body()
					local at = if root then MotorKit.at(root.Position) else nil
					if at and M.hallAt(at.X, at.Z) then
						local q = Night.DOOR
						SandKit.move(MotorKit.spot(q.a - 3, M.PLAZA - M.F, q.l, -1, 0), { colour = "#0d0818" })
					end
				elseif action == "start" then
					if result == "go" and GO[arg] and up then
						began[arg] = os.clock()
						GO[arg].begin()
					elseif result == "car" then
						SandKit.toast("The fire engine isn't ready yet. Try again in a moment")
					end
				elseif action == "quit" then
					GO.chase.stop()
					Sunrise.clear()
					MotorKit.word(nil)
				elseif ACTION[action] then
					local id = ACTION[action]
					GO[id].answer(result)
					if result == "open" then
						local i = Night.INDEX[id]
						MotorKit.word(nil)
						SandKit.sfx("win")
						task.delay(1.2, function()
							local s = state()
							if up and s.done[i] then
								MotorKit.say(WHO[i], `You did it! {Night.says(i, s.facts[i] == true)}`, function()
									if Night.allDone(state()) then
										SandKit.toast("All four clues! Find the car that fits them all 🔎")
									end
									openBook()
								end)
							end
						end)
					elseif result == "gold" or result == "again" or result == "slow" then
						MotorKit.word(nil)
						local took = math.floor((os.clock() - (began[id] or os.clock())) * 10) / 10
						SandKit.sfx(if result == "slow" then "click" else "win")
						SandKit.toast(if result == "slow" then `{took} seconds. Beat {Night.GOLD[id]} for the gold time` else `Gold time! {took} seconds 🏆`)
					end
				elseif action == "pick" then
					if result == "open" then
						SandKit.sfx("win")
						local f = SandKit.flash("#d9b8ff", 0.25)
						task.delay(0.6, function()
							SandKit.unflash(f)
							MotorKit.say("duchess", "That's it! The Masquerade is back on plinth 17. Drive it out before sunrise!")
						end)
					elseif result == "wrong" then
						frozen = os.clock() + (tonumber(more) or Night.FREEZE)
						SandKit.sfx("error")
						SandKit.toast("Wrong car! They've all shut their eyes for a minute")
						task.delay(tonumber(more) or Night.FREEZE, function()
							if up then
								MotorKit.say("duchess", "The fake has swapped places, darling. Your notebook has the new clues!", openBook)
							end
						end)
					elseif result == "frozen" then
						SandKit.toast("They're still asleep. Wait a moment 😴")
					end
				elseif action == "sunrise" then
					if result == "go" then
						GO.chase.clear()
						-- (Pip's out of the road, under it.)
						MotorKit.put(MotorMuseum.tagged["inside/pip"], CFrame.new(0, -60, 0))
						MotorKit.put(eyes and eyes.tags.eyespip, CFrame.new(0, -60, 0))
						Sunrise.begin(api)
					elseif result == "check" then
						Sunrise.answer(result)
					elseif result == "out" then
						Sunrise.clear()
						MotorKit.word(nil)
						SandKit.sfx("win")
					elseif result == "left" then
						Sunrise.clear()
						MotorKit.word(nil)
						SandKit.toast("The Masquerade's back on plinth 17. Try again from there")
						if up then
							GO.chase.build(api)
						end
					elseif result == "car" then
						SandKit.toast("The car isn't ready yet. Try again in a moment")
					end
				elseif action == "gold" and type(more) == "table" then
					SandKit.toast(if more.all then `All four gold times! 💰 {commas(more.coins + Night.ALL_GOLD.coins)} and 💎 {Night.ALL_GOLD.gems}` else `Gold time prize: 💰 {commas(more.coins)}`)
				end
			end)
			if not ok then
				warn("MotorNight:", err)
			end
		end)

		-- Marge's side door: in from the street, out from inside.
		local way: ProximityPrompt?, out: ProximityPrompt? = nil, nil
		local function hang(s: any, shut: boolean, inside: boolean)
			if shut and not doors then
				doors = MotorKit.build("NightDoors", Pieces.doors())
			elseif not shut and doors then
				doors.model:Destroy()
				doors = nil
			end
			local open = s.closing and (inside or clock.isNight(DateTime.now().UnixTimestampMillis))
			if open and not doorway then
				doorway = MotorKit.build("SideDoorway", {})
				local D, I = Night.DOOR, Night.DOOR_IN
				local w = MotorKit.prompt(doorway, "WayIn", D.a, M.PLAZA - M.F + 4, D.l, "Sneak in", "Side door", 10)
				w.Triggered:Connect(function()
					if SandKit.afoot() then
						ask("door")
					end
				end)
				local x = MotorKit.prompt(doorway, "WayOut", I.a - 6, 4, I.l, "Go out", "Side door", 8)
				x.Triggered:Connect(function()
					if not busy() then
						ask("leave")
					end
				end)
				way, out = w, x
			elseif not open and doorway then
				doorway.model:Destroy()
				doorway, way, out = nil, nil, nil
			end
			if way and out then
				-- (Nor out of a car on the Sunrise Run, driving past the door.)
				way.Enabled, out.Enabled = not inside, inside and not Sunrise.on()
			end
		end

		PlaceSounds.place("motorNight", function(): number
			return if up or Closing.on() then 1 else 0
		end)

		local look: any = nil
		local acc = 1
		RunService.Heartbeat:Connect(function(dt: number)
			if not MotorMuseum.frame then
				return
			end
			local _, root = SandKit.body()
			if not root then
				return
			end
			local p = MotorKit.at(root.Position)
			acc += dt
			if acc >= 0.4 then
				acc = 0
				local s = state()
				local ms = DateTime.now().UnixTimestampMillis
				local dark, soon = clock.isNight(ms), clock.msUntilNight(ms) / 1000
				local near = p.Magnitude < NEAR and player:GetAttribute("MotorNight") ~= nil
				local within = near and M.hallAt(p.X, p.Z) ~= nil and p.Y > -8 and p.Y < 80
				local inside = near and player:GetAttribute("InMotorNight") == true
				-- Closing time: she asks everyone out, and goes round with her torch once it's dark.
				local closing = within and not s.closing and (dark or soon < SOON)
				if closing and not Closing.on() then
					Closing.begin(api)
					if not warned then
						warned = true
						MotorKit.say("marge", "Closing time, loves! Everybody out, please.")
					end
				elseif not closing and Closing.on() and (s.closing or not (dark or soon < SOON) or not near or not within) then
					Closing.clear()
					MotorKit.word(nil)
					warned = false
				end
				-- (Been here before, and still inside as it gets dark: no need of the side door.)
				if within and dark and s.closing and not inside and not Sunrise.on() and os.clock() - asked > 3 and not SandKit.moving then
					asked = os.clock()
					ask("door")
				end
				MotorMuseum.night = inside or (Closing.on() and dark)
				if inside and not up and MotorMuseum.tagged["inside/bump1"] then
					build()
					wake()
				elseif up and not inside then
					drop()
				end
				hang(s, near and s.closing and (dark or inside) and not Sunrise.on(), inside)
				local want = if Sunrise.on() then DAWN elseif inside or (Closing.on() and dark) then LOOK else nil
				if want ~= look then
					look = want
					DayNight.setIndoor(want)
				end
				if up then
					button(not busy())
					local asleep = os.clock() < frozen
					for _, t in talk do
						t.Enabled = not busy() and not asleep
					end
					local choose = Night.allDone(s) and not s.fake and not asleep and not busy()
					for _, x in picks do
						x.Enabled = choose
					end
					if wheel then
						wheel.Enabled = s.fake and not s.out and not busy()
					end
				end
			end
			local ok, err = pcall(function()
				if Closing.on() then
					Closing.step(dt, p, clock.isNight(DateTime.now().UnixTimestampMillis))
				end
				if up then
					for id, m in GO do
						if not (id == "chase" and Sunrise.on()) then
							m.step(dt, p)
						end
					end
					Sunrise.step(dt, p)
					-- They blink, each in their own time; asleep, their lids stay shut.
					local now = os.clock()
					local asleep = now < frozen
					for slot, at in blink do
						local shut = asleep or now > at
						MotorKit.paint(eyes.tags[`lid{slot}`], nil, if shut then 0 else 1)
						if not asleep and now > at + 0.14 then
							blink[slot] = now + 2.5 + math.random() * 5
						end
					end
				end
			end)
			MotorKit.flush()
			if not ok then
				warn("MotorNight:", err)
			end
		end)
	end)
end

return ClientNight

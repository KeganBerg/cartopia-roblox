--!strict
-- The Daily Run page (ui/DailyRun.tsx DailyRunTab), in the Race menu's card look: one picture of
-- today's venue with the loaner car on its start line (where it happens, which car), the venue and
-- the time to the next one top left, today's best top right, and along the foot the three medal
-- times, each with the coins it pays on the day's first run, and RACE. The server
-- (server/Modes/Daily) starts the run and pays it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local daily = require(Game.daily) :: any
local trial = require(Game.trial) :: any
local Js = require(Game.__js) :: any
local Ui = require(script.Parent.Parent.Ui)
local DragStrip = require(script.Parent.Parent.DragStrip)
local VenueDress = require(script.Parent.Parent.VenueDress)
local Detail = require(script.Parent.Parent.Detail) :: any
local Icons = require(script.Parent.Parent.Icons)
local Builder = require(ReplicatedStorage.Shared.Models.Builder) :: any
local Paint = require(ReplicatedStorage.Shared.Models.Paint) :: any

local Daily = {}
Daily.id = "daily"
Daily.title = "Daily Run"
-- The loaner's own bar replaces the race menu's "Racing with" bar.
Daily.hideBar = true
Daily.mini = { icon = "📅", label = "Daily Run" }

local GREEN = Color3.fromHex("#45b649")

-- Milliseconds to the next day's run (UTC midnight).
local function msToTomorrow(): number
	return 86400000 - (Js.JsDate:now() % 86400000)
end

-- Today's best as saved, or nil before the first run (DailyRun.tsx dailyBest).
local function dailyBest(d: any, day: string): number?
	return if d and d.day == day then d.best else nil
end

local function fmt3(t: number): string
	return string.format("%.3fs", t)
end

-- Whether today's run is still to race (the Race menu's This Week door and the RACE button say NEW).
function Daily.due(s: any): boolean
	local run = daily.dailyRun()
	return not (s.daily ~= nil and s.daily.day == run.day)
end

-- ── The venue, as the race shows it ─────────────────────────────────────────────────────────
-- The hero picture is the real place: the venue's own drag strip and scenery (Shared.Models
-- .RaceScenery, the very model the race runs on), today's loaner standing just past the start in
-- its paint, under the venue's sky. (It was a drawing of flat bands and the car twice, a see-
-- through "par" copy beside it: Kegan, 2026-12-26: "This looks hideous".)
local LANE = -7.5 -- the loaner's lane, off the strip's middle (DragStrip LANE, the right-hand one)
local CAR_SCALE = 1.4 -- racers are drawn 1.4 times their town size (DragStrip CAR_SCALE)
-- The camera, with the car at z 0: behind it, a little up, looking up the strip past the car: the car on
-- the right, the street, its crowds and the venue's landmarks running away to the horizon.
local CAM_FROM = Vector3.new(-5, 10, -56)
local CAM_AT = Vector3.new(2, 4.5, 30)
local CAM_FOV = 30
-- A car taller than this (a monster truck) pushes the camera back in step, so it never fills
-- the picture.
local CAR_TALL = 8.5
-- The camera stands this far up the strip, just past the start gantry (at z -8), and the car
-- ahead of it: seen from behind, the gantry's bare legs were two plain grey posts cut off by the
-- picture's top edge.
local CAM_Z = 4
-- The strip's length in studs (a quarter mile, as the race hands client/VenueDress).
local STRIP_LEN = 1005

-- The venue's scenery, built once per venue (and again once full-detail meshes are in). `dressed`:
-- with what the race adds to it: the crowd and the venue's own trees, stalls and animals
-- (client/VenueDress), and Main Street's shops (client/DragStrip).
local sceneCache: { [string]: Model } = {}
local function sceneKey(id: string): string
	return `{id}:{Builder.meshVersion}`
end
-- The race's haze (DragStrip setRaceFog): a ViewportFrame draws no fog, so each far piece leans to
-- the haze's colour by how far up the strip it stands. Without it a skyline is a hard dark wall.
local function hazed(m: Model, look: any)
	if not look.fog or not look.sky then
		return
	end
	local color = Color3.fromHex(look.fog):Lerp(Color3.fromHex(look.sky), 0.5)
	local near, far = look.fogNear * 12.5, look.fogFar * 12.5
	for _, d in m:GetDescendants() do
		-- (Not the road and ground, which run from the camera to the horizon in one piece.)
		if d:IsA("BasePart") and math.max(d.Size.X, d.Size.Y, d.Size.Z) < 600 then
			local f = math.clamp((d.CFrame.Position.Z - near) / (far - near), 0, 0.85)
			if f > 0 then
				d.Color = d.Color:Lerp(color, f)
				-- (A tower's windows fade with it.)
				for _, t in d:GetChildren() do
					if t:IsA("Texture") then
						t.Color3 = t.Color3:Lerp(color, f)
						t.Transparency = f * 0.8
					end
				end
			end
		end
	end
end
local function venueScene(look: any, dressed: boolean): Model?
	local id = look.id or "main"
	local key = sceneKey(id)
	local kept = sceneCache[key]
	if kept then
		return kept:Clone()
	end
	local m = Builder.build(`race:{id}`) or Builder.build("race:main")
	if not m then
		return nil
	end
	m:PivotTo(CFrame.new())
	local far = Builder.build(`race:{id}:far`)
	if far then
		far:PivotTo(CFrame.new())
		far.Parent = m
	end
	if not dressed then
		hazed(m, look)
		return m
	end
	local whole = true
	if id == "main" then
		-- (The shops come from the model library, which reaches a phone a little after the town.)
		local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
		whole = lib ~= nil and lib:FindFirstChild("Buildings") ~= nil
		DragStrip.mainStreet(m, if Detail.phone() or Detail.low() then -125 else -90, Vector3.zero)
	end
	VenueDress.build(m, CFrame.new(), id, STRIP_LEN, far)
	hazed(m, look)
	if whole then
		sceneCache[key] = m
		return m:Clone()
	end
	return m
end

-- Today's loaner from the model library in its paint, racing size, in its lane.
local function loaner(id: string, paint: Color3): Model?
	local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
	local folder = lib and lib:FindFirstChild("Cars")
	local src = folder and folder:FindFirstChild(id)
	if not src then
		return nil
	end
	local m = src:Clone() :: Model
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			d.Color = paint
		end
	end
	Paint.coatStock(m)
	m:ScaleTo(CAR_SCALE)
	-- Wheels on the road, nose up the strip, in its lane.
	local _, size = m:GetBoundingBox()
	m:PivotTo(CFrame.new(LANE, 0, 0))
	local cf = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, size.Y / 2 - cf.Position.Y, 0))
	return m
end

-- The picture: the venue's sky behind a ViewportFrame of its strip and the car.
local function drawScene(face: GuiObject, run: any)
	local v = run.venue
	local top, haze = Color3.fromHex(v.sky or "#3d9bff"), Color3.fromHex(v.fog or "#d9f2ff")
	local sky = Ui.new("Frame", { Name = "Sky", BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 1, Parent = face })
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, top), ColorSequenceKeypoint.new(0.62, haze), ColorSequenceKeypoint.new(1, haze) }), Parent = sky })
	local vp = Ui.new("ViewportFrame", { Name = "Venue", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = face }) :: ViewportFrame
	vp.Ambient = Color3.fromRGB(178, 184, 196)
	vp.LightColor = Color3.fromRGB(255, 248, 232)
	vp.LightDirection = Vector3.new(-0.6, -1.4, 0.8)
	local cam = Instance.new("Camera")
	cam.FieldOfView = CAM_FOV
	-- The car ahead of the camera; a tall one further on (and the camera higher), so it keeps the
	-- same share of the frame.
	local function fit(car: Model?)
		local k = 1
		if car then
			local _, size = car:GetBoundingBox()
			k = math.max(1, size.Y / CAR_TALL)
		end
		local spot = Vector3.new(LANE, 0, CAM_Z - CAM_FROM.Z * k)
		local lane = Vector3.new(LANE, 0, 0)
		cam.CFrame = CFrame.lookAt(spot + (CAM_FROM - lane) * k, spot + (CAM_AT - lane) * k)
		if car then
			car:PivotTo(car:GetPivot() + Vector3.new(0, 0, spot.Z))
		end
	end
	fit(nil)
	cam.Parent = vp
	vp.CurrentCamera = cam
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local id = v.id or "main"
	local scene = venueScene(v, false)
	if scene then
		scene.Parent = world
	end
	-- The first time, the dressing follows once the page has opened, so the tap never stalls on it.
	if not sceneCache[sceneKey(id)] then
		task.delay(0.35, function()
			if not vp.Parent then
				return
			end
			local ok, full = pcall(venueScene, v, true)
			if ok and full then
				if scene then
					scene:Destroy()
				end
				full.Parent = world
			end
		end)
	end
	local paint = Color3.fromHex(run.color)
	local car = loaner(run.car.id, paint)
	if car then
		fit(car)
		car.Parent = world
	else
		-- (The model library reaches a phone a little after the town: the car joins when it does.)
		task.spawn(function()
			local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 600)
			local folder = lib and lib:WaitForChild("Cars", 60)
			local src = folder and folder:WaitForChild(run.car.id, 600)
			if src and vp.Parent then
				local m = loaner(run.car.id, paint)
				if m then
					fit(m)
					m.Parent = world
				end
			end
		end)
	end
	-- A soft shade up from the foot, where the car's name sits.
	local shade = Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.5), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0b1226"), ZIndex = 3, Parent = face })
	Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.72), NumberSequenceKeypoint.new(1, 0.38) }), Parent = shade })
end

-- A time as the game writes it: the number in the title face, a small "s" after it in the body
-- face (the title face has capitals only, so "9.21s" came out "9.21S"). Centred on `at` in
-- `parent`; returns how wide it is.
local function timeText(parent: Instance, t: number, size: number, at: UDim2, color: Color3, z: number, anchorX: number?): number
	local num = string.format("%.2f", t)
	local nw = math.ceil(Ui.textWidth(num, size)) + 2
	local sSize = math.floor(size * 0.72)
	local sw = math.ceil(sSize * 0.5) + 2
	local w = nw + sw
	local holder = Ui.new("Frame", { Name = "Time", AnchorPoint = Vector2.new(anchorX or 0.5, 0.5), Position = at, Size = UDim2.fromOffset(w, size + 6), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	Ui.text({ Name = "Number", Text = num, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0, nw, 1, 0), ZIndex = z, Parent = holder })
	Ui.text({ Name = "Unit", Text = "s", Body = true, Weight = "heavy", TextSize = sSize, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, Position = UDim2.fromOffset(nw, 0), Size = UDim2.new(0, sw, 1, -math.floor(size * 0.12)), ZIndex = z, Parent = holder })
	return w
end

-- A dark pill on the picture (the Race menu's chips), left to right from x; returns its width.
local function pill(face: GuiObject, text: string, x: number, y: number, size: number, color: Color3?): number
	local w = math.ceil(Ui.textWidth(text, size)) + 26
	local f = Ui.new("Frame", { Name = "Pill", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, size + 13), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0b0e1a"), BackgroundTransparency = 0.4, ZIndex = 20, Parent = face }, { Ui.round() })
	f:SetAttribute("Flat", true)
	Ui.text({ Text = text, TextSize = size, TextColor3 = color or Ui.WHITE, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = f })
	return w
end

function Daily.draw(page: Frame, ctx: any, api: any)
	local _ = ctx
	local run = daily.dailyRun()
	local s = store.useGame.getState()
	local best = dailyBest(s.daily, run.day)
	local medal = if best then daily.dailyMedal(run, best) else nil
	local paid = s.daily ~= nil and s.daily.day == run.day and s.daily.paid
	local v = run.venue
	local W, H = api.measure(page)
	local small = H < 430
	local BAR = if small then 74 else 88
	local GAP = 12
	local PAD = 12
	local INSET = 8.5 -- the card's white frame and edge (RaceMenu tile)
	local K = api.kit(page)

	-- ── The picture: today's venue and loaner ─────────────────────────────────────────────────
	local face = K.tile({ pos = UDim2.new(), size = UDim2.new(1, 0, 1, -(BAR + GAP)) }, "DailyRun", nil, page)
	local fw, fh = W - 2 * INSET, H - BAR - GAP - 2 * INSET
	drawScene(face, run)
	-- Top left: the venue (where it is) and when the next one comes.
	local tagSize = if small then 15 else 17
	local x = PAD - 2
	x += pill(face, string.upper(v.name), x, PAD - 2, tagSize, Color3.fromHex("#ffe27a")) + 8
	pill(face, `NEW TRACK IN {trial.shortLeft(msToTomorrow())}`, x, PAD - 2, tagSize - 3)
	-- Top right: today's best once raced (in green with its medal once one is won), else NEW.
	if best then
		local m = if medal and medal < #daily.DAILY_MEDALS then daily.DAILY_MEDALS[medal + 1] else nil
		local bw = 150
		local box = Ui.new("Frame", { Name = "Best", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(PAD - 2), 0, PAD - 2), Size = UDim2.fromOffset(bw, 58), BackgroundColor3 = Color3.fromHex("#0b0e1a"), BackgroundTransparency = 0.35, ZIndex = 20, Parent = face }, { Ui.corner(14) })
		box:SetAttribute("Flat", true)
		Ui.text({ Text = "YOUR BEST", TextSize = 13, TextColor3 = Color3.fromHex("#cfe0ff"), Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 16), ZIndex = 20, Parent = box })
		local tw = timeText(box, best, 24, UDim2.new(0.5, if m then 14 else 0, 0, 38), if m then Color3.fromHex("#7ee787") else Ui.WHITE, 20)
		if m then
			Ui.text({ Text = m.icon, TextSize = 22, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, 14 - tw / 2 - 4, 0, 38), Size = UDim2.fromOffset(26, 26), ZIndex = 20, Parent = box })
		end
	else
		K.badge(face, "NEW", true)
	end
	-- Bottom left: the car they race (a loaner: everyone races the same car today).
	local chips = { "TODAY'S LOANER", `PI {run.pi}` }
	local skill = run.car.skill and data.SKILLS[run.car.skill]
	if skill then
		table.insert(chips, `{skill.icon} {skill.name}`)
	end
	K.chips(face, chips, math.floor(fw * 0.62))
	K.title(face, run.car.name, if small then 26 else 30, math.floor(fw * 0.6))
	local _ = fh

	-- ── The foot: the three medal times with what each pays, and RACE ─────────────────────────
	local _, bar = Ui.shadowed({ Name = "Medals", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, BAR - 4), Parent = page }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy" })
	local btnW = if small then 176 else 210
	local btnH = BAR - 4 - 2 * 10
	local label = if best then "RACE AGAIN" else "RACE"
	local _, btn = Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(btnW, btnH), Parent = bar }, `{label}  ⛽{trial.TRIAL_FUEL}`, "green", function()
		api.start("daily", nil)
	end, if small then 20 else 23)
	btn:SetAttribute("Tut", "daily-go")
	local n = #daily.DAILY_MEDALS
	local tileGap = 8
	local tileW = math.floor((W - 2 * 10 - btnW - 12 - (n - 1) * tileGap) / n)
	local tileH = btnH
	for i, m in daily.DAILY_MEDALS do
		local got = medal ~= nil and medal <= i - 1
		local tile = Ui.new("Frame", { Name = `Medal{i}`, Position = UDim2.new(0, 10 + (i - 1) * (tileW + tileGap), 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(tileW, tileH), BackgroundColor3 = if got then GREEN else Ui.WHITE, Parent = bar }, { Ui.corner(12), Ui.stroke(2.5, Ui.LINE) })
		local iconS = if small then 28 else 34
		Ui.text({ Text = m.icon, TextSize = iconS, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(iconS + 4, iconS + 4), Parent = tile })
		local textX = 8 + iconS + 6
		local ink = if got then Ui.WHITE else Ui.INK
		-- The time to beat, and under it the coins it pays on the day's first run (or a tick once won).
		local mid = (textX + tileW - 6) / 2
		local payLine = not paid
		timeText(tile, run.medals[i], if small then 20 else 24, UDim2.new(0, mid, 0.5, if payLine then -(if small then 9 else 11) else 0), ink, 1)
		if payLine then
			local pay = Ui.commas(daily.DAILY_PAY[i])
			local ps = if small then 15 else 17
			local pw = math.ceil(Ui.textWidth(pay, ps)) + ps + 6
			local row = Ui.new("Frame", { Name = "Pay", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, mid, 0.5, if small then 12 else 14), Size = UDim2.fromOffset(pw, ps + 4), BackgroundTransparency = 1, Parent = tile })
			local coin = Icons.picture("coin", row, ps + 2)
			coin.AnchorPoint = Vector2.new(0, 0.5)
			coin.Position = UDim2.fromScale(0, 0.5)
			Ui.text({ Text = pay, TextSize = ps, TextColor3 = if got then Ui.WHITE else Color3.fromHex("#c77800"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ps + 6, 0), Size = UDim2.new(1, -(ps + 6), 1, 0), Parent = row })
		end
	end
	K.run(page)
end

-- The race screen: the venue in the title, and the result card as the web's DailyResult: the
-- medal and time beside the par (the card's two times), today's best, and what the run paid.
function Daily.extras(_ctx: any, _which: any, started: any, again: (string, any) -> () -> ()): DragStrip.Extras
	local venue = started.venue or {}
	return {
		title = `📅 Daily Run   {venue.name or ""}`,
		heading = function(res: any): string?
			local m = daily.DAILY_MEDALS[(res.medal or #daily.DAILY_MEDALS) + 1]
			return `{if m then m.icon else "📅"} {fmt3(res.myTime)}`
		end,
		view = function(card: Frame, res: any, y: number): number
			local best = res.best or res.myTime
			local line = if res.myTime <= best then "Today's best!" else `Best today: {fmt3(best)}`
			Ui.text({ Text = line, TextSize = 20, TextColor3 = Ui.INK, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 24), Parent = card })
			y += 28
			local paidLine = if res.paidNow then "The day's first run pays" else "Today's pay is taken: chase a better time"
			Ui.text({ Text = paidLine, Body = true, TextSize = 14, TextColor3 = if res.paidNow then Color3.fromHex("#2e7d32") else Ui.MUTED, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 20), Parent = card })
			return y + 28
		end,
		buttons = function(_res: any): { DragStrip.Button }?
			return {
				{ text = "Back", kind = "garage" },
				{ text = "↻ Again", go = again("daily", nil) },
			}
		end,
	}
end

return Daily

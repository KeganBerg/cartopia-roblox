--!strict
-- The Town League game's score on the HUD while you're around Meridian Arena (its plaza and the
-- streets beside it; not inside, where the jumbotron and boards show it):
-- a small card in the top-centre stack (client/RacewayHud.layout): the two teams' colours and
-- short names either side of the score, the period and its clock under it; before the game the
-- time to tip-off, after it FINAL. Client/ArenaGame updates it every step.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local A = require(Shared:WaitForChild("Arena")) :: any
local Sim = require(Shared:WaitForChild("HoopsSim")) :: any
local League = require(Shared:WaitForChild("HoopsLeague")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local RaceLock = require(script.Parent.RaceLock) :: any

local ArenaCard = {}

local player = Players.LocalPlayer
local W, H = 268, 74

type Card = { holder: Frame, home: Frame, away: Frame, homeName: TextLabel, awayName: TextLabel, score: TextLabel, sub: TextLabel, last: { [string]: string } }
local card: Card? = nil

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function chip(parent: Instance, x: number, anchor: number): (Frame, TextLabel)
	local f = Ui.new("Frame", {
		Name = "Chip",
		AnchorPoint = Vector2.new(anchor, 0),
		Position = UDim2.new(x, if anchor == 0 then 10 else -10, 0, 12),
		Size = UDim2.fromOffset(62, 30),
		BackgroundColor3 = Color3.fromHex("#14213d"),
		BorderSizePixel = 0,
		Parent = parent,
	}, { Ui.corner(10), Ui.stroke(2, Ui.WHITE, 0.2) })
	local l = Ui.text({ Text = "", TextSize = 20, Size = UDim2.fromScale(1, 1), Stroke = 1.5, Parent = f })
	return f, l
end

local function make(): Card?
	local parent = root()
	if not parent then
		return nil
	end
	local shadow, face = Ui.shadowed({
		Name = "ArenaScore",
		ZIndex = 38,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(W, H),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	local home, homeName = chip(face, 0, 0)
	local away, awayName = chip(face, 1, 1)
	local score = Ui.text({ Text = "", TextSize = 34, Position = UDim2.new(0, 76, 0, 4), Size = UDim2.new(1, -152, 0, 40), Stroke = 2, Shadow = 3, Parent = face })
	local sub = Ui.text({ Text = "", TextSize = 16, Position = UDim2.new(0, 10, 0, 46), Size = UDim2.new(1, -20, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	Motion.pop(shadow)
	local c = { holder = shadow, home = home, away = away, homeName = homeName, awayName = awayName, score = score, sub = sub, last = {} }
	card = c
	RacewayHud.layout()
	return c
end

local function drop()
	local c = card
	if c then
		card = nil
		c.holder:Destroy()
		RacewayHud.layout()
	end
end

local function set(c: Card, key: string, l: TextLabel, text: string)
	if c.last[key] ~= text then
		c.last[key] = text
		Ui.setText(l, text)
	end
end

local function mmss(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- td: client/ArenaGame's day (g, home, away, sim); into: seconds into the day; eye: the camera.
function ArenaCard.update(td: any, into: number, eye: Vector3)
	-- Inside, the jumbotron and boards show the score (Kegan 2026-12-15): the card is for outside.
	local here = A.onBlock(eye.X, eye.Z, 6) and not A.inside(eye.X, eye.Y, eye.Z)
	local busy = RaceLock.active and RaceLock.active()
	if not here or busy or math.abs(eye.Y - A.FLOOR) > 120 then
		drop()
		return
	end
	local c = card or make()
	if not c then
		return
	end
	local sim = td.sim
	local t = into - League.TIP
	c.home.BackgroundColor3 = Color3.fromHex(td.home.colour)
	c.away.BackgroundColor3 = Color3.fromHex(td.away.colour)
	set(c, "hn", c.homeName, td.home.abbr)
	set(c, "an", c.awayName, td.away.abbr)
	if t < 0 then
		set(c, "score", c.score, "VS")
		set(c, "sub", c.sub, `TIP-OFF IN {mmss(-t)}`)
		return
	end
	local score = Sim.scoreAt(sim, t)
	set(c, "score", c.score, `{score[1]} - {score[2]}`)
	if t > sim.length - Sim.OUTRO then
		set(c, "sub", c.sub, "FINAL")
		return
	end
	local p, left, brk = Sim.clockAt(sim, t)
	if p then
		set(c, "sub", c.sub, if brk then (if p.n == 2 then "HALFTIME" else `END OF {p.name}`) else `{p.name}  {mmss(left)}`)
	end
end

ArenaCard._drop = drop
return ArenaCard

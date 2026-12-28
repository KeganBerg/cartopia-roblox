--!strict
-- The directions' own pill in the stack at the top of the screen (Kegan, 2026-12-28: "when they reach
-- their destination or cancel the directions themselves it disappears"): where the violet line's
-- taking you and an X that ends it, without opening a map again. Up only while the line is, and only
-- for directions the player asked for: GUIDE ME (client/GuideMe) and Velora's pins (client/CityGps).
-- A taxi fare's, a delivery's or the story's line isn't theirs to cancel here.

local CityGps = require(script.Parent.CityGps) :: any
local GuideMe = require(script.Parent.GuideMe)
local Icons = require(script.Parent.Icons) :: any
local Motion = require(script.Parent.Motion)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Ui = require(script.Parent.Ui)

local Players = game:GetService("Players")

local GuidePill = {}

GuidePill.H = 48
GuidePill.WIDEST = 230 -- the name's room; a longer one's drawn smaller

local card: Frame? = nil
local cardFor: string? = nil

local function root(): Instance?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- The directions the player asked for, while their line's on screen.
local function current(): any
	local t = CityGps.target()
	if not t or not CityGps.visible() then
		return nil
	end
	return if not t.way or GuideMe.id() then t else nil
end

function GuidePill.cancel()
	if GuideMe.id() then
		GuideMe.stop()
	else
		CityGps.set(nil)
	end
	GuidePill.update()
end

local function build(r: Instance, t: any): Frame
	local name = string.upper(Ui.translate(t.name))
	local size = Ui.fitSize(name, 22, GuidePill.WIDEST, 14)
	local wide = math.min(GuidePill.WIDEST, math.ceil(Ui.textWidth(name, size)))
	local H = GuidePill.H
	-- icon (8 + 32), the name with 10 either side, the X (36) and 6 after it
	local W = 40 + 10 + wide + 10 + 36 + 6
	local shadow, face = Ui.pill({ Name = "GuidePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), ZIndex = 20, Parent = r }, 16)
	local disc = Ui.new("Frame", { Name = "Disc", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = if t.icon == "❗" then Color3.fromHex("#ffd23f") elseif t.icon == "🔍" then Color3.fromHex("#ede7f6") else CityGps.COLOR, Parent = face }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	Ui.glyph(disc, t.icon, 19)
	local label = Ui.text({ Name = "Name", Text = name, TextSize = size, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 50, 0.5, 0), Size = UDim2.fromOffset(wide, 30), Parent = face })
	label:SetAttribute("NoI18n", true)
	local _, x = Ui.button({ Name = "StopGuide", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, -1), Size = UDim2.fromOffset(36, 34), Parent = face }, "red", GuidePill.cancel, { radius = 11, stroke = 2, drop = 2, dark = 0.35 })
	Icons.draw("close", x, 14, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	return shadow
end

function GuidePill.update()
	local t = current()
	local r = root()
	local want = if t and r then `{t.icon}|{t.name}` else nil
	if want == cardFor and (want == nil or (card and card.Parent == r)) then
		return
	end
	if card then
		card:Destroy()
		card = nil
	end
	cardFor = want
	if t and r then
		card = build(r, t)
		RacewayHud.layout()
		pcall(Motion.pop, card)
	else
		RacewayHud.layout()
	end
end

function GuidePill.start()
	CityGps.changed.Event:Connect(GuidePill.update)
	task.spawn(function()
		while true do
			task.wait(0.4)
			GuidePill.update()
		end
	end)
end

return GuidePill

--!strict
-- The MOUNT EMBER card in the top-centre stack ("EmberCard", client/RacewayHud.layout): the mountain
-- with the lava on it, how long till it blows, and GO, which puts you in your car at the car park at
-- its top (server "place:eruption"). client/Eruption asks for it from the minute before, once a weekend,
-- through the main screen's one spot (client/Notices). It comes with a ship's horn, far off and soft.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number } }
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local LavaCards = require(script.Parent:WaitForChild("LavaCards")) :: any

local Call = {}
Call.W, Call.H = 440, 112
Call.SHOW_FOR = 14

local HOT = Color3.fromHex("#ff9a4a")
local card: Frame? = nil

local function close()
	local c = card
	if c then
		card = nil
		c.Name = "EmberCardOut"
		Motion.out(c)
		RacewayHud.layout()
	end
end

function Call.words(unix: number): string
	local st = Eruption.state(unix)
	if st.phase == "warn" then
		return string.format("Erupts in 0:%02d", math.clamp(math.ceil(st.at - unix), 0, 59))
	end
	return "Erupting now!"
end
-- How many places there are on the Lava Run.
function Call.places(unix: number): string
	local _, _, n = LavaCards.free(unix)
	return if n == 0 then "No places left" else `{n} place{if n == 1 then "" else "s"} left`
end

function Call.card(root: Instance, now: () -> number): Frame
	if card then
		card:Destroy()
	end
	local W, H = Call.W, Call.H
	local shadow, face = Ui.shadowed({ Name = "EmberCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	local x = 20
	local pic = AuraTextures.place_ember
	if pic and pic.id ~= 0 then
		local view = Ui.new("ImageLabel", { Name = "Mountain", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(102, H - 24), ScaleType = Enum.ScaleType.Crop, ZIndex = 21, Parent = face }, { Ui.corner(12) })
		view:SetAttribute("Key", "auratex:place_ember")
		Pictures.set(view, "Image", pic.id)
		x = 128
	end
	Ui.text({ Name = "Title", Text = "MOUNT EMBER", TextSize = 24, TextColor3 = HOT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 15), Size = UDim2.new(1, -x - 116, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local words = Ui.text({ Name = "When", Text = Call.words(now()), TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 49), Size = UDim2.new(1, -x - 116, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	local left = Ui.text({ Name = "Places", Text = Call.places(now()), TextSize = 18, TextColor3 = HOT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 76), Size = UDim2.new(1, -x - 116, 0, 24), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		close()
		pcall(Sfx.click)
		local Warp = require(script.Parent.Warp) :: any
		Warp.go("place:eruption", "Mount Ember")
	end, 22)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.play, "foghorn", { speed = 0.92, volume = 0.14 })
	task.spawn(function()
		while card == shadow and shadow.Parent do
			local unix = now()
			if not Eruption.calls(unix) then
				close()
				return
			end
			local text = Call.words(unix)
			if words.Text ~= text then
				words.Text = text
			end
			local n = Call.places(unix)
			if left.Text ~= n then
				left.Text = n
			end
			task.wait(0.25)
		end
	end)
	task.delay(Call.SHOW_FOR, function()
		if card == shadow then
			close()
		end
	end)
	return shadow
end

return Call

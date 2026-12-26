--!strict
-- Someone knocking at your home's door (server/Homes op "knock", client/HomeView's KNOCK prompt):
-- a card in the top-centre stack (client/RacewayHud.layout) with who it is, LET IN and a close
-- button, wherever you are; it goes by itself after a while. And when a neighbour lets you in, a
-- toast. The server sets the player attributes "Knock" / "LetIn" = "<userId>|<time>|<name>".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud)
local Notices = require(script.Parent.Parent.Notices) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Knock = {}

local SHOW = 20 -- seconds the card stays (server/Homes.KNOCK_OPEN is longer)
local W, H = 420, 128

local me = Players.LocalPlayer

local function ask(op: string, a: any): (any, string?)
	local folder = ReplicatedStorage:FindFirstChild("Cartopia")
	local r = folder and folder:FindFirstChild("Homes") :: RemoteFunction?
	if not r then
		return nil, "Homes aren't open yet"
	end
	local ok, res, why = pcall((r :: RemoteFunction).InvokeServer, r, op, a)
	if not ok then
		return nil, "Try again"
	end
	return res, why
end
Knock.ask = ask

local function parse(v: any): (number?, string?)
	if type(v) ~= "string" then
		return nil, nil
	end
	local id, _, name = string.match(v, "^(%d+)|([%d%.]+)|(.*)$")
	return tonumber(id or ""), name
end

-- The card (for the emulator too): who's at the door, LET IN and ✕.
function Knock.card(root: Instance, name: string, onLetIn: () -> (), onClose: () -> ()): Frame
	local shadow, face = Ui.shadowed({ Name = "KnockCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	Ui.text({ Name = "Head", Text = "🚪 KNOCK KNOCK", TextSize = 24, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -60, 0, 30), TextColor3 = Color3.fromHex("#ffd23f"), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	Ui.text({ Name = "Who", Text = `{name} is at your door`, TextSize = 18, Body = true, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 24), ZIndex = 21, Parent = face })
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(34, 34), ZIndex = 22, Parent = face }, onClose)
	Ui.buy({ Name = "LetIn", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(W - 32, 42), ZIndex = 22, Parent = face }, "LET IN", "green", onLetIn, 22)
	return shadow
end

function Knock.start(ctx: any)
	local root: Instance? = nil
	local current: Frame? = nil
	local function hide()
		if current then
			current:Destroy()
			current = nil
			RacewayHud.layout()
		end
	end
	local function knocked()
		local id, name = parse(me:GetAttribute("Knock"))
		if not id or not name then
			return
		end
		root = root or me:WaitForChild("PlayerGui"):WaitForChild("Cartopia"):WaitForChild("Root")
		hide()
		-- First in line for the main screen's one spot (client/Notices): someone's waiting.
		Notices.card("knock", function(): GuiObject?
			local card
			card = Knock.card(root :: Instance, name, function()
				local ok, why = ask("letIn", id)
				if ok then
					ctx.toast(`🚪 {name} can come in`)
				elseif why then
					ctx.toast(why)
				end
				if current == card then
					hide()
				end
			end, function()
				if current == card then
					hide()
				end
			end)
			current = card
			RacewayHud.layout()
			pcall(Motion.pop, card)
			pcall(Sfx.notify)
			task.delay(SHOW, function()
				if current == card then
					hide()
				end
			end)
			return card
		end, { rank = 0, quiet = true })
	end
	me:GetAttributeChangedSignal("Knock"):Connect(knocked)
	me:GetAttributeChangedSignal("LetIn"):Connect(function()
		local _, name = parse(me:GetAttribute("LetIn"))
		if name then
			ctx.toast(`🚪 {name} let you in: walk up to the door`)
			pcall(Sfx.notify)
		end
	end)
end

return Knock

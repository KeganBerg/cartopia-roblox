--!strict
-- Crew showdowns on the player's side (server/Showdown): the cards when another crew wants to race and
-- when your own crew is heading for the grid, and the pill along the top with both crews and the score.
-- The race itself is the Grand Prix's (client/Trials).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Showdown")) :: any
local AskCard = require(script.Parent.AskCard) :: any
local Icons = require(script.Parent.Icons) :: any
local Motion = require(script.Parent.Motion) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Remote = require(script.Parent.Remote) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local TeamCard = require(script.Parent.TeamCard) :: any
local Ui = require(script.Parent.Ui) :: any

local Showdown = {}

function Showdown.now(): any?
	local raw = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Showdown")
	if type(raw) == "string" then
		local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(v) == "table" and v.kind == "crew" then
			return v
		end
	end
	return nil
end

-- The card for how it stands, as TeamCard takes it, or nil.
function Showdown.card(v: any): any?
	if v.phase == "ask" and v.asked then
		return { icon = v.them.emblem, color = v.them.color, title = `{v.them.tag} WANT A RACE!`, line = `Beat {v.them.name}. Win`, coins = Rules.PAY.won, no = "NO THANKS", yes = "RACE THEM" }
	elseif v.phase == "grid" and not v.on then
		return { icon = v.them.emblem, color = v.them.color, title = `SHOWDOWN WITH {v.them.tag}!`, line = "3 laps of the Raceway. Win", coins = Rules.PAY.won, no = "STAY", yes = "GO" }
	end
	return nil
end

-- Whether the pill shows: for whoever asked, is in it, or to tell everyone how it ended.
local function shown(v: any): boolean
	return v.phase == "done" or v.on or v.phase == "grid" or (v.phase == "ask" and not v.asked and v.mine)
end

-- Draws the pill; returns it and the label to count down in, if it has one.
function Showdown.pill(root: Instance, v: any, left: number): (GuiObject, TextLabel?)
	local done, racing = v.phase == "done", v.phase == "race"
	local score = racing or done
	local word = if done then (if v.won then "YOUR CREW WINS!" else "THEY WIN") elseif racing then "VS" elseif v.phase == "grid" then "GO IN 00" else "ASKING 00"
	local ww = math.ceil(Ui.textWidth(word, 24)) + 6
	local action = if v.phase == "grid" and not v.on then "GO" elseif v.phase == "ask" then "CANCEL" else nil
	local bw = if action then math.ceil(Ui.textWidth(action, 20)) + 36 else 0
	local coins = if done and (v.coins or 0) > 0 then `+{Ui.commas(v.coins)}` else nil
	local cw = if coins then math.ceil(Ui.textWidth(coins, 22)) + 40 else 0
	local function side(c: any): (string, number, string, number)
		local tag = c.tag or ""
		-- (Asking: nobody's on the grid yet, so just the two tags.)
		local n = if score then tostring(c.pts or 0) elseif v.phase == "grid" then `{c.n or 0} 🚗` else ""
		return tag, math.ceil(Ui.textWidth(tag, 20)) + 6, n, if n == "" then 0 else math.ceil(Ui.textWidth(n, 24)) + 8
	end
	local ut, utw, un, unw = side(v.us)
	local tt, ttw, tn, tnw = side(v.them)
	local W = 8 + 42 + 8 + utw + 8 + unw + 14 + ww + 14 + tnw + 8 + ttw + 8 + 42 + 8 + (if bw > 0 then bw + 14 else 0) + (if cw > 0 then cw + 12 else 0)
	local pill, body = Ui.pill({ Name = "ShowdownPill", ZIndex = 38, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(W, 60), Parent = root }, 30)
	local x = 8
	local function crest(c: any)
		local ok, color = pcall(Color3.fromHex, c.color)
		local f = Ui.new("Frame", { Name = "Crest", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = if ok then color else Color3.fromHex("#ff7043"), Parent = body }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
		Ui.text({ Text = c.emblem or "🏁", TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = f })
		x += 42 + 8
	end
	local function text(name: string, s: string, size: number, w: number, gap: number, color: Color3?): TextLabel
		local t = Ui.text({ Name = name, Text = s, TextSize = size, TextColor3 = color or Ui.WHITE, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, w, 1, 0), Stroke = 2, Parent = body })
		x += w + gap
		return t
	end
	crest(v.us)
	text("UsTag", ut, 20, utw, 8):SetAttribute("NoI18n", true)
	text("UsScore", un, 24, unw, 14, if score then Color3.fromHex("#8ff07a") else nil)
	local middle = text("Middle", word, 24, ww, 14, if done and v.won then Ui.GILT else nil)
	text("ThemScore", tn, 24, tnw, 8, if score then Color3.fromHex("#ffb3a7") else nil)
	text("ThemTag", tt, 20, ttw, 8):SetAttribute("NoI18n", true)
	crest(v.them)
	if coins then
		x += 4
		local pic = Icons.picture("coin", body, 28)
		pic.AnchorPoint, pic.Position = Vector2.new(0, 0.5), UDim2.new(0, x, 0.5, 0)
		x += 32
		text("Coins", coins, 22, cw - 32, 8)
	end
	if action then
		Ui.buy({ Name = "Action", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, -1), Size = UDim2.fromOffset(bw, 42), Parent = body }, action, if action == "GO" then "green" else "garage", function()
			if action == "GO" then
				Remote.social("showdownJoin")
			else
				Remote.social("showdownAnswer", false)
			end
		end, 20)
	end
	local counting = v.phase == "ask" or v.phase == "grid"
	if counting then
		middle.Text = string.gsub(word, "00", tostring(math.max(0, math.ceil(left))))
	end
	return pill, if counting then middle else nil
end

function Showdown.start(ctx: any)
	local me = Players.LocalPlayer
	local pill: GuiObject? = nil
	local label: TextLabel? = nil
	local cur: any = nil
	local was = ""
	local asked = ""
	local function heard()
		local v = Showdown.now()
		cur = v
		if pill then
			pill:Destroy()
			pill, label = nil, nil
		end
		local now = workspace:GetServerTimeNow()
		if v and shown(v) then
			pill, label = Showdown.pill(ctx.gui, v, v.ends - now)
			if was ~= v.phase then
				pcall(Motion.pop, pill)
				if v.phase == "done" then
					pcall(if v.won then Sfx.win else Sfx.reward)
				end
			end
		end
		was = if v then v.phase else ""
		RacewayHud.layout()
		local o = if v then Showdown.card(v) else nil
		local key = if v then `showdown:{v.phase}:{math.floor(v.ends)}` else ""
		if v and o and asked ~= key then
			asked = key
			local phase = v.phase
			AskCard.show(ctx, {
				key = key,
				text = "",
				yes = "",
				left = v.ends - now,
				stroke = Ui.LINE,
				sound = Sfx.challenge,
				rank = 2,
				draw = function(parent: Instance, reply: (boolean) -> ()): Frame
					return TeamCard.draw(parent, o, reply)
				end,
				answer = function(yes: boolean)
					if phase == "ask" then
						Remote.social("showdownAnswer", yes, not yes)
					elseif yes then
						Remote.social("showdownJoin")
					end
				end,
			}, function(): boolean
				local n = Showdown.now()
				return n ~= nil and n.phase == phase and not n.on
			end)
		end
	end
	me:GetAttributeChangedSignal("Showdown"):Connect(heard)
	heard()
	task.spawn(function()
		while true do
			task.wait(0.25)
			if label and cur then
				local left = math.max(0, math.ceil(cur.ends - workspace:GetServerTimeNow()))
				label.Text = (if cur.phase == "grid" then "GO IN " else "ASKING ") .. left
			end
		end
	end)
end

return Showdown

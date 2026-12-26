--!strict
-- Crew invites on the player's side: the server keeps the ones waiting in the player's
-- "CrewInvites" attribute (server/Crews.invites, brought up to date every minute and as one is
-- sent here). A new one comes up as a card with JOIN CREW and NO THANKS (client/AskCard, taking
-- its turn like any notice); after that it waits on the Crew tab, counted on the SOCIAL button.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local AskCard = require(script.Parent.AskCard)
local Remote = require(script.Parent.Remote)
local Sfx = require(script.Parent.Sounds.Sfx)
local Ui = require(script.Parent.Ui)

local CrewInvites = {}

-- The invites waiting, newest first: { id, by, byName, at, name, tag, emblem, color, members, cap }.
function CrewInvites.waiting(): { any }
	local me = Players.LocalPlayer
	local raw = me and me:GetAttribute("CrewInvites")
	if type(raw) ~= "string" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and type(list) == "table" then list else {}
end

-- The card: the crew's crest, who's asking, the crew's name in its colour, and the two answers.
function CrewInvites.card(parent: Instance, inv: any, reply: (boolean) -> ()): Frame
	local okColor, color = pcall(Color3.fromHex, inv.color)
	if not okColor then
		color = Color3.fromHex("#ff7043")
	end
	-- (Pale crew colours are darkened for the name, to read on the white card.)
	local light = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	local ink = if light > 0.45 then color:Lerp(Color3.new(0, 0, 0), 1 - 0.45 / light) else color
	local W, H = 480, 236
	local b = Ui.new("Frame", { Size = UDim2.new(0.92, 0, 0, H), BackgroundColor3 = Ui.WHITE, ZIndex = 50, Parent = parent }, {
		Ui.corner(20),
		Ui.stroke(4, Ui.LINE),
		Ui.new("UISizeConstraint", { MaxSize = Vector2.new(W, H) }),
	})
	local crest = Ui.new("Frame", { Name = "Crest", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(68, 68), BackgroundColor3 = color, ZIndex = 51, Parent = b }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
	Ui.text({ Text = inv.emblem or "🏁", TextSize = 38, Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = crest })
	local room = W - 48
	local ask = `{inv.byName or "A driver"} WANTS YOU IN`
	local askText = Ui.text({ Name = "Ask", Text = ask, TextSize = Ui.fitSize(ask, 20, room, 14, Ui.TITLE_ENUM), TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 51, Position = UDim2.fromOffset(18, 94), Size = UDim2.new(1, -36, 0, 26), Parent = b })
	askText:SetAttribute("TitleFace", true)
	local name = inv.name or "Crew"
	Ui.text({ Name = "CrewName", Text = name, TextSize = Ui.fitSize(name, 32, room, 18, Ui.TITLE_ENUM), TextColor3 = ink, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 51, Position = UDim2.fromOffset(18, 120), Size = UDim2.new(1, -36, 0, 40), Parent = b })
	local function button(id: string, text: string, colors: string, size: UDim2, pos: UDim2, anchor: Vector2, yes: boolean)
		local shadow = Ui.button({ Name = id, ZIndex = 52, AnchorPoint = anchor, Position = pos, Size = size, Parent = b }, colors, function()
			reply(yes)
		end, { radius = 16, stroke = 3, drop = 5, dark = 0.25, strokeColor = Ui.LINE, text = text, textSize = 22, textShadow = 2, textStrokeColor = Ui.LINE })
		for _, d in shadow:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 52
			end
		end
	end
	button("No", "NO THANKS", "garage", UDim2.new(0.42, -24, 0, 50), UDim2.fromOffset(18, 170), Vector2.zero, false)
	button("Yes", "JOIN CREW", "green", UDim2.new(0.58, -24, 0, 50), UDim2.new(1, -18, 0, 170), Vector2.new(1, 0), true)
	return b
end

-- The ones already shown as a card.
local asked: { [string]: boolean } = {}

local function keyOf(inv: any): string
	return `crew:{inv.id}:{inv.at}`
end

function CrewInvites.start(ctx: any)
	local me = Players.LocalPlayer
	local function heard()
		-- Only the newest comes up by itself; the rest wait on the Crew tab.
		local inv: any = nil
		for _, i in CrewInvites.waiting() do
			if not asked[keyOf(i)] then
				asked[keyOf(i)] = true
				inv = inv or i
			end
		end
		if not inv then
			return
		end
		AskCard.show(ctx, {
			key = keyOf(inv),
			text = "",
			yes = "",
			left = 600,
			stroke = Ui.LINE,
			sound = Sfx.challenge,
			-- (After the tutorial, and never over a race: a new driver finds their feet first.)
			rank = 2,
			draw = function(parent: Instance, reply: (boolean) -> ()): Frame
				return CrewInvites.card(parent, inv, reply)
			end,
			answer = function(yes: boolean)
				local ok, r = Remote.social("crewInviteAnswer", { id = inv.id, yes = yes }, not yes)
				if not ok or not yes then
					return
				end
				if r == "joined" then
					ctx.toast(`🛡️ You joined {inv.name}!`)
					ctx.open("friends", "clan")
				else
					ctx.toast(`✋ Asked to join {inv.name}`)
				end
			end,
		}, function(): boolean
			for _, i in CrewInvites.waiting() do
				if keyOf(i) == keyOf(inv) then
					return true
				end
			end
			return false
		end)
	end
	me:GetAttributeChangedSignal("CrewInvites"):Connect(heard)
	heard()
end

return CrewInvites

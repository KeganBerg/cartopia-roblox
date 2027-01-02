--!strict
-- Squads on the player's side (server/Squads, server/TeamUp): the cards. Someone asking you into their
-- squad, and the leader bringing everyone along, which goes by itself after AUTO seconds unless you press
-- STAY. The squad itself is made on the Social menu's Friends tab (Social/Squad).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local AskCard = require(script.Parent.AskCard) :: any
local Remote = require(script.Parent.Remote) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local TeamCard = require(script.Parent.TeamCard) :: any
local Ui = require(script.Parent.Ui) :: any

local Squads = {}

Squads.AUTO = 8

-- Where a leader can bring everyone: how it's called on the cards and on the Squad page's buttons.
Squads.KINDS = {
	{ id = "race", icon = "🏁", color = "#e53935", title = "SQUAD RACE!", line = "3 laps of the Cartopia Raceway", button = "RACE" },
	{ id = "heist", icon = "💰", color = "#f9a825", title = "HEIST TIME!", line = "Plan it at The Hideout's table", button = "HEIST" },
	{ id = "depths", icon = "🔥", color = "#ef6c00", title = "INTO THE DEPTHS!", line = "Stand on the seal together", button = "DEPTHS" },
	{ id = "me", icon = "📍", color = "#1e88e5", title = "COME OVER!", line = "Straight to where they are", button = "TO ME" },
} :: { any }

function Squads.kind(id: string): any
	for _, k in Squads.KINDS do
		if k.id == id then
			return k
		end
	end
	return Squads.KINDS[1]
end

-- { list = { { id, name } }?, call?, asks = { { id, name, ends, n } }, sent = { id } }
function Squads.now(): any
	local raw = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Squad")
	if type(raw) == "string" then
		local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(v) == "table" then
			return v
		end
	end
	return { asks = {}, sent = {} }
end

function Squads.isMate(userId: number): boolean
	for _, m in Squads.now().list or {} do
		if m.id == userId then
			return true
		end
	end
	return false
end

-- Takes this player where the squad's going.
function Squads.go(kind: string, leader: number, name: string)
	if kind == "race" then
		Remote.social("showdownJoin")
		return
	end
	local go = (require(script.Parent.Popups.Warp) :: any).go
	if go then
		go(if kind == "heist" then "place:hideout" elseif kind == "depths" then "secret:depths" else `friend:{leader}`, name)
	end
end

-- The card for a call, as TeamCard takes it.
function Squads.callCard(call: any): any
	local k = Squads.kind(call.kind)
	return { icon = k.icon, color = k.color, title = k.title, line = `{call.name} is bringing the squad`, no = "STAY", yes = "GO", auto = Squads.AUTO }
end

local asked: { [string]: boolean } = {}

function Squads.start(ctx: any)
	local me = Players.LocalPlayer
	local function card(key: string, secs: number, o: any, answer: (boolean) -> (), still: () -> boolean)
		AskCard.show(ctx, {
			key = key,
			text = "",
			yes = "",
			left = secs,
			stroke = Ui.LINE,
			sound = Sfx.challenge,
			rank = 2,
			draw = function(parent: Instance, reply: (boolean) -> ()): Frame
				return TeamCard.draw(parent, o, reply)
			end,
			answer = answer,
		}, still)
	end
	local function heard()
		local v = Squads.now()
		local now = workspace:GetServerTimeNow()
		for _, a in v.asks or {} do
			local key = `squad:{a.id}:{math.floor(a.ends)}`
			if not asked[key] then
				asked[key] = true
				card(key, a.ends - now, { icon = "👥", color = "#1e88e5", title = `{a.name} WANTS YOU IN`, line = "Join their squad and play together", no = "NO THANKS", yes = "JOIN SQUAD" }, function(yes: boolean)
					local ok = Remote.social("squadAnswer", { by = a.id, yes = yes }, not yes)
					if ok and yes then
						ctx.toast("👥 You're in the squad! See everyone on the map")
					end
				end, function(): boolean
					for _, x in Squads.now().asks or {} do
						if x.id == a.id then
							return true
						end
					end
					return false
				end)
			end
		end
		local c = v.call
		if c and not asked[`call:{c.n}`] then
			asked[`call:{c.n}`] = true
			card(`call:{c.n}`, c.ends - now, Squads.callCard(c), function(yes: boolean)
				if yes then
					Squads.go(c.kind, c.by, c.name)
				end
			end, function(): boolean
				local n = Squads.now().call
				return n ~= nil and n.n == c.n
			end)
		end
	end
	me:GetAttributeChangedSignal("Squad"):Connect(heard)
	heard()
end

return Squads

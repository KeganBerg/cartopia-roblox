--!strict
-- SQUAD UP on the Social menu's Friends tab (server/Squads): a card at the top of the tab, and the page
-- behind it: who's in your squad, where its leader brings everyone, and the drivers here to ask in.

local Players = game:GetService("Players")

local Crew = require(script.Parent.Crew) :: any
local Remote = require(script.Parent.Parent.Remote) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Squads = require(script.Parent.Parent.Squads) :: any
local Ui = require(script.Parent.Parent.Ui) :: any

local Squad = {}

local MAX = 6

-- (The player on their own: their name as others see it.)
local function myself(): any
	local me = Players.LocalPlayer
	local ok, name = pcall(function()
		return me.DisplayName
	end)
	return { id = me.UserId, name = if ok then name else me.Name }
end
local CENTRE = Enum.TextXAlignment.Center

-- Six places in a row from x: whoever's in it, then empty ones.
local function faces(o: any, parent: Instance, list: { any }, size: number, x: number, y: number, step: number)
	for i = 1, MAX do
		local m = list[i]
		local at = UDim2.fromOffset(x + (i - 1) * step, y)
		if m then
			o.avatar(parent, m.name, m.id, false, size, at)
		else
			local e = Ui.new("Frame", { Name = "Empty", Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#e6edf7"), Parent = parent }, { Ui.round(), Ui.stroke(2.5, Ui.EDGE) })
			Ui.text({ Text = "+", TextSize = math.floor(size * 0.5), TextColor3 = Ui.MUTED, Size = UDim2.fromScale(1, 1), Parent = e })
		end
	end
end

-- The card at the top of the Friends tab. o: { order, avatar, open }
function Squad.card(list: Instance, o: any)
	local L = Crew.look
	local now = Squads.now()
	local mates = now.list or {}
	local c = L.card(list, o.order, 92, "SquadCard", if #mates > 0 then Color3.fromHex("#43a047") else nil)
	L.words(c, if #mates > 0 then "👥 YOUR SQUAD" else "👥 SQUAD UP", 26, { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(0, 220, 1, 0) })
	faces(o, c, if #mates > 0 then mates else { myself() }, 50, 250, 21, 58)
	L.button(c, "OpenSquad", if #mates > 0 then "OPEN" else "INVITE", "green", UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
		Sfx.click()
		o.open()
	end, 22)
end

-- The page. o: { avatar, here = the "players" op's list, toast, ctx, back, redraw }
function Squad.page(list: Instance, o: any)
	local L = Crew.look
	local me = Players.LocalPlayer
	local now = Squads.now()
	local mates = now.list or {}
	local leader = mates[1]
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local busy = false
	local function call(op: string, arg: any?, after: ((any) -> ())?)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, r = Remote.social(op, arg)
			busy = false
			if ok and after then
				after(r)
			end
		end)
	end
	local head = Ui.new("Frame", { Name = "Head", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, Parent = list })
	L.button(head, "Back", "◀ BACK", "white", UDim2.fromOffset(130, 52), UDim2.fromOffset(0, 7), Vector2.zero, function()
		Sfx.click()
		o.back()
	end, 22)
	L.words(head, if leader then "YOUR SQUAD" else "SQUAD UP", 34, { Name = "Title", TextXAlignment = CENTRE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -300, 0, 46) })
	if leader then
		L.button(head, "Leave", "LEAVE", "red", UDim2.fromOffset(130, 52), UDim2.new(1, 0, 0, 7), Vector2.new(1, 0), function()
			Sfx.click()
			call("squadLeave")
		end, 22)
	end

	-- Who's in it, a name under each face.
	local team = if leader then mates else { myself() }
	local c = L.card(list, nextOrder(), 138, "Team")
	for i = 1, MAX do
		local m = team[i]
		local cell = Ui.new("Frame", { Name = `Place{i}`, Position = UDim2.new((i - 1) / MAX, 10 - (i - 1) * 20 / MAX, 0, 14), Size = UDim2.new(1 / MAX, -20 / MAX, 0, 112), BackgroundTransparency = 1, Parent = c })
		if m then
			local a = o.avatar(cell, m.name, m.id, false, 76, UDim2.new(0.5, -38, 0, 0))
			if leader and i == 1 then
				Ui.text({ Name = "Leads", Text = "👑", TextSize = 28, Position = UDim2.new(1, -22, 0, -10), Size = UDim2.fromOffset(34, 34), ZIndex = 3, Parent = a })
			elseif leader and leader.id == me.UserId then
				-- The leader can let one go.
				Ui.buy({ Name = `Kick{i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 8), Size = UDim2.fromOffset(34, 34), ZIndex = 3, Parent = a }, "✖", "grey", function()
					call("squadKick", m.id)
				end, 16)
			end
			L.words(cell, m.name, Ui.fitSize(m.name, 18, 120, 13, Ui.TITLE_ENUM), { Name = "Who", TextXAlignment = CENTRE, Position = UDim2.fromOffset(2, 84), Size = UDim2.new(1, -4, 0, 28) }):SetAttribute("NoI18n", true)
		else
			local e = Ui.new("Frame", { Name = "Empty", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(76, 76), BackgroundColor3 = Color3.fromHex("#e6edf7"), Parent = cell }, { Ui.round(), Ui.stroke(2.5, Ui.EDGE) })
			Ui.text({ Text = "+", TextSize = 36, TextColor3 = Ui.MUTED, Size = UDim2.fromScale(1, 1), Parent = e })
		end
	end

	-- Where to: the leader's four buttons.
	local go = L.card(list, nextOrder(), if leader and leader.id ~= me.UserId then 64 else 132, "BringAll")
	if leader and leader.id ~= me.UserId then
		L.words(go, `👑 {leader.name} PICKS WHERE EVERYONE GOES`, 22, { TextXAlignment = CENTRE, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 1, 0) })
	else
		L.words(go, "ONE TAP BRINGS EVERYONE", 24, { TextXAlignment = CENTRE, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 32) })
		for i, k in Squads.KINDS do
			L.button(go, `Bring{k.id}`, `{k.icon} {k.button}`, if leader then "garage" else "grey", UDim2.new(1 / 4, -19, 0, 58), UDim2.new((i - 1) / 4, 18 - (i - 1) * 7, 0, 58), Vector2.zero, function()
				Sfx.click()
				if not leader then
					o.toast("Invite a driver first")
					return
				end
				call("squadCall", k.id, function(called: any)
					local n = if type(called) == "table" then #called else 0
					o.toast(if n == 0 then "Nobody's free right now" else `{k.icon} Bringing {n} {if n == 1 then "driver" else "drivers"} along!`)
					o.ctx.close()
					if k.id == "heist" or k.id == "depths" then
						Squads.go(k.id, me.UserId, k.title)
					end
				end)
			end, 22)
		end
	end

	-- Who's here to ask: crewmates first, then friends, then everyone.
	local mine = string.match(tostring(me:GetAttribute("CrewLook") or ""), "|([^|]+)$")
	local tags: { [number]: string? } = {}
	for _, p in Players:GetPlayers() do
		tags[p.UserId] = string.match(tostring(p:GetAttribute("CrewLook") or ""), "|([^|]+)$")
	end
	local rows = {}
	for _, p in o.here do
		local in_ = false
		for _, m in mates do
			in_ = in_ or m.id == p.id
		end
		if not in_ then
			local crew = mine ~= nil and tags[p.id] == mine
			table.insert(rows, { p = p, crew = crew, rank = if crew then 1 elseif p.friend then 2 else 3 })
		end
	end
	table.sort(rows, function(a, b)
		return if a.rank ~= b.rank then a.rank < b.rank else a.p.name < b.p.name
	end)
	if #rows == 0 then
		local none = L.card(list, nextOrder(), 92, "Nobody")
		L.words(none, if leader then "EVERYONE HERE IS IN!" else "NOBODY ELSE IS HERE YET", 24, { TextXAlignment = CENTRE, Size = UDim2.fromScale(1, 1) })
	end
	for _, r in rows do
		local row = L.card(list, nextOrder(), 84, `Ask{r.p.id}`)
		o.avatar(row, r.p.name, r.p.id, false, 56, UDim2.fromOffset(16, 14))
		L.words(row, r.p.name, 24, { Name = "Who", Position = UDim2.fromOffset(88, 0), Size = UDim2.new(1, -88 - 390, 1, 0) }):SetAttribute("NoI18n", true)
		if r.rank < 3 then
			L.chip(row, if r.crew then "🛡️" else "👫", if r.crew then "YOUR CREW" else "FRIEND", 16, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -190, 0.5, 0) })
		end
		local sent = table.find(now.sent or {}, r.p.id) ~= nil
		L.button(row, "Invite", if sent then "ASKED" else "INVITE", if sent then "grey" else "green", UDim2.fromOffset(150, 54), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
			Sfx.click()
			if not sent then
				call("squadInvite", r.p.id)
			end
		end, 22)
	end
end

return Squad

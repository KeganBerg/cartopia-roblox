--!strict
-- The Social menu's Friends tab, as the web game's FriendsPanel (ui/Friends.tsx), with Roblox's
-- own friends in place of the web's friend requests: Invite friends, your friends (in this server:
-- Visit; playing Cartopia elsewhere: Join; elsewhere or offline: greyed; anyone not here: 🏘️ to see
-- their town as they last left it, server/AwayTowns), then the
-- other drivers in this server to visit and help. Leaderboards: client/Social/Leaders; the Car Meet:
-- client/Social/Meet; Crews: client/Social/Crew; Top Towns (Rate My Town): client/Social/Towns.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local friendship = require(Game.friendship) :: any
local store = require(Game.store) :: any
local Policy = require(ReplicatedStorage.Shared.Policy)
local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Leaders = require(script.Parent.Parent.Social.Leaders)
local MeetTab = require(script.Parent.Parent.Social.Meet)
local CrewTab = require(script.Parent.Parent.Social.Crew)
local TownsTab = require(script.Parent.Parent.Social.Towns)
local Card = require(script.Parent.Parent.Social.Card)
local Squad = require(script.Parent.Parent.Social.Squad)
local Postcards = require(script.Parent.Parent.Social.Postcards)

local Friends = {}

-- The invite reward (server/Invites): gems each, once the new player reaches the level.
local INVITE_GEMS = 100
local INVITE_LEVEL = 10
Friends.id = "friends"

local ROW_H = 80
local GAP = 8
local SUB = Color3.fromHex("#37506a")
local HELPS_PER_TOWN = 5
local FRIEND_PAGES = 4

-- The web's Avatar: a coloured circle with the name's first letter (hue from the name), under
-- the player's Roblox headshot.
local function avatar(parent: Instance, name: string, userId: number?, on: boolean, size: number?, at: UDim2?): Frame
	local px = size or 56
	local hue = 7
	for _, c in utf8.codes(name) do
		hue = (hue * 31 + c) % 360
	end
	local holder = Ui.new("Frame", { Name = "Avatar", Position = at or UDim2.fromOffset(12, (ROW_H - 56) / 2), Size = UDim2.fromOffset(px, px), BackgroundColor3 = Color3.fromHSV(hue / 360, 0.6, 0.85), Parent = parent }, {
		Ui.round(),
		Ui.text({ Text = string.upper(string.sub(name, 1, 1)), TextSize = math.floor(px / 2), Size = UDim2.fromScale(1, 1) }),
	})
	if userId and userId > 0 then
		Ui.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=60&h=60`, Parent = holder }, { Ui.round() })
	end
	if on then
		Ui.new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1.05, 1.05), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromHex("#43a047"), ZIndex = 2, Parent = holder }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	end
	return holder
end

-- One row: avatar, name (and friendship badge), a small line, then its buttons right to left.
-- place: a board's place, big at the left (medals bigger); value: the score, big at the right;
-- tag: draws a pill after the name (a crew's tag), given its parent and spot on the name's line.
-- onTap: tapping the rest of the row (opens the player's card).
type Button = { text: string, kind: string, width: number, onClick: () -> () }
local function row(list: Instance, order: number, o: { name: string, userId: number?, on: boolean, line: string, badge: string?, dim: boolean?, place: string?, value: string?, tag: ((Instance, UDim2) -> Frame)?, buttons: { Button }, onTap: (() -> ())? })
	local r = Ui.new("Frame", { Name = o.name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, Ui.EDGE),
	})
	if o.onTap then
		Ui.new("TextButton", { Name = "Open", Text = "", BackgroundTransparency = 1, ZIndex = 0, Size = UDim2.fromScale(1, 1), Parent = r }).Activated:Connect(o.onTap)
	end
	local x = 12
	if o.place then
		local medal = not string.find(o.place, "%d")
		Ui.text({ Name = "Place", Text = o.place, TextSize = if medal then 34 else Ui.fitSize(o.place, 24, 54, 15), TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 58, 1, 0), Parent = r })
		x = 72
	end
	avatar(r, o.name, o.userId, o.on, nil, UDim2.fromOffset(x, (ROW_H - 56) / 2))
	x += 68
	local right = 12
	for _, b in o.buttons do
		-- Never narrower than a thumb on a phone (icon buttons were 34px: 22px at phone scale).
		local bw = math.max(math.round(b.width * 1.2), 58)
		-- (An icon-only button (🎁, 💌) draws its picture bigger: at 20 it sat small in the square.)
		local iconOnly = not string.find(b.text, "[%w]")
		Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, -1), Size = UDim2.fromOffset(bw, 50), Parent = r }, b.text, b.kind, b.onClick, if iconOnly then 26 else 20)
		right += bw + 8
	end
	local ink = if o.dim then Ui.MUTED else Ui.INK
	if o.value then
		local vw = math.ceil(Ui.textWidth(o.value, 24)) + 8
		Ui.text({ Name = "Value", Text = o.value, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right - 4, 0.5, 0), Size = UDim2.fromOffset(vw, 32), Parent = r })
		right += vw + 12
	end
	local tagW = 0
	if o.tag then
		local pill = o.tag(r, UDim2.fromOffset(x, 15))
		tagW = pill.Size.X.Offset + 10
		-- (Right after the name, or at the end of its room when the name is long.)
		local nameW = math.ceil(Ui.textWidth(o.name, 21)) + 12
		local function place()
			local room = r.AbsoluteSize.X / Ui.scaleOf(r) - x - right - tagW
			pill.Position = UDim2.fromOffset(x + (if room > 0 then math.min(nameW, room) else nameW), 15)
		end
		r:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		place()
	end
	Ui.text({ Name = "RowName", Text = o.name .. (if o.badge then ` {o.badge}` else ""), TextSize = 21, TextColor3 = ink, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, 12), Size = UDim2.new(1, -x - right - tagW, 0, 28), Parent = r })
	Ui.text({ Name = "RowLine", Text = o.line, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, 42), Size = UDim2.new(1, -x - right, 0, 22), Parent = r })
	return r
end

local function heading(list: Instance, order: number, text: string, small: string?)
	local h = Ui.new("Frame", { Name = "Heading", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = list })
	local w = Ui.textWidth(text, 24)
	Ui.text({ Text = text, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(0, w + 4, 1, 0), Parent = h })
	if small then
		Ui.text({ Text = small, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = SUB, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(w + 14, 4), Size = UDim2.new(1, -w - 12, 1, 0), Parent = h })
	end
end

local function note(list: Instance, order: number, text: string)
	Ui.text({ Name = "Note", Text = text, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = SUB, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 48), Parent = list })
end

-- The friendship badge for a player (game/friendship.ts: helps, gifts and postcards add up).
local function badge(userId: number): string?
	local s = store.useGame.getState()
	local pts = (s.friendship or {})[tostring(userId)] or 0
	if pts <= 0 then
		return nil
	end
	local lv = friendship.FRIEND_LEVELS[friendship.friendLevel(pts) + 1]
	return lv and lv.icon
end

-- Roblox friends with where they are: { id, name, online, here, cartopia }. here: the players in this
-- server (the server's "players" list).
local function robloxFriends(here: { any }): { any }
	local me = Players.LocalPlayer
	local out: { any } = {}
	local seen: { [number]: any } = {}
	local ok, online = pcall(me.GetFriendsOnline, me, 200)
	if ok and type(online) == "table" then
		for _, f in online do
			local entry = {
				id = f.VisitorId,
				name = f.DisplayName or f.UserName,
				online = true,
				here = Players:GetPlayerByUserId(f.VisitorId) ~= nil,
				cartopia = f.PlaceId == game.PlaceId and f.GameId ~= nil,
			}
			seen[f.VisitorId] = entry
			table.insert(out, entry)
		end
	end
	local pagesOk, pages = pcall(Players.GetFriendsAsync, Players, me.UserId)
	if pagesOk and pages then
		-- (Fifty to a page: a few pages, so a long friends list isn't cut off at the first.)
		for _ = 1, FRIEND_PAGES do
			for _, f in (pages :: FriendPages):GetCurrentPage() do
				-- (Banned or deleted accounts come back named "Account Deleted": nobody to visit.)
				local deleted = f.Username == "Account Deleted" or f.DisplayName == "Account Deleted" or (f :: any).IsBanned == true
				if not seen[f.Id] and not deleted then
					local entry = { id = f.Id, name = f.DisplayName or f.Username, online = false, here = false, cartopia = false }
					seen[f.Id] = entry
					table.insert(out, entry)
				end
			end
			if (pages :: FriendPages).IsFinished or not pcall((pages :: any).AdvanceToNextPageAsync, pages) then
				break
			end
		end
	end
	-- Friends the server says are here, whatever Roblox's lists said (they lag, or fail).
	for _, p in here do
		if p.friend then
			local entry = seen[p.id]
			if not entry then
				entry = { id = p.id, name = p.name }
				seen[p.id] = entry
				table.insert(out, entry)
			end
			entry.online, entry.here = true, true
		end
	end
	-- In this server, then in Cartopia, then online, then everyone else.
	local function rank(f: any): number
		return if f.here then 0 elseif f.cartopia then 1 elseif f.online then 2 else 3
	end
	table.sort(out, function(a, b)
		if rank(a) ~= rank(b) then
			return rank(a) < rank(b)
		end
		return a.name < b.name
	end)
	return out
end

function Friends.open(ctx: any, arg: any?): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Social", { wide = true, onClose = ctx.close, bodyTop = 0 })
	local soon: { [string]: string } = {}
	-- ("crewwar": the Crew tab, on its WAR view, as a war race's Crew war button opens it.)
	local first = if arg == "leaders" or arg == "meet" or arg == "clan" or arg == "towns" then arg elseif arg == "crewwar" then "clan" else "friends"
	local pick: (string) -> ()
	local show: (string) -> ()
	local drawSquad: () -> ()
	_, pick = Ui.tabs(body, {
		{ id = "friends", label = "👫 Friends" },
		{ id = "clan", label = "🛡️ Crew" },
		{ id = "meet", label = "🚗 Meet" },
		{ id = "towns", label = "⭐ Top Towns" },
		{ id = "leaders", label = "🏅 Leaders" },
	}, first, function(id)
		if soon[id] then
			ctx.toast(`{soon[id]} coming to Roblox soon`)
			pick("friends")
			return
		end
		show(id)
	end, { position = UDim2.fromOffset(-14, 0), size = UDim2.new(1, 28, 0, 60), textSize = 18, fit = true, rail = true })

	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(-6, 68), Size = UDim2.new(1, 12, 1, -68), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local me = Players.LocalPlayer
	local function visit(userId: number)
		local ok, town = Remote.social("visit", userId)
		if ok then
			ctx.close()
			ctx.setVisit(town)
		end
	end
	-- A player's card over the menu (Social/Card).
	local function card(userId: number, name: string, town: string?)
		Card.open(overlay, userId, { name = name, town = town }, { visit = visit, ctx = ctx })
	end
	local function join(userId: number, name: string)
		ctx.toast(`Joining {name}…`)
		local ok, res = Remote.social("join", userId)
		if ok and res.here then
			ctx.close()
			ctx.setVisit(res.town)
		end
	end
	local function addFriend(userId: number)
		local p = Players:GetPlayerByUserId(userId)
		if p then
			pcall(function()
				StarterGui:SetCore("PromptSendFriendRequest", p)
			end)
		end
	end

	local leaderState, meetState, crewState = {}, {}, { view = if arg == "crewwar" then "war" else nil }
	local shown = ""
	local function clear()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		list.CanvasPosition = Vector2.zero
	end
	local function drawFriends()
		local loading = Ui.text({ Name = "Loading", Text = "…", TextSize = 32, TextColor3 = SUB, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 40), Parent = list })
		task.spawn(function()
			local rules = Policy.fromAttributes(function(name)
				return me:GetAttribute(name)
			end)
			local canInvite = Policy.canShare(rules) and (function()
				local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, me)
				return ok and can == true
			end)()
			local okPlayers, here = Remote.social("players", nil, true)
			local friends = robloxFriends(if okPlayers then here else {})
			local okSent, sent = Remote.social("sent", nil, true)
			local okInvites, stats = Remote.social("invites", nil, true)
			sent = if okSent then sent else { gifts = {}, cards = {} }
			-- Today's gift and postcard for a player (Social/Postcards); ✔ once sent.
			local function mailButtons(buttons: { Button }, id: number, name: string)
				local gifted = sent.gifts[tostring(id)] == true
				local carded = sent.cards[tostring(id)] == true
				table.insert(buttons, { text = if carded then "💌✔" else "💌", kind = if carded then "grey" else "garage", width = if carded then 62 else 48, onClick = function()
					if carded then
						ctx.toast("Postcard sent today")
						return
					end
					Postcards.pick(overlay, id, name, function()
						shown = ""
						show("friends")
					end)
				end })
				table.insert(buttons, { text = if gifted then "🎁✔" else "🎁", kind = if gifted then "grey" else "garage", width = if gifted then 62 else 48, onClick = function()
					if gifted then
						ctx.toast("Gift sent today")
						return
					end
					Postcards.gift(overlay, id, name, function()
						shown = ""
						show("friends")
					end)
				end })
			end
			if not overlay.Parent or shown ~= "friends" then
				return
			end
			loading:Destroy()
			local order = 1
			local function nextOrder(): number
				order += 1
				return order
			end
			Squad.card(list, { order = nextOrder(), avatar = avatar, open = function()
				shown = ""
				show("squad")
			end })
			-- Two buttons side by side: Invite (where sharing is allowed) and Trade cars (Panels/Trade:
			-- the same menu as the hub's Trading Post, from anywhere).
			local top = Ui.new("Frame", { Name = "TopButtons", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 68), BackgroundTransparency = 1, Parent = list })
			Ui.buy({ Name = "TradeCars", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 8), Size = if canInvite then UDim2.new(0.5, -6, 0, 54) else UDim2.new(1, 0, 0, 54), Parent = top }, "🤝 Trade cars", "garage", function()
				ctx.open("trade")
			end, 22)
			if canInvite then
				-- Invite rewards (server/Invites, the web's lib/invite.ts): both get the gems once a
				-- new player who joins from the invite reaches the level.
				Ui.buy({ Name = "Invite", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(0.5, -6, 0, 54), Parent = top }, `🔗 Invite  💎 {INVITE_GEMS} each`, "green", function()
					pcall(SocialService.PromptGameInvite, SocialService, me)
				end, 22)
				local hint = if okInvites and stats.joined > 0 then `👥 {stats.joined} joined   ⭐ {stats.reached} reached level {INVITE_LEVEL}   💎 {stats.gems} earned` else `You both get 💎{INVITE_GEMS} when a new player you invite reaches level {INVITE_LEVEL}`
				Ui.text({ Name = "InviteNote", LayoutOrder = nextOrder(), Text = hint, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextWrapped = true, Size = UDim2.new(1, 0, 0, 26), Parent = list })
			end

			local byId: { [number]: any } = {}
			for _, p in (if okPlayers then here else {}) :: { any } do
				byId[p.id] = p
			end
			local online = 0
			for _, f in friends do
				if f.online then
					online += 1
				end
			end
			heading(list, nextOrder(), "Friends", if #friends > 0 then `{online} of {#friends} online` else nil)
			if #friends == 0 then
				note(list, nextOrder(), "No Roblox friends yet. Add the drivers below, or invite yours.")
			end
			-- Their town as they last left it, built here on a spare plot (server/AwayTowns).
			local function awayVisit(id: number): Button
				return { text = "🏘️ Visit", kind = "garage", width = 88, onClick = function()
					ctx.toast("Opening their town…")
					visit(id)
				end }
			end
			local listed = 0
			for _, f in friends do
				if listed >= 40 then
					break
				end
				listed += 1
				local p = byId[f.id]
				local buttons: { Button } = {}
				local line: string
				if p then
					line = `🟢 In this server   ⭐ {p.level}   🏆 {p.trophies}`
					local helpedAll = p.helped >= HELPS_PER_TOWN
					table.insert(buttons, { text = if helpedAll then "🏠 Visit" else "🤝 Visit", kind = "garage", width = 92, onClick = function()
						visit(f.id)
					end })
				elseif f.cartopia then
					line = "🟢 Playing Cartopia"
					table.insert(buttons, { text = "Join", kind = "green", width = 64, onClick = function()
						join(f.id, f.name)
					end })
					table.insert(buttons, awayVisit(f.id))
				else
					line = if f.online then "🟢 Online" else "Offline"
					table.insert(buttons, awayVisit(f.id))
				end
				mailButtons(buttons, f.id, f.name)
				row(list, nextOrder(), { name = f.name, userId = f.id, on = f.online, line = line, badge = badge(f.id), dim = not f.online, buttons = buttons, onTap = function()
					card(f.id, f.name, if p then p.townName else nil)
				end })
			end

			-- The other drivers in this server (web: "Drivers to visit").
			local others = {}
			for _, p in (if okPlayers then here else {}) :: { any } do
				if not p.friend then
					table.insert(others, p)
				end
			end
			heading(list, nextOrder(), "Drivers to visit", `tap {HELPS_PER_TOWN} shops each for coins`)
			if #others == 0 then
				note(list, nextOrder(), "Nobody else is in this server yet.")
			end
			for _, p in others do
				local helpedAll = p.helped >= HELPS_PER_TOWN
				local buttons: { Button } = {
					{ text = if helpedAll then "🏠 Visit" else "🤝 Visit", kind = "garage", width = 92, onClick = function()
						visit(p.id)
					end },
					{ text = "+ 👫", kind = "garage", width = 56, onClick = function()
						addFriend(p.id)
					end },
				}
				mailButtons(buttons, p.id, p.name)
				row(list, nextOrder(), {
					name = p.name,
					userId = p.id,
					on = true,
					line = `{p.townName}   ⭐ {p.level}   🏆 {p.trophies}`,
					badge = badge(p.id),
					onTap = function()
						card(p.id, p.name, p.townName)
					end,
					buttons = buttons,
				})
			end
		end)
	end

	-- The squad's page (Social/Squad), drawn again as anyone joins, leaves or answers.
	drawSquad = function()
		task.spawn(function()
			local ok, here = Remote.social("players", nil, true)
			if not overlay.Parent or shown ~= "squad" then
				return
			end
			clear()
			Squad.page(list, { avatar = avatar, here = if ok then here else {}, toast = ctx.toast, ctx = ctx, back = function()
				shown = ""
				show("friends")
			end })
		end)
	end
	local squadHeard = me:GetAttributeChangedSignal("Squad"):Connect(function()
		if shown == "squad" then
			drawSquad()
		elseif shown == "friends" then
			shown = ""
			show("friends")
		end
	end)
	overlay.Destroying:Connect(function()
		squadHeard:Disconnect()
	end)

	show = function(id: string)
		if shown == id then
			return
		end
		shown = id
		clear()
		if id == "squad" then
			drawSquad()
		elseif id == "leaders" then
			Leaders.draw(list, { row = row, heading = heading, note = note, visit = visit, card = card, tab = function(to: string)
				pick(to)
			end }, leaderState)
		elseif id == "meet" then
			MeetTab.draw(list, { note = note, avatar = avatar, visit = visit, card = card, toast = ctx.toast }, meetState)
		elseif id == "towns" then
			TownsTab.draw(list, { row = row, heading = heading, note = note, visit = visit, card = card })
		elseif id == "clan" then
			CrewTab.draw(list, { heading = heading, avatar = avatar, note = note, card = card, visit = visit, friends = robloxFriends, toast = ctx.toast, ctx = ctx }, crewState)
		else
			drawFriends()
		end
	end
	show(if arg == "squad" then "squad" else first)
	return overlay
end

return Friends

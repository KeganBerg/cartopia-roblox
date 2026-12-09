--!strict
-- Codes and like goals (Roblox only; server/Codes): a box to type a code for a free reward (each
-- code once per player), and the like goals: when the game's Roblox page reaches a number of
-- likes, everyone can collect that goal's gift here. The 🎟 button in the HUD's top-right row
-- opens it, with a badge while a like gift is waiting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)

local Codes = {}
Codes.id = "codes"
Codes.hudOrder = 5

local WHY = {
	bad = "Type a code first",
	slow = "Too many tries. Wait a moment.",
	unknown = "That code doesn't exist",
	expired = "That code has run out",
	used = "You've already used that code",
	busy = "Couldn't check right now. Try again.",
	locked = "Not reached yet",
	["slow down"] = "Wait a moment, then try again",
	["town not loaded"] = "Your town is still loading",
}

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

function Codes.open(ctx: any): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Codes & Gifts", { width = 520, height = 580, onClose = ctx.close })
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	-- ── The code box ─────────────────────────────────────────────────────────────────────────
	local card = Ui.new("Frame", { Name = "CodeCard", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 132), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
	})
	Ui.text({ Text = "🎟 Enter a code", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 26), Parent = card })
	local input = Ui.new("TextBox", {
		Name = "Code",
		PlaceholderText = "Type a code",
		Text = "",
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 20,
		TextColor3 = Ui.INK,
		PlaceholderColor3 = Ui.MUTED,
		BackgroundColor3 = Color3.fromHex("#f3f7fc"),
		Position = UDim2.fromOffset(14, 42),
		Size = UDim2.new(1, -168, 0, 44),
		Parent = card,
	}, { Ui.corner(10), Ui.stroke(2, Ui.EDGE), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) }) :: TextBox
	input:GetPropertyChangedSignal("Text"):Connect(function()
		if #input.Text > 24 then
			input.Text = string.sub(input.Text, 1, 24)
		end
	end)
	local result = Ui.text({ Name = "Result", Text = "Codes give free coins, gems and more. Each works once.", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 92), Size = UDim2.new(1, -28, 0, 32), Parent = card })
	local busy = false
	local function redeem()
		if busy then
			return
		end
		if not string.match(input.Text, "%w") then
			result.TextColor3 = RED
			result.Text = WHY.bad
			return
		end
		busy = true
		local ok, got = Remote.social("redeem", input.Text, true)
		busy = false
		if not overlay.Parent then
			return
		end
		if ok and type(got) == "table" then
			result.TextColor3 = GREEN
			result.Text = `🎉 You got {got.text}!`
			input.Text = ""
		else
			result.TextColor3 = RED
			result.Text = WHY[got] or "That didn't work. Try again."
		end
	end
	Ui.buy({ Name = "Redeem", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 42), Size = UDim2.fromOffset(140, 44), Parent = card }, "Redeem", "green", redeem, 19)
	input.FocusLost:Connect(function(enter: boolean)
		if enter then
			redeem()
		end
	end)

	-- ── Like goals ───────────────────────────────────────────────────────────────────────────
	local goalsCard = Ui.new("Frame", { Name = "LikeGoals", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.text({ Text = "👍 Like goals", LayoutOrder = 1, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 26), Parent = goalsCard })
	Ui.text({ Text = "When the game reaches each goal, everyone gets a free gift!", LayoutOrder = 2, Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 20), Parent = goalsCard })
	-- The bar to the next goal.
	local barBox = Ui.new("Frame", { Name = "Bar", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Color3.fromHex("#dfe8f5"), Parent = goalsCard }, {
		Ui.corner(15),
		Ui.stroke(2, Ui.LINE),
	})
	barBox.ClipsDescendants = true
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = barBox }, {
		Ui.corner(15),
		Ui.gradient("#8bea5a", "#3fae2a"),
	})
	local barText = Ui.text({ Name = "Count", Text = "", TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 2, Stroke = 2, StrokeColor = Ui.LINE, Parent = barBox })
	local rows = Ui.new("Frame", { Name = "Goals", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = goalsCard }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local loading = Ui.text({ Text = "Loading…", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 30), Parent = rows })

	local draw: (info: any) -> ()
	draw = function(info: any)
		for _, c in rows:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local likes = info.likes or 0
		local goals = info.goals or {}
		-- The bar fills from the last goal reached to the next one.
		local from, to = 0, nil
		for _, g in goals do
			if likes >= g.likes then
				from = g.likes
			elseif not to then
				to = g.likes
			end
		end
		if to then
			fill.Size = UDim2.fromScale(math.clamp((likes - from) / math.max(1, to - from), 0.04, 1), 1)
			Ui.setText(barText, `{Ui.commas(likes)} / {Ui.commas(to)} likes`)
		else
			fill.Size = UDim2.fromScale(1, 1)
			Ui.setText(barText, if #goals > 0 then `{Ui.commas(likes)} likes · every goal reached!` else `{Ui.commas(likes)} likes`)
		end
		if #goals == 0 then
			Ui.text({ Text = "New goals are coming soon.", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 30), Parent = rows })
		end
		for i, g in goals do
			local r = Ui.new("Frame", { Name = `Goal{g.likes}`, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = if g.reached and not g.claimed then Color3.fromHex("#fff8e1") else Color3.fromHex("#f3f7fc"), Parent = rows }, {
				Ui.corner(10),
				Ui.stroke(2, if g.reached and not g.claimed then Color3.fromHex("#ffb300") else Ui.EDGE),
			})
			Ui.text({ Text = `👍 {Ui.commas(g.likes)}`, TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -150, 0, 22), Parent = r })
			Ui.text({ Text = g.text or "", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -150, 0, 18), Parent = r })
			if g.claimed then
				Ui.text({ Text = "✔ Collected", TextSize = 15, TextColor3 = GREEN, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(128, 24), Parent = r })
			elseif g.reached then
				local claiming = false
				Ui.buy({ Name = "Collect", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(128, 36), Parent = r }, "🎁 Collect", "green", function()
					if claiming then
						return
					end
					claiming = true
					local ok, got = Remote.social("likeGift", g.likes, true)
					claiming = false
					if not overlay.Parent then
						return
					end
					if ok then
						g.claimed = true
						draw(info)
					else
						ctx.toast(WHY[got] or "That didn't work. Try again.")
					end
				end, 16)
			else
				Ui.text({ Text = "🔒", TextSize = 20, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(40, 24), Parent = r })
			end
		end
	end

	-- What each goal gives, in words (the server sends the amounts).
	local NAMES = { coins = "coins", bucks = "gems", parts = "parts", fuel = "fuel", crates = "Gold Crate" }
	local ORDER = { "coins", "bucks", "parts", "fuel", "crates" }
	local function describe(r: any): string
		local bits = {}
		for _, k in ORDER do
			local v = type(r) == "table" and r[k]
			if type(v) == "number" then
				table.insert(bits, `{Ui.commas(v)} {NAMES[k]}{if k == "crates" and v > 1 then "s" else ""}`)
			end
		end
		if #bits <= 1 then
			return bits[1] or ""
		end
		return table.concat(bits, ", ", 1, #bits - 1) .. " and " .. bits[#bits]
	end

	task.spawn(function()
		local ok, info = Remote.social("codes", nil, true)
		if not overlay.Parent then
			return
		end
		loading:Destroy()
		if not ok or type(info) ~= "table" then
			Ui.text({ Text = "Couldn't load the goals right now. Try again in a moment.", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, TextWrapped = true, Size = UDim2.new(1, 0, 0, 40), Parent = rows })
			return
		end
		for _, g in info.goals or {} do
			g.text = describe(g.reward)
		end
		draw(info)
	end)
	return overlay
end

-- The 🎟 button in the top-right row, with a badge while like gifts wait to be collected.
function Codes.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot = Ui.new("Frame", { Name = "Codes", Size = UDim2.fromOffset(40, 43), BackgroundTransparency = 1, LayoutOrder = Codes.hudOrder, Parent = row })
	local _, face = Ui.button({ Name = "CodesButton", Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(35, 35), Parent = slot }, "white", function()
		ctx.open("codes")
	end, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	Ui.text({ Text = "🎟", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = face })
	local badge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -6), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Color3.fromHex("#e53935"), Visible = false, ZIndex = 3, Parent = face }, { Ui.corner(10), Ui.stroke(2, Ui.WHITE) })
	local badgeText = Ui.text({ Text = "", TextSize = 12, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = badge })
	local me = Players.LocalPlayer
	return function(s: any)
		-- Once the tutorial is done (codes are often a new player's first stop).
		slot.Visible = (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		local n = me:GetAttribute("LikeGifts")
		n = if type(n) == "number" and slot.Visible then n else 0
		badge.Visible = n > 0
		Ui.setText(badgeText, tostring(n))
	end
end

return Codes

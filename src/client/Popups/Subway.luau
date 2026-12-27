--!strict
-- Velora Metro: a subway entrance in every one of Velora City's parks (shared/Metro.stations,
-- drawn by shared/StreetKit.subway). Walk up its steps and press E (or tap the prompt) to ride: a
-- card lists every station, by name and part of town, with "You are here" on this one. Pick one
-- and the screen goes dark to the rumble of the train; you come up on the path in front of that
-- station, on foot (the server's "subway" op moves you). Free, as often as you like. Once Station 13
-- has opened (shared/LineZero.OPENING) it's on the card too, and the same card rides you back out of it
-- (client/StationThirteen moves you: its rooms are drawn on your screen alone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Subway = {}
Subway.pick = nil :: ((here: number) -> ())?

local ROW_H = 76
local PARTS: { [string]: string } = { old = "Old Town", market = "Market Street", downtown = "Downtown", mixed = "Velora City" }

function Subway.start(ctx: any)
	local me = Players.LocalPlayer
	local ok, Metro = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Metro")) :: any
	end)
	if not ok or not Metro or not Metro.stations then
		return
	end
	local list = Metro.stations()
	local open: Instance? = nil
	local busy = false

	-- Dark, the train's rumble, then light again wherever you came up.
	local function fade(closing: boolean)
		local gui = me:WaitForChild("PlayerGui"):FindFirstChild("SubwayFade") :: ScreenGui?
		if not gui then
			local g = Ui.new("ScreenGui", { Name = "SubwayFade", IgnoreGuiInset = true, DisplayOrder = 60, ResetOnSpawn = false, Parent = me:WaitForChild("PlayerGui") })
			Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#05080c"), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = g })
			gui = g :: ScreenGui
		end
		local fill = (gui :: ScreenGui):FindFirstChild("Fill") :: Frame
		local tween = TweenService:Create(fill, TweenInfo.new(if closing then 0.45 else 0.6, Enum.EasingStyle.Sine, if closing then Enum.EasingDirection.In else Enum.EasingDirection.Out), { BackgroundTransparency = if closing then 0 else 1 })
		tween:Play()
		tween.Completed:Wait()
		if not closing then
			(gui :: ScreenGui):Destroy()
		end
	end

	local function ride(k: number)
		if busy then
			return
		end
		busy = true
		if open then
			open:Destroy()
			open = nil
		end
		local st = list[k]
		local done, err = pcall(function()
			pcall(Sfx.jet)
			fade(true)
			local went, why = Remote.social("subway", k)
			task.wait(0.5)
			fade(false)
			if went then
				ctx.toast(`🚇 {st.name}`)
			else
				ctx.toast(if why == "too soon" then "🚇 The next train's on its way" else "🚇 Step into a station to ride")
			end
		end)
		if not done then
			warn(`[Cartopia] subway: {err}`)
			pcall(fade, false)
		end
		busy = false
	end

	local function thirteen(): any
		return require(script.Parent.Parent:WaitForChild("StationThirteen") :: any) :: any
	end

	-- here: which station they're at, 0 for Station 13.
	local function pick(here: number)
		if open and open.Parent then
			return
		end
		local overlay: Instance
		local function close()
			if overlay and overlay.Parent then
				overlay:Destroy()
			end
			open = nil
		end
		local o, _sheet, body = Ui.panel(ctx.gui, "🚇 Velora Metro", { width = 520, height = 620, onClose = close })
		overlay = o
		overlay.Name = "SubwayPicker"
		open = overlay
		pcall(Sfx.menuOpen)
		local scroll = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = scroll })
		Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		Ui.text({ Name = "Ask", Text = "Ride to any station, free", TextSize = 24, TextColor3 = Color3.fromHex("#1f5e3b"), LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 30), Parent = scroll })
		local rows = table.clone(list)
		if here == 0 or thirteen().isOpen() then
			rows[0] = { name = "Ashgate", district = "zero" }
		end
		for k, st in rows do
			local zero = k == 0
			local r = Ui.new("Frame", { Name = st.name, LayoutOrder = if k == here then 1 else k + 2, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = if zero then Color3.fromHex("#fff3c9") else Ui.WHITE, Parent = scroll }, {
				Ui.corner(16),
				Ui.stroke(3, Color3.fromHex(if zero then "#e0b13c" elseif k == here then "#81c784" else "#a5d6a7")),
			})
			local pic = Ui.new("Frame", { Position = UDim2.fromOffset(12, (ROW_H - 52) / 2), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Color3.fromHex("#1f5e3b"), Parent = r }, { Ui.round() })
			Ui.text({ Text = if zero then "13" else "🚇", TextSize = if zero then 26 else 28, TextColor3 = Ui.WHITE, Size = UDim2.fromScale(1, 1), Parent = pic })
			Ui.text({ Text = st.name, TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(76, 10), Size = UDim2.new(1, -200, 0, 28), Parent = r })
			Ui.text({ Text = if k == here then "You are here" elseif zero then "End of Line Zero" else PARTS[st.district] or "Velora City", Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 40), Size = UDim2.new(1, -200, 0, 22), Parent = r })
			if k ~= here then
				Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(108, 48), Parent = r }, "Ride", "green", function()
					if zero or here == 0 then
						close()
						thirteen().ride(if zero then nil else st)
					else
						task.spawn(ride, k)
					end
				end, 22)
			end
		end
	end

	Subway.pick = pick

	-- A prompt at each station's way in.
	local folder = Instance.new("Folder")
	folder.Name = "SubwayStations"
	folder.Parent = workspace
	for k, st in list do
		local p = Instance.new("Part")
		p.Name = st.name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(2, 2, 2)
		p.CFrame = CFrame.new(st.x, st.y + 2.5, st.z)
		p.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Ride the subway"
		prompt.ObjectText = st.name
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = p
		prompt.Triggered:Connect(function()
			if not busy then
				pick(k)
			end
		end)
	end
end

return Subway

--!strict
-- Wave, cheer, or sit down on the floor: tap yourself when you're on foot (or press X) and three little buttons
-- come up over your head. Sat down, you stay so till you walk off or tap it again. The move itself is
-- shared/AvatarEmote, drawn by client/AvatarMotion on everyone's screen; server/Emotes passes it on.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
local Picking = require(script.Parent:WaitForChild("Picking")) :: any
local RaceLock = require(script.Parent:WaitForChild("RaceLock")) :: any
local Ui = require(script.Parent:WaitForChild("Ui"))

local Emotes = {}

Emotes.ON = true -- the off switch
Emotes.used = false -- whether they've found it (Popups/Tips)

local ICONS = { { "wave", "👋" }, { "cheer", "🙌" }, { "sit", "🧘" } }
local BUTTON, GAP, PAD, DROP = 46, 8, 7, 3 -- pixels
local STAYS = 6 -- seconds the buttons stay up
local TAP, MOVED = 0.35, 14 -- a tap: seconds, and pixels

local event: RemoteEvent? = nil
local bubble: BillboardGui? = nil
local till = 0
local count = 0

local function body(): (Model?, BasePart?, Humanoid?)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid then
		return character, root, humanoid
	end
	return nil, nil, nil
end

-- Whether they're stood about on foot, with nothing else going on.
local function may(): boolean
	local me = Players.LocalPlayer
	local _, root, humanoid = body()
	if not Emotes.ON or not root or not humanoid or root.Anchored or humanoid.Sit or humanoid.PlatformStand or humanoid.Health <= 0 or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return false
	end
	if me:GetAttribute("Driving") == true or me:GetAttribute("FullScreenUi") == true or me:GetAttribute("FishingNow") == true or me:GetAttribute("Ski") ~= nil then
		return false
	end
	return TownCamera.isWalking() and not TownCamera.isPaused() and not Picking.active() and not RaceLock.active()
end

local function moving(): boolean
	local _, root, humanoid = body()
	if not root or not humanoid then
		return true
	end
	local v = root.AssemblyLinearVelocity
	return humanoid.MoveDirection.Magnitude > 0.1 or humanoid.Jump or v.X * v.X + v.Z * v.Z > 4
end

-- What they're at ("" for nothing), by their own screen.
local function now(): string
	return string.match((Players.LocalPlayer:GetAttribute("Emote") or "") :: string, "^%a*") or ""
end

local function tell(what: string)
	count = (count + 1) % 1000
	-- (At once on your own screen; the same words come back from the server, which changes nothing.)
	Players.LocalPlayer:SetAttribute("Emote", if what == "" then "" else `{what}#{count}`)
	if event then
		event:FireServer(what, count)
	end
end

local function hide()
	if bubble then
		bubble:Destroy()
		bubble = nil
	end
end

function Emotes.play(what: string)
	hide()
	if what == "sit" and now() == "sit" then
		tell("")
	elseif may() and not moving() then
		tell(what)
	end
end

-- The three buttons, in a bubble `parent` holds.
function Emotes.draw(parent: Instance): Vector2
	local w = PAD * 2 + BUTTON * #ICONS + GAP * (#ICONS - 1)
	local h = PAD * 2 + BUTTON
	local _, face = Ui.shadowed({ Name = "Emotes", Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(2, 2), Parent = parent }, { radius = h / 2, stroke = 3, drop = DROP, dark = 0.3, colors = "navy" })
	for i, it in ICONS do
		local b = Ui.new("TextButton", {
			Name = it[1], Text = "", AutoButtonColor = false, BackgroundColor3 = Ui.WHITE,
			Position = UDim2.fromOffset(PAD + (i - 1) * (BUTTON + GAP), PAD), Size = UDim2.fromOffset(BUTTON, BUTTON), Parent = face,
		}, { Ui.round(), Ui.gradient("#ffffff", "#cfe3ff") })
		Ui.text({ Text = it[2], TextSize = 27, Size = UDim2.fromScale(1, 1), Parent = b })
		b.Activated:Connect(function()
			Emotes.play(it[1])
		end)
	end
	return Vector2.new(w + 4, h + 4 + DROP)
end

local function show()
	hide()
	local character = body()
	local head = character and character:FindFirstChild("Head")
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not head or not head:IsA("BasePart") or not pg then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EmoteBubble"
	gui.Adornee = head
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y * 0.5 + 0.6, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	local size = Emotes.draw(gui)
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.Parent = pg
	bubble = gui
	till = os.clock() + STAYS
end

local function toggle()
	Emotes.used = Emotes.used or may()
	if bubble then
		hide()
	elseif may() and not moving() then
		show()
	end
end

-- Whether a tap at `at` (on screen) is on their own avatar.
local function onMe(at: Vector2): boolean
	local cam = workspace.CurrentCamera
	local character, root = body()
	local head = character and character:FindFirstChild("Head")
	if not cam or not root or not head or not head:IsA("BasePart") or (cam.CFrame.Position - head.Position).Magnitude < 3 then
		return false
	end
	local top, seen = cam:WorldToScreenPoint(head.Position + Vector3.new(0, head.Size.Y * 0.6, 0))
	local foot = cam:WorldToScreenPoint(root.Position - Vector3.new(0, (head.Position.Y - root.Position.Y) * 1.6, 0))
	local tall = foot.Y - top.Y
	local middle = (top.X + foot.X) / 2
	return seen and tall > 0 and at.Y > top.Y - 8 and at.Y < foot.Y + 8 and math.abs(at.X - middle) < math.max(22, tall * 0.3)
end
Emotes._onMe = onMe

function Emotes.start()
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("Cartopia", 60)
		event = folder and folder:WaitForChild("Emote", 60) :: any
	end)
	local began: { [InputObject]: { at: Vector2, t: number } } = setmetatable({}, { __mode = "k" }) :: any
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.X and not processed and not UserInputService:GetFocusedTextBox() then
			toggle()
		elseif (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not processed then
			began[input] = { at = Vector2.new(input.Position.X, input.Position.Y), t = os.clock() }
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local b = began[input]
		began[input] = nil
		if not b or os.clock() - b.t > TAP then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if (at - b.at).Magnitude > MOVED then
			return
		end
		if onMe(at) then
			toggle()
		else
			hide()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if bubble and (os.clock() > till or moving() or not may()) then
			hide()
		end
		-- (Up and off: everyone's told they're not sitting any more.)
		if now() == "sit" and (moving() or not may()) then
			tell("")
		end
	end)
end

return Emotes

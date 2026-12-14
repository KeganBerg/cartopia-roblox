--!strict
-- Building windows after dark. Town windows are polished glass by day (shared/Models/Grand.glaze,
-- tagged "Window"); at night about half of them glow warm, as if someone's home, and the rest stay
-- dark glass. Which ones light is fixed by where the window is, so the same rooms are lit every
-- night. Only changes colour and material, so it costs no extra parts.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)

local WindowLights = {}

local WARM = { Color3.fromHex("#ffd98a"), Color3.fromHex("#ffe7b3"), Color3.fromHex("#ffc970") }
-- The share of windows lit at night.
local LIT = 0.5

-- Each window's day look, while it's lit.
local day: { [BasePart]: { color: Color3, material: Enum.Material, reflect: number } } = {}
setmetatable(day :: any, { __mode = "k" })
local night = false

-- A steady 0-1 number from where the window is.
local function hash(p: BasePart): number
	local v = p.Position
	local x = math.sin(math.floor(v.X * 3.1) * 12.9898 + math.floor(v.Y * 2.3) * 78.233 + math.floor(v.Z * 3.7) * 37.719) * 43758.5453
	return x - math.floor(x)
end

local function set(p: Instance)
	-- The nightclub's windows are its LED panes (client/ClubLife).
	if not p:IsA("BasePart") or p:GetAttribute("ClubLit") ~= nil then
		return
	end
	local h = hash(p)
	if night and h < LIT then
		if not day[p] then
			day[p] = { color = p.Color, material = p.Material, reflect = p.Reflectance }
		end
		p.Color = WARM[math.floor(h / LIT * #WARM) % #WARM + 1]
		p.Material = Enum.Material.Neon
		p.Reflectance = 0
	else
		local d = day[p]
		if d then
			p.Color, p.Material, p.Reflectance = d.color, d.material, d.reflect
			day[p] = nil
		end
	end
end

function WindowLights.start()
	CollectionService:GetInstanceAddedSignal("Window"):Connect(set)
	task.spawn(function()
		while true do
			local now = clock.nightAmount(clock.dayPhase(ClockShift.now())) > 0.5
			if now ~= night then
				night = now
				for i, p in CollectionService:GetTagged("Window") do
					set(p)
					if i % 400 == 0 then
						task.wait()
					end
				end
			end
			task.wait(2)
		end
	end)
end

return WindowLights

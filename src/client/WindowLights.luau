--!strict
-- Building windows after dark. Town windows are polished glass by day (shared/Models/Grand.glaze,
-- tagged "Window"); at night about half of them glow warm, as if someone's home, and the rest stay
-- dark glass. Which ones light is fixed by where the window is, so the same rooms are lit every
-- night. Only changes colour and material, so it costs no extra parts.
--
-- Curtain glass (the office towers', hospital's, condos' and landmarks' glass walls, tagged
-- "Curtain" by shared/Models/Builder) wears the web's window picture. After dark the part turns
-- Neon and its picture swaps for the night one (Catalog.TEXTURES curtainNight: the same panes
-- with the web's lit ones, curtainGlowTex, cut out), so about half the offices glow through. The
-- Vanguard Tower's penthouse ("Club") is client/ClubLife's: it glows the nightclub's colour on the
-- club's beat, and Rave Mode's.
--
-- Nothing switches on all at once: through the dusk each window, office and street lamp comes on at
-- its own moment (client/FadeIn.lit), the lamps first, so a street lights up one by one as the
-- evening darkens, and goes off the same way in the morning.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local StreetLamps = require(Shared:WaitForChild("StreetLamps"))
local ClockShift = require(script.Parent.ClockShift)
local FadeIn = require(script.Parent.FadeIn)
local NeonTown = require(Shared:WaitForChild("NeonTown")) :: any

local WindowLights = {}

-- (Amber, a good way under white: paler ones burnt out to blank sheets, Studio 2027-01-02.)
local WARM = { Color3.fromHex("#c98d42"), Color3.fromHex("#c4985a"), Color3.fromHex("#c28034") }
-- The share of windows lit at night.
local LIT = 0.5
-- More of them in the Neon town theme: a small shop could draw none and sit dark.
local NEON_LIT = 0.8
-- Lit offices behind curtain glass: the web's warm and cool whites (curtainGlowTex), a little
-- dimmer than a home's window so a whole tower's face doesn't flare.
local OFFICE = { Color3.fromHex("#c89a55"), Color3.fromHex("#86a0b8") }

local textures = (Catalog.TEXTURES or {}) :: { [string]: { image: number, name: string } }
local NIGHT = textures.curtainNight

-- Each window's day look, while it's lit. (Not weak-keyed: a part's Lua handle can be collected
-- and made again while the part lives on, which emptied a weak table, so lit windows never got
-- their day look back and glowed in the sun. Gone parts are cleared each morning instead.)
local day: { [BasePart]: { color: Color3, material: Enum.Material, reflect: number } } = {}
-- How dark it is now (clock.nightAmount in FadeIn.level steps).
local night = 0
-- Street lamps come on early in the dusk, and within a short spell of each other.
local LAMPS_FROM, LAMPS_TO = 0.08, 0.3

-- A steady 0-1 number from where the window is.
local function hash(p: BasePart): number
	local v = p.Position
	local x = math.sin(math.floor(v.X * 3.1) * 12.9898 + math.floor(v.Y * 2.3) * 78.233 + math.floor(v.Z * 3.7) * 37.719) * 43758.5453
	return x - math.floor(x)
end

-- A big pane at a small window's brightness flares into a blank white sheet from the street's end or
-- from above (a condo's whole front did, Studio 2027-01-01): the bigger it is, the softer it glows.
local function soften(c: Color3, p: BasePart, most: number): Color3
	local s = p.Size
	local area = s.X * s.Y * s.Z / math.max(0.01, math.min(s.X, s.Y, s.Z))
	return c:Lerp(Color3.new(), most * math.clamp((area - 8) / 60, 0, 1))
end

-- (A pane with no room behind it glows low, as if its curtains were drawn: beside the rooms it read as
-- a blank bright sheet, Studio 2027-01-02. Arched and round panes never get one, nor do windows joined
-- in one mesh; client/WindowRooms marks the others it can't do, NoRoom.)
local function dim(c: Color3, p: BasePart): Color3
	local low = if p:IsA("MeshPart") then 0.46 elseif not (p:IsA("Part") and p.Shape == Enum.PartType.Block) then 0.34 elseif p:GetAttribute("NoRoom") then 0.34 else 0
	return c:Lerp(Color3.new(), low)
end

-- A window of a building in the Neon town theme (shared/NeonTown) lights in its neon colours; nil
-- for any other building's.
local function neonGlow(p: BasePart, h: number): Color3?
	local model = p:FindFirstAncestorOfClass("Model")
	local pair = model and model:GetAttribute("Neon")
	if type(pair) ~= "string" then
		return nil
	end
	-- (Under the trim's brightness, more so the bigger the pane: a whole shop front of it would flare.)
	local s = p.Size
	local area = s.X * s.Y * s.Z / math.max(0.01, math.min(s.X, s.Y, s.Z))
	return Color3.fromHex(NeonTown.window(pair, h)):Lerp(Color3.new(), math.min(0.5, 0.15 + area / 250))
end

local function set(p: Instance)
	-- The nightclub's windows are its LED panes (client/ClubLife).
	if not p:IsA("BasePart") or p:GetAttribute("ClubLit") ~= nil then
		return
	end
	local h = hash(p)
	-- (Its moment in the dusk: from a second number, so the colour doesn't follow the order.)
	local order = (h * 7.31) % 1
	local neon = neonGlow(p, h / NEON_LIT)
	if h < (if neon then NEON_LIT else LIT) and FadeIn.lit(order, night) then
		if not day[p] then
			day[p] = { color = p.Color, material = p.Material, reflect = p.Reflectance }
		end
		p.Color = neon or dim(soften(WARM[math.floor(h / LIT * #WARM) % #WARM + 1], p, 0.45), p)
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

-- Marks whether a pane can have a room behind it (client/WindowRooms), and lights it again to suit.
function WindowLights.noRoom(p: BasePart, none: boolean)
	if (p:GetAttribute("NoRoom") == true) ~= none then
		p:SetAttribute("NoRoom", if none then true else nil)
		if day[p] and p:HasTag("Window") then
			set(p)
		end
	end
end

-- Curtain glass: its picture by day or by night (client/ClubLife's penthouse too).
function WindowLights.pictures(p: BasePart, lit: boolean)
	if not NIGHT or NIGHT.image == 0 then
		return
	end
	for _, t in p:GetChildren() do
		if t:IsA("Texture") and t.Name == "Curtain" then
			local id = if lit then NIGHT.image else t:GetAttribute("Picture")
			if lit and t:GetAttribute("DayImage") == nil then
				t:SetAttribute("DayImage", t:GetAttribute("Pattern"))
			end
			if type(id) == "number" then
				Pictures.set(t, "Texture", id)
				t:SetAttribute("Pattern", if lit then NIGHT.name else t:GetAttribute("DayImage") or t:GetAttribute("Pattern"))
			end
		end
	end
end

local pictures = WindowLights.pictures

local function setCurtain(p: Instance)
	if not p:IsA("BasePart") or not NIGHT or NIGHT.image == 0 or p:GetAttribute("Club") ~= nil or p:GetAttribute("ClubLit") ~= nil then
		return
	end
	if FadeIn.lit((hash(p) * 3.7) % 1, night) then
		if not day[p] then
			day[p] = { color = p.Color, material = p.Material, reflect = p.Reflectance }
			p.Color = neonGlow(p, hash(p)) or soften(OFFICE[if hash(p) < 0.55 then 1 else 2], p, 0.34)
			p.Material = Enum.Material.Neon
			p.Reflectance = 0
			pictures(p, true)
		end
	else
		local d = day[p]
		-- (Rave Mode puts its lights back first: client/Rave keeps what they were as RaveColor.)
		if d and p:GetAttribute("RaveColor") == nil then
			p.Color, p.Material, p.Reflectance = d.color, d.material, d.reflect
			day[p] = nil
			pictures(p, false)
		end
	end
end

-- A shop sign's neon tube coming on with the dusk, while you're there (client/SignLife has it stutter).
WindowLights.tube = nil :: ((p: BasePart) -> ())?
-- Is this one lit now?
function WindowLights.lit(p: BasePart): boolean
	return day[p] ~= nil
end

-- Has the dusk reached this sign or lamp (its Order)?
function WindowLights.nightFor(p: BasePart): boolean
	return FadeIn.lit((p:GetAttribute("Order") :: any) or hash(p), night, LAMPS_FROM, LAMPS_TO)
end

-- A street lamp's glass (tagged "Lantern" by client/Farmland, its colour lit in attribute Night):
-- glowing at night, plain glass by day.
-- (Warm yellow glows lemon green in Studio, 2027-01-02: a lit lamp takes a deeper amber of it. The
-- other colours stay as picked.)
local function burning(c: Color3): Color3
	local h, s, v = c:ToHSV()
	return if h > 0.085 and h < 0.17 and s > 0.35 then Color3.fromHSV(0.083, math.max(s, 0.78), math.min(v, 0.86)) else c
end
WindowLights.burning = burning

-- (A shop sign's pieces share its Order: the whole name comes on together. passing: the dusk just
-- reached it, it wasn't built lit.)
local function setLantern(p: Instance, passing: boolean?)
	if not p:IsA("BasePart") then
		return
	end
	local hex = p:GetAttribute("Night")
	if typeof(hex) == "string" and FadeIn.lit((p:GetAttribute("Order") :: any) or hash(p), night, LAMPS_FROM, LAMPS_TO) then
		local fresh = not day[p]
		if fresh then
			day[p] = { color = p.Color, material = p.Material, reflect = p.Reflectance }
		end
		p.Color = burning(Color3.fromHex(hex))
		p.Material = Enum.Material.Neon
		if fresh and passing and WindowLights.tube and p:GetAttribute("Tube") then
			WindowLights.tube(p)
		end
	else
		local d = day[p]
		if d then
			p.Color, p.Material, p.Reflectance = d.color, d.material, d.reflect
			day[p] = nil
		end
	end
end

local function all()
	for i, p in CollectionService:GetTagged("Window") do
		set(p)
		if i % 400 == 0 then
			task.wait()
		end
	end
	for i, p in CollectionService:GetTagged("Curtain") do
		setCurtain(p)
		if i % 400 == 0 then
			task.wait()
		end
	end
	for i, p in CollectionService:GetTagged("Lantern") do
		setLantern(p, true)
		if i % 400 == 0 then
			task.wait()
		end
	end
end

function WindowLights.start()
	CollectionService:GetInstanceAddedSignal("Window"):Connect(set)
	CollectionService:GetInstanceAddedSignal("Curtain"):Connect(setCurtain)
	-- (A town's lamps change colour while they stand, from the Menu: shared/StreetLamps.)
	local function addLantern(p: Instance)
		setLantern(p)
		if p.Parent and p.Parent.Name == "StreetLamp" then
			p:GetAttributeChangedSignal("Night"):Connect(function()
				local hex = p:GetAttribute("Night")
				local d = day[p :: BasePart]
				if d and typeof(hex) == "string" then
					d.color = StreetLamps.dayGlass(hex)
				end
				setLantern(p)
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("Lantern"):Connect(addLantern)
	for _, p in CollectionService:GetTagged("Lantern") do
		addLantern(p)
	end
	task.spawn(function()
		-- (After a rave that ended at night's end, lit offices go back once Rave Mode has put its
		-- lights back: see setCurtain.)
		local settling = false
		while true do
			local now = FadeIn.level(clock.nightAmount(clock.dayPhase(ClockShift.now())))
			if now ~= night or settling then
				night = now
				all()
				settling = false
				if night <= 0 then
					for p in day do
						if p.Parent == nil then
							day[p] = nil
						end
					end
					for p in day do
						if p:GetAttribute("RaveColor") ~= nil then
							settling = true
							break
						end
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

return WindowLights

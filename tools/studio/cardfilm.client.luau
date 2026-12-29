--!nocheck
-- The prize films' Studio check, on the player's screen (built by cardfilmbuild.py). Set on the player:
--   CfShow  "id"        : puts that secret's card up with its film ("" takes it down as CLAIM would)
--   CfHold  seconds     : holds the film at that moment (nil lets it run)
--   CfLook  "id lamps=0.3 moon=2 brightness=1.5" : changes a film's light for the next CfShow
--   CfGo    "id id ..." : plays each film once through and prints how evenly its frames come
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CardFilm = require(Client.CardFilm)
local CardFilms = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").CardFilms)

-- (The film now on, to know when its still picture goes.)
local on: any = nil
local load = CardFilm.load
CardFilm.load = function(...)
	on = load(...)
	return on
end

local up = {}
local function down()
	for _, d in up do
		d:Destroy()
	end
	table.clear(up)
end
local function show(id)
	down()
	local root = player.PlayerGui:FindFirstChild("Root", true)
	local conn = root.ChildAdded:Connect(function(d)
		table.insert(up, d)
	end)
	require(Client.Popups.SecretPrize).show({ gui = root, open = function() end, toast = function() end }, id, false, 12, function() end)
	conn:Disconnect()
end
local function folder()
	return workspace:FindFirstChild("PrizeFilm")
end

player:GetAttributeChangedSignal("CfHold"):Connect(function()
	CardFilm.hold = player:GetAttribute("CfHold")
end)
player:GetAttributeChangedSignal("CfLook"):Connect(function()
	local text = player:GetAttribute("CfLook") or ""
	local f = CardFilms.get(string.match(text, "^%S+") or "")
	for k, v in string.gmatch(text, "(%a+)=([%d%.%-]+)") do
		if f then
			f.look[k] = tonumber(v)
		end
	end
end)
player:GetAttributeChangedSignal("CfShow"):Connect(function()
	local id = player:GetAttribute("CfShow")
	if id and id ~= "" then
		show(id)
	else
		down()
	end
end)
-- (Studio holds a window that isn't in front to about 15 frames a second, and slows down by itself
-- after a while: so each film's numbers come with whether it was in front, and with the plain
-- game's just before and just after.)
local front = true
local Input = game:GetService("UserInputService")
Input.WindowFocused:Connect(function()
	front = true
end)
Input.WindowFocusReleased:Connect(function()
	front = false
end)
local function plain(): number
	local n, sum = 0, 0
	while sum < 2 do
		sum += RunService.RenderStepped:Wait()
		n += 1
	end
	return n / sum
end
-- What Roblox holds of each kind, in MB, and what it's still fetching: what grew at a hitch is what
-- it had stopped for.
local Stats = game:GetService("Stats")
local KINDS = { tex = "GraphicsTexture", mesh = "GraphicsMeshParts", solid = "GraphicsSolidModels", part = "GraphicsParts", smoke = "GraphicsParticles", hash = "GraphicsSpatialHash", inst = "Instances", lua = "LuaHeap" }
local function held(): { [string]: number }
	local out = { asks = game:GetService("ContentProvider").RequestQueueSize }
	for name, tag in KINDS do
		-- (A kind this Roblox doesn't have mustn't stop the check.)
		local ok, mb = pcall(function()
			return Stats:GetMemoryUsageMbForTag((Enum.DeveloperMemoryTag :: any)[tag])
		end)
		out[name] = if ok then mb else 0
	end
	return out
end
local function grew(a: { [string]: number }, b: { [string]: number }): string
	local out = {}
	for name, n in b do
		if math.abs(n - a[name]) >= 0.05 then
			table.insert(out, string.format("%s%+.1f", name, n - a[name]))
		end
	end
	table.sort(out)
	return if #out > 0 then "(" .. table.concat(out, ",") .. ")" else ""
end
player:GetAttributeChangedSignal("CfGo"):Connect(function()
	-- (The game by itself for as long as a film: what stalls without one isn't a film's.)
	do
		local sum, list = 0, {}
		while sum < 24 do
			local dt = RunService.RenderStepped:Wait()
			sum += dt
			if dt > 0.045 then
				table.insert(list, string.format("%.1fs:%.0f", sum, dt * 1000))
			end
		end
		print("CARDFILM no film for 24 s  hitches " .. table.concat(list, " "))
	end
	for id in string.gmatch(player:GetAttribute("CfGo") or "", "%S+") do
		local before = plain()
		local inFront = front
		local t0, worst = os.clock(), 0
		show(id)
		while not folder() and os.clock() - t0 < 30 do
			worst = math.max(worst, RunService.RenderStepped:Wait())
		end
		local built = os.clock() - t0
		local rolled = os.clock()
		local under = 0 -- the worst frame behind the still picture, where a stall doesn't show
		while on and not on.rolling() and os.clock() - rolled < 10 do
			under = math.max(under, RunService.RenderStepped:Wait())
		end
		rolled = os.clock() - rolled
		local parts = 0
		for _, d in folder() and folder():GetDescendants() or {} do
			parts += if d:IsA("BasePart") then 1 else 0
		end
		local dts, sum, late = {}, 0, 0
		-- (When its lamps swell up, to hold against the hitches.)
		local lamp = folder() and folder():FindFirstChildWhichIsA("Light", true) :: Light?
		local up0, up1 = nil :: number?, nil :: number?
		local bright = lamp and lamp.Brightness or 0
		local hitches = {} -- when in the film, and how long
		local was = held()
		local begun = was
		while sum < 12 do
			local dt = RunService.RenderStepped:Wait()
			local now = held()
			table.insert(dts, dt)
			sum += dt
			if lamp and lamp.Brightness ~= bright then
				bright = lamp.Brightness
				up0, up1 = up0 or sum, sum
			end
			inFront = inFront and front
			late += if dt > 0.0205 then 1 else 0
			if dt > 0.045 then
				table.insert(hitches, string.format("%.1fs:%.0f%s", sum, dt * 1000, grew(was, now)))
			end
			was = now
		end
		local all = grew(begun, was)
		table.sort(dts)
		down()
		task.wait(1)
		local after = plain()
		print(string.format("CARDFILM %-10s ready in %.1f s (worst frame %.0f ms)  rolls after %.1f s more (worst %.0f ms)  %d parts  fps %.1f  p99 %.1f ms  worst %.1f ms  late %d of %d  no film %.1f before, %.1f after  %s", id, built, worst * 1000, rolled, under * 1000, parts, #dts / sum, dts[math.floor(#dts * 0.99)] * 1000, dts[#dts] * 1000, late, #dts, before, after, (if inFront then "in front" else "NOT IN FRONT") .. (if up0 then string.format("  lamps %.1f to %.1f s", up0, up1 :: number) else "  lamps steady") .. "  loaded " .. all .. "  hitches " .. table.concat(hitches, " ")))
	end
	print("CARDFILM done")
end)
print("CARDFILM ready")

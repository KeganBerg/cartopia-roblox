--!nocheck
-- The exhaust's fire (client/Exhaust) run in the real client code.
--
--   lune run tools/emulate/exhaust.luau build/place.rbxl                 every car, stock and with each exhaust mod:
--       its flames hang on the body at the car's own pipes (Catalog.EXHAUSTS), wherever the car stands, however
--       it leans, at the size it's driven; electric cars have none; nothing is left burning
--   lune run tools/emulate/exhaust.luau build/place.rbxl film out.json car[:mod] [car...]     what a drive of each
--       lights, frame by frame at 60 a second, to draw them from

local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance

local emitted = {}
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function(e, n)
	table.insert(emitted, { e, n })
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)
for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
Builder.previewMeshes = true
local Catalog = emu.require(RS.Shared.Models.Catalog)
local Mods = emu.require(RS.Shared.Models.Mods)
local pics = emu.require(RS.Shared.AuraTextures)
for _, k in { "backfire", "backflare", "spark" } do
	pics[k] = if pics[k] and pics[k].id ~= 0 then pics[k] else { id = 1 }
end
-- (Time stands still unless a check moves it.)
local now = 1000
workspace = game:GetService("Workspace")
workspace:SetAttribute("EmuNow", now)
Client.Exhaust.Source = 'local os = { clock = function() return workspace:GetAttribute("EmuNow") end }\n' .. Client.Exhaust.Source
local sounds = {}
emu.require(Client.Sounds.Sfx).play = function(name, o)
	table.insert(sounds, { name = name, volume = o.volume, speed = o.speed, at = o.at })
end
local Motion = emu.require(Client.Motion)
local Exhaust = emu.require(Client.Exhaust)
local ExhaustPops = emu.require(RS.Shared.ExhaustPops)
local EngineNote = emu.require(RS.Shared.EngineNote)
local CarFeel = emu.require(RS.Shared.CarFeel)

local SCALE = 0.8 -- server/Drive.SCALE
local function built(id, mod, stance)
	local m = Builder.build(id)
	local mods = {}
	for _, x in { mod or false, stance or false } do
		if x then
			table.insert(mods, x)
		end
	end
	Mods.fit(m, id, mods, Builder.build)
	m:ScaleTo(SCALE)
	return m
end

if process.args[2] ~= "film" then
	local fails, cars, pipes, silent = {}, 0, 0, {}
	local function say(what)
		table.insert(fails, what)
	end
	local stand = CFrame.new(120, 4, -60) * CFrame.Angles(0.05, 2.1, 0.08)
	for id, list in Catalog.EXHAUSTS do
		if not Catalog.MODELS[id] then
			say(`{id} isn't a car`)
			continue
		end
		cars += 1
		for mod, text in list do
			local m = built(id, if mod == "stock" then nil else mod)
			m.Parent = workspace
			local pivot = m:GetPivot()
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.CFrame = stand * pivot:ToObjectSpace(d.CFrame)
				end
			end
			local rig = Exhaust.fit(m, id, true)
			if not rig then
				silent[id] = true
				m:Destroy()
				continue
			end
			local tips = ExhaustPops.tips(text, Vector3.new)
			if #rig.tips ~= #tips then
				say(`{id} {mod}: {#rig.tips} of its {#tips} pipes`)
			end
			for i, t in rig.tips do
				pipes += 1
				local cf = rig.at.CFrame * t.base.CFrame
				local want = stand * (tips[i].at * SCALE - tips[i].out.Unit * ExhaustPops.INSIDE)
				local off = (cf.Position - want).Magnitude
				if off > 0.02 then
					say(string.format("%s %s: fire %.2f studs off its pipe", id, mod, off))
				end
				if cf.LookVector:Dot(stand:VectorToWorldSpace(tips[i].out)) < 0.99 then
					say(`{id} {mod}: fire pointing the wrong way`)
				end
			end
			-- A bang, watched till it's out.
			Exhaust.pop(rig, { kind = "shift", force = 1 })
			local lit = 0
			for _ = 1, 40 do
				now += 1 / 60
				workspace:SetAttribute("EmuNow", now)
				Exhaust.burn()
				for _, t in rig.tips do
					if t.outer.Enabled then
						lit += 1
						if t.outer.Width0 > rig.look.wide * 1.5 or t.outer.Width0 < 0 then
							say(`{id} {mod}: a flame {t.outer.Width0} wide`)
						end
					end
				end
			end
			if #tips > 0 and lit == 0 then
				say(`{id} {mod}: nothing lit`)
			end
			for _, t in rig.tips do
				if t.outer.Enabled or t.core.Enabled then
					say(`{id} {mod}: left burning`)
				end
			end
			if rig.light and rig.light.Enabled then
				say(`{id} {mod}: left its light on`)
			end
			Exhaust.drop(rig)
			if #m:GetDescendants() > 0 and (m:FindFirstChild("Exhaust", true) or m:FindFirstChild("ExhaustLight", true)) then
				say(`{id} {mod}: left pieces behind`)
			end
			m:Destroy()
		end
	end
	-- Lifted and lowered, the pipes go with the body.
	for stance, rise in (Catalog.STANCE or {}).civic or {} do
		local m = built("civic", nil, stance)
		local rig = Exhaust.fit(m, "civic", true)
		local want = ExhaustPops.tips(Catalog.EXHAUSTS.civic.stock, Vector3.new)[1].at * SCALE + Vector3.new(0, rise * SCALE, ExhaustPops.INSIDE)
		local at = m:GetPivot():ToObjectSpace(rig.at.CFrame * rig.tips[1].base.CFrame).Position
		if (at - want).Magnitude > 0.03 then
			say(`civic, {stance}: its fire stays behind`)
		end
	end
	-- Reduce flashing: one soft glow a lift, no light, nothing quicker than a tenth of it a frame.
	local calm = Motion.calmFlash
	Motion.calmFlash = function()
		return true
	end
	local m = built("civic")
	m.Parent = workspace
	local rig = Exhaust.fit(m, "civic", true)
	now += 10
	workspace:SetAttribute("EmuNow", now)
	Exhaust.pop(rig, { kind = "crackle", force = 1 })
	local born = rig.tips[1].born
	local last, most = 1, 0
	for i = 1, 60 do
		now += 1 / 60
		workspace:SetAttribute("EmuNow", now)
		if i == 8 then
			Exhaust.pop(rig, { kind = "crackle", force = 1 })
		end
		Exhaust.burn()
		if rig.light and rig.light.Enabled then
			say("Reduce flashing: a light")
		end
		local clear = if rig.tips[1].outer.Enabled then rig.tips[1].outer.Transparency.Keypoints[1].Value else 1
		most = math.max(most, math.abs(clear - last))
		last = clear
	end
	if rig.tips[1].born ~= born then
		say("Reduce flashing: a second flash")
	end
	if most > 0.1 then
		say(`Reduce flashing: jumps by {most}`)
	end
	Motion.calmFlash = calm
	local quiet = {}
	for id in silent do
		table.insert(quiet, id)
	end
	table.sort(quiet)
	print(`{cars} cars, {pipes} pipes; no fire at all from {table.concat(quiet, ", ")}`)
	print(`one sound a pop: {#sounds}`)
	for i = 1, math.min(#fails, 30) do
		print("  WRONG " .. fails[i])
	end
	if #fails > 0 then
		print(`{#fails} wrong`)
		process.exit(1)
	end
	print("every flame comes out of its own car's pipes")
	return
end

-- The film: a pull through the gears, a lift, back on it, a longer lift.
local LEGS = { { 3.2, 1 }, { 0.9, 0 }, { 1.6, 1 }, { 1.4, 0 } }
local function nums(cf)
	return { cf:GetComponents() }
end
local function hex(c)
	return c:ToHex()
end
local out = {}
for i = 4, #process.args do
	local id, mod = table.unpack(string.split(process.args[i], ":"))
	local m = built(id, mod)
	m.Parent = workspace
	local rig, profile = Exhaust.fit(m, id, true)
	local tune = CarFeel.tune(if rig then 60 + 12 * rig.level else 80)
	local car, note, state = CarFeel.new(), EngineNote.new(profile), ExhaustPops.new()
	-- (Already rolling, so the gears come by in a few seconds.)
	car.speed = tune.top * 0.3
	local frames, z = {}, 0
	local seed = 11 + i
	local rand = function()
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
	table.clear(sounds)
	for _, leg in LEGS do
		for _ = 1, math.floor(leg[1] * 60 + 0.5) do
			now += 1 / 60
			workspace:SetAttribute("EmuNow", now)
			table.clear(emitted)
			car = CarFeel.step(car, 1 / 60, leg[2], 0, false, tune)
			z += car.speed / 60
			note = EngineNote.step(note, profile, 1 / 60, car.speed, tune.top, leg[2])
			local rev = EngineNote.rev(profile, note.rpm)
			local before = #sounds
			local pop = rig and ExhaustPops.step(state, 1 / 60, rig.level, rev, leg[2], note.shifted, car.speed, rand)
			if pop then
				Exhaust.pop(rig, pop)
			end
			Exhaust.burn()
			local f = { z = z, speed = car.speed, rev = rev, throttle = leg[2], beams = {}, puffs = {}, light = 0 }
			if #sounds > before then
				f.sound = sounds[#sounds]
				f.sound.at = nil
			end
			for k, t in if rig then rig.tips else {} do
				for _, b in { t.outer, t.core } do
					if b.Enabled then
						local a0, a1 = (rig.at.CFrame * t.base.CFrame).Position, (rig.at.CFrame * t.far.CFrame).Position
						table.insert(f.beams, { a = { a0.X, a0.Y, a0.Z }, b = { a1.X, a1.Y, a1.Z }, wide = b.Width0, clear = b.Transparency.Keypoints[1].Value, bright = b.Brightness, core = b == t.core })
					end
				end
				for _, e in emitted do
					if e[1] == t.puff or e[1] == t.sparks then
						local cf = rig.at.CFrame * t.base.CFrame
						table.insert(f.puffs, { tip = k, spark = e[1] == t.sparks, n = e[2], cf = nums(cf), v = e[1].Speed.Max, life = { e[1].Lifetime.Min, e[1].Lifetime.Max }, size = e[1].Size.Keypoints[2].Value })
					end
				end
			end
			if rig and rig.light and rig.light.Enabled then
				local p = (rig.at.CFrame * rig.light.Parent.CFrame).Position
				f.light, f.lightAt = rig.light.Brightness, { p.X, p.Y, p.Z }
			end
			table.insert(frames, f)
		end
	end
	local c = {}
	if rig then
		local l = rig.look
		c = { root = l.root, mid = l.mid, tip = l.tip, core = l.core, range = rig.light and rig.light.Range }
	end
	table.insert(out, { name = process.args[i], level = rig and rig.level, colors = c, frames = frames })
	print(process.args[i], rig and rig.level, #sounds .. " pops")
end
fs.writeFile(process.args[3], serde.encode("json", out))

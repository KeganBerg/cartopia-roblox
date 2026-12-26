--!strict
-- Barns and farm things torn apart by the tornado (Kegan, 2026-12-24: "barn destruction physics ...
-- they will reappear 15 minutes after the storm ends"). shared/Storms decides, from the storm and
-- each piece's own spot, which pieces the wind takes and where they come down, so every player
-- sees the same farm torn up the same way, a player who arrives later included. Here, on each farm
-- client/Farmland has built (near, fine and simple far shapes alike):
--   • as the funnel reaches a piece it's ripped off, whirled round the funnel, flung out and
--     tumbles down onto the ground (never onto a road; into a lake means gone);
--   • trees and posts fall over where they stand; glass is gone;
--   • the rubble stays where it lands, then fades out as the farm fades back in, whole again,
--     15 minutes after the storm that wrecked it ends (hit again before then: the wait restarts).
-- Nothing anyone needs is touched: the farms holding this week's barn finds are skipped, and
-- quest givers, drop-offs, treasure and the like aren't farm pieces. Rubble never blocks anyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Storms")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Barn = require(Shared:WaitForChild("BarnFinds")) :: any
local Detail = require(script.Parent.Detail)
local Farmland = require(script.Parent.Farmland) :: any

local StormWreck = {}

-- Pieces in the air at once (past this, one lands where it's going without the flight).
StormWreck.MOST = 200
StormWreck.MOST_LOW = 60
-- Seconds a frame spent working out what the wind takes.
StormWreck.WORK = 0.003
StormWreck.WORK_LOW = 0.002
local FADE = 1.6 -- seconds the rubble takes to fade out, and the farm to fade back

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- May a torn-off piece come down at (x, z)? Not on a road or its verge, nor in a lake.
local function landing(x: number, z: number): boolean
	local s = Landscape.sample(x, z)
	return s.road > Landscape.SHOULDER + 6 and s.lake >= 1
end

-- This week's barn-find farms (their barns are left standing: the car's in there).
local skipWeek, skip = -1, {} :: { [number]: boolean }
local function skipped(): { [number]: boolean }
	local w = Barn.weekOf((workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0)))
	if w ~= skipWeek then
		skipWeek = w
		skip = {}
		for _, s in Barn.slots(w) do
			if s.farm then
				skip[s.farm.seed] = true
			end
		end
	end
	return skip
end

type Piece = {
	inst: Instance, -- a part, or a tree's model
	cf0: CFrame, -- where it stands (for a model: its pivot)
	size: Vector3,
	trans: { [BasePart]: number }, -- each part's own transparency
	collide: { [BasePart]: boolean },
	fate: any, -- shared/Storms.fate
	rest: CFrame, -- where it comes to rest
	state: string, -- "stand" | "fly" | "down" | "back"
}

type Wreck = {
	model: Model,
	seed: number,
	pieces: { Piece },
	back: number, -- server time it's whole again
	key: string, -- which storms (so a new hit redoes it)
}

local wrecks: { [Model]: Wreck } = setmetatable({}, { __mode = "k" }) :: any
local flying = 0

local function partsOf(inst: Instance): { BasePart }
	if inst:IsA("BasePart") then
		return { inst }
	end
	local out = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function setCF(p: Piece, cf: CFrame)
	if p.inst:IsA("BasePart") then
		(p.inst :: BasePart).CFrame = cf
	else
		(p.inst :: Model):PivotTo(cf)
	end
end

local function setFade(p: Piece, k: number)
	for part, t in p.trans do
		part.Transparency = t + (1 - t) * k
	end
end

local function setSolid(p: Piece, on: boolean)
	for part, c in p.collide do
		part.CanCollide = on and c
		part.CanQuery = on and c
	end
end

-- Where a piece comes to rest: lying on the ground at its landing spot, turned and tipped by its
-- fate, its lowest face down.
local function restOf(p: Piece): CFrame
	local f = p.fate
	if f.how == "topple" then
		-- Fallen over about its foot, the way the wind threw it.
		local h = p.size.Y
		local foot = p.cf0 * CFrame.new(0, -h / 2, 0)
		local axis = CFrame.Angles(0, f.fall, 0)
		local fallen = CFrame.new(foot.Position) * axis * CFrame.Angles(math.rad(84), 0, 0) * axis:Inverse() * foot.Rotation
		return fallen * CFrame.new(0, h / 2, 0)
	end
	local s = p.size
	local y = Landscape.sample(f.lx, f.lz).h
	-- Which of its sides lies down: its thinnest (flat), its middle (on its side), or for a tree
	-- or post, along the ground.
	local dims = { { s.X, "x" }, { s.Y, "y" }, { s.Z, "z" } }
	table.sort(dims, function(a, b)
		return a[1] < b[1]
	end)
	local pick = dims[if f.tip == 0 then 1 elseif f.tip == 1 then 2 else 1]
	local up = pick[2]
	local tilt = if up == "x" then CFrame.Angles(0, 0, math.pi / 2) elseif up == "z" then CFrame.Angles(math.pi / 2, 0, 0) else CFrame.identity
	-- (A little off level, as things lie on rough ground.)
	local jitter = CFrame.Angles((f.spin - 1.4) * 0.08, 0, (f.orbit % 1 - 0.5) * 0.12)
	return CFrame.new(f.lx, y + pick[1] / 2 - 0.15, f.lz) * CFrame.Angles(0, f.turn, 0) * jitter * tilt
end

-- Where a flying piece is, k (0..1) of the way through its flight: carried up and round the
-- funnel's middle (which moves on), then flung out on an arc down to where it lands.
local function flightAt(p: Piece, k: number): CFrame
	local f = p.fate
	local tAt = f.at + k * f.time
	local st = Rules.at(tAt)
	local ground = p.cf0.Position.Y
	local start = p.cf0.Position
	local foot = Vector3.new(st.x, ground, st.z)
	local rel = Vector3.new(start.X - st.x, 0, start.Z - st.z)
	local r0 = math.max(rel.Magnitude, 6)
	local a0 = math.atan2(rel.Z, rel.X)
	local up = smooth(0, 0.55, k)
	-- The whirl: round the funnel (anticlockwise from above, as it turns), rising.
	local a = a0 - f.orbit * k
	local rr = r0 * (1 - 0.35 * up)
	local whirl = foot + Vector3.new(math.cos(a) * rr, (start.Y - ground) + f.high * up, math.sin(a) * rr)
	-- The throw: a straight arc from where it stood to where it lands.
	local land = p.rest.Position
	local arc = start:Lerp(land, k) + Vector3.new(0, 4 * f.high * 0.8 * k * (1 - k), 0)
	local w = smooth(0.3, 0.85, k)
	local pos = whirl:Lerp(arc, w)
	-- Tumbling, settling into its rest pose at the end.
	local spin = CFrame.Angles(k * f.time * f.spin * 4.1, k * f.time * f.spin * 2.3, k * f.time * f.spin * 3.3)
	local turning = (p.cf0.Rotation * spin):Lerp(p.rest.Rotation, smooth(0.82, 1, k))
	return CFrame.new(pos) * turning
end

local function toppleAt(p: Piece, k: number): CFrame
	-- Falling faster and faster, a small bounce at the end.
	local e = k * k
	if k > 0.85 then
		e = 1 - math.sin((k - 0.85) / 0.15 * math.pi) * 0.04
	end
	return p.cf0:Lerp(p.rest, e)
end

-- Everything storm-hit about this farm now: the storms (oldest first) and when it's whole again.
local function chainFor(seed: number, t: number): ({ any }, number)
	local chain, back = Rules.wrecked(seed, t)
	-- And the storm on now, if it's coming for this farm (its pieces wait for it).
	local s = Rules.storm(Rules.index(t))
	local listed = false
	for _, c in chain do
		if c.i == s.i then
			listed = true
		end
	end
	if not listed and t < s.lift then
		for _, h in Rules.farmHits(s.i) do
			if h.farm.seed == seed then
				table.insert(chain, s)
				back = s.ends + Rules.REBUILD
				break
			end
		end
	end
	return chain, back
end

-- Works out each piece's fate on a farm model (the first storm in the chain that takes it). A farm has
-- hundreds of pieces and each looks up the ground it lands on, which all at once froze a phone for a
-- moment: `rest` is called after each piece, and holds it over to the next frame when this one's share
-- of time is spent.
local function prepare(model: Model, seed: number, chain: { any }, back: number, key: string, old: Wreck?, rest: () -> ()): Wreck
	local w: Wreck = { model = model, seed = seed, pieces = {}, back = back, key = key }
	-- (Torn up already: each piece is known by where it stood, not by where it lies now.)
	local had: { [Instance]: Piece } = {}
	if old then
		for _, p in old.pieces do
			had[p.inst] = p
		end
	end
	for _, child in model:GetChildren() do
		rest()
		local name = child.Name
		local isTree = child:IsA("Model")
		if not isTree and not child:IsA("BasePart") then
			continue
		end
		if not isTree and not Rules.CLASS[name] then
			continue
		end
		local was = had[child]
		local cf0 = if was then was.cf0 elseif isTree then (child :: Model):GetPivot() else (child :: BasePart).CFrame
		local size = if was then was.size elseif isTree then (child :: Model):GetExtentsSize() else (child :: BasePart).Size
		if isTree and not was then
			-- (A tree's pivot is at its foot: its middle is half its height up.)
			cf0 = cf0 * CFrame.new(0, size.Y / 2, 0)
		end
		local pos = cf0.Position
		for _, s in chain do
			local fate = Rules.fate(s, seed, if isTree then "Tree" else name, pos.X, pos.Y, pos.Z, landing)
			if fate then
				local trans, collide = {}, {}
				if was then
					trans, collide = was.trans, was.collide
				else
					for _, part in partsOf(child) do
						trans[part] = part.Transparency
						collide[part] = part.CanCollide
					end
				end
				local p: Piece = { inst = child, cf0 = cf0, size = size, trans = trans, collide = collide, fate = fate, rest = cf0, state = "stand" }
				p.rest = if fate.how == "fly" or fate.how == "topple" then restOf(p) else cf0
				table.insert(w.pieces, p)
				break
			end
		end
	end
	return w
end

local function treeCF(p: Piece, cf: CFrame): CFrame
	-- (Trees move by their pivot at the foot.)
	if p.inst:IsA("Model") then
		return cf * CFrame.new(0, -p.size.Y / 2, 0)
	end
	return cf
end

-- Puts a piece where it should be at time t (the flight's frames: StormWreck.step).
local function settle(w: Wreck, p: Piece, t: number, most: number)
	local f = p.fate
	if t >= w.back then
		-- Whole again: back where it stood, fading in (the rubble fades out first).
		if p.state ~= "stand" and p.state ~= "back" then
			p.state = "back"
			local into = t - w.back
			if into > FADE * 2 then
				setCF(p, treeCF(p, p.cf0))
				setFade(p, 0)
				setSolid(p, true)
				p.state = "stand"
			else
				task.spawn(function()
					local s0 = os.clock()
					while os.clock() - s0 < FADE and p.inst.Parent do
						setFade(p, smooth(0, FADE, os.clock() - s0))
						RunService.Heartbeat:Wait()
					end
					if not p.inst.Parent then
						return
					end
					setCF(p, treeCF(p, p.cf0))
					local s1 = os.clock()
					while os.clock() - s1 < FADE and p.inst.Parent do
						setFade(p, 1 - smooth(0, FADE, os.clock() - s1))
						RunService.Heartbeat:Wait()
					end
					setFade(p, 0)
					setSolid(p, true)
					p.state = "stand"
				end)
			end
		end
		return
	end
	if t < f.at then
		if p.state ~= "stand" then
			if p.state == "fly" then
				flying -= 1
			end
			setCF(p, treeCF(p, p.cf0))
			setFade(p, 0)
			setSolid(p, true)
			p.state = "stand"
		end
		return
	end
	local k = (t - f.at) / f.time
	if k < 1 then
		if f.how == "shatter" then
			setFade(p, 1)
			setSolid(p, false)
			p.state = "down"
		elseif p.state == "fly" or flying < most then
			if p.state ~= "fly" then
				flying += 1
				p.state = "fly"
				setSolid(p, false)
			end
			local cf = if f.how == "topple" then toppleAt(p, k) else flightAt(p, k)
			setCF(p, treeCF(p, cf))
			if f.how == "gone" then
				setFade(p, smooth(0.6, 1, k))
			end
		end
		return
	end
	if p.state ~= "down" then
		if p.state == "fly" then
			flying -= 1
		end
		p.state = "down"
		setSolid(p, false)
		if f.how == "shatter" or f.how == "gone" then
			setFade(p, 1)
		else
			setCF(p, treeCF(p, p.rest))
		end
	end
end

local function tagSeed(tag: string): number?
	if string.sub(tag, 1, 5) ~= "farm:" then
		return nil
	end
	return tonumber(string.sub(tag, 6))
end

-- The farms waiting to be worked out (prepare), a little each frame.
type Job = { model: Model, seed: number, key: string, run: thread }
local jobs: { Job } = {}
local jobFor: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local spentBy = 0

local function startJob(model: Model, seed: number, chain: { any }, back: number, key: string)
	jobFor[model] = key
	local run = coroutine.create(function()
		local old = wrecks[model]
		local w = prepare(model, seed, chain, back, key, old, function()
			if os.clock() > spentBy then
				coroutine.yield()
			end
		end)
		-- (Hit again while it lay torn up: a piece already down goes on from there.)
		if old then
			local state: { [Instance]: Piece } = {}
			for _, p in w.pieces do
				state[p.inst] = p
			end
			for _, p in old.pieces do
				local q = state[p.inst]
				if q and q.fate.at == p.fate.at then
					q.state = p.state
				else
					if p.state == "fly" then
						flying -= 1
					end
					-- (Back where it stood, for this storm to take or leave.)
					if p.state ~= "stand" then
						setCF(p, treeCF(p, p.cf0))
						setFade(p, 0)
						setSolid(p, true)
					end
				end
			end
		end
		wrecks[model] = w
	end)
	table.insert(jobs, { model = model, seed = seed, key = key, run = run })
end

-- Up to `most` seconds of that work.
local function work(most: number)
	spentBy = os.clock() + most
	while jobs[1] do
		local j = jobs[1]
		if j.model.Parent and jobFor[j.model] == j.key then
			local ok, err = coroutine.resume(j.run)
			if not ok then
				warn("StormWreck:", err)
			end
		end
		if not j.model.Parent or jobFor[j.model] ~= j.key or coroutine.status(j.run) == "dead" then
			table.remove(jobs, 1)
			if jobFor[j.model] == j.key then
				jobFor[j.model] = nil
			end
		end
		if os.clock() > spentBy then
			return
		end
	end
end

local function check(model: Model, seed: number, t: number)
	if skipped()[seed] then
		return
	end
	local chain, back = chainFor(seed, t)
	local old = wrecks[model]
	if #chain == 0 then
		if old then
			-- (Everything's back: let the last pieces settle home.)
			for _, p in old.pieces do
				settle(old, p, t, 0)
			end
			local busy = false
			for _, p in old.pieces do
				if p.state ~= "stand" then
					busy = true
				end
			end
			if not busy then
				wrecks[model] = nil
			end
		end
		return
	end
	local ids = {}
	for _, s in chain do
		table.insert(ids, tostring(s.i))
	end
	local key = table.concat(ids, ",")
	if not old or old.key ~= key then
		if jobFor[model] ~= key then
			startJob(model, seed, chain, back, key)
		end
		return
	end
	old.back = back
end

function StormWreck.start()
	Farmland.onBuilt(function(tag: string, _lod: string, model: Model)
		local seed = tagSeed(tag)
		if seed then
			-- (Its pieces go to where they lie as soon as they're worked out, while the farm's still
			-- fading in: the frames below.)
			check(model, seed, (workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0)))
		end
	end)
	-- Every second: which built farms are storm-hit now (a storm coming, torn up, or back).
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(function()
				local t = (workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0))
				local seen: { [number]: boolean } = {}
				for _, j in Rules.recent(t, 3) do
					for _, h in Rules.farmHits(j) do
						seen[h.farm.seed] = true
					end
				end
				for tag, live in Farmland.live do
					local seed = tagSeed(tag)
					if seed and seen[seed] then
						for _, lod in { "near", "fine", "mid" } do
							local m = (live :: any)[lod] :: Model?
							if m and m.Parent then
								check(m, seed, t)
							end
						end
					end
				end
			end)
			if not ok then
				warn("StormWreck:", err)
			end
		end
	end)
	-- Every frame: the pieces in the air, and any that just went or came back.
	local function frame()
		local t = (workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0))
		local low = Detail.low()
		local most = if low then StormWreck.MOST_LOW else StormWreck.MOST
		work(if low then StormWreck.WORK_LOW else StormWreck.WORK)
		for model, w in wrecks do
			if not model.Parent then
				for _, p in w.pieces do
					if p.state == "fly" then
						flying -= 1
					end
				end
				wrecks[model] = nil
				continue
			end
			for _, p in w.pieces do
				local f = p.fate
				local live = (t >= f.at and t < f.at + f.time) or p.state == "fly" or (p.state == "stand" and t >= f.at and t < w.back) or (t >= w.back and p.state ~= "stand" and p.state ~= "back")
				if live then
					settle(w, p, t, most)
				end
			end
		end
	end
	RunService.Heartbeat:Connect(function()
		local lab = (_G :: any).STORMLAB
		if lab and lab.noWreck then return end
		local z0 = os.clock()
		frame()
		if lab then lab.wreck += os.clock() - z0; lab.flying = math.max(lab.flying, flying) end
	end)
end

return StormWreck

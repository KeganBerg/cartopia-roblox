--!nocheck
-- The Breakaway's Studio check, server side (tools/studio/breakawaybuild.py puts it in a throwaway
-- build): puts the Breakaway where breakawaytour.client.luau asks, moves the day on, and drives two
-- stand-ins for other players after it (they have a place on the server, not a car to see).
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local B = require(RS:WaitForChild("Shared"):WaitForChild("Breakaway"))
local ask = Instance.new("RemoteFunction")
ask.Name = "BkAsk"
ask.Parent = RS
_G.BkFakes = {}
local fakes = {} -- uid -> { gap, riding }
_G.BkSay = function(uid, e)
	if e.op ~= "held" then
		print(`BK event {if uid < 0 then `stand-in {-uid}` else "player"}: {e.op} {e.k or ""} {e.why or ""}`)
	end
end
game:GetService("RunService").Heartbeat:Connect(function()
	local bk = _G.Bk
	if not bk then
		return
	end
	local w = bk.self:way()
	for uid, f in fakes do
		local x, y, z = B.at(w, bk.self.s - f.gap * bk.self.dir)
		_G.BkFakes[uid] = { x = x, y = y, z = z, speed = 60, driving = true, busy = false, riding = f.riding == true }
	end
end)
ask.OnServerInvoke = function(player, op, a, b)
	local bk = _G.Bk
	while not bk do
		task.wait(0.2)
		bk = _G.Bk
	end
	local self, st = bk.self, bk.quests.state[player.UserId]

	if op == "place" then -- to place a, b studs along its way, for as long as the stop lasts
		self.k, self.s, self.dir, self.mode, self.v = a, b, 1, "roam", B.CRUISE
		self.lo, self.hi, self.next = b - 700, b, workspace:GetServerTimeNow() + 900
		self.chases, self.rest, self.kept, self.hold = {}, {}, {}, nil
		bk.tell()
	elseif op == "travel" then
		self.next = 0
	elseif op == "fuel" then -- a chase already this far on
		for _, c in self.chases do
			c.fuel = math.max(c.fuel, a)
		end
	elseif op == "link" then -- place a's link, if the pilot lost it: marked as the server marks it
		if not st[B.linkKey(a)] then
			st[B.linkKey(a)] = 1
			bk.quests:mark(player.UserId, B.countKey(B.links(st)), 1)
			bk.tell()
			return "given"
		end
		return "won"
	elseif op == "day" then
		_G.BkDay = (_G.BkDay or 0) + 1
	elseif op == "stand-ins" then
		table.clear(_G.BkFakes)
		table.clear(fakes)
		for i = 1, a do
			bk.quests.state[-i] = bk.quests.state[-i] or {}
			fakes[-i] = { gap = 30 + 25 * i }
		end
	elseif op == "all" then -- the stand-ins have every link
		fakes[-1].gap = 20 -- (near enough to leap)
		for i = 1, a do
			for k in B.PLACES do
				bk.quests.state[-i][B.linkKey(k)] = 1
			end
		end
	elseif op == "theirs" then -- stand-in 1 leaps in
		local c = _G.BkFakes[-1]
		local ok = self:leap(-1, c, workspace:GetServerTimeNow())
		fakes[-1].riding, fakes[-1].gap = true, 0
		return ok
	elseif op == "state" then
		local links = 0
		for k in B.PLACES do
			links += if st and st[B.linkKey(k)] then 1 else 0
		end
		local theirs = 0
		for k in B.PLACES do
			theirs += if bk.quests.state[-1] and bk.quests.state[-1][B.linkKey(k)] then 1 else 0
		end
		return { mode = self.mode, s = self.s, k = self.k, links = links, won = st and st[B.WON_KEY], theirs = theirs, rental = player:GetAttribute("Rental") }
	end
	return true
end
print("BK server ready")

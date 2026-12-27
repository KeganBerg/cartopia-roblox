--!strict
-- The 1955 mystery on the server (shared/PastCase has the clues and the answers, client/PastCase the
-- cards): that the player's in 1955 and really at the thing they're asking about, that they've found
-- what comes before it, and that the answer's right. What they find is kept with their side quests
-- ("past55.<id>") and shown to their client as the "PastCase" attribute.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Case = shared("PastCase")

local Server = {}
Server.__index = Server

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	at: (what: string, k: number?, x: number, y: number, z: number) -> boolean, -- are they there?
}

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		boards = {} :: { [number]: { seed: number, from: number } }, -- a go at the switchboard under way
		goes = {} :: { [number]: number },
	}, Server)
end

function Server.state(self: any, userId: number): { [string]: number }?
	local sq = self.opts.sideQuests
	return if sq.loaded[userId] then sq.state[userId] or {} else nil
end

function Server.encode(self: any, userId: number): string?
	local st = self:state(userId)
	return if st then Case.encode(st) else nil
end

-- An answer from someone in 1955 at (x, y, z): its result, or nil when it's ignored.
--   met            Dottie's told them about it: "ok"
--   truck k        truck k's tyres held against the marks: "right" | "wrong"
--   songs "a-b-c"  played on the jukebox: "right" | "wrong"
--   reel "..."     the newsreel spliced in this order: "right" | "wrong"
--   prints "..."   the photographs pegged up in this order: "right" | "wrong"
--   sit            down at the switchboard: "ok" and the go's seed
--   board "..."    the lines they plugged in: "right" | "wrong"
function Server.act(self: any, userId: number, action: string, a: any, x: number, y: number, z: number, now: number): (string?, number?)
	local st = self:state(userId)
	if not st then
		return nil
	end
	local function at(what: string, k: number?): boolean
		return self.opts.at(what, k, x, y, z)
	end
	local function found(id: string): string
		self.opts.sideQuests:mark(userId, Case.key(id), 1)
		return "right"
	end
	if action == "met" then
		if Case.has(st, "met") or not at("dottie") then
			return nil
		end
		found("met")
		return "ok"
	elseif not Case.has(st, "met") then
		return nil
	end
	local step = Case.STEPS[Case.at(st)]
	if action == "truck" then
		if step ~= "works" or type(a) ~= "number" or not Case.TRUCKS[a] or not at("truck", a) then
			return nil
		end
		return if a == Case.RIGHT_TRUCK then found("works") else "wrong"
	elseif action == "songs" then
		if step ~= "diner" or not at("jukebox") then
			return nil
		end
		local right = Case.songsRight(userId, a)
		return if right == nil then nil elseif right then found("diner") else "wrong"
	elseif action == "reel" then
		if step ~= "film" or not at("reel") then
			return nil
		end
		local right = Case.reelRight(a)
		return if right == nil then nil elseif right then found("film") else "wrong"
	elseif action == "prints" then
		if step ~= "photos" or not at("darkroom") then
			return nil
		end
		local right = Case.photosRight(a)
		return if right == nil then nil elseif right then found("photos") else "wrong"
	elseif action == "sit" then
		if step ~= "calls" or not at("switchboard") then
			return nil
		end
		-- (Another set of calls every time they sit down.)
		local go = (self.goes[userId] or 0) + 1
		self.goes[userId] = go
		local seed = (math.abs(userId) * 7 + go * 131) % 100003
		self.boards[userId] = { seed = seed, from = now }
		return "ok", seed
	elseif action == "board" then
		local b = self.boards[userId]
		if step ~= "calls" or not b or not at("switchboard") then
			return nil
		end
		local right = Case.boardRight(b.seed, a)
		if right == nil then
			return nil
		end
		self.boards[userId] = nil
		return if right and now - b.from >= Case.BOARD_TIME then found("calls") else "wrong"
	end
	return nil
end

function Server.forget(self: any, userId: number)
	self.boards[userId] = nil
	self.goes[userId] = nil
end

return Server

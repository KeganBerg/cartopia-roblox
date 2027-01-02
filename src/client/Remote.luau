--!strict
-- The client's link to its town on the server. Keeps a copy of the town in the shared store
-- (useGame), loaded from what the server sends, so UI code can read it the way the web game's
-- UI does. Changes go through Remote.act; the server's answer comes back as a new snapshot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local NameWait = require(ReplicatedStorage.Shared:WaitForChild("NameWait")) :: any

local remotes = ReplicatedStorage:WaitForChild("Cartopia")
local actRemote = remotes:WaitForChild("Act") :: RemoteFunction
local townEvent = remotes:WaitForChild("Town") :: RemoteEvent
local raceRemote = remotes:WaitForChild("Race") :: RemoteFunction
local crateRemote = remotes:WaitForChild("Crate") :: RemoteFunction
local meshRemote = remotes:WaitForChild("Meshes") :: RemoteFunction
local socialRemote = remotes:WaitForChild("Social") :: RemoteFunction
local webLinkRemote = remotes:WaitForChild("WebLink") :: RemoteFunction
local levelPictureEvent = remotes:WaitForChild("LevelPicture") :: RemoteEvent

local Remote = {}

-- Fires after every snapshot from the server: (snap) where snap is { save, need, panel, toasts }.
local changed = Instance.new("BindableEvent")
Remote.changed = changed.Event
-- The last snapshot, or nil until the town arrives.
Remote.last = nil :: any
Remote.search = nil :: any

-- Fires when the server couldn't run an action at all (not loaded yet, too many taps, an error),
-- with what to tell the player, so a tap never silently does nothing.
local failed = Instance.new("BindableEvent")
Remote.failed = failed.Event

local WHY = {
	["like limit"] = "That's all 40 likes for today",
	["liked"] = "You already liked this town",
	["look first"] = "Have a look round their town first",
	["rate limit"] = "You've rated lots of towns this week. More next week!",
	["gift limit"] = "That's all 10 gifts for today",
	["card limit"] = "That's all 20 postcards for today",
	["sent today"] = "One a day to each friend",
	["not a friend"] = "Send these to friends or drivers in this server",
	["town not loaded"] = "Your town is still loading",
	["slow down"] = "Slow down a little",
	["need fuel"] = "Not enough fuel to race",
	["You need a car to race"] = "You need a car to race",
	["That race isn't open yet"] = "That race isn't open yet",
	["too quick"] = "That race didn't count. Try again.",
	filter = "Couldn't check that name. Try again.",
	["town name hidden"] = "Roblox won't show that name. Try another.",
	["paid crates restricted"] = "Gem crates aren't available where you live",
	["no free crate"] = "No free crates of that kind left",
	["crate complete"] = "You've won everything in that crate!",
	["crate failed"] = "Couldn't open the crate. Try again.",
	["not here"] = "They've left this server",
	-- Warping to a friend from the world map (server op "friend").
	["friend gone"] = "Your friend isn't out in the world right now",
	["friend racing"] = "Your friend is racing. Try again when they finish!",
	["finish race"] = "Finish your race first",
	["friend secret"] = "🤫 Your friend is somewhere secret. Find it yourself!",
	["too soon"] = "Wait a moment, then try again",
	["not found yet"] = "Find it yourself first, then you can warp there",
	["claim first"] = "Pick your town first",
	["friends only"] = "You can visit the towns of friends and crewmates",
	["no town"] = "They haven't built a town in Cartopia yet",
	["loading"] = "Their town is on its way. Try again in a moment.",
	["couldn't load"] = "Couldn't load their town. Try again.",
	["no plots"] = "Every plot in this server is taken right now",
	["towns busy"] = "Lots of towns are open right now. Try again in a minute.",
	["racing"] = "One of you is already in a live race",
	["no requests"] = "They're not taking race requests",
	["wait"] = "Give them a moment before asking again",
	["expired"] = "That challenge has run out",
	["declined"] = "Maybe next time",
	["crew house"] = "Build a Crew House first",
	["coins"] = "Not enough coins",
	["in a crew"] = "You're already in a crew",
	["name"] = "Crew names are 3 to 24 letters",
	["tag"] = "Tags are 2 to 4 letters or numbers",
	["name taken"] = "Another crew has that name",
	["tag taken"] = "Another crew has that tag",
	["name filtered"] = "Try a different crew name",
	["tag filtered"] = "Try a different tag",
	["motto filtered"] = "Try a different motto",
	["motto"] = "Mottos are 140 letters at most",
	["closed"] = "That crew isn't taking new drivers",
	["full"] = "That crew is full",
	["level"] = "Your level is too low for that crew",
	["asks"] = "You can ask 5 crews at a time",
	["busy"] = "That crew has too many requests right now",
	["gone"] = "That crew is gone",
	-- Crew invites (server ops "crewInvite", "crewInviteAnswer").
	["invite who"] = "You can invite friends and drivers in this server",
	["has crew"] = "They're already in a crew",
	["crew full"] = "Your crew is full",
	["invite rank"] = "Only the Leader or a Co-Leader can invite",
	["their level"] = "Their level is too low for your crew",
	["invited"] = "Your crew already invited them",
	["invites full"] = "They have lots of invites waiting. Try again later.",
	["invite limit"] = "You've sent 20 invites today. More tomorrow!",
	["invite gone"] = "That invite has run out",
	["rank"] = "Only the Leader or a Co-Leader can do that",
	["hq liked"] = "You've liked this HQ this week",
	["hq not in"] = "Go inside an HQ to like it",
	-- Squads and crew showdowns (server/TeamUp).
	["squad already"] = "They're in your squad already",
	["squad full"] = "A squad is six drivers at most",
	["squad taken"] = "They're in another squad",
	["squad no"] = "They said no just now. Ask again in a minute",
	["squad gone"] = "That invite has run out",
	["squad none"] = "You're not in a squad",
	["squad lead"] = "Only the squad's leader can do that",
	["squad busy"] = "Finish what you're doing first",
	["squad depths"] = "Beat the Catacombs first to open the Endless Depths",
	["showdown gone"] = "That showdown has closed",
	["showdown on"] = "Another race has the Raceway. Try again when it's over",
	["showdown no"] = "They said no just now. Ask again in a minute",
	["showdown gp"] = "The Grand Prix has the Raceway. Try again when it's over",
	["showdown full"] = "Your crew's side is full: six cars at most",
	["crew level"] = "Your crew's level hasn't opened that yet",
	["no crew"] = "You're not in a crew",
	["hq full up"] = "That's all the furniture your HQ has room for. Open the next level for more",
	["hq gift"] = "A gem piece: GIVE it to the crew first",
	["hq broke"] = "Not enough in the crew fund. CHIP IN for more",
	["hq present"] = "That one was a present: it can't be sold",
	["hq fund"] = "The crew fund isn't full yet",
	["hq top"] = "Your headquarters is as big as it gets",
	["hq opened"] = "That level's open already",
	["hq closed"] = "Open your headquarters first",
	["hq spaces"] = "Every show car space is taken",
	["hq shut"] = "That crew keeps its headquarters to itself",
	["hq full"] = "Crew Row is full right now. Try again in a minute.",
	["no car"] = "That car isn't in your garage",
	["asked today"] = "You already asked today",
	["no parts"] = "You have no parts to give",
	["part full"] = "That request is already filled",
	["part limit"] = "You can give 5 to each request and 20 a day",
	["chest expired"] = "That crew chest has expired",
	["chest opened"] = "You already opened that crew chest",
	["chest points"] = "Add 30 crew points to earn the chest",
	["chest locked"] = "Your crew has not reached its goal yet",
	["battle locked"] = "That battle chest isn't yours to open",
	["war locked"] = "Your crew needs more war points for that chest",
	["war points"] = "Score 20 war points yourself to earn war chests",
	["no war"] = "Your crew has no war this week",
	["not rival"] = "They're not in the rival crew",
	["no ghost"] = "They have no car to race yet",
	["no war races"] = "No war races left today",
	["try again"] = "That didn't work. Try again.",
	["not playing"] = "They aren't playing Cartopia right now",
	["not friends"] = "You can only join your friends",
	["couldn't join"] = "Couldn't join their server. Try again.",
	["already helped"] = "You already helped there today",
	["town done"] = "That's all 5 helps here today",
	["day done"] = "You've helped plenty of towns today. Come back tomorrow!",
	["not a business"] = "Only businesses need a hand",
	["already in a party"] = "You're already in a kart party",
	["The party has already started"] = "That kart party has already started",
	["The party is full"] = "That kart party is full",
	["Wait for someone to join"] = "Wait for someone to join your party",
	["Your visitor already left town."] = "Your visitor already left town.",
	["You already raced them"] = "Your visitor already left town.",
}

-- Asks the server to run a store action, e.g. Remote.act("tapBuilding", uid).
-- Returns ok and the action's result (or why it was refused).
function Remote.act(name: string, ...: any): (boolean, any)
	local sent, ok, result = pcall(actRemote.InvokeServer, actRemote, name, ...)
	if not sent then
		warn(`[Cartopia] {name}: {ok}`)
		failed:Fire("Couldn't reach the server. Try again.")
		return false, "no answer"
	end
	if not ok then
		warn(`[Cartopia] {name} refused: {result}`)
		failed:Fire(WHY[result] or NameWait.words(result) or "That didn't work. Try again.")
	end
	return ok, result
end

-- Asks the server's race desk (server/Races): "rivals", "campaign", "start" { mode, which } or
-- "finish" (the race's presses). Returns ok and the answer, toasting why when it's refused
-- (quiet: no toast, for the menu's own lookups).
function Remote.race(op: string, arg: any?, quiet: boolean?): (boolean, any)
	local sent, ok, result = pcall(raceRemote.InvokeServer, raceRemote, op, arg)
	if not sent then
		warn(`[Cartopia] race {op}: {ok}`)
		failed:Fire("Couldn't reach the server. Try again.")
		return false, "no answer"
	end
	if not ok then
		warn(`[Cartopia] race {op} refused: {result}`)
		-- Out of fuel opens the fuel menu instead (the server sends it with the snapshot).
		if not quiet and result ~= "need fuel" then
			failed:Fire(WHY[result] or "That didn't work. Try again.")
		end
	end
	return ok, result
end

-- Opens crates on the server (server/Crates): count of crate id, or the free crate from source
-- `free`. Returns the opens for the reveal, or nil (the "you need" popup or a toast says why).
function Remote.crate(id: string, free: string?, count: number?): { any }?
	local sent, ok, result = pcall(crateRemote.InvokeServer, crateRemote, id, free, count or 1)
	if not sent then
		warn(`[Cartopia] crate {id}: {ok}`)
		failed:Fire("Couldn't reach the server. Try again.")
		return nil
	end
	if not ok then
		warn(`[Cartopia] crate {id} refused: {result}`)
		-- Short on coins or level opens the "you need" popup instead (sent with the snapshot); a
		-- free crate never needs anything, so one that didn't open says so.
		if result ~= "not opened" or (free ~= nil and free ~= "") then
			failed:Fire(WHY[result] or "Couldn't open the crate. Try again.")
		end
		return nil
	end
	return result
end

-- Spins today's Daily Spin on the server (server/Crates spin, through the Crate remote). Returns
-- the spin { slice, open } for the wheel to land on, or nil (with a toast saying why).
function Remote.spin(): any?
	local sent, ok, result = pcall(crateRemote.InvokeServer, crateRemote, "wheel")
	if not sent then
		warn(`[Cartopia] wheel: {ok}`)
		failed:Fire("Couldn't reach the server. Try again.")
		return nil
	end
	if not ok then
		warn(`[Cartopia] wheel refused: {result}`)
		failed:Fire(if result == "spun today" then "Spun today. Back tomorrow!" else WHY[result] or "Couldn't spin. Try again.")
		return nil
	end
	return result
end

-- The Bank's gem and car packs (server/Purchases): "shop" -> { open, packs = { [id] = { robux,
-- owned } } }, or "buy" with a pack id, which opens Roblox's purchase prompt. Returns ok and the
-- answer or why not ("soon", "owned").
function Remote.bank(op: string, id: string?): (boolean, any)
	local bankRemote = remotes:FindFirstChild("Bank") :: RemoteFunction?
	if not bankRemote then
		return false, "soon"
	end
	local sent, ok, result = pcall(bankRemote.InvokeServer, bankRemote, op, id)
	if not sent then
		warn(`[Cartopia] bank {op}: {ok}`)
		return false, "no answer"
	end
	return ok, result
end

-- Playing together (server/Social): "players", "visit" (user id), "home", "help" (building uid)
-- or "join" (a friend's user id). Returns ok and the answer, toasting why when it's refused.
function Remote.social(op: string, arg: any?, quiet: boolean?): (boolean, any)
	local sent, ok, result = pcall(socialRemote.InvokeServer, socialRemote, op, arg)
	if not sent then
		warn(`[Cartopia] social {op}: {ok}`)
		failed:Fire("Couldn't reach the server. Try again.")
		return false, "no answer"
	end
	if not ok and not quiet then
		failed:Fire(WHY[result] or NameWait.words(result) or "That didn't work. Try again.")
	end
	return ok, result
end

-- What a refusal from Remote.social means, in words (for a screen that says it itself: ask with quiet).
function Remote.words(result: any): string
	return WHY[result] or NameWait.words(result) or (if type(result) == "string" and string.match(result, "^%u") then result else "Try again")
end

-- Brings the player's web town over with a code from the web game's Settings (server/WebLink).
-- Returns ok, or false and what to tell the player.
local LINK_WHY = {
	code = "That code didn't work. Get a new one on the web.",
	other = "That web town is already on another Roblox account",
	offline = "Couldn't reach the web game. Try again soon.",
	tries = "Too many tries. Rejoin to try again.",
	["slow down"] = "Wait a moment, then try again",
	["town not loaded"] = "Your town is still loading",
}
function Remote.webLink(code: string): (boolean, string?)
	local sent, ok, why = pcall(webLinkRemote.InvokeServer, webLinkRemote, code)
	if not sent then
		return false, "Couldn't reach the server. Try again."
	end
	if ok then
		return true, nil
	end
	return false, LINK_WHY[why] or "That didn't work. Try again."
end

-- Buys a beaten campaign boss's car (server/RivalCars): ok, and why not ("beat", "owned",
-- "coins", "busy"), toasting anything but coins (the caller opens the coins card for that).
function Remote.rivalCar(chapter: number): (boolean, string?)
	local fn = remotes:FindFirstChild("RivalCar") :: RemoteFunction?
	if not fn then
		failed:Fire("Couldn't reach the server. Try again.")
		return false, "busy"
	end
	local sent, ok, why = pcall(fn.InvokeServer, fn, "buy", chapter)
	if not sent then
		failed:Fire("Couldn't reach the server. Try again.")
		return false, "busy"
	end
	if not ok and why ~= "coins" then
		failed:Fire(if why == "owned" then "That car is already in your garage" elseif why == "beat" then "Beat that boss in the Campaign first" else "That didn't work. Try again.")
	end
	return ok == true, why
end

-- Town visitors (server/Visitors): "next", or "claim" / "leave" with the visitor's id. Returns ok
-- and the answer or why not, quietly (the visitors' own toasts say what happened).
function Remote.visitor(op: string, id: string?): (boolean, any)
	local visitorRemote = remotes:FindFirstChild("Visitor") :: RemoteFunction?
	if not visitorRemote then
		return false, "soon"
	end
	local sent, ok, result = pcall(visitorRemote.InvokeServer, visitorRemote, op, id)
	if not sent then
		warn(`[Cartopia] visitor {op}: {ok}`)
		return false, "no answer"
	end
	return ok, result
end

townEvent.OnClientEvent:Connect(function(snap)
	store.useGame.getState().loadSave(snap.save)
	store.useGame.setState({ need = snap.need, panel = snap.panel })
	-- One-off news for the pop-ups (client/Popups); each pop-up clears its own when closed.
	if snap.popups and next(snap.popups) ~= nil then
		store.useGame.setState(snap.popups)
	end
	Remote.last = snap
	-- Rusty's search in progress (not part of the save), or nil.
	Remote.search = snap.search
	changed:Fire(snap)
end)

-- Asks the server for a car's mod meshes (they load the first time a car needs them) and waits
-- until they're here. Returns at once when they already are.
local meshesHere: { [string]: boolean } = {}
function Remote.meshesFor(car: string)
	if meshesHere[car] then
		return
	end
	local sent, ok = pcall(meshRemote.InvokeServer, meshRemote, car)
	if sent and ok then
		meshesHere[car] = true
	end
end

-- The mod and custom paint meshes of every car in a race, asked for all at once, waiting at most
-- timeout seconds (a race won't hold its start for a slow pack). Without them another racer's
-- spoiler or panels came out as grey boxes: their cars' packs had never been asked for on this
-- client (Kegan, 2026-12-17). Each look is { model, mods?, panels? }.
function Remote.meshesForRacers(looks: { any }, timeout: number?)
	local waiting = 0
	local asked: { [string]: boolean } = {}
	for _, look in looks do
		local model = type(look) == "table" and look.model
		local dressed = type(look) == "table" and ((type(look.mods) == "table" and #look.mods > 0) or look.panels ~= nil)
		if type(model) == "string" and dressed and not meshesHere[model] and not asked[model] then
			asked[model] = true
			waiting += 1
			task.spawn(function()
				Remote.meshesFor(model)
				waiting -= 1
			end)
		end
	end
	local start = os.clock()
	while waiting > 0 and os.clock() - start < (timeout or 4) do
		task.wait(0.05)
	end
end

-- The model library's name for a building at a level ("<id>@<level>"; level 1 is just the id),
-- asking the server to add it the first time (only the level 1 models are there from the start).
local levelAsked: { [string]: boolean } = {}
function Remote.levelPicture(id: string, level: number): string
	if level <= 1 then
		return id
	end
	local key = `{id}@{level}`
	if not levelAsked[key] then
		levelAsked[key] = true
		levelPictureEvent:FireServer(id, level)
	end
	return key
end

return Remote

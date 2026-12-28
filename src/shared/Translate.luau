--!strict
-- Turns the game's English into another language from a dictionary (the web's src/i18n/translate.ts,
-- dictionaries converted by tools/i18n/build.mjs into shared/I18n/<lang>). A line with `{}` or a
-- lone `#` in the web's dictionary is a pattern here: "Win {} races" also covers "Win 12 races".
-- A translation fills its gaps in order with `{}`, or by position with `{0}`, `{1}`.

local Translate = {}

type Pattern = { pat: string, to: string }
export type Compiled = { exact: { [string]: string }, byWord: { [string]: { Pattern } }, loose: { Pattern }, cache: { [string]: string | false }, size: number }

local CACHE_MAX = 4000
local SEP = " · "

-- exacts: the dictionary's exact lines (in parts); pats: { longest word, Lua pattern, translation }.
function Translate.compile(exacts: { { [string]: string } }, pats: { { string } }): Compiled
	local exact = {}
	for _, part in exacts do
		for en, to in part do
			exact[en] = to
		end
	end
	local byWord: { [string]: { Pattern } } = {}
	local loose: { Pattern } = {}
	for _, p in pats do
		local entry = { pat = p[2], to = p[3] }
		if p[1] == "" then
			table.insert(loose, entry)
		else
			local list = byWord[p[1]]
			if not list then
				list = {}
				byWord[p[1]] = list
			end
			table.insert(list, entry)
		end
	end
	return { exact = exact, byWord = byWord, loose = loose, cache = {}, size = 0 }
end

-- The words of three or more letters, lowercase, each once, in order.
local function words(text: string): { string }
	local out, seen = {}, {}
	for w in string.gmatch(string.lower(text), "%a+") do
		if #w >= 3 and not seen[w] then
			seen[w] = true
			table.insert(out, w)
		end
	end
	return out
end

local function fill(to: string, gaps: { string }): string
	local i = 0
	return (string.gsub(to, "{(%d*)}", function(n: string)
		if n == "" then
			i += 1
			return gaps[i] or ""
		end
		return gaps[(tonumber(n) :: number) + 1] or ""
	end))
end

local function find(c: Compiled, text: string): string?
	local hit = c.exact[text]
	if hit then
		return hit
	end
	if not string.find(text, "%a%a") then
		return nil
	end
	local tried = {}
	local list = words(text)
	table.insert(list, "")
	for _, w in list do
		local pats = if w == "" then c.loose else c.byWord[w]
		if pats and not tried[pats] then
			tried[pats] = true
			for _, p in pats :: { Pattern } do
				local m = { string.match(text, p.pat) }
				if #m > 0 then
					-- Gaps are usually numbers or names; a gap that is itself English in the dictionary is translated too.
					local gaps = {}
					for k, g in m do
						gaps[k] = c.exact[g] or g
					end
					return fill(p.to, gaps)
				end
			end
		end
	end
	return nil
end

local function upFirst(s: string): string
	-- (The first letter may be more than one byte: á, ç.)
	local first = utf8.offset(s, 2) or #s + 1
	return string.upper(string.sub(s, 1, first - 1)) .. string.sub(s, first)
end

-- The translation of one piece of text (trimmed), or nil when the dictionary has none. Past the
-- dictionary's own lines it also tries the line with a capital the game added, a count in
-- brackets ("Compact (1)"), an icon in front, and each part of a line joined with " · " ("Back Streets · 1/5").
function Translate.lookup(c: Compiled, text: string): string?
	local known = c.cache[text]
	if known ~= nil then
		return if known == false then nil else known :: string
	end
	local out = find(c, text)
	if out == nil and string.find(text, "^%u%l") then
		local low = find(c, string.lower(string.sub(text, 1, 1)) .. string.sub(text, 2))
		if low ~= nil then
			out = upFirst(low)
		end
	end
	if out == nil then
		local head, count = string.match(text, "^(.-)( %(%d[%d,]*%))$")
		if head and head ~= "" then
			local h = Translate.lookup(c, head)
			if h ~= nil then
				out = h .. (count :: string)
			end
		end
	end
	if out == nil and string.find(text, SEP, 1, true) then
		local parts = string.split(text, SEP)
		local any = false
		for i, p in parts do
			local d = Translate.lookup(c, p)
			if d ~= nil then
				parts[i] = d
				any = true
			end
		end
		if any then
			out = table.concat(parts, SEP)
		end
	end
	-- An icon in front ("🌐  Language", "🏁 Quick race"): the web draws the two apart, so its
	-- dictionary has the words alone.
	if out == nil then
		local pre, rest = string.match(text, "^([^%w%s%(%[]+%s+)(.+)$")
		if pre and rest then
			local r = Translate.lookup(c, rest)
			if r ~= nil then
				out = pre .. r
			end
		end
	end
	if c.size > CACHE_MAX then
		c.cache = {}
		c.size = 0
	end
	c.cache[text] = if out == nil then false else out
	c.size += 1
	return out
end

-- Kegan: no "·" dots between the parts of a line ("Chapter 2 · Back Streets"). The web's words
-- and the dictionaries still join parts with them (lookup splits on them), so the game's screens
-- turn each into a plain gap as they draw (client/Lang): "Chapter 2   Back Streets".
local DOT = "\xC2\xB7"
Translate.GAP = "   "
function Translate.nodots(text: string): string
	if not string.find(text, DOT, 1, true) then
		return text
	end
	local out = string.gsub(text, " *\xC2\xB7 *", Translate.GAP)
	out = string.gsub(out, "^%s+", "")
	out = string.gsub(out, "%s+$", "")
	return out
end

-- Roblox's emoji font (Twemoji 0.5.1, read from Studio's own copy 2026-12-28) stops at Emoji 12:
-- every newer one draws as nothing. Each the game's words use, and what's drawn instead; client/Lang
-- swaps them on every screen. tools/check/labels.mjs fails on a new one that isn't listed. (Words out
-- in the world, on signs and carts, aren't swapped: write one that draws.)
Translate.EMOJI = {
	["🪙"] = "💰",
	["🛞"] = "⚙️",
	["🫧"] = "🔵", -- Bubble Shield, the Bubble Pop card
	["🪽"] = "🌬️", -- car mods: spoilers, downforce
	["🪶"] = "🎈", -- light cars
	["🛻"] = "🚙",
	["🪩"] = "🕺", -- the club
	["🪅"] = "🎉", -- the sombrero
	["🪞"] = "🔆", -- the sunbeam's mirror
	["🪣"] = "💧", -- the well
	["🪧"] = "📍", -- road signs, For sale
	["🪨"] = "⛰️", -- the sea stacks
	["🪵"] = "💥", -- the attic floor giving way
	["🫒"] = "🌿", -- Ollie Oakhurst's olive green
	["🛝"] = "🎠", -- the playground
	["🛟"] = "🏊", -- the pool
	["🪪"] = "👤", -- your username
	["🫡"] = "👮", -- the prison officer
} :: { [string]: string }
-- Finds a line that may hold one (they all start with one of these three bytes after F0 9F).
Translate.NEW_EMOJI = "\xF0\x9F[\x9B\xAA\xAB]"
function Translate.emoji(text: string): string
	if not string.find(text, Translate.NEW_EMOJI) then
		return text
	end
	return (string.gsub(text, "\xF0\x9F[\x80-\xBF][\x80-\xBF]", Translate.EMOJI))
end

-- Translate keeping one leading and one trailing space if the text had them.
function Translate.text(c: Compiled, raw: string): string?
	local text = string.gsub(string.gsub(raw, "%s+", " "), "^ ", "")
	text = string.gsub(text, " $", "")
	if text == "" then
		return nil
	end
	local to = Translate.lookup(c, text)
	if to == nil then
		return nil
	end
	local lead = if string.find(raw, "^%s") then " " else ""
	local trail = if string.find(raw, "%s$") then " " else ""
	return lead .. to .. trail
end

return Translate
